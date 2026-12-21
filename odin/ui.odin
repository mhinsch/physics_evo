package main

import "core:math"
import rl "vendor:raylib"

UIParams :: struct
{
	zoom_min: f32,
	zoom_max: f32,
	window_w: int,
	window_h: int,
	world_w:  int,
	world_h:  int,
}


handle_input :: proc(camera: ^rl.Camera2D, uipars: UIParams, fx: f32, fy: f32)
{
	if rl.IsMouseButtonDown(.LEFT)
	{
		delta := rl.GetMouseDelta()
		camera_pan(camera, uipars, delta.x, delta.y)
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
