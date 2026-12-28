package main

remove_dead_animals :: proc(
	animals: []Animal,
	shapes: []Shape2D,
	geom: []Geometry,
	segments: []Segment,
	descs: []ShapeDesc,
) -> (
	int,
	int,
)
{
	a_gap := 0
	s_gap := 0

	for a in 0 ..< len(animals)
	{
		if is_dead(animals[a])
		{
			a_gap += 1
			s_gap += animals[a].size
		}
		else
		{
			// old index of animal's body and geom
			s_idx := animals[a].body
			a_size := animals[a].size
			copy(geom[s_idx - s_gap:][:a_size], geom[s_idx:][:a_size])
			copy(segments[s_idx - s_gap:][:a_size], segments[s_idx:][:a_size])
			copy(shapes[s_idx - s_gap:][:a_size], shapes[s_idx:][:a_size])
			copy(descs[s_idx - s_gap:][:a_size], descs[s_idx:][:a_size])
			for i in s_idx - s_gap + 1 ..< s_idx - s_gap + a_size
			{
				shapes[i].parent_idx -= s_gap
			}
			animals[a - a_gap] = animals[a]
			animals[a - a_gap].body = s_idx - s_gap
		}
	}
	return len(animals) - a_gap, len(shapes) - s_gap
}


ReprPlan :: struct
{
	idx:      int,
	n_shapes: int,
}


pop_sim_step :: proc(
	animals: ^[dynamic]Animal,
	shapes: ^[dynamic]Shape2D,
	geoms: ^[dynamic]Geometry,
	segments: ^[dynamic]Segment,
	descs: ^[dynamic]ShapeDesc,
) -> (
	int,
	int,
)
{
	n_died := len(animals)
	n_a, n_s := remove_dead_animals(animals[:], shapes[:], geoms[:], segments[:], descs[:])
	resize(animals, n_a)
	resize(shapes, n_s)
	resize(geoms, n_s)
	resize(segments, n_s)
	resize(descs, n_s)
	n_died -= len(animals)

	repr_plan := make([dynamic]ReprPlan, 0)
	defer delete(repr_plan)
	new_n_s := len(shapes)
	new_n_a := len(animals)

	for a, i in animals
	{
		n_s := does_reproduce(a, get_animal(shapes[:], a), get_animal(geoms[:], a))
		if n_s > 0 && new_n_s + n_s < cap(shapes) && new_n_a + 1 < cap(animals)
		{
			append(&repr_plan, ReprPlan{i, n_s})
			new_n_s += n_s
			new_n_a += 1
		}
	}

	for r in repr_plan
	{
		resize(animals, len(animals) + 1)
		a := &animals[r.idx]
		new_a := &animals[len(animals) - 1]
		new_a^ = a^
		new_a.body = len(shapes)
		new_a.size = r.n_shapes

		resize(shapes, len(shapes) + r.n_shapes)
		resize(geoms, len(geoms) + r.n_shapes)
		resize(segments, len(segments) + r.n_shapes)
		resize(descs, len(descs) + r.n_shapes)

		reproduce(
			a,
			get_animal(shapes[:], a^),
			get_animal(geoms[:], a^),
			get_animal(segments[:], a^),
			get_animal(descs[:], a^),
			new_a,
			get_animal(shapes[:], new_a^),
			get_animal(geoms[:], new_a^),
			get_animal(segments[:], new_a^),
			get_animal(descs[:], new_a^),
			new_a.body,
		)
	}

	return n_died, len(repr_plan)
}
