package main

import "core:math"
import rl "vendor:raylib"

import "core:fmt"

UIParams :: struct
{
	zoom_min: f32,
	zoom_max: f32,
	window_w: int,
	window_h: int,
	world_w:  int,
	world_h:  int,
}


rnd_color :: proc() -> rl.Color
{
	return rl.Color {
		u8(100 + rnd_range(0, 150)),
		u8(100 + rnd_range(0, 150)),
		u8(100 + rnd_range(0, 150)),
		255,
	}
}


handle_input :: proc(
	camera: ^rl.Camera2D,
	uipars: UIParams,
	fx: f32,
	fy: f32,
	nf: ^int,
	nut: ^f32,
	fast_fps: ^bool,
)
{
	if rl.IsMouseButtonDown(.LEFT)
	{
		delta := rl.GetMouseDelta()
		camera_pan(camera, uipars, delta.x, delta.y)
	}
	if rl.IsMouseButtonDown(.MIDDLE) && !rl.IsKeyDown(.LEFT_SHIFT)
	{
		mouse := rl.GetMousePosition()
		camera_zoom_at(camera, uipars, mouse.x, mouse.y, 10)
	}

	if rl.IsMouseButtonDown(.MIDDLE) && rl.IsKeyDown(.LEFT_SHIFT)
	{
		mouse := rl.GetMousePosition()
		camera_zoom_at(camera, uipars, mouse.x, mouse.y, -20)
	}

	if rl.IsMouseButtonDown(.RIGHT)
	{
		camera_zoom_to(camera, uipars, fx, fy)
	}

	wheel := rl.GetMouseWheelMove()
	if wheel != 0.0
	{
		mouse := rl.GetMousePosition()
		camera_zoom_at(camera, uipars, mouse.x, mouse.y, wheel)
	}

	/* Keyboard camera controls */
	dt := rl.GetFrameTime()
	pan_speed := 600.0 * dt
	pan_x := f32(0.0)
	pan_y := f32(0.0)

	if rl.IsKeyDown(.W) || rl.IsKeyDown(.UP)
	{
		pan_y += pan_speed
	}
	if rl.IsKeyDown(.S) || rl.IsKeyDown(.DOWN)
	{
		pan_y -= pan_speed
	}
	if rl.IsKeyDown(.A) || rl.IsKeyDown(.LEFT)
	{
		pan_x += pan_speed
	}
	if rl.IsKeyDown(.D) || rl.IsKeyDown(.RIGHT)
	{
		pan_x -= pan_speed
	}
	if pan_x != 0.0 || pan_y != 0.0
	{
		camera_pan(camera, uipars, pan_x, pan_y)
	}

	zoom_in := rl.IsKeyDown(.EQUAL) || rl.IsKeyDown(.KP_ADD)
	zoom_out := rl.IsKeyDown(.MINUS) || rl.IsKeyDown(.KP_SUBTRACT)
	if zoom_in || zoom_out
	{
		zoom_factor := 1.0 + 2.0 * dt
		if !zoom_in
		{
			zoom_factor = 1.0 / zoom_factor
		}
		camera_zoom_center(camera, uipars, zoom_factor)
	}

	if rl.IsKeyPressed(.R)
	{
		camera_init(camera, uipars)
	}

	if rl.IsKeyPressed(.F)
	{
		if fast_fps^
		{
			rl.SetTargetFPS(60)
			fast_fps^ = false
		}
		else
		{
			rl.SetTargetFPS(0)
			fast_fps^ = true
		}
	}
	if rl.IsKeyPressed(.M) && !rl.IsKeyDown(.LEFT_SHIFT)
	{
		nf^ += 1
	}
	if rl.IsKeyPressed(.N) && !rl.IsKeyDown(.LEFT_SHIFT)
	{
		nf^ -= 1
	}
	if rl.IsKeyPressed(.M) && rl.IsKeyDown(.LEFT_SHIFT)
	{
		nut^ += 1
	}
	if rl.IsKeyPressed(.N) && rl.IsKeyDown(.LEFT_SHIFT)
	{
		nut^ -= 1
	}
}

camera_init :: proc(camera: ^rl.Camera2D, pars: UIParams)
{
	camera.offset = rl.Vector2{f32(rl.GetRenderWidth()) / 2.0, f32(rl.GetRenderHeight()) / 2.0}
	camera.target = camera.offset
	camera.rotation = 0.0
	camera.zoom = 1.0
	_ = pars
}

camera_clamp :: proc(camera: ^rl.Camera2D, pars: UIParams)
{
	camera.zoom = clamp(camera.zoom, pars.zoom_min, pars.zoom_max)

	min_target_x := camera.offset.x / camera.zoom
	min_target_y := camera.offset.y / camera.zoom

	max_target_x := f32(pars.world_w) - (f32(pars.window_w) - camera.offset.x) / camera.zoom
	max_target_y := f32(pars.world_h) - (f32(pars.window_h) - camera.offset.y) / camera.zoom

	camera.target.x = clamp(camera.target.x, min_target_x, max_target_x)
	camera.target.y = clamp(camera.target.y, min_target_y, max_target_y)
}

camera_pan :: proc(camera: ^rl.Camera2D, pars: UIParams, dx_screen: f32, dy_screen: f32)
{
	camera.target.x -= dx_screen / camera.zoom
	camera.target.y -= dy_screen / camera.zoom
	camera_clamp(camera, pars)
}

camera_zoom_at :: proc(
	camera: ^rl.Camera2D,
	pars: UIParams,
	screen_x: f32,
	screen_y: f32,
	wheel: f32,
)
{
	mouse := rl.GetMousePosition()
	_ = screen_x
	_ = screen_y
	old_zoom := camera.zoom
	new_zoom := clamp(old_zoom * math.pow_f32(1.1, wheel), pars.zoom_min, pars.zoom_max)

	mx := mouse.x - camera.offset.x
	my := mouse.y - camera.offset.y

	world_x := camera.target.x + mx / old_zoom
	world_y := camera.target.y + my / old_zoom

	camera.zoom = new_zoom
	camera.target.x = world_x - mx / new_zoom
	camera.target.y = world_y - my / new_zoom
	camera_clamp(camera, pars)
}

camera_zoom_to :: proc(camera: ^rl.Camera2D, pars: UIParams, world_x: f32, world_y: f32)
{
	new_zoom := pars.zoom_max

	camera.zoom = new_zoom
	camera.target.x = world_x
	camera.target.y = world_y
	camera_clamp(camera, pars)
}

camera_zoom_center :: proc(camera: ^rl.Camera2D, pars: UIParams, factor: f32)
{
	old_zoom := camera.zoom
	new_zoom := clamp(old_zoom * factor, pars.zoom_min, pars.zoom_max)

	/* Zoom around the center of the viewport, keeping the target fixed. */
	camera.zoom = new_zoom
	camera_clamp(camera, pars)
}
