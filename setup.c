#include <stdlib.h>

#include "setup.h"

#include "zrand.h"

static BodyDesc create_rnd_shape(int parent_idx)
	{
	float pick = zrand_f32();

	BodyDesc shape;

	shape.parent_idx = parent_idx;
	shape.material_density = 1.0;
	if (parent_idx < 0)
		{
		shape.init_x = zrand_f64() * 1000;
		shape.init_y = zrand_f64() * 1000;
		}
	else
		{
		shape.init_x = 0;
		shape.init_y = 0;
		}

	shape.init_angle = zrand_f64() * 2 * M_PI;
	shape.parent_anchor_x = zrand_f64();
	shape.parent_anchor_y = zrand_f64();
	shape.child_hinge_x = zrand_f64();
	shape.child_hinge_y = zrand_f64();

	shape.rest_angle = zrand_f64() * 2 * M_PI;
	shape.target_angle = zrand_f64() * 2 * M_PI;
	shape.motor_force = 10 * zrand_f64();
	shape.elasticity = zrand_f64();
	shape.damping = zrand_f64();

	if (pick < 0.3333)
		{
		shape.type = SHAPE_RECT;
		shape.geom.rect.w = zrand_f64() * 5 + 2;
		shape.geom.rect.h = zrand_f64() * 5 + 2;
		}
	else if (pick < 0.6666)
		{
		shape.type = SHAPE_CIRCLE;
		shape.geom.circle.r = zrand_f64() * 2 + 1;
		}
	else
		{
		shape.type = SHAPE_TRIANGLE;
		shape.geom.tri.base = zrand_f64() * 5 + 2;
		shape.geom.tri.height = zrand_f64() * 5 + 2;
		}

	return shape;
	}

Body2D *create_ini_pop(int n, int *count)
	{
	int sum = 0;
	int sizes[n];
	for (int i = 0; i < n; i++)
		{
		sizes[i] = zrand_range(2, 5);
		sum += sizes[i];
		}

	*count = sum;

	Body2D *bodies = calloc(sizeof(Body2D), sum);

	BodyDesc tmp[6];

	int idx = 0;
	for (int i = 0; i < n; i++)
		{
		tmp[0] = create_rnd_shape(-1);
		for (int b = 1; b < sizes[i]; b++)
			{
			tmp[b] = create_rnd_shape(b - 1);
			}
		bodies_from_desc(tmp, sizes[i], bodies + idx, idx);
		idx += sizes[i];
		}

	return bodies;
	}

/*	BodyDesc parts[3] = {{.type = SHAPE_RECT,
                          .parent_idx = -1,
                          .material_density = 1.0f,
                          .geom.rect = {.w = 2.0f, .h = 1.0f},
                          .init_x = 0.0f,
                          .init_y = 0.0f,
                          .init_angle = 0.0f},
                         {.type = SHAPE_TRIANGLE,
                          .parent_idx = 0,
                          .material_density = 1.0f,
                          .geom.tri = {.base = 1.5f, .height = 1.2f},
                          .parent_anchor_x = -1.0f,
                          .parent_anchor_y = 0.0f,
                          .child_hinge_x = 0.0f,
                          .child_hinge_y = 0.6f,
                          .rest_angle = 0.0f,
                          .target_angle = 0.0f,
                          .motor_force = 15.0f,
                          .elasticity = 40.0f,
                          .damping = 4.0f},
                         {.type = SHAPE_CIRCLE,
                          .parent_idx = 0,
                          .material_density = 1.0f,
                          .geom.circle = {.r = 0.45f},
                          .parent_anchor_x = 0.2f,
                          .parent_anchor_y = 0.5f,
                          .child_hinge_x = 0.0f,
                          .child_hinge_y = -0.45f,
                          .rest_angle = 0.0f,
                          .target_angle = 0.0f,
                          .motor_force = 8.0f,
                          .elasticity = 25.0f,
                          .damping = 2.5f}};

*/
