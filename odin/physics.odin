package main

import "core:math"

M_PI :: f32(math.PI)

SHAPE_RECT :: ShapeType.SHAPE_RECT
SHAPE_CIRCLE :: ShapeType.SHAPE_CIRCLE
SHAPE_TRIANGLE :: ShapeType.SHAPE_TRIANGLE

ShapeType :: enum
{
	SHAPE_RECT = 0,
	SHAPE_CIRCLE,
	SHAPE_TRIANGLE,
}

/* Geometry */
Shape_Geometry_Data :: struct #raw_union
{
	rect:   struct
	{
		w, h: f32,
	},
	circle: struct
	{
		r: f32,
	},
	tri:    struct
	{
		base, height: f32,
	},
}

Geometry :: struct
{
	type:  ShapeType,
	angle: f32, /* World orientation in radians */
	x, y:  f32, /* Center of mass in world space */
	geom:  Shape_Geometry_Data,
}

Shape2D :: struct
{
	mass:                             f32,
	inertia:                          f32,
	inv_mass:                         f32,
	inv_inertia:                      f32,
	area:                             f32, /* Used for fluid drag scaling */
	span:                             f32, /* Characteristic length for rotational drag */

	/* Local anchor on parent (relative to parent CoM) and vector from hinge
	 * to child CoM */
	parent_anchor_x, parent_anchor_y: f32,
	local_offset_x, local_offset_y:   f32,

	/* Rotated hinge anchor vectors cached for the velocity solver */
	hinge_ax, hinge_ay:               f32,
	hinge_bx, hinge_by:               f32,

	/* Hinge state & controls (unused on root where parent_idx < 0) */
	parent_idx:                       int,
	rest_angle:                       f32, /* Relative angle offset (child_angle - parent_angle) */
	target_angle:                     f32, /* Desired relative angle */
	motor_force:                      f32, /* Max torque / drive strength */
	elasticity:                       f32, /* Angular spring stiffness (k) */
	damping:                          f32, /* Angular velocity damping */
	action:                           f32,

	/* World state */
	vx, vy:                           f32,
	omega:                            f32, /* Angular velocity */

	/* Scratch accumulators for the step */
	fx, fy:                           f32,
	torque:                           f32,
}

Fluid2D :: struct
{
	density:      f32, /* Fluid density */
	drag_normal:  f32, /* Broadside / normal drag coefficient */
	drag_tangent: f32, /* Streamlined / tangential drag coefficient */
	rot_drag:     f32, /* Rotational fluid damping */
	gx, gy:       f32, /* Gravity / buoyancy bias */
	flow_vx:      f32, /* Ambient fluid velocity */
	flow_vy:      f32,
	max_x:        f32,
	max_y:        f32,
}


wrap_angle :: proc(a: f32) -> f32
{
	x := a
	for x > 3.14159265
	{
		x -= 6.2831853
	}
	for x < -3.14159265
	{
		x += 6.2831853
	}
	return x
}

rot2d :: proc(x, y, ang: f32) -> (ox, oy: f32)
{
	c := math.cos_f32(ang)
	s := math.sin_f32(ang)
	return c * x - s * y, s * x + c * y
}

/* Assumes `bodies` is ordered topologically (parents appear before children).
 */
sim_step :: proc(shapes: []Shape2D, geom: []Geometry, fluid: ^Fluid2D, dt: f32, pos_iters: int)
{
	if len(shapes) <= 0 || dt <= 0.0
	{
		return
	}

	border_x := f32(0) //fluid.max_x / 40
	border_y := f32(0) //fluid.max_y / 40

	/* 1. Clear forces and apply gravity + anisotropic 2D fluid drag */
	for &b, i in shapes
	{
		g := &geom[i]
		b.fx = b.mass * fluid.gx
		b.fy = b.mass * fluid.gy
		switch
		{
		case g.x < border_x:
			b.fx += b.mass * 10.0
		case g.y < border_y:
			b.fy += b.mass * 10.0
		case g.x > fluid.max_x - border_x:
			b.fx -= b.mass * 10.0
		case g.y > fluid.max_y - border_y:
			b.fy -= b.mass * 10.0
		}
		b.torque = 0.0

		/* Relative velocity through fluid */
		rvx := b.vx - fluid.flow_vx
		rvy := b.vy - fluid.flow_vy
		speed_sq := rvx * rvx + rvy * rvy

		if speed_sq > 1e-8 && b.area > 0.0
		{
			speed := math.sqrt_f32(speed_sq)
			/*vx_n := rvx / speed
			vy_n := rvy / speed
			_ = vx_n
			_ = vy_n
*/
			/* Body's forward/heading unit vector */
			hx := math.cos_f32(g.angle)
			hy := math.sin_f32(g.angle)

			/* Component of velocity along heading (tangent) vs perpendicular
			 * (normal)
			 */
			v_tan := rvx * hx + rvy * hy
			v_nor := -rvx * hy + rvy * hx

			q := 0.5 * fluid.density * b.area * speed
			f_tan := -fluid.drag_tangent * q * v_tan
			f_nor := -fluid.drag_normal * q * v_nor

			/* Convert back to world frame: f = f_tan * h + f_nor * perp(h) */
			b.fx += f_tan * hx - f_nor * hy
			b.fy += f_tan * hy + f_nor * hx
		}

		/* Rotational fluid damping */
		b.torque -= fluid.rot_drag * fluid.density * b.span * b.span * b.omega * abs(b.omega)
	}

	/* 2. Powered & elastic hinges (bottom-up for parent reaction torque) */
	for i := len(shapes) - 1; i >= 0; i -= 1
	{
		child_b := &shapes[i]
		child_g := &geom[i]
		if child_b.parent_idx < 0
		{
			continue
		}

		parent_b := &shapes[child_b.parent_idx]
		parent_g := &geom[child_b.parent_idx]

		rel_angle := wrap_angle(child_g.angle - parent_g.angle)
		angle_err := wrap_angle(child_b.action + child_b.target_angle - rel_angle)
		rel_omega := child_b.omega - parent_b.omega

		/* Spring-damper motor torque */
		hinge_torque := child_b.elasticity * angle_err - child_b.damping * rel_omega
		if child_b.motor_force > 0.0
		{
			hinge_torque = clamp(hinge_torque, -child_b.motor_force, child_b.motor_force)
		}

		child_b.torque += hinge_torque
		parent_b.torque -= hinge_torque
	}

	/* 3. Semi-implicit Euler velocity integration */
	for &b, i in shapes
	{
		b.vx += b.fx * b.inv_mass * dt
		b.vy += b.fy * b.inv_mass * dt
		b.omega += b.torque * b.inv_inertia * dt
	}

	/* 4. Velocity-level hinge constraint solver.
	 * Each hinge transmits equal-and-opposite impulses so fluid drag is applied
	 * once per shape while momentum is transferred properly through the body.
	 */
	for i := 0; i < len(shapes); i += 1
	{
		child_b := &shapes[i]
		if child_b.parent_idx < 0
		{
			continue
		}
		parent_g := &geom[child_b.parent_idx]
		child_g := &geom[i]

		pax, pay := rot2d(child_b.parent_anchor_x, child_b.parent_anchor_y, parent_g.angle)
		cbx, cby := rot2d(-child_b.local_offset_x, -child_b.local_offset_y, child_g.angle)
		child_b.hinge_ax = pax
		child_b.hinge_ay = pay
		child_b.hinge_bx = cbx
		child_b.hinge_by = cby
	}

	vel_iters := max(2, pos_iters)
	for iter := 0; iter < vel_iters; iter += 1
	{
		for i := 0; i < len(shapes); i += 1
		{
			child_b := &shapes[i]
			if child_b.parent_idx < 0
			{
				continue
			}
			parent_b := &shapes[child_b.parent_idx]

			inv_mA := parent_b.inv_mass
			inv_mB := child_b.inv_mass
			inv_IA := parent_b.inv_inertia
			inv_IB := child_b.inv_inertia
			rax := child_b.hinge_ax
			ray := child_b.hinge_ay
			rbx := child_b.hinge_bx
			rby := child_b.hinge_by

			/* Relative velocity at the shared hinge point. */
			vax := parent_b.vx - parent_b.omega * ray
			vay := parent_b.vy + parent_b.omega * rax
			vbx := child_b.vx - child_b.omega * rby
			vby := child_b.vy + child_b.omega * rbx
			relx := vbx - vax
			rely := vby - vay

			/* Solve x constraint. */
			kx := inv_mA + inv_mB + inv_IA * ray * ray + inv_IB * rby * rby
			jx := f32(0.0)
			if kx > 0.0
			{
				jx = -relx / kx
				child_b.vx += inv_mB * jx
				child_b.omega -= inv_IB * rby * jx
				parent_b.vx -= inv_mA * jx
				parent_b.omega += inv_IA * ray * jx
			}

			/* Recompute y relative velocity after the x impulse. */
			vax = parent_b.vx - parent_b.omega * ray
			vay = parent_b.vy + parent_b.omega * rax
			vbx = child_b.vx - child_b.omega * rby
			vby = child_b.vy + child_b.omega * rbx
			rely = vby - vay

			/* Solve y constraint. */
			ky := inv_mA + inv_mB + inv_IA * rax * rax + inv_IB * rbx * rbx
			jy := f32(0.0)
			if ky > 0.0
			{
				jy = -rely / ky
				child_b.vy += inv_mB * jy
				child_b.omega += inv_IB * rbx * jy
				parent_b.vy -= inv_mA * jy
				parent_b.omega -= inv_IA * rax * jy
			}
		}
	}

	/* 5. Integrate positions using the constrained velocities. */
	for &b, i in shapes
	{
		g := &geom[i]
		g.x += b.vx * dt
		g.y += b.vy * dt
		g.angle = wrap_angle(g.angle + b.omega * dt)
	}

	/* 6. Fast positional hinge projection (top-down, no inter-body collision)
	 */
	for iter := 0; iter < pos_iters; iter += 1
	{
		for &child_b, i in shapes
		{
			child_g := &geom[i]
			if child_b.parent_idx < 0
			{
				continue
			}

			parent_b := &shapes[child_b.parent_idx]
			parent_g := &geom[child_b.parent_idx]

			/* World hinge pivot from parent */
			pax, pay := rot2d(child_b.parent_anchor_x, child_b.parent_anchor_y, parent_g.angle)
			jx := parent_g.x + pax
			jy := parent_g.y + pay

			/* Child's hinge pivot in world space */
			cox, coy := rot2d(-child_b.local_offset_x, -child_b.local_offset_y, child_g.angle)
			cx := child_g.x + cox
			cy := child_g.y + coy

			err_x := jx - cx
			err_y := jy - cy

			w_p := parent_b.inv_mass
			w_c := child_b.inv_mass
			w_sum := w_p + w_c
			if w_sum <= 0.0
			{
				continue
			}

			/* Positionally snap joint error weighted by inverse mass */
			parent_g.x -= err_x * (w_p / w_sum)
			parent_g.y -= err_y * (w_p / w_sum)
			child_g.x += err_x * (w_c / w_sum)
			child_g.y += err_y * (w_c / w_sum)
		}
	}
}
