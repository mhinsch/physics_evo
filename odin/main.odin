package main

import "core:c"
import "core:fmt"
import "core:math"
import "core:time"
import rl "vendor:raylib"

MEASURE_C :: 100

SIZE_SCALE_MIN :: 2.0 / 3.0
SIZE_SCALE_MAX :: 1.5
ROTATE_SPEED_MIN :: 0.2
ROTATE_SPEED_MAX :: 0.8

bench_now :: proc() -> f64
{
	return f64(time.tick_now()._nsec) * 1e-9
}


rnd_colors :: proc(n: int) -> [dynamic]rl.Color
{
	colors := make([dynamic]rl.Color, n)
	for c := 0; c < n; c += 1
	{
		colors[c] = rl.Color {
			u8(100 + rnd_range(0, 150)),
			u8(100 + rnd_range(0, 150)),
			u8(100 + rnd_range(0, 150)),
			255,
		}
	}

	return colors
}

Spd :: struct
{
	x, y: f32,
	d:    f32,
}

record_speed :: proc(animals: []Animal, geom: []Geometry, spd: []Spd, fastest: ^int) -> f32
{
	max_v := f32(0)
	for a, i in animals
	{
		g := a.body
		if spd[i].x != 0 || spd[i].y != 0
		{
			dx := geom[g].x - spd[i].x
			dy := geom[g].y - spd[i].y
			spd[i].d = math.sqrt_f32(dx * dx + dy * dy)
			if spd[i].d > max_v
			{
				max_v = spd[i].d
				fastest^ = i
			}
		}
		spd[i].x = geom[g].x
		spd[i].y = geom[g].y
	}

	return max_v
}

main :: proc()
{
	uipars := UIParams \
	{
		zoom_min = 0.5,
		zoom_max = 8.0,
		window_w = 2000,
		window_h = 1200,
	}

	uipars.world_w = uipars.window_w * 2
	uipars.world_h = uipars.window_h * 2

	rl.InitWindow(
		c.int(uipars.window_w),
		c.int(uipars.window_h),
		"Raylib v5 (atlas+cull) - 10000 shapes",
	)
	rl.SetWindowPosition(80, 80)
	rl.SetTargetFPS(60)

	camera: rl.Camera2D
	camera_init(&camera, uipars)

	running := true
	_ = running

	now_sim := f64(0)
	sim_dt := f64(0.001)
	sim_t := f64(0)
	sim_count := 0

	now_render := f64(0)
	render_dt := f64(0)
	render_t := f64(0)
	render_count := 0

	t := 0

	pop_count := 10000
	shapes, geom, animals, shape_count := create_ini_pop(pop_count, uipars.world_w, uipars.world_h)
	colors := rnd_colors(shape_count)
	fluid := Fluid2D \
	{
		density      = 1,
		drag_normal  = 1.2,
		drag_tangent = 0.1,
		rot_drag     = 0.15,
		gx           = 0,
		gy           = 0,
		flow_vx      = 0.0,
		flow_vy      = 0.0,
	}

	circle := make_circle_texture(256)

	speedup := 5

	fastest := 0
	spd := make([dynamic]Spd, pop_count)

	for !rl.WindowShouldClose()
	{
		if rl.IsMouseButtonDown(.LEFT)
		{
			delta := rl.GetMouseDelta()
			camera_pan(&camera, uipars, delta.x, delta.y)
		}
		if rl.IsMouseButtonDown(.RIGHT)
		{
			sh := &geom[animals[fastest].body]
			camera_zoom_to(&camera, uipars, sh.x, sh.y)
		}

		wheel := rl.GetMouseWheelMove()
		if wheel != 0.0
		{
			mouse := rl.GetMousePosition()
			camera_zoom_at(&camera, uipars, mouse.x, mouse.y, wheel)
		}

		now_sim = bench_now()
		if t % 3 == 0
		{
			sim_step_animals(animals[:], shapes[:], t)
		}

		for s in 0 ..< speedup
		{
			sim_step(shapes[:], geom[:], shape_count, &fluid, 0.01, 3)
		}
		sim_dt = bench_now() - now_sim
		sim_t += sim_dt

		if sim_count >= MEASURE_C
		{
			fmt.printf("sim: %g\n", sim_t / f64(sim_count))
			sim_t = 0
			sim_count = 0
			max_v := record_speed(animals[:], geom[:], spd[:], &fastest)
			fmt.printf("fastest: %g\n", max_v)
		}
		sim_count += 1

		rl.BeginDrawing()
		rl.BeginMode2D(camera)
		rl.ClearBackground(rl.Color{20, 20, 20, 255})

		now_render = bench_now()
		draw_bodies_fast(geom[:], colors[:], circle, camera)
		render_dt = bench_now() - now_render
		render_t += render_dt
		if render_count >= MEASURE_C
		{
			fmt.printf("render: %g\n", render_t / f64(render_count))
			render_t = 0
			render_count = 0
		}
		render_count += 1

		rl.EndMode2D()
		rl.EndDrawing()

		t += 1
	}

	rl.CloseWindow()
}
