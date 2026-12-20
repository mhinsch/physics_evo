package main

import "core:math"

create_rnd_shape :: proc(parent_idx: int, maxx: int, maxy: int) -> ShapeDesc
{
	pick := rnd_f32()

	shape := ShapeDesc{}

	shape.parent_idx = parent_idx
	shape.material_density = rnd_f32() * 0.4 + 0.8
	if parent_idx < 0
	{
		shape.geom.x = f32(rnd_f64() * f64(maxx))
		shape.geom.y = f32(rnd_f64() * f64(maxy))
	}
	else
	{
		shape.geom.x = 0
		shape.geom.y = 0
	}

	shape.geom.angle = f32(rnd_f64() * 2 * f64(M_PI))
	shape.parent_anchor_x = f32(2 * (rnd_f64() - 0.5))
	shape.parent_anchor_y = f32(2 * (rnd_f64() - 0.5))
	shape.child_hinge_x = f32(2 * (rnd_f64() - 0.5))
	shape.child_hinge_y = f32(2 * (rnd_f64() - 0.5))

	shape.rest_angle = f32(rnd_f64() * 2 * f64(M_PI))
	shape.target_angle = f32(rnd_f64() * 2 * f64(M_PI))
	shape.motor_force = f32(50 * rnd_f64())
	shape.elasticity = f32(50 * rnd_f64())
	shape.damping = f32(5 * rnd_f64())

	if pick < 0.3333
	{
		shape.geom.type = SHAPE_RECT
		area := rnd_f32() * 20 + 1
		one_side := math.sqrt(area) * math.exp_f32(-rnd_f32() * math.ln_f32(0.2))
		pick := rnd_f32() > 0.5
		shape.geom.geom.rect.w = pick ? one_side : area / one_side
		shape.geom.geom.rect.h = !pick ? one_side : area / one_side
	}
	else if pick < 0.6666
	{
		shape.geom.type = SHAPE_CIRCLE
		shape.geom.geom.circle.r = rnd_f32() * 2 + 0.6
	}
	else
	{
		shape.geom.type = SHAPE_TRIANGLE
		area := rnd_f32() * 20 + 1
		one_side := math.sqrt(area) * math.exp_f32(-rnd_f32() * math.ln_f32(0.2))
		pick := rnd_f32() > 0.5
		shape.geom.geom.tri.base = pick ? one_side : area / one_side
		shape.geom.geom.tri.height = !pick ? one_side : area / one_side
		//shape.geom.geom.tri.base = f32(rnd_f64() * 5 + 0.8)
		//shape.geom.geom.tri.height = f32(rnd_f64() * 5 + 0.8)
	}

	return shape
}

create_rnd_animal :: proc(idx: int, size: int) -> Animal
{
	return Animal {
		body = idx,
		size = size,
		energy = 50,
		age = 1,
		amplitude_t = f32(rnd_f64() * 3),
		amplitude_b = f32(rnd_f64() * 3),
		period_t = f32(rnd_f64() * 20),
		period_b = f32(rnd_f64() * 10),
	}
}

create_ini_pop :: proc(
	n: int,
	maxx: int,
	maxy: int,
	max_size: i32 = 7,
) -> (
	[dynamic]Shape2D,
	[dynamic]Geometry,
	[dynamic]Animal,
	[dynamic]ShapeDesc,
)
{
	sum := 0
	sizes := make([]int, n)
	defer delete(sizes)

	n_eels := 0 //min(5000, n)

	for i in 0 ..< n_eels
	{
		sizes[i] = EEL_SHAPE_COUNT
		sum += sizes[i]
	}

	for i in n_eels ..< n
	{
		sizes[i] = int(rnd_range(2, max_size))
		sum += sizes[i]
	}

	shape_count := sum

	shapes := make([dynamic]Shape2D, sum)
	geoms := make([dynamic]Geometry, sum)
	animals := make([dynamic]Animal, n)
	descs := make([dynamic]ShapeDesc, sum)

	idx := 0
	for i in 0 ..< n
	{
		if i < n_eels
		{
			desc, animal := make_eel(rnd_f32() * 1000, rnd_f32() * 1000, idx)
			copy(descs[idx:][:len(desc)], desc[:])
			animals[i] = animal
		}
		else
		{
			descs[idx] = create_rnd_shape(-1, maxx, maxy)
			for b in 1 ..< sizes[i]
			{
				descs[idx + b] = create_rnd_shape(int(rnd_range(0, i32(b - 1))), maxx, maxy)
			}
			animals[i] = create_rnd_animal(idx, sizes[i])
		}
		shapes_from_desc(
			descs[idx:][:sizes[i]],
			shapes[idx:][:sizes[i]],
			geoms[idx:][:sizes[i]],
			idx,
		)
		animals[i].oldx = geoms[idx].x
		animals[i].oldy = geoms[idx].y
		idx += sizes[i]
	}

	return shapes, geoms, animals, descs
}
