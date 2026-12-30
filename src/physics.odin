package main

import "core:math"
import rl "vendor:raylib"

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
		rx, ry: f32,
	},
	tri:    struct
	{
		base, height: f32,
	},
}

Geometry :: struct
{
	type:      ShapeType,
	angle:     f32, /* World orientation in radians */
	cos_angle: f32,
	sin_angle: f32,
	x, y:      f32, /* Center of mass in world space */
	geom:      Shape_Geometry_Data,
	color:     rl.Color,
}

Shape2D :: struct
{
	mass:                             f32,
	inertia:                          f32,
	inv_mass:                         f32,
	inv_inertia:                      f32,
	area:                             f32, /* Used for fluid drag scaling */
	span:                             f32, /* Characteristic length for rotational drag */
	span_sq:                          f32, /* Geometry factor for rotational drag */
	drag_perp_x:                      f32, /* Projected extent perpendicular to local X */
	drag_perp_y:                      f32, /* Projected extent perpendicular to local Y */

	/* Local anchor on parent (relative to parent CoM) and vector from hinge
	 * to child CoM */
	parent_anchor_x, parent_anchor_y: f32,
	local_offset_x, local_offset_y:   f32,

	/* Rotated hinge anchor vectors and mass weights cached for solver passes */
	hinge_ax, hinge_ay:               f32,
	hinge_bx, hinge_by:               f32,
	hinge_wp, hinge_wc:               f32,

	/* Hinge state & controls (unused on root where parent_idx < 0) */
	parent_idx:                       int,
	target_angle:                     f32, /* Desired relative angle */
	max_force:                        f32, /* Max torque / drive strength */
	force:                            f32, /* Angular spring stiffness (k) */
	damping:                          f32, /* Angular velocity damping */
	action:                           f32,

	/* World state */
	vx, vy:                           f32,
	omega:                            f32, /* Angular velocity */

	/* Scratch accumulators for the step */
	fx, fy:                           f32,
	torque:                           f32,

	/* energy */
	energy_used:                      f32,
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
	if x > math.PI
	{
		x -= math.TAU
		if x > math.PI
		{
			x = math.remainder_f32(x, math.TAU)
		}
	}
	else if x < -math.PI
	{
		x += math.TAU
		if x < -math.PI
		{
			x = math.remainder_f32(x, math.TAU)
		}
	}
	return x
}

rot2d_cached :: proc(x, y, c, s: f32) -> (ox, oy: f32)
{
	return c * x - s * y, s * x + c * y
}

sim_step :: proc(shapes: []Shape2D, geoms: []Geometry, fluid: ^Fluid2D, dt: f32, pos_iters: int)
{
	sim_step_range(shapes, geoms, 0, len(shapes), fluid, dt, pos_iters)
}

/* Assumes `shapes` is ordered topologically (parents appear before children),
 * and that [start, end) begins and ends on whole-animal boundaries.
 */
sim_step_range :: proc(
	shapes: []Shape2D,
	geoms: []Geometry,
	start, end: int,
	fluid: ^Fluid2D,
	dt: f32,
	pos_iters: int,
)
{
	if end <= start || dt <= 0.0
	{
		return
	}

	half_density := 0.5 * fluid.density
	pressure_drag := fluid.drag_normal
	friction_drag := fluid.drag_tangent
	rot_drag_coeff := fluid.rot_drag * fluid.density

	/* 1. Forces + fluid drag + powered hinges.
	 * Parents appear before children, so each parent's own torque is initialized
	 * before any child adds its hinge reaction torque.
	 */
	for i := start; i < end; i += 1
	{
		shape := &shapes[i]
		geom := &geoms[i]
		shape.fx = shape.mass * fluid.gx
		shape.fy = shape.mass * fluid.gy
		shape.torque = 0.0

		/* Relative velocity through fluid */
		rvx := shape.vx - fluid.flow_vx
		rvy := shape.vy - fluid.flow_vy
		speed_sq := rvx * rvx + rvy * rvy

		if speed_sq > 1e-8 && shape.area > 0.0
		{
			speed := math.sqrt_f32(speed_sq)
			hx := geom.cos_angle
			hy := geom.sin_angle

			/* Velocity components in the shape's local frame. */
			v_local_x := rvx * hx + rvy * hy
			v_local_y := -rvx * hy + rvy * hx

			/* Pressure drag scales with projected extent perpendicular to the
			 * motion axis; skin friction scales with surface area. */
			q := half_density * speed
			coeff_x := pressure_drag * shape.drag_perp_x + friction_drag * shape.area
			coeff_y := pressure_drag * shape.drag_perp_y + friction_drag * shape.area
			f_local_x := -q * coeff_x * v_local_x
			f_local_y := -q * coeff_y * v_local_y

			/* Rotate drag back to world space. */
			shape.fx += f_local_x * hx - f_local_y * hy
			shape.fy += f_local_x * hy + f_local_y * hx
		}

		/* Rotational fluid damping */
		shape.torque -= rot_drag_coeff * shape.span_sq * shape.omega * abs(shape.omega)

		/* Powered & elastic hinge torque. */
		if shape.parent_idx >= 0
		{
			p_shape := &shapes[shape.parent_idx]
			p_geom := &geoms[shape.parent_idx]

			rel_angle := geom.angle - p_geom.angle
			if rel_angle > math.PI
			{
				rel_angle -= math.TAU
			}
			else if rel_angle < -math.PI
			{
				rel_angle += math.TAU
			}
			angle_err := wrap_angle(shape.action + shape.target_angle - rel_angle)
			rel_omega := shape.omega - p_shape.omega

			hinge_torque := shape.force * angle_err - shape.damping * rel_omega
			if shape.max_force > 0.0
			{
				hinge_torque = clamp(hinge_torque, -shape.max_force, shape.max_force)
			}

			shape.torque += hinge_torque
			p_shape.torque -= hinge_torque

			if shape.action > 0
			{
				shape.energy_used += abs(hinge_torque * rel_omega) * dt
			}
		}
	}

	/* 2. Semi-implicit Euler velocity integration */
	for i := start; i < end; i += 1
	{
		shape := &shapes[i]
		shape.vx += shape.fx * shape.inv_mass * dt
		shape.vy += shape.fy * shape.inv_mass * dt
		shape.omega += shape.torque * shape.inv_inertia * dt
	}

	/* 4. Velocity-level hinge constraint solver.
	 * Each hinge transmits equal-and-opposite impulses so fluid drag is applied
	 * once per shape while momentum is transferred properly through the body.
	 */
	vel_iters := max(2, pos_iters)
	for iter := 0; iter < vel_iters; iter += 1
	{
		for i := start; i < end; i += 1
		{
			shape := &shapes[i]
			if shape.parent_idx < 0
			{
				continue
			}
			p_shape := &shapes[shape.parent_idx]

			inv_mA := p_shape.inv_mass
			inv_mB := shape.inv_mass
			inv_IA := p_shape.inv_inertia
			inv_IB := shape.inv_inertia
			rax := shape.hinge_ax
			ray := shape.hinge_ay
			rbx := shape.hinge_bx
			rby := shape.hinge_by

			/* Relative velocity at the shared hinge point. */
			vax := p_shape.vx - p_shape.omega * ray
			vay := p_shape.vy + p_shape.omega * rax
			vbx := shape.vx - shape.omega * rby
			vby := shape.vy + shape.omega * rbx
			relx := vbx - vax
			rely := vby - vay

			/* Solve x constraint. */
			kx := inv_mA + inv_mB + inv_IA * ray * ray + inv_IB * rby * rby
			jx := f32(0.0)
			if kx > 0.0
			{
				jx = -relx / kx
				shape.vx += inv_mB * jx
				shape.omega -= inv_IB * rby * jx
				p_shape.vx -= inv_mA * jx
				p_shape.omega += inv_IA * ray * jx
			}

			/* Recompute y relative velocity after the x impulse. */
			vax = p_shape.vx - p_shape.omega * ray
			vay = p_shape.vy + p_shape.omega * rax
			vbx = shape.vx - shape.omega * rby
			vby = shape.vy + shape.omega * rbx
			rely = vby - vay

			/* Solve y constraint. */
			ky := inv_mA + inv_mB + inv_IA * rax * rax + inv_IB * rbx * rbx
			jy := f32(0.0)
			if ky > 0.0
			{
				jy = -rely / ky
				shape.vy += inv_mB * jy
				shape.omega += inv_IB * rbx * jy
				p_shape.vy -= inv_mA * jy
				p_shape.omega -= inv_IA * rax * jy
			}
		}
	}

	dx := f32(0.0)
	dy := f32(0.0)

	/* 5. Integrate positions using the constrained velocities. And
	move shapes back into world area. */
	for i := start; i < end; i += 1
	{
		shape := &shapes[i]
		geom := &geoms[i]

		geom.x += shape.vx * dt - dx
		geom.y += shape.vy * dt - dy
		geom.angle = wrap_angle(geom.angle + shape.omega * dt)
		geom.cos_angle = math.cos_f32(geom.angle)
		geom.sin_angle = math.sin_f32(geom.angle)

		/* Refresh hinge anchors once for the positional projection pass. */
		if shape.parent_idx >= 0
		{
			p_geom := &geoms[shape.parent_idx]
			pax, pay := rot2d_cached(
				shape.parent_anchor_x,
				shape.parent_anchor_y,
				p_geom.cos_angle,
				p_geom.sin_angle,
			)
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
		}
		else
		{
			// stupid, but avoids an additional check
			geom.x += dx
			geom.y += dy
			dx = 0; dy = 0
			if geom.x < 0
			{
				dx = geom.x
			}
			else if geom.x > fluid.max_x
			{
				dx = geom.x - fluid.max_x
			}
			if geom.y < 0
			{
				dy = geom.y
			}
			else if geom.y > fluid.max_y
			{
				dy = geom.y - fluid.max_y
			}

			geom.x -= dx
			geom.y -= dy
		}
	}

	/* 6. Fast positional hinge projection (top-down, no inter-body collision)
	 */
	for iter := 0; iter < pos_iters; iter += 1
	{
		for i := start; i < end; i += 1
		{
			shape := &shapes[i]
			if shape.parent_idx < 0
			{
				continue
			}

			p_geom := &geoms[shape.parent_idx]
			geom := &geoms[i]

			/* World hinge pivot from parent */
			jx := p_geom.x + shape.hinge_ax
			jy := p_geom.y + shape.hinge_ay

			/* Child's hinge pivot in world space */
			cx := geom.x + shape.hinge_bx
			cy := geom.y + shape.hinge_by

			err_x := jx - cx
			err_y := jy - cy

			if shape.hinge_wp + shape.hinge_wc <= 0.0
			{
				continue
			}

			/* Positionally snap joint error weighted by inverse mass */
			p_geom.x -= err_x * shape.hinge_wp
			p_geom.y -= err_y * shape.hinge_wp
			geom.x += err_x * shape.hinge_wc
			geom.y += err_y * shape.hinge_wc
		}
	}
}
