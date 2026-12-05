package slate

import "base:runtime"
import lua "vendor:lua/5.5"

// =============================================================================
// Implementation Helpers
// =============================================================================

@(private = "file")
lua_next_bounding_box :: #force_inline proc(cursor: ^Lua_Argument_Cursor) -> Bounding_Box {
    return Bounding_Box{minimum = lua_next_vector3(cursor), maximum = lua_next_vector3(cursor)}
}

@(private = "file")
lua_return_ray_collision_2d :: #force_inline proc(L: ^lua.State, collision: Ray_Collision, hit: bool) -> i32 {
    lua.pushboolean(L, b32(hit))
    lua.pushnumber(L, lua.Number(collision.distance))
    lua.pushnumber(L, lua.Number(collision.point.x))
    lua.pushnumber(L, lua.Number(collision.point.y))
    lua.pushnumber(L, lua.Number(collision.normal.x))
    lua.pushnumber(L, lua.Number(collision.normal.y))

    return 6
}

@(private = "file")
lua_return_ray_collision_3d :: #force_inline proc(L: ^lua.State, collision: Ray_Collision, hit: bool) -> i32 {
    lua.pushboolean(L, b32(hit))
    lua.pushnumber(L, lua.Number(collision.distance))
    lua.pushnumber(L, lua.Number(collision.point.x))
    lua.pushnumber(L, lua.Number(collision.point.y))
    lua.pushnumber(L, lua.Number(collision.point.z))
    lua.pushnumber(L, lua.Number(collision.normal.x))
    lua.pushnumber(L, lua.Number(collision.normal.y))
    lua.pushnumber(L, lua.Number(collision.normal.z))

    return 8
}

// =============================================================================
// Lua Procedures
// =============================================================================

@(private = "file")
lua_collision_check_rectangles :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle_a := lua_next_rectangle(&cursor)
    rectangle_b := lua_next_rectangle(&cursor)

    return lua_return_boolean(L, check_collision_rectangles(rectangle_a, rectangle_b))
}

@(private = "file")
lua_collision_check_circles :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre_a := lua_next_vector2(&cursor)
    radius_a := lua_next_float(&cursor)
    centre_b := lua_next_vector2(&cursor)
    radius_b := lua_next_float(&cursor)

    return lua_return_boolean(L, check_collision_circles(centre_a, radius_a, centre_b, radius_b))
}

@(private = "file")
lua_collision_check_circle_rectangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    rectangle := lua_next_rectangle(&cursor)

    return lua_return_boolean(L, check_collision_circle_rectangle(centre, radius, rectangle))
}

@(private = "file")
lua_collision_check_point_rectangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    point := lua_next_vector2(&cursor)
    rectangle := lua_next_rectangle(&cursor)

    return lua_return_boolean(L, check_point_in_rectangle(point, rectangle))
}

@(private = "file")
lua_collision_check_point_circle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    point := lua_next_vector2(&cursor)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)

    return lua_return_boolean(L, check_point_in_circle(point, centre, radius))
}

@(private = "file")
lua_collision_check_lines :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    start_a := lua_next_vector2(&cursor)
    end_a := lua_next_vector2(&cursor)
    start_b := lua_next_vector2(&cursor)
    end_b := lua_next_vector2(&cursor)

    intersection, hit := check_collision_lines(start_a, end_a, start_b, end_b)

    lua.pushboolean(L, b32(hit))
    lua.pushnumber(L, lua.Number(intersection.x))
    lua.pushnumber(L, lua.Number(intersection.y))

    return 3
}

@(private = "file")
lua_collision_get_manifold_rectangles :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle_a := lua_next_rectangle(&cursor)
    rectangle_b := lua_next_rectangle(&cursor)

    manifold := get_collision_manifold_rectangles(rectangle_a, rectangle_b)

    lua.pushboolean(L, b32(manifold.hit))
    lua.pushnumber(L, lua.Number(manifold.normal.x))
    lua.pushnumber(L, lua.Number(manifold.normal.y))
    lua.pushnumber(L, lua.Number(manifold.penetration))

    return 4
}

@(private = "file")
lua_collision_raycast_rectangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    ray_position := lua_next_vector2(&cursor)
    ray_direction := lua_next_vector2(&cursor)
    rectangle := lua_next_rectangle(&cursor)
    maximum_distance := lua_next_float(&cursor, 10000.0)

    ray := ray_2d(ray_position, ray_direction)
    collision, hit := raycast_rectangle(ray, rectangle, maximum_distance)

    return lua_return_ray_collision_2d(L, collision, hit)
}

@(private = "file")
lua_collision_raycast_box :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    ray := Ray {
        position  = lua_next_vector3(&cursor),
        direction = lua_next_vector3(&cursor),
    }
    box := lua_next_bounding_box(&cursor)
    maximum_distance := lua_next_float(&cursor, 10000.0)

    collision, hit := raycast_box(ray, box, maximum_distance)

    return lua_return_ray_collision_3d(L, collision, hit)
}

@(private = "file")
lua_collision_check_boxes :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    box_a := lua_next_bounding_box(&cursor)
    box_b := lua_next_bounding_box(&cursor)

    return lua_return_boolean(L, check_collision_boxes(box_a, box_b))
}

@(private = "file")
lua_collision_check_point_triangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    point := lua_next_vector2(&cursor)
    vertex_a := lua_next_vector2(&cursor)
    vertex_b := lua_next_vector2(&cursor)
    vertex_c := lua_next_vector2(&cursor)

    return lua_return_boolean(L, check_point_in_triangle(point, vertex_a, vertex_b, vertex_c))
}

@(private = "file")
lua_collision_check_point_polygon :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    point := lua_next_vector2(&cursor)
    polygon_points := lua_argument_vector2_slice(L, cursor.index)

    return lua_return_boolean(L, check_point_in_polygon(point, polygon_points))
}

@(private = "file")
lua_collision_get_overlap_rectangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    rectangle_a := lua_next_rectangle(&cursor)
    rectangle_b := lua_next_rectangle(&cursor)

    return lua_return_rectangle(L, get_collision_rectangle(rectangle_a, rectangle_b))
}

@(private = "file")
lua_collision_resolve_rectangles :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    dynamic_rectangle := lua_next_rectangle(&cursor)
    static_rectangle := lua_next_rectangle(&cursor)

    normal, resolved := resolve_collision_rectangles(&dynamic_rectangle, static_rectangle)

    lua.pushboolean(L, b32(resolved))
    lua.pushnumber(L, lua.Number(dynamic_rectangle.x))
    lua.pushnumber(L, lua.Number(dynamic_rectangle.y))
    lua.pushnumber(L, lua.Number(normal.x))
    lua.pushnumber(L, lua.Number(normal.y))

    return 5
}

@(private = "file")
lua_collision_raycast_circle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    ray_position := lua_next_vector2(&cursor)
    ray_direction := lua_next_vector2(&cursor)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    maximum_distance := lua_next_float(&cursor, 10000.0)

    ray := ray_2d(ray_position, ray_direction)
    collision, hit := raycast_circle(ray, centre, radius, maximum_distance)

    return lua_return_ray_collision_2d(L, collision, hit)
}

@(private = "file")
lua_collision_raycast_line_segment :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    ray_position := lua_next_vector2(&cursor)
    ray_direction := lua_next_vector2(&cursor)
    line_start := lua_next_vector2(&cursor)
    line_end := lua_next_vector2(&cursor)
    maximum_distance := lua_next_float(&cursor, 10000.0)

    ray := ray_2d(ray_position, ray_direction)
    collision, hit := raycast_line_segment(ray, line_start, line_end, maximum_distance)

    return lua_return_ray_collision_2d(L, collision, hit)
}

@(private = "file")
lua_collision_check_spheres :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    centre_a := lua_next_vector3(&cursor)
    radius_a := lua_next_float(&cursor)
    centre_b := lua_next_vector3(&cursor)
    radius_b := lua_next_float(&cursor)

    return lua_return_boolean(L, check_collision_spheres(centre_a, radius_a, centre_b, radius_b))
}

@(private = "file")
lua_collision_check_box_sphere :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    box := lua_next_bounding_box(&cursor)
    centre := lua_next_vector3(&cursor)
    radius := lua_next_float(&cursor)

    return lua_return_boolean(L, check_collision_box_sphere(box, centre, radius))
}

@(private = "file")
lua_collision_get_world_bounding_box :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    local_box := lua_next_bounding_box(&cursor)
    position := lua_next_vector3(&cursor)
    scale := lua_next_vector3(&cursor, {1.0, 1.0, 1.0})

    world_box := get_world_bounding_box(local_box, position, scale)

    lua.pushnumber(L, lua.Number(world_box.minimum.x))
    lua.pushnumber(L, lua.Number(world_box.minimum.y))
    lua.pushnumber(L, lua.Number(world_box.minimum.z))
    lua.pushnumber(L, lua.Number(world_box.maximum.x))
    lua.pushnumber(L, lua.Number(world_box.maximum.y))
    lua.pushnumber(L, lua.Number(world_box.maximum.z))

    return 6
}

@(private = "file")
lua_collision_is_in_draw_distance :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    object_position := lua_next_vector3(&cursor)
    camera_position := lua_next_vector3(&cursor)
    maximum_distance := lua_next_float(&cursor)

    return lua_return_boolean(L, is_in_draw_distance(object_position, camera_position, maximum_distance))
}

@(private = "file")
lua_collision_raycast_sphere :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    ray := Ray {
        position  = lua_next_vector3(&cursor),
        direction = lua_next_vector3(&cursor),
    }
    centre := lua_next_vector3(&cursor)
    radius := lua_next_float(&cursor)
    maximum_distance := lua_next_float(&cursor, 10000.0)

    collision, hit := raycast_sphere(ray, centre, radius, maximum_distance)

    return lua_return_ray_collision_3d(L, collision, hit)
}

@(private = "file")
lua_collision_raycast_triangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    cursor := lua_cursor(L, 1)
    ray := Ray {
        position  = lua_next_vector3(&cursor),
        direction = lua_next_vector3(&cursor),
    }
    vertex_a := lua_next_vector3(&cursor)
    vertex_b := lua_next_vector3(&cursor)
    vertex_c := lua_next_vector3(&cursor)
    maximum_distance := lua_next_float(&cursor, 10000.0)

    collision, hit := raycast_triangle(ray, vertex_a, vertex_b, vertex_c, maximum_distance)

    return lua_return_ray_collision_3d(L, collision, hit)
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_COLLISION_FUNCTIONS := [?]Lua_Function {
    {"check_rectangles", lua_collision_check_rectangles},
    {"check_circles", lua_collision_check_circles},
    {"check_circle_rectangle", lua_collision_check_circle_rectangle},
    {"check_point_rectangle", lua_collision_check_point_rectangle},
    {"check_point_circle", lua_collision_check_point_circle},
    {"check_lines", lua_collision_check_lines},
    {"get_manifold_rectangles", lua_collision_get_manifold_rectangles},
    {"raycast_rectangle", lua_collision_raycast_rectangle},
    {"raycast_box", lua_collision_raycast_box},
    {"check_boxes", lua_collision_check_boxes},
    {"check_point_triangle", lua_collision_check_point_triangle},
    {"check_point_polygon", lua_collision_check_point_polygon},
    {"get_overlap_rectangle", lua_collision_get_overlap_rectangle},
    {"resolve_rectangles", lua_collision_resolve_rectangles},
    {"raycast_circle", lua_collision_raycast_circle},
    {"raycast_line_segment", lua_collision_raycast_line_segment},
    {"check_spheres", lua_collision_check_spheres},
    {"check_box_sphere", lua_collision_check_box_sphere},
    {"get_world_bounding_box", lua_collision_get_world_bounding_box},
    {"is_in_draw_distance", lua_collision_is_in_draw_distance},
    {"raycast_sphere", lua_collision_raycast_sphere},
    {"raycast_triangle", lua_collision_raycast_triangle},
}

@(private = "file")
module_collision := Lua_Module{"slate.collision", MODULE_COLLISION_FUNCTIONS[:]}

@(private)
script_register_module_collision :: proc() {
    script_register_module(&module_collision)
}
