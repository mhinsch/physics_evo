#include <math.h>
#include <stdio.h>

#include "physics.h"

#include "draw.h"

/* Create once at init */
Texture2D make_circle_texture(int size)
	{
	RenderTexture2D rt = LoadRenderTexture(size, size);
	BeginTextureMode(rt);
	ClearBackground(BLANK);
	DrawCircleV((Vector2){size * 0.5f, size * 0.5f}, size * 0.45f, WHITE);
	EndTextureMode();
	Texture2D tex = rt.texture;
	/* Note: RenderTexture Y is flipped in OpenGL; handle via negative source
	 * height or shader */
	return tex;
	}

static inline Vector2 to_world(float bx, float by, float ang, float lx,
                               float ly)
	{
	float c = cosf(ang);
	float s = sinf(ang);
	return (Vector2){bx + c * lx - s * ly, by + s * lx + c * ly};
	}

static inline float span(const Geometry *shape)
	{
	if (shape->type == SHAPE_CIRCLE)
		{
		return 2 * shape->geom.circle.r;
		}
	if (shape->type == SHAPE_TRIANGLE)
		{
		return shape->geom.tri.base + shape->geom.tri.height;
		}
	return fmaxf(shape->geom.rect.h, shape->geom.rect.w);
	}

void draw_bodies_fast(const Geometry *shapes, const Color *colors, int count,
                      Texture2D circle_tex, Camera2D cam)
	{
	/* Optional simple view bounds check */
	float half_w = (GetScreenWidth() * 0.5f) / cam.zoom;
	float half_h = (GetScreenHeight() * 0.5f) / cam.zoom;
	float min_x = cam.target.x - half_w;
	float max_x = cam.target.x + half_w;
	float min_y = cam.target.y - half_h;
	float max_y = cam.target.y + half_h;

	/* Pass 1: Batch all triangles & rectangle quads in one RL_TRIANGLES stream
	 */
	rlSetTexture(rlGetTextureIdDefault());
	rlDisableBackfaceCulling();
	rlBegin(RL_TRIANGLES);

	for (int i = 0; i < count; i++)
		{
		const Geometry *b = &shapes[i];
		const Color col = colors[i];
		float pad = span(b);
		if (b->x + pad < min_x || b->x - pad > max_x || b->y + pad < min_y ||
		    b->y - pad > max_y)
			{
			continue;
			}

		rlColor4ub(col.r, col.g, col.b, col.a);

		if (b->type == SHAPE_RECT)
			{
			float hw = b->geom.rect.w * 0.5f;
			float hh = b->geom.rect.h * 0.5f;
			Vector2 p0 = to_world(b->x, b->y, b->angle, -hw, -hh);
			Vector2 p1 = to_world(b->x, b->y, b->angle, hw, -hh);
			Vector2 p2 = to_world(b->x, b->y, b->angle, hw, hh);
			Vector2 p3 = to_world(b->x, b->y, b->angle, -hw, hh);

			rlVertex2f(p0.x, p0.y);
			rlVertex2f(p1.x, p1.y);
			rlVertex2f(p2.x, p2.y);
			rlVertex2f(p0.x, p0.y);
			rlVertex2f(p2.x, p2.y);
			rlVertex2f(p3.x, p3.y);
			}
		else if (b->type == SHAPE_TRIANGLE)
			{
			/* Local vertices relative to centroid (base/3, height/3) */
			float cx = b->geom.tri.base / 3.0f;
			float cy = b->geom.tri.height / 3.0f;
			Vector2 v0 = to_world(b->x, b->y, b->angle, -cx, -cy);
			Vector2 v1 =
			    to_world(b->x, b->y, b->angle, b->geom.tri.base - cx, -cy);
			Vector2 v2 =
			    to_world(b->x, b->y, b->angle, -cx, b->geom.tri.height - cy);

			rlVertex2f(v0.x, v0.y);
			rlVertex2f(v1.x, v1.y);
			rlVertex2f(v2.x, v2.y);
			}
		}

	rlEnd();

	/* Pass 2: Draw circles as textured quads (batches under circle_tex) */
	Rectangle src = {0.0f, 0.0f, (float)circle_tex.width,
	                 -(float)circle_tex.height};
	for (int i = 0; i < count; i++)
		{
		const Geometry *b = &shapes[i];
		const Color col = colors[i];
		if (b->type != SHAPE_CIRCLE)
			continue;

		float r = b->geom.circle.r;
		if (b->x + r < min_x || b->x - r > max_x || b->y + r < min_y ||
		    b->y - r > max_y)
			{
			continue;
			}

		/* Circle texture was drawn with radius ~0.45 * size; scale dst slightly
		 * so radius matches */
		float draw_r = r / (2 * 0.45f);
		Rectangle dst = {b->x, b->y, draw_r * 2.0f, draw_r * 2.0f};
		Vector2 origin = {draw_r, draw_r};
		// DrawTexturePro(circle_tex, src, dst, origin, b->angle * RAD2DEG,
		// col);
		DrawTexturePro(circle_tex, src, dst, origin, 0, col);
		}
	}
