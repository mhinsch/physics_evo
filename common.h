#ifndef COMMON_H
#define COMMON_H

#include <stdbool.h>
#include <stdint.h>

#define WINDOW_WIDTH 1280
#define WINDOW_HEIGHT 720
#define OBJECT_COUNT 10000

/* v4 renders a world 2x wider and 2x taller than the window (4x the area). */
#define WORLD_WIDTH (WINDOW_WIDTH * 2)
#define WORLD_HEIGHT (WINDOW_HEIGHT * 2)

#define CAMERA_ZOOM_MIN 0.5f
#define CAMERA_ZOOM_MAX 8.0f

#define SQRT2 1.4142135623730951f

typedef struct
	{
	float x, y; /* top-left of the visible area, in world coordinates */
	float zoom;
	} DemoCamera;

void camera_init(DemoCamera *camera);
void camera_clamp(DemoCamera *camera);
void camera_pan(DemoCamera *camera, float dx_screen, float dy_screen);
void camera_zoom_at(DemoCamera *camera, float screen_x, float screen_y,
                    float wheel);

#define SPEED_MIN 60.0f
#define SPEED_MAX 240.0f

#define BACKGROUND_R 15
#define BACKGROUND_G 15
#define BACKGROUND_B 20

static float clampf(float value, float min_value, float max_value)
	{
	if (value < min_value)
		{
		return min_value;
		}
	if (value > max_value)
		{
		return max_value;
		}
	return value;
	}

#endif
