
#include "common.h"
#include "draw.h"
#include "setup.h"
#include "ui.h"

#include <assert.h>
#include <math.h>
#include <raylib.h>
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

#define MEASURE_C 100

double bench_now(void)
	{
	static struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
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

typedef struct
	{
	float x, y;
	float d;
	} Spd;

float record_speed(const Animal *animals, int count, const Geometry *geom,
                   Spd *spd, int *fastest)
	{
	float max_v = 0;
	for (int i = 0; i < count; i++)
		{
		int g = animals[i].body;
		if (spd[i].x != 0 || spd[i].y != 0)
			{
			float dx = geom[g].x - spd[i].x;
			float dy = geom[g].y - spd[i].y;
			spd[i].d = sqrt(dx * dx + dy * dy);
			if (spd[i].d > max_v)
				{
				max_v = spd[i].d;
				*fastest = i;
				}
			}
		spd[i].x = geom[g].x;
		spd[i].y = geom[g].y;
		}

	return max_v;
	}

int main(int argc, char **argv)
	{
	UIParams uipars = {
	    .zoom_min = 0.5f, .zoom_max = 8.0f, .window_w = 2000, .window_h = 1200};

	uipars.world_w = uipars.window_w * 2;
	uipars.world_h = uipars.window_h * 2;

	InitWindow(uipars.window_w, uipars.window_h,
	           "Raylib v5 (atlas+cull) - 10000 shapes");
	SetWindowPosition(80, 80);
	SetTargetFPS(60);

	Camera2D camera;
	camera_init(&camera, uipars);

	char renderer[64];

	bool running = true;

	double now_sim = 0;
	double sim_dt = 0.001;
	double sim_t = 0;
	int sim_count = 0;

	double now_render = 0;
	double render_dt = 0;
	double render_t = 0;
	double render_count = 0;

	int t = 0;

	int pop_count = 10000;
	int shape_count = 0;
	Shape2D *shapes;
	Geometry *geom;
	Animal *animals;

	create_ini_pop(pop_count, &shape_count, &shapes, &geom, &animals,
	               uipars.world_w, uipars.world_h);
	Color *colors = rnd_colors(shape_count);
	Fluid2D fluid = {.density = 1,
	                 .drag_normal = 1.2,
	                 .drag_tangent = 0.1,
	                 .rot_drag = 0.15,
	                 .gx = 0,
	                 .gy = 0,
	                 .flow_vx = 0,
	                 .flow_vy = 0};

	Texture2D circle = make_circle_texture(256);

	int speedup = 5;

	int fastest = 0;
	Spd *spd = calloc(sizeof(Spd), pop_count);

	while (running && !WindowShouldClose())
		{

		if (IsMouseButtonDown(MOUSE_BUTTON_LEFT))
			{
			Vector2 delta = GetMouseDelta();
			camera_pan(&camera, uipars, delta.x, delta.y);
			}
		if (IsMouseButtonDown(MOUSE_BUTTON_RIGHT))
			{
			Geometry *sh = &geom[animals[fastest].body];
			camera_zoom_to(&camera, uipars, sh->x, sh->y);
			}

		float wheel = GetMouseWheelMove();
		if (wheel != 0.0f)
			{
			Vector2 mouse = GetMousePosition();
			camera_zoom_at(&camera, uipars, mouse.x, mouse.y, wheel);
			}

		now_sim = bench_now();
		if (t % 3 == 0)
			{
			sim_step_animals(animals, pop_count, shapes, t);
			}

		for (int s = 0; s < speedup; s++)
			{
			sim_step(shapes, geom, shape_count, &fluid, 0.01, 3);
			}
		sim_dt = bench_now() - now_sim;
		sim_t += sim_dt;
		if (sim_count++ >= MEASURE_C)
			{
			printf("sim: %g\n", sim_t / sim_count);
			sim_t = 0;
			sim_count = 0;
			float max_v = record_speed(animals, pop_count, geom, spd, &fastest);

			printf("fastest: %g\n", max_v);
			}
		//		printf(".");

		BeginDrawing();
		BeginMode2D(camera);
		ClearBackground((Color){20, 20, 20, 255});
		now_render = bench_now();
		draw_bodies_fast(geom, colors, shape_count, circle, camera);
		render_dt = bench_now() - now_render;
		render_t += render_dt;
		if (render_count++ >= MEASURE_C)
			{
			printf("render: %g\n", render_t / render_count);
			render_t = 0;
			render_count = 0;
			}
		EndMode2D();
		EndDrawing();

		t++;
		}

	CloseWindow();
	return 0;
	}
