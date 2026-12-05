package slate

import "core:mem"

// =============================================================================
// Constants
// =============================================================================

DEFAULT_QUADTREE_MAX_ELEMENTS :: 8
DEFAULT_QUADTREE_MAX_DEPTH :: 6

// =============================================================================
// Types
// =============================================================================

Quadtree_Element :: struct($T: typeid) {
    value:  T,
    bounds: Rectangle,
}

Quadtree_Node :: struct($T: typeid) {
    bounds:         Rectangle,
    depth:          int,
    elements:       [dynamic]Quadtree_Element(T),
    children_index: i32, // -1 indicates leaf; >= 0 indicates contiguous child node block
}

Quadtree :: struct($T: typeid) {
    boundary:                  Rectangle,
    maximum_elements_per_node: int,
    maximum_depth:             int,
    nodes:                     [dynamic]Quadtree_Node(T),
    allocator:                 mem.Allocator,
}

// =============================================================================
// Lifecycle
// =============================================================================

quadtree_init :: proc(tree: ^Quadtree($T), boundary: Rectangle, maximum_elements_per_node: int = DEFAULT_QUADTREE_MAX_ELEMENTS, maximum_depth: int = DEFAULT_QUADTREE_MAX_DEPTH, allocator := context.allocator) {
    tree.boundary = boundary
    tree.maximum_elements_per_node = max(1, maximum_elements_per_node)
    tree.maximum_depth = max(1, maximum_depth)
    tree.allocator = allocator
    tree.nodes = make([dynamic]Quadtree_Node(T), allocator)

    // Root node always occupies index 0
    append_root_node(tree)
}

quadtree_destroy :: proc(tree: ^Quadtree($T)) {
    if tree == nil {
        return
    }

    for &node in tree.nodes {
        delete(node.elements)
    }

    delete(tree.nodes)
    tree.nodes = nil
}

quadtree_clear :: proc(tree: ^Quadtree($T)) {
    if tree == nil || len(tree.nodes) == 0 {
        return
    }

    for &node in tree.nodes {
        delete(node.elements)
    }

    clear(&tree.nodes)
    append_root_node(tree)
}

// =============================================================================
// Insertion
// =============================================================================

quadtree_insert :: proc(tree: ^Quadtree($T), bounds: Rectangle, value: T) -> bool {
    if tree == nil || len(tree.nodes) == 0 {
        return false
    }

    if !check_collision_rectangles(tree.boundary, bounds) {
        return false
    }

    element := Quadtree_Element(T) {
        value  = value,
        bounds = bounds,
    }

    current_node_index := 0

    for {
        children_index := tree.nodes[current_node_index].children_index

        if children_index != -1 {
            quadrant := quadtree_find_child_quadrant(tree.nodes[current_node_index].bounds, element.bounds)

            if quadrant != -1 {
                current_node_index = int(children_index) + quadrant
                continue
            }

            // Element straddles the centre lines; store in parent node
            append(&tree.nodes[current_node_index].elements, element)
            return true
        }

        // Current node is a leaf
        append(&tree.nodes[current_node_index].elements, element)

        if len(tree.nodes[current_node_index].elements) > tree.maximum_elements_per_node && tree.nodes[current_node_index].depth < tree.maximum_depth {
            quadtree_subdivide(tree, current_node_index)
        }

        return true
    }
}

// =============================================================================
// Query Operations
// =============================================================================

quadtree_query_rectangle :: proc(tree: ^Quadtree($T), query_rectangle: Rectangle, allocator := context.temp_allocator) -> []T {
    if tree == nil || len(tree.nodes) == 0 || query_rectangle.width <= 0.0 || query_rectangle.height <= 0.0 {
        return nil
    }

    results := make([dynamic]T, allocator)
    quadtree_query_rectangle_recursive(tree, 0, query_rectangle, &results)

    return results[:]
}

quadtree_query_circle :: proc(tree: ^Quadtree($T), centre: Vector2, radius: f32, allocator := context.temp_allocator) -> []T {
    if tree == nil || len(tree.nodes) == 0 || radius <= 0.0 {
        return nil
    }

    results := make([dynamic]T, allocator)
    quadtree_query_circle_recursive(tree, 0, centre, radius, &results)

    return results[:]
}

quadtree_query_point :: proc(tree: ^Quadtree($T), point: Vector2, allocator := context.temp_allocator) -> []T {
    if tree == nil || len(tree.nodes) == 0 {
        return nil
    }

    results := make([dynamic]T, allocator)
    quadtree_query_point_recursive(tree, 0, point, &results)

    return results[:]
}

// =============================================================================
// Private Internal Logic
// =============================================================================

@(private = "file")
append_root_node :: #force_inline proc(tree: ^Quadtree($T)) {
    append(&tree.nodes, Quadtree_Node(T){bounds = tree.boundary, depth = 0, elements = make([dynamic]Quadtree_Element(T), tree.allocator), children_index = -1})
}

@(private = "file")
quadtree_find_child_quadrant :: #force_inline proc(node_bounds: Rectangle, element_bounds: Rectangle) -> int {
    half_width := node_bounds.width * 0.5
    half_height := node_bounds.height * 0.5
    centre_x := node_bounds.x + half_width
    centre_y := node_bounds.y + half_height

    fits_top := element_bounds.y + element_bounds.height <= centre_y
    fits_bottom := element_bounds.y >= centre_y
    fits_left := element_bounds.x + element_bounds.width <= centre_x
    fits_right := element_bounds.x >= centre_x

    if fits_left {
        if fits_top {
            return 0 // North_West (Top-Left)
        } else if fits_bottom {
            return 2 // South_West (Bottom-Left)
        }
    } else if fits_right {
        if fits_top {
            return 1 // North_East (Top-Right)
        } else if fits_bottom {
            return 3 // South_East (Bottom-Right)
        }
    }

    return -1 // Straddles quadrant axes
}

@(private = "file")
quadtree_subdivide :: proc(tree: ^Quadtree($T), node_index: int) {
    node_bounds := tree.nodes[node_index].bounds
    child_depth := tree.nodes[node_index].depth + 1

    half_width := node_bounds.width * 0.5
    half_height := node_bounds.height * 0.5

    child_bounds := [4]Rectangle {
        {node_bounds.x, node_bounds.y, half_width, half_height},
        {node_bounds.x + half_width, node_bounds.y, half_width, half_height},
        {node_bounds.x, node_bounds.y + half_height, half_width, half_height},
        {node_bounds.x + half_width, node_bounds.y + half_height, half_width, half_height},
    }

    children_index := i32(len(tree.nodes))
    for bounds in child_bounds {
        append(&tree.nodes, Quadtree_Node(T){bounds = bounds, depth = child_depth, elements = make([dynamic]Quadtree_Element(T), tree.allocator), children_index = -1})
    }
    tree.nodes[node_index].children_index = children_index

    // Redistribute existing elements that fit into children
    remaining_elements := make([dynamic]Quadtree_Element(T), tree.allocator)

    for element in tree.nodes[node_index].elements {
        quadrant := quadtree_find_child_quadrant(node_bounds, element.bounds)
        if quadrant != -1 {
            target_child_index := int(children_index) + quadrant
            append(&tree.nodes[target_child_index].elements, element)
        } else {
            append(&remaining_elements, element)
        }
    }

    delete(tree.nodes[node_index].elements)
    tree.nodes[node_index].elements = remaining_elements
}

@(private = "file")
quadtree_query_rectangle_recursive :: proc(tree: ^Quadtree($T), node_index: int, query_rectangle: Rectangle, results: ^[dynamic]T) {
    node := &tree.nodes[node_index]

    if !check_collision_rectangles(query_rectangle, node.bounds) {
        return
    }

    for element in node.elements {
        if check_collision_rectangles(query_rectangle, element.bounds) {
            append(results, element.value)
        }
    }

    if node.children_index != -1 {
        for quadrant in 0 ..< 4 {
            quadtree_query_rectangle_recursive(tree, int(node.children_index) + quadrant, query_rectangle, results)
        }
    }
}

@(private = "file")
quadtree_query_circle_recursive :: proc(tree: ^Quadtree($T), node_index: int, centre: Vector2, radius: f32, results: ^[dynamic]T) {
    node := &tree.nodes[node_index]

    if !check_collision_circle_rectangle(centre, radius, node.bounds) {
        return
    }

    for element in node.elements {
        if check_collision_circle_rectangle(centre, radius, element.bounds) {
            append(results, element.value)
        }
    }

    if node.children_index != -1 {
        for quadrant in 0 ..< 4 {
            quadtree_query_circle_recursive(tree, int(node.children_index) + quadrant, centre, radius, results)
        }
    }
}

@(private = "file")
quadtree_query_point_recursive :: proc(tree: ^Quadtree($T), node_index: int, point: Vector2, results: ^[dynamic]T) {
    node := &tree.nodes[node_index]

    if !check_point_in_rectangle(point, node.bounds) {
        return
    }

    for element in node.elements {
        if check_point_in_rectangle(point, element.bounds) {
            append(results, element.value)
        }
    }

    if node.children_index != -1 {
        for quadrant in 0 ..< 4 {
            quadtree_query_point_recursive(tree, int(node.children_index) + quadrant, point, results)
        }
    }
}

// =============================================================================
// Debug Rendering
// =============================================================================

draw_quadtree :: proc(
    tree: ^Quadtree($T),
    show_element_bounds: bool = false,
    show_element_counts: bool = true,
    node_outline_colour: Colour = Colour{255, 255, 255, 55},
    occupied_node_colour: Colour = Colour{100, 149, 237, 45},
    element_bounds_colour: Colour = Colour{255, 203, 0, 140},
) {
    if tree == nil || len(tree.nodes) == 0 {
        return
    }

    viewport := resolve_quadtree_debug_viewport()
    if viewport.width <= 0.0 || viewport.height <= 0.0 {
        return
    }

    // Pass 1: Fill visible occupied leaf nodes
    draw_quadtree_fill_recursive(tree, 0, viewport, occupied_node_colour)

    // Pass 2: Outline visible leaf quadrants (avoids double-drawn parent borders)
    draw_quadtree_outline_recursive(tree, 0, viewport, node_outline_colour)

    // Pass 3: Optionally draw visible element bounding boxes
    if show_element_bounds {
        draw_quadtree_elements_recursive(tree, 0, viewport, element_bounds_colour)
    }

    // Pass 4: Optionally draw element counts inside visible nodes
    if show_element_counts {
        default_font := get_default_font_handle()
        if font_is_valid(default_font) {
            draw_quadtree_counts_recursive(tree, 0, viewport, default_font)
        }
    }
}

draw_quadtree_query_rectangle :: proc(tree: ^Quadtree($T), query_rectangle: Rectangle, checked_empty_colour: Colour = Colour{0, 255, 0, 35}, checked_occupied_colour: Colour = Colour{255, 161, 0, 90}, outline_colour: Colour = Colour{0, 255, 0, 220}) {
    if tree == nil || len(tree.nodes) == 0 || query_rectangle.width <= 0.0 || query_rectangle.height <= 0.0 {
        return
    }

    query := Quadtree_Debug_Query(query_rectangle)
    draw_quadtree_query_fill_recursive(tree, 0, query, checked_empty_colour, checked_occupied_colour)
    draw_quadtree_query_outline_recursive(tree, 0, query, fade(outline_colour, 0.75), outline_colour)
    draw_rectangle_outline(query_rectangle, 1.5, outline_colour)
}

draw_quadtree_query_circle :: proc(tree: ^Quadtree($T), centre: Vector2, radius: f32, checked_empty_colour: Colour = Colour{0, 255, 0, 35}, checked_occupied_colour: Colour = Colour{255, 161, 0, 90}, outline_colour: Colour = Colour{0, 255, 0, 220}) {
    if tree == nil || len(tree.nodes) == 0 || radius <= 0.0 {
        return
    }

    query := Quadtree_Debug_Query(Quadtree_Debug_Circle{centre = centre, radius = radius})
    draw_quadtree_query_fill_recursive(tree, 0, query, checked_empty_colour, checked_occupied_colour)
    draw_quadtree_query_outline_recursive(tree, 0, query, fade(outline_colour, 0.75), outline_colour)
    draw_circle_outline(centre, radius, 1.5, outline_colour)
}

draw_quadtree_query_point :: proc(tree: ^Quadtree($T), point: Vector2, checked_empty_colour: Colour = Colour{0, 255, 0, 35}, checked_occupied_colour: Colour = Colour{255, 161, 0, 90}, outline_colour: Colour = Colour{0, 255, 0, 220}) {
    if tree == nil || len(tree.nodes) == 0 {
        return
    }

    query := Quadtree_Debug_Query(point)
    draw_quadtree_query_fill_recursive(tree, 0, query, checked_empty_colour, checked_occupied_colour)
    draw_quadtree_query_outline_recursive(tree, 0, query, fade(outline_colour, 0.75), outline_colour)
    draw_crosshair(point, 8.0, 1.5, outline_colour)
}

draw_quadtree_query :: proc {
    draw_quadtree_query_rectangle,
    draw_quadtree_query_circle,
    draw_quadtree_query_point,
}

@(private = "file")
Quadtree_Debug_Circle :: struct {
    centre: Vector2,
    radius: f32,
}

@(private = "file")
Quadtree_Debug_Query :: union {
    Rectangle,
    Quadtree_Debug_Circle,
    Vector2,
}

@(private = "file")
bounds_match_quadtree_debug_query :: #force_inline proc(bounds: Rectangle, query: Quadtree_Debug_Query) -> bool {
    switch variant in query {
    case Rectangle:
        return check_collision_rectangles(variant, bounds)
    case Quadtree_Debug_Circle:
        return check_collision_circle_rectangle(variant.centre, variant.radius, bounds)
    case Vector2:
        return check_point_in_rectangle(variant, bounds)
    }

    return false
}

@(private = "file")
draw_quadtree_fill_recursive :: proc(tree: ^Quadtree($T), node_index: int, viewport: Rectangle, occupied_node_colour: Colour) {
    node := &tree.nodes[node_index]
    if !check_collision_rectangles(viewport, node.bounds) {
        return
    }

    if node.children_index == -1 {
        if len(node.elements) > 0 {
            draw_rectangle(node.bounds, occupied_node_colour)
        }
        return
    }

    for quadrant in 0 ..< 4 {
        draw_quadtree_fill_recursive(tree, int(node.children_index) + quadrant, viewport, occupied_node_colour)
    }
}

@(private = "file")
draw_quadtree_outline_recursive :: proc(tree: ^Quadtree($T), node_index: int, viewport: Rectangle, node_outline_colour: Colour) {
    node := &tree.nodes[node_index]
    if !check_collision_rectangles(viewport, node.bounds) {
        return
    }

    if node.children_index == -1 {
        draw_rectangle_outline(node.bounds, 1.0, node_outline_colour)
        return
    }

    for quadrant in 0 ..< 4 {
        draw_quadtree_outline_recursive(tree, int(node.children_index) + quadrant, viewport, node_outline_colour)
    }
}

@(private = "file")
draw_quadtree_elements_recursive :: proc(tree: ^Quadtree($T), node_index: int, viewport: Rectangle, element_bounds_colour: Colour) {
    node := &tree.nodes[node_index]
    if !check_collision_rectangles(viewport, node.bounds) {
        return
    }

    for element in node.elements {
        if check_collision_rectangles(viewport, element.bounds) {
            draw_rectangle_outline(element.bounds, 1.0, element_bounds_colour)
        }
    }

    if node.children_index != -1 {
        for quadrant in 0 ..< 4 {
            draw_quadtree_elements_recursive(tree, int(node.children_index) + quadrant, viewport, element_bounds_colour)
        }
    }
}

@(private = "file")
draw_quadtree_counts_recursive :: proc(tree: ^Quadtree($T), node_index: int, viewport: Rectangle, font: Font_Handle) {
    node := &tree.nodes[node_index]
    if !check_collision_rectangles(viewport, node.bounds) {
        return
    }

    if len(node.elements) > 0 && node.bounds.width >= 14.0 && node.bounds.height >= 14.0 {
        count_buffer: [16]u8
        label_size := clamp(min(node.bounds.width, node.bounds.height) * 0.2, 10.0, 18.0)

        if node.children_index == -1 {
            count_text := buffer_format_string(&count_buffer, "%d", len(node.elements))
            label_position := Vector2{node.bounds.x + 4.0, node.bounds.y + 4.0}
            draw_text(font, count_text, label_position, label_size, WHITE)
        } else {
            // Elements stored in a branch node straddle its centre split axes
            count_text := buffer_format_string(&count_buffer, "+%d", len(node.elements))
            label_position := Vector2{node.bounds.x + node.bounds.width * 0.5 + 4.0, node.bounds.y + node.bounds.height * 0.5 + 4.0}
            draw_text(font, count_text, label_position, label_size, GOLD)
        }
    }

    if node.children_index != -1 {
        for quadrant in 0 ..< 4 {
            draw_quadtree_counts_recursive(tree, int(node.children_index) + quadrant, viewport, font)
        }
    }
}

@(private = "file")
draw_quadtree_query_fill_recursive :: proc(tree: ^Quadtree($T), node_index: int, query: Quadtree_Debug_Query, checked_empty_colour: Colour, checked_occupied_colour: Colour) {
    node := &tree.nodes[node_index]
    if !bounds_match_quadtree_debug_query(node.bounds, query) {
        return
    }

    if node.children_index == -1 {
        draw_rectangle(node.bounds, len(node.elements) > 0 ? checked_occupied_colour : checked_empty_colour)
        return
    }

    for quadrant in 0 ..< 4 {
        draw_quadtree_query_fill_recursive(tree, int(node.children_index) + quadrant, query, checked_empty_colour, checked_occupied_colour)
    }
}

@(private = "file")
draw_quadtree_query_outline_recursive :: proc(tree: ^Quadtree($T), node_index: int, query: Quadtree_Debug_Query, node_outline_colour: Colour, hit_element_colour: Colour) {
    node := &tree.nodes[node_index]
    if !bounds_match_quadtree_debug_query(node.bounds, query) {
        return
    }

    for element in node.elements {
        if bounds_match_quadtree_debug_query(element.bounds, query) {
            draw_rectangle_outline(element.bounds, 1.5, hit_element_colour)
        }
    }

    if node.children_index == -1 {
        draw_rectangle_outline(node.bounds, 1.0, node_outline_colour)
        return
    }

    for quadrant in 0 ..< 4 {
        draw_quadtree_query_outline_recursive(tree, int(node.children_index) + quadrant, query, node_outline_colour, hit_element_colour)
    }
}

@(private = "file")
resolve_quadtree_debug_viewport :: proc() -> Rectangle {
    viewport: Rectangle
    if view_is_rendering() {
        viewport = view_get_viewport_bounds()
    }

    if viewport.width <= 0.0 || viewport.height <= 0.0 {
        if canvas_is_rendering() {
            virtual_width, virtual_height := canvas_get_dimensions()
            viewport = Rectangle{0.0, 0.0, f32(virtual_width), f32(virtual_height)}
        } else {
            window_width, window_height := get_window_size()
            viewport = Rectangle{0.0, 0.0, window_width, window_height}
        }
    }

    return viewport
}
