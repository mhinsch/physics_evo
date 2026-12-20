package main

import "core:math"

ShapeDesc :: struct
{
	parent_idx:                       int, /* -1 for root */
	material_density:                 f32, /* Mass per unit area */
	geom:                             Geometry,

	/* Hinge connection (used when parent_idx >= 0) */
	parent_anchor_x, parent_anchor_y: f32, /* Hinge point on parent (in parent's local frame) */
	child_hinge_x, child_hinge_y:     f32, /* Hinge point on child (in child's description frame) */
	rest_angle:                       f32,
	target_angle:                     f32,
	motor_force:                      f32,
	elasticity:                       f32,
	damping:                          f32,
}

compute_shape_props :: proc(
	desc: ShapeDesc,
	out_area: ^f32,
	out_mass: ^f32,
	out_inertia: ^f32,
	out_span: ^f32,
	out_com_x: ^f32,
	out_com_y: ^f32,
)
{
	area := f32(0.0)
	inertia := f32(0.0)
	span := f32(0.0)
	com_x := f32(0.0)
	com_y := f32(0.0)

	switch desc.geom.type
	{
	case .SHAPE_RECT:
		w := desc.geom.geom.rect.w
		h := desc.geom.geom.rect.h
		area = w * h
		m := desc.material_density * area
		inertia = (m * (w * w + h * h)) / 12.0
		span = max(w, h)
		com_x = 0.0
		com_y = 0.0
	case .SHAPE_CIRCLE:
		r := desc.geom.geom.circle.r
		area = f32(math.PI) * r * r
		m := desc.material_density * area
		inertia = 0.5 * m * r * r
		span = 2.0 * r
		com_x = 0.0
		com_y = 0.0
	case .SHAPE_TRIANGLE:
		/* Right triangle with legs along +X (base) and +Y (height) */
		b := desc.geom.geom.tri.base
		h := desc.geom.geom.tri.height
		area = 0.5 * b * h
		m := desc.material_density * area
		/* Centroidal moment of inertia for triangle: m * (b^2 + h^2) / 18 */
		inertia = (m * (b * b + h * h)) / 18.0
		span = math.hypot_f32(b, h)
		com_x = b / 3.0
		com_y = h / 3.0
	}

	out_area^ = area
	out_mass^ = desc.material_density * area
	out_inertia^ = inertia
	out_span^ = span
	out_com_x^ = com_x
	out_com_y^ = com_y
}

/* Builds `out_bodies` from `descs`. Assumes `descs` is ordered topologically
   (parent_idx < i whenever parent_idx >= 0). Returns number of bodies created.
 */
shapes_from_desc :: proc(
	descs: []ShapeDesc,
	count: int,
	shapes: []Shape2D,
	geoms: []Geometry,
	parent_idx_offs: int,
) -> int
{
	if len(descs) == 0 || len(shapes) == 0 || count <= 0
	{
		return 0
	}

	for desc, i in descs
	{
		shape_from_desc(
			desc,
			&shapes[i],
			&geoms[i],
			shapes[desc.parent_idx],
			geoms[desc.parent_idx],
		)
		if shapes[i].parent_idx >= 0
		{
			shapes[i].parent_idx += parent_idx_offs
		}
	}


	return count
}

/* Builds `out_bodies` from `descs`. Assumes `descs` is ordered topologically
   (parent_idx < i whenever parent_idx >= 0). Returns number of bodies created.
 */
shape_from_desc :: proc(
	desc: ShapeDesc,
	shape: ^Shape2D,
	geom: ^Geometry,
	p_shape: Shape2D,
	p_geom: Geometry,
)
{
	com_x, com_y: f32
	compute_shape_props(
		desc,
		&shape.area,
		&shape.mass,
		&shape.inertia,
		&shape.span,
		&com_x,
		&com_y,
	)

	shape.inv_mass = 1.0 / shape.mass
	shape.inv_inertia = 1.0 / shape.inertia
	shape.span_sq = shape.span * shape.span

	geom^ = desc.geom
	shape.parent_idx = desc.parent_idx
	shape.target_angle = desc.target_angle
	shape.motor_force = desc.motor_force
	shape.elasticity = desc.elasticity
	shape.damping = desc.damping
	shape.action = 0.0

	shape.vx = 0.0
	shape.vy = 0.0
	shape.omega = 0.0
	shape.fx = 0.0
	shape.fy = 0.0
	shape.torque = 0.0

	if desc.parent_idx < 0
	{
		/* Root (or fallback) body */
		shape.parent_idx = -1
		shape.parent_anchor_x = 0.0
		shape.parent_anchor_y = 0.0
		shape.local_offset_x = 0.0
		shape.local_offset_y = 0.0
		shape.hinge_ax = 0.0
		shape.hinge_ay = 0.0
		shape.hinge_bx = 0.0
		shape.hinge_by = 0.0
		shape.hinge_wp = 0.0
		shape.hinge_wc = 0.0
		geom.cos_angle = math.cos_f32(geom.angle)
		geom.sin_angle = math.sin_f32(geom.angle)
	}
	else
	{
		/* Hinge point in child's CoM-relative frame */
		hinge_rel_x := desc.child_hinge_x - com_x
		hinge_rel_y := desc.child_hinge_y - com_y

		/* Vector from child's hinge to child's CoM (matches -local_offset
			 * in sim_step) */
		shape.local_offset_x = -hinge_rel_x
		shape.local_offset_y = -hinge_rel_y
		shape.parent_anchor_x = desc.parent_anchor_x
		shape.parent_anchor_y = desc.parent_anchor_y

		/* Initial angle and world CoM aligned cleanly to parent's hinge */
		geom.angle = p_geom.angle + desc.rest_angle
		geom.cos_angle = math.cos_f32(geom.angle)
		geom.sin_angle = math.sin_f32(geom.angle)

		pax, pay := rot2d_cached(
			shape.parent_anchor_x,
			shape.parent_anchor_y,
			p_geom.cos_angle,
			p_geom.sin_angle,
		)
		jx := p_geom.x + pax
		jy := p_geom.y + pay

		cox, coy := rot2d_cached(hinge_rel_x, hinge_rel_y, p_geom.cos_angle, p_geom.sin_angle)
		geom.x = jx - cox
		geom.y = jy - coy

		cbx, cby := rot2d_cached(
			-shape.local_offset_x,
			-shape.local_offset_y,
			geom.cos_angle,
			geom.sin_angle,
		)
		shape.hinge_ax = pax
		shape.hinge_ay = pay
		shape.hinge_bx = cbx
		shape.hinge_by = cby

		w_p := p_shape.inv_mass
		w_c := shape.inv_mass
		w_sum := w_p + w_c
		if w_sum > 0.0
		{
			shape.hinge_wp = w_p / w_sum
			shape.hinge_wc = w_c / w_sum
		}
		else
		{
			shape.hinge_wp = 0.0
			shape.hinge_wc = 0.0
		}
	}
}
