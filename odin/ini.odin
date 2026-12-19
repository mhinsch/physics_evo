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
	desc: ^ShapeDesc,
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

rot2d_create :: proc(x, y, ang: f32, ox, oy: ^f32)
{
	c := math.cos_f32(ang)
	s := math.sin_f32(ang)
	ox^ = c * x - s * y
	oy^ = s * x + c * y
}

/* Builds `out_bodies` from `descs`. Assumes `descs` is ordered topologically
   (parent_idx < i whenever parent_idx >= 0). Returns number of bodies created.
 */
shapes_from_desc :: proc(
	descs: []ShapeDesc,
	count: int,
	out_bodies: []Shape2D,
	out_geom: []Geometry,
	parent_idx_offs: int,
) -> int
{
	if len(descs) == 0 || len(out_bodies) == 0 || count <= 0
	{
		return 0
	}

	for i := 0; i < count; i += 1
	{
		d := &descs[i]
		b := &out_bodies[i]
		g := &out_geom[i]

		com_x, com_y: f32
		compute_shape_props(d, &b.area, &b.mass, &b.inertia, &b.span, &com_x, &com_y)
		if b.mass > 0.0
		{
			b.inv_mass = 1.0 / b.mass
		}
		else
		{
			b.inv_mass = 0.0
		}
		if b.inertia > 0.0
		{
			b.inv_inertia = 1.0 / b.inertia
		}
		else
		{
			b.inv_inertia = 0.0
		}
		b.span_sq = b.span * b.span

		g^ = d.geom
		b.parent_idx = d.parent_idx
		b.rest_angle = d.rest_angle
		b.target_angle = d.target_angle
		b.motor_force = d.motor_force
		b.elasticity = d.elasticity
		b.damping = d.damping
		b.action = 0.0

		b.vx = 0.0
		b.vy = 0.0
		b.omega = 0.0
		b.fx = 0.0
		b.fy = 0.0
		b.torque = 0.0

		if d.parent_idx < 0 || d.parent_idx >= i
		{
			/* Root (or fallback) body */
			b.parent_idx = -1
			b.parent_anchor_x = 0.0
			b.parent_anchor_y = 0.0
			b.local_offset_x = 0.0
			b.local_offset_y = 0.0
		}
		else
		{
			parent_b := &out_bodies[d.parent_idx]
			parent_g := &out_geom[d.parent_idx]
			/* update, so that it's consistent with population */
			b.parent_idx += parent_idx_offs
			_ = parent_b

			/* Hinge point in child's CoM-relative frame */
			hinge_rel_x := d.child_hinge_x - com_x
			hinge_rel_y := d.child_hinge_y - com_y

			/* Vector from child's hinge to child's CoM (matches -local_offset
			 * in sim_step) */
			b.local_offset_x = -hinge_rel_x
			b.local_offset_y = -hinge_rel_y
			b.parent_anchor_x = d.parent_anchor_x
			b.parent_anchor_y = d.parent_anchor_y

			/* Initial angle and world CoM aligned cleanly to parent's hinge */
			g.angle = parent_g.angle + d.rest_angle

			pax, pay: f32
			rot2d_create(b.parent_anchor_x, b.parent_anchor_y, parent_g.angle, &pax, &pay)
			jx := parent_g.x + pax
			jy := parent_g.y + pay

			cox, coy: f32
			rot2d_create(hinge_rel_x, hinge_rel_y, g.angle, &cox, &coy)
			g.x = jx - cox
			g.y = jy - coy
		}

		g.cos_angle = math.cos_f32(g.angle)
		g.sin_angle = math.sin_f32(g.angle)

		if b.parent_idx >= 0
		{
			parent_b := &out_bodies[d.parent_idx]
			parent_g := &out_geom[d.parent_idx]

			pax, pay := rot2d_cached(
				b.parent_anchor_x,
				b.parent_anchor_y,
				parent_g.cos_angle,
				parent_g.sin_angle,
			)
			cbx, cby := rot2d_cached(
				-b.local_offset_x,
				-b.local_offset_y,
				g.cos_angle,
				g.sin_angle,
			)
			b.hinge_ax = pax
			b.hinge_ay = pay
			b.hinge_bx = cbx
			b.hinge_by = cby

			w_p := parent_b.inv_mass
			w_c := b.inv_mass
			w_sum := w_p + w_c
			if w_sum > 0.0
			{
				b.hinge_wp = w_p / w_sum
				b.hinge_wc = w_c / w_sum
			}
			else
			{
				b.hinge_wp = 0.0
				b.hinge_wc = 0.0
			}
		}
		else
		{
			b.hinge_ax = 0.0
			b.hinge_ay = 0.0
			b.hinge_bx = 0.0
			b.hinge_by = 0.0
			b.hinge_wp = 0.0
			b.hinge_wc = 0.0
		}
	}

	return count
}
