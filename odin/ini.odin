package main

import "core:math"

MATERIAL_DENSITY_MIN :: 0.4
MATERIAL_DENSITY_MAX :: 1.4
SHAPE_OPACITY_MIN :: 0.20
SHAPE_OPACITY_MAX :: 1.0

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
		rx := desc.geom.geom.circle.rx
		ry := desc.geom.geom.circle.ry
		area = f32(math.PI) * rx * ry
		m := desc.material_density * area
		inertia = m * (rx * rx + ry * ry) / 4.0
		span = 2.0 * max(rx, ry)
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
	shapes: []Shape2D,
	geoms: []Geometry,
	parent_idx_offs: int,
)
{
	for desc, i in descs
	{
		shape_from_desc(
			desc,
			&shapes[i],
			&geoms[i],
			shapes[desc.parent_idx < 0 ? 0 : desc.parent_idx],
			geoms[desc.parent_idx < 0 ? 0 : desc.parent_idx],
		)
		if shapes[i].parent_idx >= 0
		{
			shapes[i].parent_idx += parent_idx_offs
		}
	}
}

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

	switch desc.geom.type
	{
	case .SHAPE_RECT:
		w := desc.geom.geom.rect.w
		h := desc.geom.geom.rect.h
		shape.drag_perp_x = h
		shape.drag_perp_y = w
		shape.span_sq = w * w + h * h
	case .SHAPE_CIRCLE:
		rx := desc.geom.geom.circle.rx
		ry := desc.geom.geom.circle.ry
		shape.drag_perp_x = 2.0 * ry
		shape.drag_perp_y = 2.0 * rx
		shape.span_sq = 2.0 * (rx * rx + ry * ry)
	case .SHAPE_TRIANGLE:
		b := desc.geom.geom.tri.base
		h := desc.geom.geom.tri.height
		shape.drag_perp_x = h
		shape.drag_perp_y = b
		shape.span_sq = b * b + h * h
	}

	geom^ = desc.geom
	density_t := clamp(
		(desc.material_density - MATERIAL_DENSITY_MIN) /
		(MATERIAL_DENSITY_MAX - MATERIAL_DENSITY_MIN),
		0.0,
		1.0,
	)
	opacity :=
		SHAPE_OPACITY_MIN + (SHAPE_OPACITY_MAX - SHAPE_OPACITY_MIN) * density_t
	geom.color[3] = u8(opacity * 255.0 + 0.5)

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

		/* Vector from child's hinge to child's CoM (matches -local_offset
			 * in sim_step) */
		shape.local_offset_x = -(desc.child_hinge_x - com_x)
		shape.local_offset_y = -(desc.child_hinge_y - com_y)
		shape.parent_anchor_x = desc.parent_anchor_x
		shape.parent_anchor_y = desc.parent_anchor_y

		/* Initial angle and world CoM aligned cleanly to parent's hinge */
		geom.angle = p_geom.angle + desc.rest_angle
		geom.cos_angle = math.cos_f32(geom.angle)
		geom.sin_angle = math.sin_f32(geom.angle)

		shape.hinge_ax, shape.hinge_ay = rot2d_cached(
			shape.parent_anchor_x,
			shape.parent_anchor_y,
			p_geom.cos_angle,
			p_geom.sin_angle,
		)

		shape.hinge_bx, shape.hinge_by = rot2d_cached(
			-shape.local_offset_x,
			-shape.local_offset_y,
			geom.cos_angle,
			geom.sin_angle,
		)

		geom.x = p_geom.x + shape.hinge_ax - shape.hinge_bx
		geom.y = p_geom.y + shape.hinge_ay - shape.hinge_by

		shape.hinge_wp = p_shape.inv_mass / (p_shape.inv_mass + shape.inv_mass)
		shape.hinge_wc = shape.inv_mass / (p_shape.inv_mass + shape.inv_mass)
	}
	shape.energy_used = 0
}
