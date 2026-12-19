#include <stdlib.h>

#include "ini.h"
#include "setup.h"

#include "zrand.h"

static ShapeDesc create_rnd_shape(int parent_idx, int maxx, int maxy)
	{
	float pick = zrand_f32();

	ShapeDesc shape;

	shape.parent_idx = parent_idx;
	shape.material_density = 1.0;
	if (parent_idx < 0)
		{
		shape.geom.x = zrand_f64() * maxx;
		shape.geom.y = zrand_f64() * maxy;
		}
	else
		{
		shape.geom.x = 0;
		shape.geom.y = 0;
		}

	shape.geom.angle = zrand_f64() * 2 * M_PI;
	shape.parent_anchor_x = 2 * (zrand_f64() - 0.5);
	shape.parent_anchor_y = 2 * (zrand_f64() - 0.5);
	shape.child_hinge_x = 2 * (zrand_f64() - 0.5);
	shape.child_hinge_y = 2 * (zrand_f64() - 0.5);

	shape.rest_angle = zrand_f64() * 2 * M_PI;
	shape.target_angle = zrand_f64() * 2 * M_PI;
	shape.motor_force = 50 * zrand_f64();
	shape.elasticity = 50 * zrand_f64();
	shape.damping = 5 * zrand_f64();

	if (pick < 0.3333)
		{
		shape.geom.type = SHAPE_RECT;
		shape.geom.geom.rect.w = zrand_f64() * 5 + 2;
		shape.geom.geom.rect.h = zrand_f64() * 5 + 2;
		}
	else if (pick < 0.6666)
		{
		shape.geom.type = SHAPE_CIRCLE;
		shape.geom.geom.circle.r = zrand_f64() * 2 + 1;
		}
	else
		{
		shape.geom.type = SHAPE_TRIANGLE;
		shape.geom.geom.tri.base = zrand_f64() * 5 + 2;
		shape.geom.geom.tri.height = zrand_f64() * 5 + 2;
		}

	return shape;
	}

Animal create_rnd_animal(int idx, int size)
	{
	return (Animal){.body = idx,
	                .size = size,
	                .energy = 1,
	                .amplitude_t = zrand_f64() * 3,
	                .amplitude_b = zrand_f64() * 3,
	                .period_t = zrand_f64() * 20,
	                .period_b = zrand_f64() * 10};
	}

void create_ini_pop(int n, int *count, Shape2D **shapes, Geometry **geom,
                    Animal **animals, int maxx, int maxy)
	{
	int sum = 0;
	int sizes[n];
	for (int i = 0; i < n; i++)
		{
		sizes[i] = zrand_range(2, 7);
		sum += sizes[i];
		}

	*count = sum;

	*shapes = calloc(sizeof(Shape2D), sum);
	*geom = calloc(sizeof(Geometry), sum);
	*animals = calloc(sizeof(Animal), n);

	ShapeDesc tmp[7];

	int idx = 0;
	for (int i = 0; i < n; i++)
		{
		tmp[0] = create_rnd_shape(-1, maxx, maxy);
		for (int b = 1; b < sizes[i]; b++)
			{
			// tmp[b] = create_rnd_shape(b - 1, maxx, maxy);
			tmp[b] = create_rnd_shape(zrand_range(0, b - 1), maxx, maxy);
			}
		shapes_from_desc(tmp, sizes[i], *shapes + idx, *geom + idx, idx);
		(*animals)[i] = create_rnd_animal(idx, sizes[i]);
		idx += sizes[i];
		}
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
