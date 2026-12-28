#include "physics.h"
#include "raylib.h"
#include "rlgl.h"

Texture2D make_circle_texture(int size);

void draw_bodies_fast(const Geometry *bodies, const Color *colors, int count,
                      Texture2D circle_tex, Camera2D cam);
