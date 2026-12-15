#ifndef INI_H
#define INI_H

#include "physics.h"

typedef struct
	{
	ShapeType type;
	int parent_idx;         /* -1 for root */
	float material_density; /* Mass per unit area */

	Geometry geom;

	/* Initial world placement (used for root, or offset seed for children) */
	float init_x, init_y;
	float init_angle;

	/* Hinge connection (used when parent_idx >= 0) */
	float parent_anchor_x,
	    parent_anchor_y; /* Hinge point on parent (in parent's local frame) */
	float child_hinge_x,
	    child_hinge_y; /* Hinge point on child (in child's description frame) */
	float rest_angle;
	float target_angle;
	float motor_force;
	float elasticity;
	float damping;
	} BodyDesc;

/* Builds `out_bodies` from `descs`. Assumes `descs` is ordered topologically
   (parent_idx < i whenever parent_idx >= 0). Returns number of bodies created.
 */
int bodies_from_desc(const BodyDesc *descs, int count, Body2D *out_bodies,
                     int parent_idx_offs);

#endif // INI_H
