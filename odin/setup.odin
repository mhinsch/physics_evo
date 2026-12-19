package main


create_rnd_shape :: proc(parent_idx: int, maxx: int, maxy: int) -> ShapeDesc
{
	pick := rnd_f32()

	shape := ShapeDesc{}

	shape.parent_idx = parent_idx
	shape.material_density = 1.0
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
		shape.geom.geom.rect.w = f32(rnd_f64() * 5 + 2)
		shape.geom.geom.rect.h = f32(rnd_f64() * 5 + 2)
	}
	else if pick < 0.6666
	{
		shape.geom.type = SHAPE_CIRCLE
		shape.geom.geom.circle.r = f32(rnd_f64() * 2 + 1)
	}
	else
	{
		shape.geom.type = SHAPE_TRIANGLE
		shape.geom.geom.tri.base = f32(rnd_f64() * 5 + 2)
		shape.geom.geom.tri.height = f32(rnd_f64() * 5 + 2)
	}

	return shape
}

create_rnd_animal :: proc(idx: int, size: int) -> Animal
{
	return Animal {
		body = idx,
		size = size,
		energy = 1,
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
	shapes: [dynamic]Shape2D,
	geom: [dynamic]Geometry,
	animals: [dynamic]Animal,
	shape_count: int,
)
{
	sum := 0
	sizes := make([]int, n)
	defer delete(sizes)
	for i in 0 ..< n
	{
		sizes[i] = int(rnd_range(2, max_size))
		sum += sizes[i]
	}

	shape_count = sum

	shapes = make([dynamic]Shape2D, sum)
	geom = make([dynamic]Geometry, sum)
	animals = make([dynamic]Animal, n)

	tmp := make([]ShapeDesc, max_size)
	defer delete(tmp)

	idx := 0
	for i in 0 ..< n
	{
		tmp[0] = create_rnd_shape(-1, maxx, maxy)
		for b in 1 ..< sizes[i]
		{
			tmp[b] = create_rnd_shape(int(rnd_range(0, i32(b - 1))), maxx, maxy)
		}
		shapes_from_desc(
			tmp[:sizes[i]],
			sizes[i],
			shapes[idx:idx + sizes[i]],
			geom[idx:idx + sizes[i]],
			idx,
		)
		animals[i] = create_rnd_animal(idx, sizes[i])
		idx += sizes[i]
	}

	return shapes, geom, animals, shape_count
}
