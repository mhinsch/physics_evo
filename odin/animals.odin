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


get_animal :: proc(pop: []$T, animal: Animal) -> []T
{
	return pop[animal.body:][:animal.size]
}


sim_step_animals :: proc(animals: []Animal, shapes: []Shape2D, t: int, mean_v: f32, food: f32)
{
	for &a, i in animals
	{
		//action_t := a.amplitude_t * math.sin_f32(f32(t) / a.period_t)
		g := a.body

		energy := f32(0.0)

		for s := 1; s < a.size; s += 1
		{
			shapes[g + s].action =
				a.amplitude_b * math.sin_f32(f32(t) / a.period_t - f32(s) / a.period_b)

			energy += shapes[g + s].energy_used
			shapes[g + s].energy_used = 0
		}

		if mean_v > 0
		{
			a.energy -= 0.02 * f32(a.size) + 0.02 * energy
			a.energy += max(food * (a.d - mean_v), 0.0)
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
		return animal.size + int(rnd_f32() < 0.05 ? rnd_range(-1, 1) : 0)
	}
	else do return 0
}


reproduce :: proc(
	parent: ^Animal,
	p_shapes: []Shape2D,
	p_geoms: []Geometry,
	p_descs: []ShapeDesc,
	animal: ^Animal,
	shapes: []Shape2D,
	geoms: []Geometry,
	descs: []ShapeDesc,
	idx: int,
)
{
	animal.energy /= 2.0
	parent.energy /= 2.0

	mutate(animal)
	if animal.size < parent.size
	{
		// delete one random shape of parent
		removed := rnd_range(0, i32(parent.size - 1))
		// we have to reparent children of the deleted shape
		new_parent := 0
		i := i32(0); j := i32(0)
		for (j < i32(animal.size)) && (i < i32(parent.size))
		{
			if i == removed
			{
				// orphans now become children of removed's parent or of 0
				// if removed was root
				new_parent = max(0, p_descs[i].parent_idx)
				i += 1
			}

			descs[j] = p_descs[i]
			// root was removed, next one becomes the new root
			if j == removed && j == 0
			{
				descs[j].parent_idx = -1
			}
			else if i32(descs[j].parent_idx) == removed
			{
				descs[j].parent_idx = new_parent
			}
			else if i32(descs[j].parent_idx) > removed
			{
				descs[j].parent_idx -= 1
			}

			i += 1; j += 1
		}


	}
	else if animal.size > parent.size
	{
		inserted := rnd_range(0, i32(animal.size - 1))
		i := i32(0); j := i32(0)
		for i < i32(animal.size)
		{
			if i == inserted
			{
				parent := int(i - 1)
				descs[i] = create_rnd_shape(parent, 0, 0)
			}
			else
			{
				descs[i] = p_descs[j]
				// parents have moved one up
				if descs[i].parent_idx >= int(inserted)
				{
					descs[i].parent_idx += 1
				}
				else // inserted replaces its parent
				if descs[i].parent_idx == int(inserted - 1)
				{
					descs[i].parent_idx = int(inserted)
				}

				j += 1
			}
			i += 1
		}
	}
	else
	{
		copy(descs, p_descs)
	}

	descs[0].geom.x = p_geoms[0].x + rnd_f32() * 5 - 2.5
	descs[0].geom.y = p_geoms[0].y + rnd_f32() * 5 - 2.5
	descs[0].geom.angle = rnd_f32() * math.PI

	shapes_from_desc(descs, shapes, geoms, idx)
	animal.oldx = geoms[0].x
	animal.oldy = geoms[0].y
	animal.age = 1
	animal.d = 0
}

mutate :: proc(animal: ^Animal)
{
	if rnd_f32() < 0.1 do animal.amplitude_b += f32_n(0, 0.1)
	if rnd_f32() < 0.1 do animal.amplitude_t += f32_n(0, 0.1)
	if rnd_f32() < 0.1 do animal.period_b += f32_n(0, 1)
	if rnd_f32() < 0.1 do animal.period_t += f32_n(0, 0.3)
}
