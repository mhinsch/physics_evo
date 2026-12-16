#ifndef PHYSICS_H
#define PHYSICS_H

#ifndef M_PI
#define M_PI 3.14159265358979323846f
#endif

/*
Local origin convention for descriptions:

    SHAPE_RECT: w (width along local X), h (height along local Y), local origin
at the rectangle's center.

    SHAPE_CIRCLE: r (radius), local origin at the circle's center.

    SHAPE_TRIANGLE: base (along local X from 0 to base) and height (along local
Y from 0 to height), with vertices at (0, 0), (base, 0), and (0, height). Its
centroid (CoM) is (base / 3, height / 3), so local_offset shifts the body's
origin so Body2D.x, y represents the CoM while hinge anchors in local space stay
consistent.

Hinge attachment: If parent_idx >= 0, parent_anchor_x, parent_anchor_y is where
the hinge sits in the parent's CoM-relative local frame, and child_hinge_x,
child_hinge_y is where the hinge sits in the child's own local frame (converted
automatically into local_offset_x, local_offset_y from the child's CoM to its
hinge).
*/

typedef enum
	{
	SHAPE_RECT = 0,
	SHAPE_CIRCLE,
	SHAPE_TRIANGLE
	} ShapeType;

/* Geometry */
typedef struct
	{
	ShapeType type;
	float angle; /* World orientation in radians */
	float x, y;  /* Center of mass in world space */

		union {
		struct
			{
			float w, h;
			} rect;
		struct
			{
			float r;
			} circle;
		struct
			{
			float base, height;
			} tri; /* Vertices: (0,0), (base,0), (0,height) */
		} geom;

	} Geometry;

typedef struct
	{
	float mass;
	float inertia;
	float area; /* Used for fluid drag scaling */
	float span; /* Characteristic length for rotational drag */

	/* Local anchor on parent (relative to parent CoM) and vector from hinge
	 * to child CoM */
	float parent_anchor_x, parent_anchor_y;
	float local_offset_x, local_offset_y;

	/* Hinge state & controls (unused on root where parent_idx < 0) */
	int parent_idx;
	float rest_angle;   /* Relative angle offset (child_angle - parent_angle) */
	float target_angle; /* Desired relative angle */
	float motor_force;  /* Max torque / drive strength */
	float elasticity;   /* Angular spring stiffness (k) */
	float damping;      /* Angular velocity damping */
	float action;

	/* World state */
	float vx, vy;
	float omega; /* Angular velocity */

	/* Scratch accumulators for the step */
	float fx, fy;
	float torque;
	} Shape2D;

typedef struct
	{
	float density;          /* Fluid density */
	float drag_normal;      /* Broadside / normal drag coefficient */
	float drag_tangent;     /* Streamlined / tangential drag coefficient */
	float rot_drag;         /* Rotational fluid damping */
	float gx, gy;           /* Gravity / buoyancy bias */
	float flow_vx, flow_vy; /* Ambient fluid velocity */
	} Fluid2D;

/* Assumes `bodies` is ordered topologically (parents appear before
 * children).
 */
void sim_step(Shape2D *shapes, Geometry *geom, int count, const Fluid2D *fluid,
              float dt, int pos_iters);

#endif // PHYSICS_H
