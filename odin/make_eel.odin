package main

EEL_SHAPE_COUNT :: 7

make_eel :: proc(
	animals: []Animal,
	shapes: []Shape2D,
	geom: []Geometry,
	animal_idx: int,
	shape_idx: int,
	start_x, start_y: f32,
) -> int
{
	if animal_idx < 0 || animal_idx >= len(animals)
	{
		return 0
	}
	if shape_idx < 0 ||
	   shape_idx + EEL_SHAPE_COUNT > len(shapes) ||
	   shape_idx + EEL_SHAPE_COUNT > len(geom)
	{
		return 0
	}

	length := f32(3.0)
	eel_h := [EEL_SHAPE_COUNT]f32{1.5, 1.5, 1.4, 1.2, 1.0, 0.8, 0.6}

	descs: [EEL_SHAPE_COUNT]ShapeDesc
	for i in 0 ..< EEL_SHAPE_COUNT
	{
		s := &descs[i]
		s^ = ShapeDesc{}
		s.material_density = 1.0
		s.geom.type = SHAPE_RECT
		s.geom.geom.rect.w = length
		s.geom.geom.rect.h = eel_h[i]
		s.geom.x = start_x - f32(i) * length
		s.geom.y = start_y
		s.geom.angle = 0

		s.parent_idx = i == 0 ? -1 : i - 1
		if i > 0
		{
			s.parent_anchor_x = -length * 0.5
			s.parent_anchor_y = 0
			s.child_hinge_x = length * 0.5
			s.child_hinge_y = 0
			s.rest_angle = 0
			s.target_angle = 0
			s.elasticity = 15.0 + rnd_f32() * 15
			s.damping = 1 + rnd_f32()
			s.motor_force = 10 + rnd_f32() * 10
		}
	}

	shapes_from_desc(
		descs[:],
		EEL_SHAPE_COUNT,
		shapes[shape_idx:shape_idx + EEL_SHAPE_COUNT],
		geom[shape_idx:shape_idx + EEL_SHAPE_COUNT],
		shape_idx,
	)

	for i in 0 ..< EEL_SHAPE_COUNT
	{
		shapes[shape_idx + i].action = 0
	}

	animals[animal_idx] = Animal \
	{
		body        = shape_idx,
		size        = EEL_SHAPE_COUNT,
		oldx        = geom[shape_idx].x,
		oldy        = geom[shape_idx].y,
		energy      = 50,
		age         = 1,
		amplitude_t = 0.1 + rnd_f32() * 0.3,
		amplitude_b = 0.1 + rnd_f32() * 0.3,
		period_t    = 10.0 + rnd_f32() * 10,
		period_b    = 1.0 + rnd_f32(),
	}

	return EEL_SHAPE_COUNT
}
