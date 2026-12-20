package main

import "core:math"

Animal :: struct
{
	body:        int,
	size:        int,
	oldx, oldy:  f32,
	d:           f32,
	age:         int,
	energy:      f32,
	amplitude_b: f32,
	amplitude_t: f32,
	period_t:    f32,
	period_b:    f32,
}


animal_shapes :: proc(shapes: []Shape2D, animal: Animal) -> []Shape2D
{
	return shapes[animal.body:][:animal.size]
}

animal_geom :: proc(geom: []Geometry, animal: Animal) -> []Geometry
{
	return geom[animal.body:][:animal.size]
}

sim_step_animals :: proc(animals: []Animal, shapes: []Shape2D, t: int, mean_v: f32)
{
	for &a, i in animals
	{
		//action_t := a.amplitude_t * math.sin_f32(f32(t) / a.period_t)
		g := a.body

		for s := 1; s < a.size; s += 1
		{
			shapes[g + s].action =
				a.amplitude_b * math.sin_f32(f32(t) / a.period_t - f32(s) / a.period_b)
		}
		if mean_v > 0
		{
			a.energy += 10 * (a.d - mean_v - 0.01)
		}
		a.age += 1
	}
}

is_dead :: proc(animal: Animal) -> bool
{
	return animal.energy < 0
}

does_reproduce :: proc(animal: Animal, shapes: []Shape2D, gem: []Geometry) -> int
{
	if animal.energy > 5 && rnd_f32() < 0.1
	{
		return animal.size //+ int(rnd_f32() < 0.05 ? rnd_range(-1, 1) : 0)
	}
	else do return 0
}


reproduce :: proc(
	parent: ^Animal,
	p_shapes: []Shape2D,
	p_geom: []Geometry,
	animal: ^Animal,
	offset: int,
	shapes: []Shape2D,
	geom: []Geometry,
)
{
	animal^ = parent^
	animal.energy /= 2.0
	parent.energy /= 2.0
	copy(shapes, p_shapes)
	copy(geom, p_geom)

	animal.body = parent.body + offset
	mutate(animal)
	if animal.size < len(shapes)
	{
		copy(shapes, p_shapes)
		copy(geom, p_geom)
		s_desc := create_rnd_shape(0, 0, 0)

	}
	for i in 1 ..< len(shapes)
	{
		shapes[i].parent_idx += offset
	}

	animal.oldx = geom[0].x
	animal.oldy = geom[0].y
	animal.age = 1
}

mutate :: proc(animal: ^Animal)
{
	animal.amplitude_b += rnd_f32() * 0.4 - 0.2
	animal.amplitude_t += rnd_f32() * 0.4 - 0.2
	animal.period_b += rnd_f32() * 2 - 1
	animal.period_t += rnd_f32() * 1 - 0.5
}
