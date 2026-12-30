package main

import "base:intrinsics"
import "core:math"
import rl "vendor:raylib"


Animal :: struct
{
	body:        int,
	size:        int,
	oldx, oldy:  f32,
	d:           f32,
	age:         int,
	generation:  int,
	energy:      f32,
	min_energy:  f32,
	repro_idx:   i32,
	amplitude_b: f32,
	amplitude_t: f32,
	period_t:    f32,
	period_b:    f32,
	color:       rl.Color,
}

SegmentType :: enum
{
	MOUTH = 0,
	STORAGE,
	REPRO,
	MOVE,
	NONE,
}

SEG_MOUTH :: SegmentType.MOUTH
SEG_STORAGE :: SegmentType.STORAGE
SEG_REPRO :: SegmentType.REPRO
SEG_MOVE :: SegmentType.MOVE
SEG_NONE :: SegmentType.NONE

Segment :: struct
{
	type: SegmentType,
}

apply_animal_color :: proc(geoms: []Geometry, animal_color: rl.Color)
{
	for i in 0 ..< len(geoms)
	{
		/* Preserve alpha, which encodes material density. */
		geoms[i].color[0] = animal_color[0]
		geoms[i].color[1] = animal_color[1]
		geoms[i].color[2] = animal_color[2]
	}
}


get_animal :: proc(pop: []$T, animal: Animal) -> []T
{
	return pop[animal.body:][:animal.size]
}


shape_storage :: proc(s: Shape2D, ta: ShapeType, te: SegmentType) -> f32
{
	f := f32(0.5)
	if ta == SHAPE_CIRCLE && te == SEG_STORAGE
	{
		f = 3.0
	}
	else if ta != SHAPE_CIRCLE && te == SEG_STORAGE
	{
		f = 1.5
	}
	else if te == SEG_MOUTH
	{
		f = 0.0
	}
	else if te == SEG_REPRO
	{
		f = 2.0
	}
	return s.mass * f
}


shape_food :: proc(s: Shape2D, ta: ShapeType, te: SegmentType) -> f32
{
	f := f32(0.0)

	if ta == SHAPE_TRIANGLE && te == SEG_MOUTH
	{
		f = 5.0
	}
	else if ta != SHAPE_TRIANGLE && te == SEG_MOUTH
	{
		f = 1.0
	}

	return s.mass * f
}

shape_movement :: proc(s: Shape2D, ta: ShapeType, te: SegmentType) -> f32
{
	f := f32(2)


	if ta == SHAPE_RECT && te == SEG_MOVE
	{
		f = 0.5
	}
	else if te == SEG_MOVE
	{
		f = 1.0
	}
	return f
}


sim_step_animals :: proc(
	animals: []Animal,
	shapes: []Shape2D,
	geoms: []Geometry,
	segments: []Segment,
	t: int,
	food: FoodSpace,
	nutrition: f32,
	upkeep_cost: f32,
	movement_cost: f32,
)
{
	for &a, i in animals
	{
		if a.energy < 0
		{
			continue
		}

		g := a.body

		a.min_energy = math.INF_F32

		energy := f32(0)
		mass := f32(0)
		storage := f32(0)

		for s := 0; s < a.size; s += 1
		{
			shapes[g + s].action =
				segments[g + s].type == SEG_MOVE ? a.amplitude_b * math.sin_f32(f32(t) / a.period_t - f32(s) / a.period_b) : 0

			energy +=
				shapes[g + s].energy_used *
				shape_movement(shapes[g + s], geoms[g + s].type, segments[g + s].type)
			shapes[g + s].energy_used = 0

			mass += shapes[g + s].mass
			this_st := shape_storage(shapes[g + s], geoms[g + s].type, segments[g + s].type)
			storage += this_st
			bite_size := shape_food(shapes[g + s], geoms[g + s].type, segments[g + s].type)
			if bite_size > 0
			{
				f := eat_s(food, i32(math.floor(geoms[g + s].x)), i32(math.floor(geoms[g + s].y)))
				a.energy += min(bite_size, f32(f) * nutrition)
			}
			if a.repro_idx == i32(s)
			{
				// min energy == mass of all upstream segments
				a.min_energy = mass
			}
		}

		a.energy -= upkeep_cost * f32(math.sqrt(mass)) + movement_cost * energy
		a.energy = min(a.energy, 2 * storage)
		a.age += 1
	}
}

is_dead :: proc(animal: Animal) -> bool
{
	return animal.energy < 0
}

does_reproduce :: proc(animal: Animal, shapes: []Shape2D, gem: []Geometry) -> int
{
	if animal.energy > animal.min_energy && rnd_f32() < 0.05
	{
		return animal.size + int(rnd_f32() < 0.05 ? rnd_range(-1, 1) : 0)
	}
	else do return 0
}

advance_repro_idx :: proc(animal: ^Animal, segments: []Segment)
{
	idx := animal.repro_idx
	i := i32(len(segments)) - 1
	found := i32(len(segments))
	for i >= 0
	{
		if i > idx && segments[i].type == SEG_REPRO
		{
			found = i
		}
		if i == idx && found < i32(len(segments))
		{
			break
		}
		if i <= idx && segments[i].type == SEG_REPRO
		{
			found = i
		}
		i -= 1
	}
	animal.repro_idx = found
}

reproduce :: proc(
	parent: ^Animal,
	p_shapes: []Shape2D,
	p_geoms: []Geometry,
	p_segments: []Segment,
	p_descs: []ShapeDesc,
	animal: ^Animal,
	shapes: []Shape2D,
	geoms: []Geometry,
	segments: []Segment,
	descs: []ShapeDesc,
	idx: int,
)
{
	en_transfer := shape_storage(
		p_shapes[parent.repro_idx],
		p_geoms[parent.repro_idx].type,
		p_segments[parent.repro_idx].type,
	)
	animal.energy = en_transfer
	parent.energy -= en_transfer
	parent.energy -= 0.5

	advance_repro_idx(parent, p_segments)
	parent.min_energy = math.INF_F32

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
			segments[j] = p_segments[i]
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
				descs[i] = create_rnd_shape(parent, 0, 0, 0)
				segments[i].type = SegmentType(rnd_range(0, i32(SEG_NONE)))
			}
			else
			{
				descs[i] = p_descs[j]
				segments[i] = p_segments[j]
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
		copy(segments, p_segments)
	}

	mutate_shapes(descs)

	descs[0].geom.x = p_geoms[0].x + rnd_f32() * 5 - 2.5
	descs[0].geom.y = p_geoms[0].y + rnd_f32() * 5 - 2.5
	descs[0].geom.angle = rnd_f32() * math.PI

	shapes_from_desc(descs, shapes, geoms, idx)
	mutate_segments(segments)
	apply_animal_color(geoms, animal.color)
	animal.oldx = geoms[0].x
	animal.oldy = geoms[0].y
	animal.age = 1
	animal.generation = parent.generation + 1
	animal.d = 0
	animal.repro_idx = i32(len(segments))
	animal.min_energy = math.INF_F32
	advance_repro_idx(animal, segments)
}

mutate_shapes :: proc(descs: []ShapeDesc)
{
	for &d in descs
	{
		if rnd_f32() > 0.05
		{
			continue
		}

		mutate_property(&d.material_density, 0.1, MATERIAL_DENSITY_MIN, MATERIAL_DENSITY_MAX)
		mutate_property(&d.parent_anchor_x, 0.1, -0.5, 1.5)
		mutate_property(&d.parent_anchor_y, 0.1, -0.5, 1.5)
		mutate_property(&d.child_hinge_x, 0.1, -0.5, 1.5)
		mutate_property(&d.child_hinge_y, 0.1, -0.5, 1.5)

		mutate_property(&d.rest_angle, 0.2, 0, 2 * M_PI)
		mutate_property(&d.target_angle, 0.2, 0, 2 * M_PI)

		mutate_property(&d.motor_force, 3, 1, 60)
		mutate_property(&d.elasticity, 3, 1, 60)
		mutate_property(&d.damping, 0.5, 0.1, 6)

		if rnd_f32() < 0.2
		{
			old_st := d.geom.type
			new_st := ShapeType(rnd_range(0, i32(SHAPE_TRIANGLE)))

			d.geom.type = new_st

			if new_st != old_st
			{
				if new_st == SHAPE_CIRCLE
				{
					d.geom.geom.circle.rx /= 2
					d.geom.geom.circle.ry /= 2
				}
				else if old_st == SHAPE_CIRCLE
				{
					d.geom.geom.circle.rx *= 2
					d.geom.geom.circle.ry *= 2

				}
			}
		}

		switch (d.geom.type)
		{
		case SHAPE_RECT:
			if rnd_f32() < 0.5
			{
				mutate_property(
					&d.geom.geom.rect.w,
					0.1,
					1.0 / d.geom.geom.rect.h,
					21.0 / d.geom.geom.rect.h,
				)
			}
			else
			{
				mutate_property(
					&d.geom.geom.rect.h,
					0.1,
					1.0 / d.geom.geom.rect.w,
					21.0 / d.geom.geom.rect.w,
				)
			}
		case SHAPE_CIRCLE:
			if rnd_f32() < 0.5
			{
				mutate_property(&d.geom.geom.circle.rx, 0.05, 0.5, 3.0)
			}
			else
			{
				mutate_property(&d.geom.geom.circle.ry, 0.05, 0.5, 3.0)
			}
		case SHAPE_TRIANGLE:
			if rnd_f32() < 0.5
			{
				mutate_property(
					&d.geom.geom.tri.base,
					0.1,
					1.0 / d.geom.geom.tri.height,
					21.0 / d.geom.geom.tri.height,
				)
			}
			else
			{
				mutate_property(
					&d.geom.geom.tri.height,
					0.1,
					1.0 / d.geom.geom.tri.base,
					21.0 / d.geom.geom.tri.base,
				)
			}
		}
	}
}

mutate_segments :: proc(segments: []Segment)
{
	for &s in segments
	{
		if rnd_f32() < 0.05
		{
			s.type = SegmentType(rnd_range(0, i32(SEG_NONE)))
		}
	}
}

mutate_property :: proc(prop: ^$T, s: T, mi: T, ma: T)
{
	when intrinsics.type_is_integer(T)
	{
		prop^ = clamp(prop^ + T(math.floor(f32_n(0, f32(s)))), mi, ma)
	}
	else
	{
		prop^ = clamp(prop^ + T(f32_n(0, s)), mi, ma)
	}
}

mutate :: proc(animal: ^Animal)
{
	if rnd_f32() < 0.1 do animal.amplitude_b += f32_n(0, 0.1)
	if rnd_f32() < 0.1 do animal.amplitude_t += f32_n(0, 0.1)
	if rnd_f32() < 0.1 do animal.period_b += f32_n(0, 1)
	if rnd_f32() < 0.1 do animal.period_t += f32_n(0, 0.3)
	if rnd_f32() < 0.1
	{
		pick := rnd_f32() * 3
		switch (pick)
		{
		case 0 ..< 1:
			mutate_property(&animal.color.r, 3, 100, 255)
		case 1 ..< 2:
			mutate_property(&animal.color.g, 3, 100, 255)
		case:
			mutate_property(&animal.color.b, 3, 100, 255)
		}
	}
}
