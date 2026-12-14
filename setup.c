BodyDesc parts[3] = {
    {
        .type = SHAPE_RECT,
        .parent_idx = -1,
        .material_density = 1.0f,
        .geom.rect = { .w = 2.0f, .h = 1.0f },
        .init_x = 0.0f, .init_y = 0.0f, .init_angle = 0.0f
    },
    {
        .type = SHAPE_TRIANGLE,
        .parent_idx = 0,
        .material_density = 1.0f,
        .geom.tri = { .base = 1.5f, .height = 1.2f },
        .parent_anchor_x = -1.0f, .parent_anchor_y = 0.0f,
        .child_hinge_x = 0.0f, .child_hinge_y = 0.6f,
        .rest_angle = 0.0f, .target_angle = 0.0f,
        .motor_force = 15.0f, .elasticity = 40.0f, .damping = 4.0f
    },
    {
        .type = SHAPE_CIRCLE,
        .parent_idx = 0,
        .material_density = 1.0f,
        .geom.circle = { .r = 0.45f },
        .parent_anchor_x = 0.2f, .parent_anchor_y = 0.5f,
        .child_hinge_x = 0.0f, .child_hinge_y = -0.45f,
        .rest_angle = 0.0f, .target_angle = 0.0f,
        .motor_force = 8.0f, .elasticity = 25.0f, .damping = 2.5f
    }
};

Body2D bodies[3];
int n = bodies_from_desc(parts, 3, bodies);