package slate

import "base:runtime"
import lua "vendor:lua/5.5"

// =============================================================================
// Lua Procedures (2D Primitives)
// =============================================================================

@(private = "file")
lua_draw_rectangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle := lua_next_rectangle(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_rectangle(rectangle, colour)
    return 0
}

@(private = "file")
lua_draw_rectangle_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle := lua_next_rectangle(&cursor)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_rectangle_outline(rectangle, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_rectangle_rounded :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle := lua_next_rectangle(&cursor)
    roundness := lua_next_float(&cursor, 0.25)
    segments := lua_next_integer(&cursor, 16)
    colour := lua_next_colour(&cursor, WHITE)

    draw_rectangle_rounded(rectangle, roundness, segments, colour)
    return 0
}

@(private = "file")
lua_draw_circle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_circle(centre, radius, colour)
    return 0
}

@(private = "file")
lua_draw_circle_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_circle_outline(centre, radius, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_line :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_position := lua_next_vector2(&cursor)
    end_position := lua_next_vector2(&cursor)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_line(start_position, end_position, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_pixel :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector2(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_pixel(position, colour)
    return 0
}

@(private = "file")
lua_draw_triangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    vertex_a := lua_next_vector2(&cursor)
    vertex_b := lua_next_vector2(&cursor)
    vertex_c := lua_next_vector2(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_triangle(vertex_a, vertex_b, vertex_c, colour)
    return 0
}

@(private = "file")
lua_draw_clear :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    colour := lua_next_colour(&cursor, CORNFLOWER_BLUE)
    clear_window(colour)
    return 0
}

// =============================================================================
// Lua Procedures (Extended 2D Primitives)
// =============================================================================

@(private = "file")
lua_draw_point :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector2(&cursor)
    size := lua_next_float(&cursor, 2.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_point(position, size, colour)
    return 0
}

@(private = "file")
lua_draw_line_bezier :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_position := lua_next_vector2(&cursor)
    end_position := lua_next_vector2(&cursor)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_line_bezier(start_position, end_position, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_line_strip :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    points := lua_argument_vector2_slice(L, 1)
    colour := lua_argument_colour(L, 2, WHITE)

    draw_line_strip(points, colour)
    return 0
}

@(private = "file")
lua_draw_line_dashed :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_position := lua_next_vector2(&cursor)
    end_position := lua_next_vector2(&cursor)
    dash_length := lua_next_float(&cursor, 6.0)
    gap_length := lua_next_float(&cursor, 4.0)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_line_dashed(start_position, end_position, dash_length, gap_length, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_ray_2d :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    origin := lua_next_vector2(&cursor)
    direction := lua_next_vector2(&cursor)
    length := lua_next_float(&cursor, 100.0)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_ray_2d(origin, direction, length, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_arrow_2d :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_position := lua_next_vector2(&cursor)
    end_position := lua_next_vector2(&cursor)
    head_size := lua_next_float(&cursor, 8.0)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_arrow_2d(start_position, end_position, head_size, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_rectangle_rounded_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle := lua_next_rectangle(&cursor)
    roundness := lua_next_float(&cursor, 0.25)
    segments := lua_next_integer(&cursor, 16)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_rectangle_rounded_outline(rectangle, roundness, segments, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_rectangle_rotated :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle := lua_next_rectangle(&cursor)
    origin := lua_next_vector2(&cursor, {0.0, 0.0})
    rotation := lua_next_float(&cursor, 0.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_rectangle_rotated(rectangle, origin, rotation, colour)
    return 0
}

@(private = "file")
lua_draw_rectangle_gradient_vertical :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle := lua_next_rectangle(&cursor)
    top_colour := lua_next_colour(&cursor, WHITE)
    bottom_colour := lua_next_colour(&cursor, WHITE)

    draw_rectangle_gradient_vertical(rectangle, top_colour, bottom_colour)
    return 0
}

@(private = "file")
lua_draw_rectangle_gradient_horizontal :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle := lua_next_rectangle(&cursor)
    left_colour := lua_next_colour(&cursor, WHITE)
    right_colour := lua_next_colour(&cursor, WHITE)

    draw_rectangle_gradient_horizontal(rectangle, left_colour, right_colour)
    return 0
}

@(private = "file")
lua_draw_square :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector2(&cursor)
    size := lua_next_float(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_square(position, size, colour)
    return 0
}

@(private = "file")
lua_draw_square_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector2(&cursor)
    size := lua_next_float(&cursor)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_square_outline(position, size, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_circle_sector :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    start_angle := lua_next_float(&cursor)
    end_angle := lua_next_float(&cursor)
    segments := lua_next_integer(&cursor, 36)
    colour := lua_next_colour(&cursor, WHITE)

    draw_circle_sector(centre, radius, start_angle, end_angle, segments, colour)
    return 0
}

@(private = "file")
lua_draw_circle_sector_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    start_angle := lua_next_float(&cursor)
    end_angle := lua_next_float(&cursor)
    segments := lua_next_integer(&cursor, 36)
    colour := lua_next_colour(&cursor, WHITE)

    draw_circle_sector_outline(centre, radius, start_angle, end_angle, segments, colour)
    return 0
}

@(private = "file")
lua_draw_circle_gradient :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    inner_colour := lua_next_colour(&cursor, WHITE)
    outer_colour := lua_next_colour(&cursor, BLANK)

    draw_circle_gradient(centre, radius, inner_colour, outer_colour)
    return 0
}

@(private = "file")
lua_draw_ellipse :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    radius_horizontal := lua_next_float(&cursor)
    radius_vertical := lua_next_float(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_ellipse(centre, radius_horizontal, radius_vertical, colour)
    return 0
}

@(private = "file")
lua_draw_ellipse_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    radius_horizontal := lua_next_float(&cursor)
    radius_vertical := lua_next_float(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_ellipse_outline(centre, radius_horizontal, radius_vertical, colour)
    return 0
}

@(private = "file")
lua_draw_ring :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    inner_radius := lua_next_float(&cursor)
    outer_radius := lua_next_float(&cursor)
    start_angle := lua_next_float(&cursor, 0.0)
    end_angle := lua_next_float(&cursor, 360.0)
    segments := lua_next_integer(&cursor, 36)
    colour := lua_next_colour(&cursor, WHITE)

    draw_ring(centre, inner_radius, outer_radius, start_angle, end_angle, segments, colour)
    return 0
}

@(private = "file")
lua_draw_ring_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    inner_radius := lua_next_float(&cursor)
    outer_radius := lua_next_float(&cursor)
    start_angle := lua_next_float(&cursor, 0.0)
    end_angle := lua_next_float(&cursor, 360.0)
    segments := lua_next_integer(&cursor, 36)
    colour := lua_next_colour(&cursor, WHITE)

    draw_ring_outline(centre, inner_radius, outer_radius, start_angle, end_angle, segments, colour)
    return 0
}

@(private = "file")
lua_draw_triangle_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    vertex_a := lua_next_vector2(&cursor)
    vertex_b := lua_next_vector2(&cursor)
    vertex_c := lua_next_vector2(&cursor)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_triangle_outline(vertex_a, vertex_b, vertex_c, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_triangle_fan :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    points := lua_argument_vector2_slice(L, 1)
    colour := lua_argument_colour(L, 2, WHITE)

    draw_triangle_fan(points, colour)
    return 0
}

@(private = "file")
lua_draw_triangle_strip :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    points := lua_argument_vector2_slice(L, 1)
    colour := lua_argument_colour(L, 2, WHITE)

    draw_triangle_strip(points, colour)
    return 0
}

@(private = "file")
lua_draw_polygon_regular :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    sides := lua_next_integer(&cursor, 6)
    radius := lua_next_float(&cursor)
    rotation := lua_next_float(&cursor, 0.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_polygon_regular(centre, sides, radius, rotation, colour)
    return 0
}

@(private = "file")
lua_draw_polygon_regular_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    sides := lua_next_integer(&cursor, 6)
    radius := lua_next_float(&cursor)
    rotation := lua_next_float(&cursor, 0.0)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_polygon_regular_outline(centre, sides, radius, rotation, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_polygon :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    points := lua_argument_vector2_slice(L, 1)
    colour := lua_argument_colour(L, 2, WHITE)

    draw_polygon(points, colour)
    return 0
}

@(private = "file")
lua_draw_polygon_outline :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    points := lua_argument_vector2_slice(L, 1)
    thickness := lua_argument_float(L, 2, 1.0)
    closed := lua_argument_boolean(L, 3, true)
    colour := lua_argument_colour(L, 4, WHITE)

    draw_polygon_outline(points, thickness, closed, colour)
    return 0
}

@(private = "file")
lua_draw_crosshair :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    size := lua_next_float(&cursor, 8.0)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_crosshair(centre, size, thickness, colour)
    return 0
}

@(private = "file")
lua_draw_bounds :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    bounds := lua_next_rectangle(&cursor)
    thickness := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, RED)

    draw_bounds(bounds, thickness, colour)
    return 0
}

// =============================================================================
// Lua Procedures (3D Primitives)
// =============================================================================

@(private = "file")
lua_draw_point_3d :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector3(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_point_3d(position, colour)
    return 0
}

@(private = "file")
lua_draw_line_3d :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_position := lua_next_vector3(&cursor)
    end_position := lua_next_vector3(&cursor)
    colour := lua_next_colour(&cursor, WHITE)

    draw_line_3d(start_position, end_position, colour)
    return 0
}

@(private = "file")
lua_draw_cube :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector3(&cursor)
    width := lua_next_float(&cursor, 1.0)
    height := lua_next_float(&cursor, 1.0)
    length := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_cube(position, width, height, length, colour)
    return 0
}

@(private = "file")
lua_draw_cube_wires :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector3(&cursor)
    width := lua_next_float(&cursor, 1.0)
    height := lua_next_float(&cursor, 1.0)
    length := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_cube_wires(position, width, height, length, colour)
    return 0
}

@(private = "file")
lua_draw_sphere :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector3(&cursor)
    radius := lua_next_float(&cursor, 1.0)
    colour := lua_next_colour(&cursor, WHITE)

    draw_sphere(centre, radius, colour)
    return 0
}

@(private = "file")
lua_draw_sphere_wires :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector3(&cursor)
    radius := lua_next_float(&cursor, 1.0)
    rings := lua_next_integer(&cursor, 16)
    slices := lua_next_integer(&cursor, 16)
    colour := lua_next_colour(&cursor, WHITE)

    draw_sphere_wires(centre, radius, rings, slices, colour)
    return 0
}

@(private = "file")
lua_draw_cylinder :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector3(&cursor)
    radius_top := lua_next_float(&cursor, 1.0)
    radius_bottom := lua_next_float(&cursor, 1.0)
    height := lua_next_float(&cursor, 2.0)
    slices := lua_next_integer(&cursor, 16)
    colour := lua_next_colour(&cursor, WHITE)

    draw_cylinder(position, radius_top, radius_bottom, height, slices, colour)
    return 0
}

@(private = "file")
lua_draw_cylinder_wires :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    position := lua_next_vector3(&cursor)
    radius_top := lua_next_float(&cursor, 1.0)
    radius_bottom := lua_next_float(&cursor, 1.0)
    height := lua_next_float(&cursor, 2.0)
    slices := lua_next_integer(&cursor, 16)
    colour := lua_next_colour(&cursor, WHITE)

    draw_cylinder_wires(position, radius_top, radius_bottom, height, slices, colour)
    return 0
}

@(private = "file")
lua_draw_capsule :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_position := lua_next_vector3(&cursor)
    end_position := lua_next_vector3(&cursor)
    radius := lua_next_float(&cursor, 0.5)
    slices := lua_next_integer(&cursor, 16)
    rings := lua_next_integer(&cursor, 8)
    colour := lua_next_colour(&cursor, WHITE)

    draw_capsule(start_position, end_position, radius, slices, rings, colour)
    return 0
}

@(private = "file")
lua_draw_capsule_wires :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_position := lua_next_vector3(&cursor)
    end_position := lua_next_vector3(&cursor)
    radius := lua_next_float(&cursor, 0.5)
    slices := lua_next_integer(&cursor, 16)
    rings := lua_next_integer(&cursor, 8)
    colour := lua_next_colour(&cursor, WHITE)

    draw_capsule_wires(start_position, end_position, radius, slices, rings, colour)
    return 0
}

@(private = "file")
lua_draw_plane :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector3(&cursor)
    size := lua_next_vector2(&cursor, {10.0, 10.0})
    colour := lua_next_colour(&cursor, WHITE)

    draw_plane(centre, size, colour)
    return 0
}

@(private = "file")
lua_draw_grid_3d :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    slices := lua_argument_integer(L, 1, 10)
    spacing := lua_argument_float(L, 2, 1.0)

    draw_grid_3d(slices, spacing)
    return 0
}

@(private = "file")
lua_draw_ray :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    ray := Ray {
        position  = lua_next_vector3(&cursor),
        direction = lua_next_vector3(&cursor),
    }
    colour := lua_next_colour(&cursor, WHITE)

    draw_ray(ray, colour)
    return 0
}

@(private = "file")
lua_draw_bounding_box :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    box := Bounding_Box {
        minimum = lua_next_vector3(&cursor),
        maximum = lua_next_vector3(&cursor),
    }
    colour := lua_next_colour(&cursor, WHITE)

    draw_bounding_box(box, colour)
    return 0
}

@(private = "file")
lua_draw_arrow_3d :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_position := lua_next_vector3(&cursor)
    end_position := lua_next_vector3(&cursor)
    head_size := lua_next_float(&cursor, 0.25)
    colour := lua_next_colour(&cursor, WHITE)

    draw_arrow_3d(start_position, end_position, head_size, colour)
    return 0
}

// =============================================================================
// Lua Procedures (Scissor & Blend Modes)
// =============================================================================

@(private = "file")
lua_draw_begin_scissor :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle := lua_next_rectangle(&cursor)

    begin_scissor(rectangle)
    return 0
}

@(private = "file")
lua_draw_end_scissor :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    end_scissor()
    return 0
}

@(private = "file")
lua_draw_begin_blend_mode :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    mode := Blend_Mode(lua_argument_integer(L, 1, int(Blend_Mode.Alpha)))
    begin_blend_mode(mode)
    return 0
}

@(private = "file")
lua_draw_end_blend_mode :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    end_blend_mode()
    return 0
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_DRAW_FUNCTIONS := [?]Lua_Function {
    {"rectangle", lua_draw_rectangle},
    {"rectangle_outline", lua_draw_rectangle_outline},
    {"rectangle_rounded", lua_draw_rectangle_rounded},
    {"circle", lua_draw_circle},
    {"circle_outline", lua_draw_circle_outline},
    {"line", lua_draw_line},
    {"pixel", lua_draw_pixel},
    {"triangle", lua_draw_triangle},
    {"clear", lua_draw_clear},
    {"begin_scissor", lua_draw_begin_scissor},
    {"end_scissor", lua_draw_end_scissor},
    {"begin_blend_mode", lua_draw_begin_blend_mode},
    {"end_blend_mode", lua_draw_end_blend_mode},
    {"point", lua_draw_point},
    {"line_bezier", lua_draw_line_bezier},
    {"line_strip", lua_draw_line_strip},
    {"line_dashed", lua_draw_line_dashed},
    {"ray_2d", lua_draw_ray_2d},
    {"arrow_2d", lua_draw_arrow_2d},
    {"rectangle_rounded_outline", lua_draw_rectangle_rounded_outline},
    {"rectangle_rotated", lua_draw_rectangle_rotated},
    {"rectangle_gradient_vertical", lua_draw_rectangle_gradient_vertical},
    {"rectangle_gradient_horizontal", lua_draw_rectangle_gradient_horizontal},
    {"square", lua_draw_square},
    {"square_outline", lua_draw_square_outline},
    {"circle_sector", lua_draw_circle_sector},
    {"circle_sector_outline", lua_draw_circle_sector_outline},
    {"circle_gradient", lua_draw_circle_gradient},
    {"ellipse", lua_draw_ellipse},
    {"ellipse_outline", lua_draw_ellipse_outline},
    {"ring", lua_draw_ring},
    {"ring_outline", lua_draw_ring_outline},
    {"triangle_outline", lua_draw_triangle_outline},
    {"triangle_fan", lua_draw_triangle_fan},
    {"triangle_strip", lua_draw_triangle_strip},
    {"polygon_regular", lua_draw_polygon_regular},
    {"polygon_regular_outline", lua_draw_polygon_regular_outline},
    {"polygon", lua_draw_polygon},
    {"polygon_outline", lua_draw_polygon_outline},
    {"crosshair", lua_draw_crosshair},
    {"bounds", lua_draw_bounds},
    {"point_3d", lua_draw_point_3d},
    {"line_3d", lua_draw_line_3d},
    {"cube", lua_draw_cube},
    {"cube_wires", lua_draw_cube_wires},
    {"sphere", lua_draw_sphere},
    {"sphere_wires", lua_draw_sphere_wires},
    {"cylinder", lua_draw_cylinder},
    {"cylinder_wires", lua_draw_cylinder_wires},
    {"capsule", lua_draw_capsule},
    {"capsule_wires", lua_draw_capsule_wires},
    {"plane", lua_draw_plane},
    {"grid_3d", lua_draw_grid_3d},
    {"ray", lua_draw_ray},
    {"bounding_box", lua_draw_bounding_box},
    {"arrow_3d", lua_draw_arrow_3d},
}

@(private = "file")
module_draw := Lua_Module{"slate.draw", MODULE_DRAW_FUNCTIONS[:]}

@(private)
script_register_module_draw :: proc() {
    script_register_module(&module_draw)
}
