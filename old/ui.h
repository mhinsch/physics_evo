#include <raylib.h>

typedef struct
	{
	float zoom_min;
	float zoom_max;
	int window_w;
	int window_h;
	int world_w;
	int world_h;
	} UIParams;

void camera_init(Camera2D *camera, UIParams pars);
void camera_clamp(Camera2D *camera, UIParams pars);
void camera_pan(Camera2D *camera, UIParams pars, float dx_screen,
                float dy_screen);
void camera_zoom_at(Camera2D *camera, UIParams pars, float screen_x,
                    float screen_y, float wheel);
void camera_zoom_to(Camera2D *camera, UIParams pars, float world_x,
                    float world_y);
