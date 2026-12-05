package rect_pack

/*
    Port of stb_rect_pack (v1.02) to native Odin.
    Skyline 2D rectangle packing algorithm with Bottom-Left and Best-Fit heuristics.
*/

import "base:runtime"
import "core:slice"

// =============================================================================
// Constants
// =============================================================================

MAXIMUM_COORDINATE :: max(int)

// =============================================================================
// Types
// =============================================================================

Coordinate :: int

Rectangle :: struct {
    identifier: int,
    width:      int,
    height:     int,
    x:          int,
    y:          int,
    was_packed: bool,
}

Heuristic :: enum {
    Skyline_Default     = 0,
    Skyline_Bottom_Left = Skyline_Default,
    Skyline_Best_Fit    = 1,
}

Node :: struct {
    x:    Coordinate,
    y:    Coordinate,
    next: ^Node,
}

Context :: struct {
    width:       int,
    height:      int,
    align:       int,
    heuristic:   Heuristic,
    node_count:  int,
    active_head: ^Node,
    free_head:   ^Node,
    extra:       [2]Node, // Sentinel boundary nodes
}

@(private = "file")
Find_Result :: struct {
    x:             int,
    y:             int,
    previous_link: ^^Node,
}

// =============================================================================
// Lifecycle & Configuration
// =============================================================================

init_target :: proc(packer_context: ^Context, width, height: int, nodes: []Node) {
    assert(packer_context != nil, "Context pointer must not be nil")
    assert(width > 0 && height > 0, "Dimensions must be positive")

    node_count := len(nodes)
    if node_count > 1 {
        for index in 0 ..< node_count - 1 {
            nodes[index].next = &nodes[index + 1]
        }
        nodes[node_count - 1].next = nil
        packer_context.free_head = &nodes[0]
    } else if node_count == 1 {
        nodes[0].next = nil
        packer_context.free_head = &nodes[0]
    } else {
        packer_context.free_head = nil
    }

    packer_context.width = width
    packer_context.height = height
    packer_context.node_count = node_count
    packer_context.heuristic = .Skyline_Default

    // By default, quantise widths if nodes are fewer than width to prevent memory exhaustion
    setup_allow_out_of_memory(packer_context, false)

    // Sentinel boundary nodes:
    // Node 0 covers the initial base from x = 0 with height = 0.
    // Node 1 is the right-hand boundary sentinel at x = width with effectively infinite height.
    packer_context.extra[0].x = 0
    packer_context.extra[0].y = 0
    packer_context.extra[0].next = &packer_context.extra[1]

    packer_context.extra[1].x = width
    packer_context.extra[1].y = (1 << 30)
    packer_context.extra[1].next = nil

    packer_context.active_head = &packer_context.extra[0]
}

init_target_allocated :: proc(packer_context: ^Context, width, height: int, node_count: int, allocator := context.allocator) -> (nodes: []Node, error: runtime.Allocator_Error) {
    nodes = make([]Node, node_count, allocator) or_return
    init_target(packer_context, width, height, nodes)

    return nodes, .None
}

init :: proc {
    init_target,
    init_target_allocated,
}

setup_allow_out_of_memory :: proc(packer_context: ^Context, allow_out_of_memory: bool) {
    if allow_out_of_memory || packer_context.node_count <= 0 {
        packer_context.align = 1
    } else {
        // Quantise widths to multiples of ceil(width / node_count) so node storage is guaranteed to suffice
        packer_context.align = (packer_context.width + packer_context.node_count - 1) / packer_context.node_count
    }
}

setup_heuristic :: proc(packer_context: ^Context, heuristic: Heuristic) {
    packer_context.heuristic = heuristic
}

// =============================================================================
// Packing
// =============================================================================

pack_rectangles :: proc(packer_context: ^Context, rectangles: []Rectangle, temporary_allocator := context.temp_allocator) -> (all_packed: bool) {
    if len(rectangles) == 0 {
        return true
    }

    Rectangle_Order :: struct {
        index:  int,
        width:  int,
        height: int,
    }

    // Create temporary sort indices so the caller's slice order remains unaltered
    order, allocation_error := make([]Rectangle_Order, len(rectangles), temporary_allocator)
    if allocation_error != .None {
        return false
    }

    for rectangle, index in rectangles {
        order[index] = {
            index  = index,
            width  = rectangle.width,
            height = rectangle.height,
        }
    }

    // Sort descending by height, then width, preserving stability via original index
    slice.sort_by(order, proc(first, second: Rectangle_Order) -> bool {
        if first.height != second.height {
            return first.height > second.height
        }

        if first.width != second.width {
            return first.width > second.width
        }

        return first.index < second.index
    })

    all_packed = true

    for &entry in order {
        rectangle := &rectangles[entry.index]
        if rectangle.width <= 0 || rectangle.height <= 0 {
            rectangle.x = 0
            rectangle.y = 0
            rectangle.was_packed = true
            continue
        }

        result := skyline_pack_rectangle(packer_context, rectangle.width, rectangle.height)
        if result.previous_link != nil {
            rectangle.x = result.x
            rectangle.y = result.y
            rectangle.was_packed = true
        } else {
            rectangle.x = MAXIMUM_COORDINATE
            rectangle.y = MAXIMUM_COORDINATE
            rectangle.was_packed = false
            all_packed = false
        }
    }

    return all_packed
}

// =============================================================================
// Private Implementation Helpers
// =============================================================================

@(private = "file")
skyline_find_minimum_y :: proc(packer_context: ^Context, first: ^Node, x_start, width: int) -> (minimum_y: int, waste_area: int) {
    node := first
    x_end := x_start + width
    visited_width := 0
    minimum_y = 0
    waste_area = 0

    for node != nil && node.x < x_end {
        if node.y > minimum_y {
            // Raise minimum_y and account for additional waste over previously visited segments
            waste_area += visited_width * (node.y - minimum_y)
            minimum_y = node.y

            if node.x < x_start {
                visited_width += node.next.x - x_start
            } else {
                visited_width += node.next.x - node.x
            }
        } else {
            // Accumulate waste area under current segment
            under_width := node.next.x - node.x
            if under_width + visited_width > width {
                under_width = width - visited_width
            }

            waste_area += under_width * (minimum_y - node.y)
            visited_width += under_width
        }

        node = node.next
    }

    return minimum_y, waste_area
}

@(private = "file")
skyline_find_best_position :: proc(packer_context: ^Context, width, height: int) -> Find_Result {
    aligned_width := width

    if packer_context.align > 1 {
        aligned_width = width + packer_context.align - 1
        aligned_width -= aligned_width % packer_context.align
    }

    find_result: Find_Result
    if aligned_width > packer_context.width || height > packer_context.height {
        find_result.previous_link = nil
        find_result.x = 0
        find_result.y = 0

        return find_result
    }

    best_waste := (1 << 30)
    best_y := (1 << 30)
    best_x := 0
    best_link: ^^Node = nil

    // Left-aligned evaluation across all candidate skyline nodes
    node := packer_context.active_head
    previous_link := &packer_context.active_head

    for node != nil && (node.x + aligned_width) <= packer_context.width {
        candidate_y, waste := skyline_find_minimum_y(packer_context, node, node.x, aligned_width)

        if packer_context.heuristic == .Skyline_Bottom_Left {
            if candidate_y < best_y {
                best_y = candidate_y
                best_link = previous_link
            }
        } else {
            if candidate_y + height <= packer_context.height {
                if candidate_y < best_y || (candidate_y == best_y && waste < best_waste) {
                    best_y = candidate_y
                    best_waste = waste
                    best_link = previous_link
                }
            }
        }

        previous_link = &node.next
        node = node.next
    }

    best_x = (best_link == nil) ? 0 : best_link^.x

    // For Best-Fit, additionally test right-aligned positions against all skyline edges
    if packer_context.heuristic == .Skyline_Best_Fit {
        tail := packer_context.active_head
        node = packer_context.active_head
        previous_link = &packer_context.active_head

        for tail != nil && tail.x < aligned_width {
            tail = tail.next
        }

        for tail != nil {
            x_position := tail.x - aligned_width
            for node.next != nil && node.next.x <= x_position {
                previous_link = &node.next
                node = node.next
            }

            candidate_y, waste := skyline_find_minimum_y(packer_context, node, x_position, aligned_width)
            if candidate_y + height <= packer_context.height {
                if candidate_y <= best_y {
                    if candidate_y < best_y || waste < best_waste || (waste == best_waste && x_position < best_x) {
                        best_x = x_position
                        best_y = candidate_y
                        best_waste = waste
                        best_link = previous_link
                    }
                }
            }

            tail = tail.next
        }
    }

    find_result.previous_link = best_link
    find_result.x = best_x
    find_result.y = best_y

    return find_result
}

@(private = "file")
skyline_pack_rectangle :: proc(packer_context: ^Context, width, height: int) -> Find_Result {
    result := skyline_find_best_position(packer_context, width, height)

    if result.previous_link == nil || (result.y + height) > packer_context.height || packer_context.free_head == nil {
        result.previous_link = nil
        return result
    }

    // Allocate a new node from the free list
    node := packer_context.free_head
    node.x = result.x
    node.y = result.y + height
    packer_context.free_head = node.next

    // Splice the new node into the skyline
    current := result.previous_link^
    if current.x < result.x {
        next_node := current.next
        current.next = node
        current = next_node
    } else {
        result.previous_link^ = node
    }

    // Traverse subsumed nodes and recycle them back to the free list
    for current.next != nil && current.next.x <= (result.x + width) {
        next_node := current.next
        current.next = packer_context.free_head
        packer_context.free_head = current
        current = next_node
    }

    node.next = current
    if current.x < (result.x + width) {
        current.x = result.x + width
    }

    return result
}
