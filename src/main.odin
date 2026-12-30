package main

import "core:c"
import "core:fmt"
import "core:math"
import "core:os"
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


measure :: proc(animals: []Animal, geom: []Geometry) -> (int, f32, f32, f32, int, int)
{
	max_v := f32(0)
	fastest := 0
	mean := f32(0)
	mean_en := f32(0)
	count := 0
	oldest := 0
	max_gen := 0

	for &a, i in animals
	{
		g := a.body
		if a.age > 50
		{
			dx := geom[g].x - a.oldx
			dy := geom[g].y - a.oldy
			assert(a.age > 0, "age")
			assert(!math.is_nan(geom[g].x), "geomx")
			assert(!math.is_nan(a.oldx), "oldx")
			assert(!math.is_nan(dx), "dx")
			assert(!math.is_nan(dy), "dy")
			a.d = math.sqrt_f32(dx * dx + dy * dy) / f32(a.age)
			mean += a.d
			count += 1
			if a.d > max_v
			{
				max_v = a.d
				fastest = i
			}
		}
		mean_en += a.energy
		oldest = max(oldest, a.age)
		max_gen = max(max_gen, a.generation)
	}

	return fastest, max_v, mean / f32(count), mean_en / f32(len(animals)), oldest, max_gen
}

main :: proc()
{
	config := load_config(os.args)
	uipars := UIParams \
	{
		zoom_min = config.zoom_min,
		zoom_max = config.zoom_max,
		window_w = config.window_width,
		window_h = config.window_height,
	}

	uipars.world_w = uipars.window_w * 2
	uipars.world_h = uipars.window_h * 2

	rl.InitWindow(c.int(uipars.window_w), c.int(uipars.window_h), "Pysics Evo")
	rl.SetWindowPosition(80, 80)
	rl.SetTargetFPS(i32(config.target_fps))

	camera: rl.Camera2D
	camera_init(&camera, uipars)

	now_sim := f64(0)
	sim_dt := f64(0.001)
	sim_t := f64(0)
	sim_count := 0
	fast_fps := false

	now_render := f64(0)
	render_dt := f64(0)
	render_t := f64(0)
	render_count := 0

	t := 0
	t_pop := 0

	shapes, geoms, segments, animals, descs := create_ini_pop(
		config.ini_population,
		config.max_population,
		config.eels,
		uipars.world_w,
		uipars.world_h,
		i32(config.max_shapes),
	)
	res_rows := uipars.window_h / 10
	res_cols := uipars.window_w / 10
	food := create_ini_food(i32(uipars.world_w), i32(uipars.world_h), 10, 50000, 1)
	resources := make([dynamic]Resource, 10000)
	n_food := config.food
	fluid := Fluid2D \
	{
		density      = config.fluid_density,
		drag_normal  = config.drag_normal,
		drag_tangent = config.drag_tangent,
		rot_drag     = config.rot_drag,
		gx           = config.gravity_x,
		gy           = config.gravity_y,
		flow_vx      = 0.0,
		flow_vy      = 0.0,
		max_x        = f32(uipars.world_w),
		max_y        = f32(uipars.world_h),
	}

	atlas := make_segment_atlas(64)

	physics_pool: PhysicsPool
	physics_pool_init(&physics_pool)
	defer physics_pool_destroy(&physics_pool)

	fastest := 0
	fastest_x := f32(0)
	fastest_y := f32(0)
	max_v := f32(0)
	mean_v := f32(0)
	mean_en := f32(0)
	oldest := 0
	max_gen := 0

	n_repr := 0
	n_died := 0
	nutrition := config.nutrition
	info := InfoOverlay{}
	info_init(&info)
	defer info_destroy(&info)

	for !rl.WindowShouldClose()
	{
		handle_input(&camera, uipars, fastest_x, fastest_y, &n_food, &nutrition, &fast_fps)
		info_update(&info, &camera, animals[:], shapes[:], geoms[:], segments[:])

		now_sim = bench_now()
		for i in 0 ..< n_food
		{
			add_rnd(food)
		}

		if t % config.sim_animal_freq == 0
		{
			sim_step_animals(
				animals[:],
				shapes[:],
				geoms[:],
				segments[:],
				t,
				food,
				nutrition,
				config.upkeep_cost,
				config.movement_cost,
			)
			if t_pop % config.sim_pop_freq == 0
			{
				n_m, n_p := pop_sim_step(&animals, &shapes, &geoms, &segments, &descs)
				n_died += n_m
				n_repr += n_p
			}
			t_pop += 1
		}


		physics_pool_run(
			&physics_pool,
			shapes[:],
			geoms[:],
			animals[:],
			&fluid,
			config.dt,
			config.pos_iters,
			config.speedup,
		)
		sim_dt = bench_now() - now_sim
		sim_t += sim_dt

		if sim_count >= MEASURE_C
		{
			fmt.printf("sim: %g\n", sim_t / f64(sim_count))
			sim_t = 0
			sim_count = 0
			fastest, max_v, mean_v, mean_en, oldest, max_gen = measure(animals[:], geoms[:])
			fmt.printf("fastest: %g, mean: %g\n", max_v, mean_v)
			fmt.printf("%dx%g food, energy: %g\n", n_food, nutrition, mean_en)
			fmt.printf(
				"%d\tpop: %d -%d, +%d; mage: %d, mgen %d\n",
				t / 100,
				len(animals),
				n_died,
				n_repr,
				oldest,
				max_gen,
			)
			n_repr = 0
			n_died = 0
			fastest_x = geoms[animals[fastest].body].x
			fastest_y = geoms[animals[fastest].body].y
		}
		sim_count += 1

		rl.BeginDrawing()
		rl.BeginMode2D(camera)
		rl.ClearBackground(rl.Color{20, 20, 20, 255})

		now_render = bench_now()
		draw_bodies_fast(geoms[:], segments[:], atlas, camera)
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
		draw_resource_points(food, camera, 0.5, uipars.window_w, uipars.window_h)
		draw_info_overlay(&info)
		rl.EndDrawing()
		t += 1
	}

	rl.CloseWindow()
}
