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
			animals[a - a_gap] = animals[a]
			animals[a - a_gap].body = s_idx - s_gap
		}
	}
	return len(animals) - a_gap, len(shapes) - s_gap
}
