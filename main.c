
#include "common.h"
#include "draw.h"
#include "setup.h"

#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define ZRAND_IMPLEMENTATION
#include "zrand.h"

#define TAU 6.28318530717958647692
#define SQRT3_2 0.8660254037844386f

#define SIZE_SCALE_MIN (2.0f / 3.0f)
#define SIZE_SCALE_MAX 1.5f
#define ROTATE_SPEED_MIN 0.2f
#define ROTATE_SPEED_MAX 0.8f

void camera_init(Camera2D *camera)
	{
	camera->target = (Vector2){0, 0};
	camera->offset =
	    (Vector2){GetRenderWidth() / 2.0f, GetRenderHeight() / 2.0f};
	camera->rotation = 0.0f;
	camera->zoom = 1.0f;
	}

void camera_clamp(Camera2D *camera)
	{
	camera->zoom = clampf(camera->zoom, CAMERA_ZOOM_MIN, CAMERA_ZOOM_MAX);

	float view_width = (float)WINDOW_WIDTH / camera->zoom;
	float view_height = (float)WINDOW_HEIGHT / camera->zoom;

	camera->target.x =
	    clampf(camera->target.x, 0.0f, (float)WORLD_WIDTH - view_width);
	camera->target.y =
	    clampf(camera->target.y, 0.0f, (float)WORLD_HEIGHT - view_height);
	}

void camera_pan(Camera2D *camera, float dx_screen, float dy_screen)
	{
	camera->target.x -= dx_screen / camera->zoom;
	camera->target.y -= dy_screen / camera->zoom;
	camera_clamp(camera);
	}

Color *rnd_colors(int n)
	{
	Color *colors = calloc(sizeof(Color), n);
	for (int c = 0; c < n; c++)
		{
		colors[c] =
		    (Color){100 + zrand_range(0, 150), 100 + zrand_range(0, 150),
			        100 + zrand_range(0, 150), 255};
		}

	return colors;
	}

void camera_zoom_at(Camera2D *camera, float screen_x, float screen_y,
                    float wheel)
	{
	if (wheel == 0.0f)
		{
		return;
		}

	float world_x = camera->target.x + screen_x / camera->zoom;
	float world_y = camera->target.y + screen_y / camera->zoom;

	camera->zoom = clampf(camera->zoom * powf(1.1f, wheel), CAMERA_ZOOM_MIN,
	                      CAMERA_ZOOM_MAX);

	camera->target.x = world_x - screen_x / camera->zoom;
	camera->target.y = world_y - screen_y / camera->zoom;
	camera_clamp(camera);
	}

int main(int argc, char **argv)
	{
	InitWindow(WINDOW_WIDTH, WINDOW_HEIGHT,
	           "Raylib v5 (atlas+cull) - 10000 shapes");
	SetWindowPosition(80, 80);
	SetTargetFPS(0);

	Camera2D camera;
	camera_init(&camera);

	char renderer[64];

	double replace_accum = 0.0;
	uint64_t title_frames = 0;
	uint64_t replacements = 0;
	bool running = true;

	int pop_count = 0;
	Shape2D *shapes;
	Geometry *geom;

	create_ini_pop(20, &pop_count, &shapes, &geom);
	Color *colors = rnd_colors(pop_count);
	Fluid2D fluid = {.density = 1,
	                 .drag_normal = 1.2,
	                 .drag_tangent = 0.1,
	                 .rot_drag = 0.15,
	                 .gx = 0,
	                 .gy = 0,
	                 .flow_vx = 0,
	                 .flow_vy = 0};

	Texture2D circle = make_circle_texture(256);

	while (running && !WindowShouldClose())
		{

		if (IsMouseButtonDown(MOUSE_BUTTON_LEFT))
			{
			Vector2 delta = GetMouseDelta();
			camera_pan(&camera, delta.x, delta.y);
			}

		float wheel = GetMouseWheelMove();
		if (wheel != 0.0f)
			{
			Vector2 mouse = GetMousePosition();
			camera_zoom_at(&camera, mouse.x, mouse.y, wheel);
			}

		// replace_accum += (double)dt;

		sim_step(shapes, geom, pop_count, &fluid, 0.01, 3);

		//		printf(".");

		BeginDrawing();
		BeginMode2D(camera);
		ClearBackground((Color){20, 20, 20, 255});
		draw_bodies_fast(geom, colors, pop_count, circle, camera);
		EndMode2D();
		EndDrawing();
		}

	CloseWindow();
	return 0;
	}
