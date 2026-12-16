#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdio.h>

#include "ini.h"

static void compute_shape_props(const ShapeDesc *desc, float *out_area,
                                float *out_mass, float *out_inertia,
                                float *out_span, float *out_com_x,
                                float *out_com_y)
	{
	float area = 0.0f;
	float inertia = 0.0f;
	float span = 0.0f;
	float com_x = 0.0f;
	float com_y = 0.0f;

	switch (desc->geom.type)
		{
	case SHAPE_RECT:
		{
		float w = desc->geom.geom.rect.w;
		float h = desc->geom.geom.rect.h;
		area = w * h;
		float m = desc->material_density * area;
		inertia = (m * (w * w + h * h)) / 12.0f;
		span = fmaxf(w, h);
		com_x = 0.0f;
		com_y = 0.0f;
		break;
		}
	case SHAPE_CIRCLE:
		{
		float r = desc->geom.geom.circle.r;
		area = (float)M_PI * r * r;
		float m = desc->material_density * area;
		inertia = 0.5f * m * r * r;
		span = 2.0f * r;
		com_x = 0.0f;
		com_y = 0.0f;
		break;
		}
	case SHAPE_TRIANGLE:
		{
		/* Right triangle with legs along +X (base) and +Y (height) */
		float b = desc->geom.geom.tri.base;
		float h = desc->geom.geom.tri.height;
		area = 0.5f * b * h;
		float m = desc->material_density * area;
		/* Centroidal moment of inertia for triangle: m * (b^2 + h^2) / 18 */
		inertia = (m * (b * b + h * h)) / 18.0f;
		span = hypotf(b, h);
		com_x = b / 3.0f;
		com_y = h / 3.0f;
		break;
		}
		}

	*out_area = area;
	*out_mass = desc->material_density * area;
	*out_inertia = inertia;
	*out_span = span;
	*out_com_x = com_x;
	*out_com_y = com_y;
	}

static void rot2d_create(float x, float y, float ang, float *ox, float *oy)
	{
	float c = cosf(ang);
	float s = sinf(ang);
	*ox = c * x - s * y;
	*oy = s * x + c * y;
	}

/* Builds `out_bodies` from `descs`. Assumes `descs` is ordered topologically
   (parent_idx < i whenever parent_idx >= 0). Returns number of bodies created.
 */
int shapes_from_desc(const ShapeDesc *descs, int count, Shape2D *out_bodies,
                     Geometry *out_geom, int parent_idx_offs)
	{
	if (!descs || !out_bodies || count <= 0)
		return 0;

	for (int i = 0; i < count; i++)
		{
		const ShapeDesc *d = &descs[i];
		Shape2D *b = &out_bodies[i];
		Geometry *g = &out_geom[i];

		float com_x = 0.0f, com_y = 0.0f;
		compute_shape_props(d, &b->area, &b->mass, &b->inertia, &b->span,
		                    &com_x, &com_y);

		*g = d->geom;
		b->parent_idx = d->parent_idx;
		b->rest_angle = d->rest_angle;
		b->target_angle = d->target_angle;
		b->motor_force = d->motor_force;
		b->elasticity = d->elasticity;
		b->damping = d->damping;
		b->action = 1.0;

		b->vx = 0.0f;
		b->vy = 0.0f;
		b->omega = 0.0f;
		b->fx = 0.0f;
		b->fy = 0.0f;
		b->torque = 0.0f;

		if (d->parent_idx < 0 || d->parent_idx >= i)
			{
			/* Root (or fallback) body */
			b->parent_idx = -1;
			b->parent_anchor_x = 0.0f;
			b->parent_anchor_y = 0.0f;
			b->local_offset_x = 0.0f;
			b->local_offset_y = 0.0f;
			// printf("%g, %g\n", g->x, g->y);
			}
		else
			{
			const Shape2D *parent_b = &out_bodies[d->parent_idx];
			const Geometry *parent_g = &out_geom[d->parent_idx];
			// update, so that it's consistent with population
			b->parent_idx += parent_idx_offs;

			/* Hinge point in child's CoM-relative frame */
			float hinge_rel_x = d->child_hinge_x - com_x;
			float hinge_rel_y = d->child_hinge_y - com_y;

			/* Vector from child's hinge to child's CoM (matches -local_offset
			 * in sim_step) */
			b->local_offset_x = -hinge_rel_x;
			b->local_offset_y = -hinge_rel_y;
			b->parent_anchor_x = d->parent_anchor_x;
			b->parent_anchor_y = d->parent_anchor_y;

			/* Initial angle and world CoM aligned cleanly to parent's hinge */
			g->angle = parent_g->angle + d->rest_angle;

			float pax, pay;
			rot2d_create(b->parent_anchor_x, b->parent_anchor_y,
			             parent_g->angle, &pax, &pay);
			float jx = parent_g->x + pax;
			float jy = parent_g->y + pay;

			float cox, coy;
			rot2d_create(hinge_rel_x, hinge_rel_y, g->angle, &cox, &coy);
			g->x = jx - cox;
			g->y = jy - coy;
			// printf("->%g, %g\n", g->x, g->y);
			}
		}

	return count;
	}
