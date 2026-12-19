package main

import "core:math"

Animal :: struct
{
	body:        int,
	size:        int,
	energy:      f32,
	amplitude_b: f32,
	amplitude_t: f32,
	period_t:    f32,
	period_b:    f32,
}

sim_step_animals :: proc(animals: []Animal, shapes: []Shape2D, t: int)
{
	for &a, i in animals
	{
		action_t := a.amplitude_t * math.sin_f32(f32(t) / a.period_t)

		for s := 1; s < a.size; s += 1
		{
			shapes[a.body + s].action =
				action_t + a.amplitude_b * math.sin_f32(f32(s) / a.period_b)
		}
	}
}

is_dead :: proc(animal: Animal) -> bool
{
	return animal.energy < 0
}

mutate :: proc(animal: ^Animal)
{
	animal.amplitude_b += rnd_f32() * 0.4 - 0.2
	animal.amplitude_t += rnd_f32() * 0.4 - 0.2
	animal.period_b += rnd_f32() * 2 - 1
	animal.period_t += rnd_f32() * 1 - 0.5
}
