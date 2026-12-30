package main

import "core:math"

create_rnd_shape :: proc(parent_idx: int, maxx: int, maxy: int, scale: f32 = 1.0) -> ShapeDesc
{
	pick := rnd_f32()

	shape := ShapeDesc{}

	shape.parent_idx = parent_idx
	shape.material_density = rnd_f32() * 0.4 + 0.8
	if parent_idx < 0
	{
		shape.geom.x = f32(rnd_f32() * f32(maxx))
		shape.geom.y = f32(rnd_f32() * f32(maxy))
	}
	else
	{
		shape.geom.x = 0
		shape.geom.y = 0
	}

	shape.geom.angle = rnd_f32() * 2 * M_PI
	shape.parent_anchor_x = 2 * (rnd_f32() - 0.5)
	shape.parent_anchor_y = 2 * (rnd_f32() - 0.5)
	shape.child_hinge_x = 2 * (rnd_f32() - 0.5)
	shape.child_hinge_y = 2 * (rnd_f32() - 0.5)

	shape.rest_angle = rnd_f32() * 2 * M_PI
	shape.target_angle = rnd_f32() * 2 * M_PI
	shape.motor_force = 50 * rnd_f32()
	shape.elasticity = 50 * rnd_f32()
	shape.damping = 5 * rnd_f32()

	if pick < 0.3333
	{
		shape.geom.type = SHAPE_RECT
		area := scale * rnd_f32() * 20 + 1
		one_side := math.sqrt(area) * math.exp_f32(-rnd_f32() * math.ln_f32(0.2))
		pick := rnd_f32() > 0.5
		shape.geom.geom.rect.w = pick ? one_side : area / one_side
		shape.geom.geom.rect.h = !pick ? one_side : area / one_side
	}
	else if pick < 0.6666
	{
		shape.geom.type = SHAPE_CIRCLE
		area := scale * rnd_f32() * 20 + 1
		one_side := math.sqrt(area) * math.exp_f32(-rnd_f32() * math.ln_f32(0.2))
		pick := rnd_f32() > 0.5
		shape.geom.geom.circle.rx = (pick ? one_side : area / one_side) / 2
		shape.geom.geom.circle.ry = (!pick ? one_side : area / one_side) / 2
	}
	else
	{
		shape.geom.type = SHAPE_TRIANGLE
		area := scale * rnd_f32() * 20 + 1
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
		min_energy = math.INF_F32,
		repro_idx = i32(size),
		color = rnd_color(),
	}
}

create_ini_pop :: proc(
	n: int,
	max_n: int,
	n_eels: int,
	maxx: int,
	maxy: int,
	max_size: i32,
) -> (
	[dynamic]Shape2D,
	[dynamic]Geometry,
	[dynamic]Segment,
	[dynamic]Animal,
	[dynamic]ShapeDesc,
)
{
	assert(max_n >= n, "maximum number")
	assert(n_eels <= n, "eels")

	sum := 0
	sizes := make([]int, n)
	defer delete(sizes)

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
	max_n_shapes := sum + (max_n - n) * int(max_size)

	shapes := make([dynamic]Shape2D, sum, max_n_shapes)
	geoms := make([dynamic]Geometry, sum, max_n_shapes)
	segments := make([dynamic]Segment, sum, max_n_shapes)
	animals := make([dynamic]Animal, n, max_n)
	descs := make([dynamic]ShapeDesc, sum, max_n_shapes)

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
		assign_segment_types(geoms[idx:][:sizes[i]], segments[idx:][:sizes[i]])
		apply_animal_color(geoms[idx:][:sizes[i]], animals[i].color)
		animals[i].oldx = geoms[idx].x
		animals[i].oldy = geoms[idx].y
		advance_repro_idx(&animals[i], segments[idx:][:sizes[i]])
		idx += sizes[i]
	}

	return shapes, geoms, segments, animals, descs
}

assign_segment_types :: proc(geoms: []Geometry, segments: []Segment)
{
	for &seg in segments
	{
		seg.type = SegmentType(rnd_range(0, i32(SEG_NONE)))
	}

	segments[0].type = SEG_MOUTH
	segments[1].type = SEG_STORAGE
	if len(segments) > 2
	{
		segments[2].type = SEG_STORAGE
	}
}


create_ini_food :: proc(nx: i32, ny: i32, scale: i32, npre: i32 = 0, maxf: i32 = 1) -> FoodSpace
{
	fs := FoodSpace{}
	fs.nx = nx / scale
	fs.ny = ny / scale
	fs.scale = scale
	fs.maxf = maxf
	fs.food = make([dynamic]i32, fs.nx * fs.ny)


	for i in 0 ..< npre
	{
		add_rnd(fs)
	}

	return fs
}
