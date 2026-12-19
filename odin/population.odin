package main

remove_dead_animals :: proc(animals: []Animal, shapes: []Shape2D, geom: []Geometry) -> (int, int)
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
			copy(shapes[s_idx - s_gap:][:a_size], shapes[s_idx:][:a_size])
			for &s in shapes[s_idx - s_gap + 1:][:a_size - 1]
			{
				s.parent_idx -= s_gap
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
	geom: ^[dynamic]Geometry,
) -> (
	int,
	int,
)
{
	n_died := len(animals)
	n_a, n_s := remove_dead_animals(animals[:], shapes[:], geom[:])
	resize(animals, n_a)
	resize(shapes, n_s)
	resize(geom, n_s)
	n_died -= len(animals)

	repr_plan := make([dynamic]ReprPlan, 0)
	defer delete(repr_plan)
	new_n_s := len(shapes)
	new_n_a := len(animals)

	for a, i in animals
	{
		n_s := does_reproduce(a, animal_shapes(shapes[:], a), animal_geom(geom[:], a))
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
		resize(shapes, len(shapes) + r.n_shapes)
		resize(geom, len(geom) + r.n_shapes)

		a := animals[r.idx]

		reproduce(
			&a,
			animal_shapes(shapes[:], a),
			animal_geom(geom[:], a),
			&animals[len(animals) - 1],
			len(shapes) - r.n_shapes - a.body,
			shapes[len(shapes) - r.n_shapes:][:r.n_shapes],
			geom[len(geom) - r.n_shapes:][:r.n_shapes],
		)
	}

	return n_died, len(repr_plan)
}
