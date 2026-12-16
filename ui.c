#include "ui.h"

#include "common.h"

#include <math.h>

void camera_init(Camera2D *camera, UIParams pars)
	{
	camera->offset =
	    (Vector2){GetRenderWidth() / 2.0f, GetRenderHeight() / 2.0f};
	camera->target = camera->offset; //(Vector2){250, 250};
	camera->rotation = 0.0f;
	camera->zoom = 1.0f;
	}

void camera_clamp(Camera2D *camera, UIParams pars)
	{
	camera->zoom = clampf(camera->zoom, pars.zoom_min, pars.zoom_max);

	float min_target_x = camera->offset.x / camera->zoom;
	float min_target_y = camera->offset.y / camera->zoom;

	float max_target_x =
	    pars.world_w - (pars.window_w - camera->offset.x) / camera->zoom;
	float max_target_y =
	    pars.world_h - (pars.window_h - camera->offset.y) / camera->zoom;

	camera->target.x = clampf(camera->target.x, min_target_x, max_target_x);
	camera->target.y = clampf(camera->target.y, min_target_y, max_target_y);
	}

void camera_pan(Camera2D *camera, UIParams pars, float dx_screen,
                float dy_screen)
	{
	camera->target.x -= dx_screen / camera->zoom;
	camera->target.y -= dy_screen / camera->zoom;
	camera_clamp(camera, pars);
	}

void camera_zoom_at(Camera2D *camera, UIParams pars, float screen_x,
                    float screen_y, float wheel)
	{
	Vector2 mouse = GetMousePosition();
	float old_zoom = camera->zoom;
	float new_zoom =
	    clampf(old_zoom * powf(1.1f, wheel), pars.zoom_min, pars.zoom_max);

	float mx = mouse.x - camera->offset.x;
	float my = mouse.y - camera->offset.y;

	float world_x = camera->target.x + mx / old_zoom;
	float world_y = camera->target.y + my / old_zoom;

	camera->zoom = new_zoom;
	camera->target.x = world_x - mx / new_zoom;
	camera->target.y = world_y - my / new_zoom;
	camera_clamp(camera, pars);

	/*if (wheel == 0.0f)
	    {
	    return;
	    }

	float world_x = camera->target.x + screen_x / camera->zoom;
	float world_y = camera->target.y + screen_y / camera->zoom;

	camera->zoom =
	    clampf(camera->zoom * powf(1.1f, wheel), pars.zoom_min, pars.zoom_max);

	camera->target.x = world_x - screen_x / camera->zoom;
	camera->target.y = world_y - screen_y / camera->zoom;
	camera_clamp(camera, pars);*/
	}
