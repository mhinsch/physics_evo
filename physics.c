#include <math.h>
#include <stdbool.h>

#include "physics.h"

typedef struct
	{
	float density;          /* Fluid density */
	float drag_normal;      /* Broadside / normal drag coefficient */
	float drag_tangent;     /* Streamlined / tangential drag coefficient */
	float rot_drag;         /* Rotational fluid damping */
	float gx, gy;           /* Gravity / buoyancy bias */
	float flow_vx, flow_vy; /* Ambient fluid velocity */
	} Fluid2D;

static inline float clampf(float v, float lo, float hi)
	{
	return v < lo ? lo : (v > hi ? hi : v);
	}

static inline float wrap_angle(float a)
	{
	while (a > 3.14159265f)
		a -= 6.2831853f;
	while (a < -3.14159265f)
		a += 6.2831853f;
	return a;
	}

static inline void rot2d(float x, float y, float ang, float *ox, float *oy)
	{
	float c = cosf(ang);
	float s = sinf(ang);
	*ox = c * x - s * y;
	*oy = s * x + c * y;
	}

/* Assumes `bodies` is ordered topologically (parents appear before children).
 */
void sim_step(Body2D *bodies, int count, const Fluid2D *fluid, float dt,
              int pos_iters)
	{
	if (count <= 0 || dt <= 0.0f)
		return;

	/* 1. Clear forces and apply gravity + anisotropic 2D fluid drag */
	for (int i = 0; i < count; i++)
		{
		Body2D *b = &bodies[i];
		b->fx = b->mass * fluid->gx;
		b->fy = b->mass * fluid->gy;
		b->torque = 0.0f;

		/* Relative velocity through fluid */
		float rvx = b->vx - fluid->flow_vx;
		float rvy = b->vy - fluid->flow_vy;
		float speed_sq = rvx * rvx + rvy * rvy;

		if (speed_sq > 1e-8f && b->area > 0.0f)
			{
			float speed = sqrtf(speed_sq);
			float vx_n = rvx / speed;
			float vy_n = rvy / speed;

			/* Body's forward/heading unit vector */
			float hx = cosf(b->angle);
			float hy = sinf(b->angle);

			/* Component of velocity along heading (tangent) vs perpendicular
			 * (normal)
			 */
			float v_tan = rvx * hx + rvy * hy;
			float v_nor = -rvx * hy + rvy * hx;

			float q = 0.5f * fluid->density * b->area * speed;
			float f_tan = -fluid->drag_tangent * q * v_tan;
			float f_nor = -fluid->drag_normal * q * v_nor;

			/* Convert back to world frame: f = f_tan * h + f_nor * perp(h) */
			b->fx += f_tan * hx - f_nor * hy;
			b->fy += f_tan * hy + f_nor * hx;
			}

		/* Rotational fluid damping */
		b->torque -= fluid->rot_drag * fluid->density * b->span * b->span *
		             b->omega * fabsf(b->omega);
		}

	/* 2. Powered & elastic hinges (bottom-up for parent reaction torque) */
	for (int i = count - 1; i >= 0; i--)
		{
		Body2D *child = &bodies[i];
		if (child->parent_idx < 0)
			continue;

		Body2D *parent = &bodies[child->parent_idx];

		float rel_angle = wrap_angle(child->angle - parent->angle);
		float angle_err = wrap_angle(child->target_angle - rel_angle);
		float rel_omega = child->omega - parent->omega;

		/* Spring-damper motor torque */
		float hinge_torque =
		    child->elasticity * angle_err - child->damping * rel_omega;
		if (child->motor_force > 0.0f)
			{
			hinge_torque =
			    clampf(hinge_torque, -child->motor_force, child->motor_force);
			}

		child->torque += hinge_torque;
		parent->torque -= hinge_torque;

		/* Propagate child's linear force to parent's hinge anchor for emergent
		 * propulsion */
		float ax, ay;
		rot2d(child->parent_anchor_x, child->parent_anchor_y, parent->angle,
		      &ax, &ay);
		float rx = (parent->x + ax) - parent->x;
		float ry = (parent->y + ay) - parent->y;

		parent->fx += child->fx;
		parent->fy += child->fy;
		parent->torque += rx * child->fy - ry * child->fx;
		}

	/* 3. Semi-implicit Euler velocity integration */
	for (int i = 0; i < count; i++)
		{
		Body2D *b = &bodies[i];
		float inv_m = (b->mass > 0.0f) ? (1.0f / b->mass) : 0.0f;
		float inv_i = (b->inertia > 0.0f) ? (1.0f / b->inertia) : 0.0f;

		b->vx += b->fx * inv_m * dt;
		b->vy += b->fy * inv_m * dt;
		b->omega += b->torque * inv_i * dt;

		b->x += b->vx * dt;
		b->y += b->vy * dt;
		b->angle = wrap_angle(b->angle + b->omega * dt);
		}

	/* 4. Fast positional hinge projection (top-down, no inter-body collision)
	 */
	for (int iter = 0; iter < pos_iters; iter++)
		{
		for (int i = 0; i < count; i++)
			{
			Body2D *child = &bodies[i];
			if (child->parent_idx < 0)
				continue;

			Body2D *parent = &bodies[child->parent_idx];

			/* World hinge pivot from parent */
			float pax, pay;
			rot2d(child->parent_anchor_x, child->parent_anchor_y, parent->angle,
			      &pax, &pay);
			float jx = parent->x + pax;
			float jy = parent->y + pay;

			/* Child's hinge pivot in world space */
			float cox, coy;
			rot2d(-child->local_offset_x, -child->local_offset_y, child->angle,
			      &cox, &coy);
			float cx = child->x + cox;
			float cy = child->y + coy;

			float err_x = jx - cx;
			float err_y = jy - cy;

			float w_p = (parent->mass > 0.0f) ? (1.0f / parent->mass) : 0.0f;
			float w_c = (child->mass > 0.0f) ? (1.0f / child->mass) : 0.0f;
			float w_sum = w_p + w_c;
			if (w_sum <= 0.0f)
				continue;

			/* Positionally snap joint error weighted by inverse mass */
			parent->x -= err_x * (w_p / w_sum);
			parent->y -= err_y * (w_p / w_sum);
			child->x += err_x * (w_c / w_sum);
			child->y += err_y * (w_c / w_sum);
			}
		}
	}
