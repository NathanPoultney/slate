package slate

import "core:math"
import "core:mem"

// =============================================================================
// Types
// =============================================================================

@(private = "file")
Cell_Coordinate :: [2]i32

Hash_Grid_Entry :: struct($T: typeid) {
    identifier:       u32,
    generation:       u32,
    occupied:         bool,
    value:            T,
    bounds:           Rectangle,
    last_query_token: u32,
}

Hash_Grid :: struct($T: typeid) {
    cell_size:         f32,
    inverse_cell_size: f32,
    cells:             map[Cell_Coordinate][dynamic]u32,
    free_cell_lists:   [dynamic][dynamic]u32,
    entries:           [dynamic]Hash_Grid_Entry(T),
    free_indices:      [dynamic]u32,
    query_token:       u32,
    allocator:         mem.Allocator,
}

// =============================================================================
// Lifecycle
// =============================================================================

hash_grid_init :: proc(grid: ^Hash_Grid($T), cell_size: f32 = 64.0, allocator := context.allocator) {
    actual_cell_size := max(1.0, cell_size)

    grid.cell_size = actual_cell_size
    grid.inverse_cell_size = 1.0 / actual_cell_size
    grid.cells = make(map[Cell_Coordinate][dynamic]u32, 64, allocator)
    grid.free_cell_lists = make([dynamic][dynamic]u32, allocator)
    grid.entries = make([dynamic]Hash_Grid_Entry(T), allocator)
    grid.free_indices = make([dynamic]u32, allocator)
    grid.query_token = 1
    grid.allocator = allocator
}

hash_grid_destroy :: proc(grid: ^Hash_Grid($T)) {
    if grid == nil {
        return
    }

    for _, &cell_entry_list in grid.cells {
        delete(cell_entry_list)
    }

    for &pooled_list in grid.free_cell_lists {
        delete(pooled_list)
    }

    delete(grid.cells)
    delete(grid.free_cell_lists)
    delete(grid.entries)
    delete(grid.free_indices)

    grid.cells = nil
    grid.free_cell_lists = nil
    grid.entries = nil
    grid.free_indices = nil
}

hash_grid_clear :: proc(grid: ^Hash_Grid($T)) {
    if grid == nil {
        return
    }

    for _, &cell_entry_list in grid.cells {
        clear(&cell_entry_list)
        append(&grid.free_cell_lists, cell_entry_list)
    }
    clear(&grid.cells)

    clear(&grid.free_indices)

    for &entry, index in grid.entries {
        if entry.occupied {
            entry.occupied = false
            bump_entry_generation(&entry)
        }

        append(&grid.free_indices, u32(index))
    }
}

// =============================================================================
// Mutation & Management
// =============================================================================

hash_grid_insert :: proc(grid: ^Hash_Grid($T), bounds: Rectangle, value: T) -> Handle(Hash_Grid_Entry(T)) {
    entry_index: u32
    generation: u32 = 1

    if len(grid.free_indices) > 0 {
        entry_index = pop(&grid.free_indices)
        slot := &grid.entries[entry_index]
        generation = slot.generation

        slot.occupied = true
        slot.value = value
        slot.bounds = bounds
        slot.last_query_token = 0
    } else {
        entry_index = u32(len(grid.entries))
        append(&grid.entries, Hash_Grid_Entry(T){identifier = entry_index, generation = 1, occupied = true, value = value, bounds = bounds, last_query_token = 0})
    }

    hash_grid_link_cells(grid, entry_index, bounds)

    return Handle(Hash_Grid_Entry(T)){index = entry_index, generation = generation}
}

hash_grid_remove :: proc(grid: ^Hash_Grid($T), handle: Handle(Hash_Grid_Entry(T))) -> bool {
    entry, valid := hash_grid_get_entry(grid, handle)
    if !valid {
        return false
    }

    hash_grid_unlink_cells(grid, handle.index, entry.bounds)

    entry.occupied = false
    bump_entry_generation(entry)

    append(&grid.free_indices, handle.index)

    return true
}

hash_grid_update :: proc(grid: ^Hash_Grid($T), handle: Handle(Hash_Grid_Entry(T)), new_bounds: Rectangle) -> bool {
    entry, valid := hash_grid_get_entry(grid, handle)
    if !valid {
        return false
    }

    old_start_column, old_start_row, old_end_column, old_end_row := hash_grid_get_cell_range(grid, entry.bounds)
    new_start_column, new_start_row, new_end_column, new_end_row := hash_grid_get_cell_range(grid, new_bounds)

    // Skip rehashing if the bounding box has not crossed cell lines
    if old_start_column == new_start_column && old_start_row == new_start_row && old_end_column == new_end_column && old_end_row == new_end_row {
        entry.bounds = new_bounds
        return true
    }

    hash_grid_unlink_cells(grid, handle.index, entry.bounds)
    entry.bounds = new_bounds
    hash_grid_link_cells(grid, handle.index, new_bounds)

    return true
}

hash_grid_get :: proc(grid: ^Hash_Grid($T), handle: Handle(Hash_Grid_Entry(T))) -> (^T, bool) {
    if entry, valid := hash_grid_get_entry(grid, handle); valid {
        return &entry.value, true
    }

    return nil, false
}

hash_grid_get_bounds :: proc(grid: ^Hash_Grid($T), handle: Handle(Hash_Grid_Entry(T))) -> (bounds: Rectangle, exists: bool) {
    if entry, valid := hash_grid_get_entry(grid, handle); valid {
        return entry.bounds, true
    }

    return {}, false
}

// =============================================================================
// Query Operations (Zero-Allocation Buffer Variants & Slice Variants)
// =============================================================================

hash_grid_query_rectangle_into :: proc(grid: ^Hash_Grid($T), query_rectangle: Rectangle, results: ^[dynamic]T) {
    if results == nil {
        return
    }

    clear(results)

    if grid == nil || query_rectangle.width <= 0.0 || query_rectangle.height <= 0.0 {
        return
    }

    query_token := next_query_token(grid)
    start_column, start_row, end_column, end_row := hash_grid_get_cell_range(grid, query_rectangle)

    for row in start_row ..= end_row {
        for column in start_column ..= end_column {
            coordinate := Cell_Coordinate{i32(column), i32(row)}
            cell_entry_list, exists := grid.cells[coordinate]
            if !exists {
                continue
            }

            for entry_index in cell_entry_list {
                entry := &grid.entries[entry_index]
                if !entry.occupied || entry.last_query_token == query_token {
                    continue
                }

                entry.last_query_token = query_token

                if check_collision_rectangles(query_rectangle, entry.bounds) {
                    append(results, entry.value)
                }
            }
        }
    }
}

hash_grid_query_rectangle :: proc(grid: ^Hash_Grid($T), query_rectangle: Rectangle, allocator := context.temp_allocator) -> []T {
    if grid == nil || query_rectangle.width <= 0.0 || query_rectangle.height <= 0.0 {
        return nil
    }

    results := make([dynamic]T, allocator)
    hash_grid_query_rectangle_into(grid, query_rectangle, &results)

    return results[:]
}

hash_grid_query_circle_into :: proc(grid: ^Hash_Grid($T), centre: Vector2, radius: f32, results: ^[dynamic]T) {
    if results == nil {
        return
    }

    clear(results)

    if grid == nil || radius <= 0.0 {
        return
    }

    query_token := next_query_token(grid)
    bounding_box := Rectangle {
        x      = centre.x - radius,
        y      = centre.y - radius,
        width  = radius * 2.0,
        height = radius * 2.0,
    }

    start_column, start_row, end_column, end_row := hash_grid_get_cell_range(grid, bounding_box)
    radius_squared := radius * radius
    cell_size := grid.cell_size

    for row in start_row ..= end_row {
        cell_y := f32(row) * cell_size
        closest_y := clamp(centre.y, cell_y, cell_y + cell_size)
        delta_y := centre.y - closest_y
        delta_y_squared := delta_y * delta_y

        if delta_y_squared > radius_squared {
            continue
        }

        for column in start_column ..= end_column {
            cell_x := f32(column) * cell_size
            closest_x := clamp(centre.x, cell_x, cell_x + cell_size)
            delta_x := centre.x - closest_x

            if (delta_x * delta_x + delta_y_squared) > radius_squared {
                continue
            }

            coordinate := Cell_Coordinate{i32(column), i32(row)}
            cell_entry_list, exists := grid.cells[coordinate]
            if !exists {
                continue
            }

            for entry_index in cell_entry_list {
                entry := &grid.entries[entry_index]
                if !entry.occupied || entry.last_query_token == query_token {
                    continue
                }

                entry.last_query_token = query_token

                if check_collision_circle_rectangle(centre, radius, entry.bounds) {
                    append(results, entry.value)
                }
            }
        }
    }
}

hash_grid_query_circle :: proc(grid: ^Hash_Grid($T), centre: Vector2, radius: f32, allocator := context.temp_allocator) -> []T {
    if grid == nil || radius <= 0.0 {
        return nil
    }

    results := make([dynamic]T, allocator)
    hash_grid_query_circle_into(grid, centre, radius, &results)

    return results[:]
}

hash_grid_query_point_into :: proc(grid: ^Hash_Grid($T), point: Vector2, results: ^[dynamic]T) {
    if results == nil {
        return
    }

    clear(results)

    if grid == nil {
        return
    }

    column := i32(math.floor(point.x * grid.inverse_cell_size))
    row := i32(math.floor(point.y * grid.inverse_cell_size))
    coordinate := Cell_Coordinate{column, row}

    cell_entry_list, exists := grid.cells[coordinate]
    if !exists || len(cell_entry_list) == 0 {
        return
    }

    for entry_index in cell_entry_list {
        entry := &grid.entries[entry_index]
        if !entry.occupied {
            continue
        }

        if check_point_in_rectangle(point, entry.bounds) {
            append(results, entry.value)
        }
    }
}

hash_grid_query_point :: proc(grid: ^Hash_Grid($T), point: Vector2, allocator := context.temp_allocator) -> []T {
    if grid == nil {
        return nil
    }

    column := i32(math.floor(point.x * grid.inverse_cell_size))
    row := i32(math.floor(point.y * grid.inverse_cell_size))
    coordinate := Cell_Coordinate{column, row}

    cell_entry_list, exists := grid.cells[coordinate]
    if !exists || len(cell_entry_list) == 0 {
        return nil
    }

    results := make([dynamic]T, allocator)
    hash_grid_query_point_into(grid, point, &results)

    return results[:]
}

// =============================================================================
// Private Helpers
// =============================================================================

@(private = "file")
hash_grid_cell_overlaps_circle :: #force_inline proc(cell_size: f32, column, row: int, centre: Vector2, radius_squared: f32) -> bool {
    cell_x := f32(column) * cell_size
    cell_y := f32(row) * cell_size

    closest_x := clamp(centre.x, cell_x, cell_x + cell_size)
    closest_y := clamp(centre.y, cell_y, cell_y + cell_size)

    delta_x := centre.x - closest_x
    delta_y := centre.y - closest_y

    return (delta_x * delta_x + delta_y * delta_y) <= radius_squared
}

@(private = "file")
hash_grid_get_entry :: #force_inline proc(grid: ^Hash_Grid($T), handle: Handle(Hash_Grid_Entry(T))) -> (^Hash_Grid_Entry(T), bool) {
    if grid == nil || !handle_is_valid(handle) || int(handle.index) >= len(grid.entries) {
        return nil, false
    }

    entry := &grid.entries[handle.index]
    if !entry.occupied || entry.generation != handle.generation {
        return nil, false
    }

    return entry, true
}

@(private = "file")
bump_entry_generation :: #force_inline proc(entry: ^Hash_Grid_Entry($T)) {
    entry.generation += 1
    if entry.generation == 0 {
        entry.generation = 1
    }
}

@(private = "file")
next_query_token :: #force_inline proc(grid: ^Hash_Grid($T)) -> u32 {
    grid.query_token += 1
    if grid.query_token == 0 {
        grid.query_token = 1
    }

    return grid.query_token
}

@(private = "file")
hash_grid_get_cell_range :: #force_inline proc(grid: ^Hash_Grid($T), bounds: Rectangle) -> (start_column, start_row, end_column, end_row: int) {
    start_column = int(math.floor(bounds.x * grid.inverse_cell_size))
    start_row = int(math.floor(bounds.y * grid.inverse_cell_size))
    end_column = int(math.floor((bounds.x + bounds.width) * grid.inverse_cell_size))
    end_row = int(math.floor((bounds.y + bounds.height) * grid.inverse_cell_size))

    return start_column, start_row, end_column, end_row
}

@(private = "file")
hash_grid_link_cells :: proc(grid: ^Hash_Grid($T), entry_index: u32, bounds: Rectangle) {
    start_column, start_row, end_column, end_row := hash_grid_get_cell_range(grid, bounds)

    for row in start_row ..= end_row {
        for column in start_column ..= end_column {
            coordinate := Cell_Coordinate{i32(column), i32(row)}

            if coordinate not_in grid.cells {
                if len(grid.free_cell_lists) > 0 {
                    grid.cells[coordinate] = pop(&grid.free_cell_lists)
                } else {
                    grid.cells[coordinate] = make([dynamic]u32, grid.allocator)
                }
            }

            append(&grid.cells[coordinate], entry_index)
        }
    }
}

@(private = "file")
hash_grid_unlink_cells :: proc(grid: ^Hash_Grid($T), entry_index: u32, bounds: Rectangle) {
    start_column, start_row, end_column, end_row := hash_grid_get_cell_range(grid, bounds)

    for row in start_row ..= end_row {
        for column in start_column ..= end_column {
            coordinate := Cell_Coordinate{i32(column), i32(row)}

            cell_entry_list, exists := &grid.cells[coordinate]
            if !exists {
                continue
            }

            #reverse for stored_identifier, list_index in cell_entry_list^ {
                if stored_identifier == entry_index {
                    unordered_remove(cell_entry_list, list_index)
                    break
                }
            }

            if len(cell_entry_list^) == 0 {
                clear(cell_entry_list)
                append(&grid.free_cell_lists, cell_entry_list^)
                delete_key(&grid.cells, coordinate)
            }
        }
    }
}

// =============================================================================
// Debug Rendering
// =============================================================================

draw_hash_grid :: proc(
    grid: ^Hash_Grid($T),
    show_entry_bounds: bool = false,
    show_cell_counts: bool = true,
    grid_colour: Colour = Colour{255, 255, 255, 28},
    occupied_colour: Colour = Colour{100, 149, 237, 45},
    entry_bounds_colour: Colour = Colour{255, 203, 0, 140},
) {
    if grid == nil || grid.cell_size <= 0.0 {
        return
    }

    viewport := resolve_hash_grid_debug_viewport()
    if viewport.width <= 0.0 || viewport.height <= 0.0 {
        return
    }

    start_column, start_row, end_column, end_row := hash_grid_get_cell_range(grid, viewport)
    column_span := (end_column - start_column) + 1
    row_span := (end_row - start_row) + 1
    cell_size := grid.cell_size

    // 1. Highlight occupied cells visible inside the viewport
    if column_span > 0 && row_span > 0 && column_span * row_span <= len(grid.cells) && column_span * row_span <= 4096 {
        for row in start_row ..= end_row {
            for column in start_column ..= end_column {
                coordinate := Cell_Coordinate{i32(column), i32(row)}
                if cell_entry_list, exists := grid.cells[coordinate]; exists && len(cell_entry_list) > 0 {
                    cell_rectangle := Rectangle{f32(column) * cell_size, f32(row) * cell_size, cell_size, cell_size}
                    draw_rectangle(cell_rectangle, occupied_colour)
                }
            }
        }
    } else {
        for coordinate, cell_entry_list in grid.cells {
            if len(cell_entry_list) == 0 {
                continue
            }

            if int(coordinate.x) < start_column || int(coordinate.x) > end_column || int(coordinate.y) < start_row || int(coordinate.y) > end_row {
                continue
            }

            cell_rectangle := Rectangle{f32(coordinate.x) * cell_size, f32(coordinate.y) * cell_size, cell_size, cell_size}
            draw_rectangle(cell_rectangle, occupied_colour)
        }
    }

    // 2. Draw visible grid lines (capped to avoid excessive lines at extreme zoom-out)
    if column_span <= 256 && row_span <= 256 {
        grid_left := f32(start_column) * cell_size
        grid_right := f32(end_column + 1) * cell_size
        grid_top := f32(start_row) * cell_size
        grid_bottom := f32(end_row + 1) * cell_size

        for column in start_column ..= end_column + 1 {
            line_x := f32(column) * cell_size
            draw_line(Vector2{line_x, grid_top}, Vector2{line_x, grid_bottom}, 1.0, grid_colour)
        }

        for row in start_row ..= end_row + 1 {
            line_y := f32(row) * cell_size
            draw_line(Vector2{grid_left, line_y}, Vector2{grid_right, line_y}, 1.0, grid_colour)
        }
    }

    // 3. Optionally draw stored entry bounds inside visible cells
    if show_entry_bounds {
        query_token := next_query_token(grid)

        for row in start_row ..= end_row {
            for column in start_column ..= end_column {
                coordinate := Cell_Coordinate{i32(column), i32(row)}
                cell_entry_list, exists := grid.cells[coordinate]
                if !exists {
                    continue
                }

                for entry_index in cell_entry_list {
                    entry := &grid.entries[entry_index]
                    if !entry.occupied || entry.last_query_token == query_token {
                        continue
                    }

                    entry.last_query_token = query_token
                    draw_rectangle_outline(entry.bounds, 1.0, entry_bounds_colour)
                }
            }
        }
    }

    // 4. Optionally draw cell occupancy counts
    if show_cell_counts && column_span * row_span <= 4096 {
        default_font := get_default_font_handle()
        if font_is_valid(default_font) {
            count_buffer: [16]u8
            label_size := clamp(cell_size * 0.2, 10.0, 18.0)

            for coordinate, cell_entry_list in grid.cells {
                if len(cell_entry_list) == 0 {
                    continue
                }

                if int(coordinate.x) < start_column || int(coordinate.x) > end_column || int(coordinate.y) < start_row || int(coordinate.y) > end_row {
                    continue
                }

                count_text := buffer_format_string(&count_buffer, "%d", len(cell_entry_list))
                label_position := Vector2{f32(coordinate.x) * cell_size + 4.0, f32(coordinate.y) * cell_size + 4.0}
                draw_text(default_font, count_text, label_position, label_size, WHITE)
            }
        }
    }
}

draw_hash_grid_query_rectangle :: proc(grid: ^Hash_Grid($T), query_rectangle: Rectangle, checked_empty_colour: Colour = Colour{0, 255, 0, 35}, checked_occupied_colour: Colour = Colour{255, 161, 0, 90}, outline_colour: Colour = Colour{0, 255, 0, 220}) {
    if grid == nil || query_rectangle.width <= 0.0 || query_rectangle.height <= 0.0 {
        return
    }

    start_column, start_row, end_column, end_row := hash_grid_get_cell_range(grid, query_rectangle)
    draw_hash_grid_checked_cell_range(grid, start_column, start_row, end_column, end_row, checked_empty_colour, checked_occupied_colour, outline_colour)
    draw_rectangle_outline(query_rectangle, 1.5, outline_colour)
}

draw_hash_grid_query_circle :: proc(
    grid: ^Hash_Grid($T),
    centre: Vector2,
    radius: f32,
    checked_empty_colour: Colour = Colour{0, 255, 0, 35},
    checked_occupied_colour: Colour = Colour{255, 161, 0, 90},
    outline_colour: Colour = Colour{0, 255, 0, 220},
) {
    if grid == nil || radius <= 0.0 {
        return
    }

    bounding_box := Rectangle {
        x      = centre.x - radius,
        y      = centre.y - radius,
        width  = radius * 2.0,
        height = radius * 2.0,
    }

    start_column, start_row, end_column, end_row := hash_grid_get_cell_range(grid, bounding_box)
    radius_squared := radius * radius
    cell_size := grid.cell_size

    // Pass 1: Fill checked cells overlapping the circle
    for row in start_row ..= end_row {
        for column in start_column ..= end_column {
            if !hash_grid_cell_overlaps_circle(cell_size, column, row, centre, radius_squared) {
                continue
            }

            coordinate := Cell_Coordinate{i32(column), i32(row)}
            cell_entry_list, exists := grid.cells[coordinate]
            has_entries := exists && len(cell_entry_list) > 0

            cell_rectangle := Rectangle{f32(column) * cell_size, f32(row) * cell_size, cell_size, cell_size}
            draw_rectangle(cell_rectangle, has_entries ? checked_occupied_colour : checked_empty_colour)
        }
    }

    // Pass 2: Outline checked cells
    cell_outline_colour := fade(outline_colour, 0.75)
    for row in start_row ..= end_row {
        for column in start_column ..= end_column {
            if !hash_grid_cell_overlaps_circle(cell_size, column, row, centre, radius_squared) {
                continue
            }

            cell_rectangle := Rectangle{f32(column) * cell_size, f32(row) * cell_size, cell_size, cell_size}
            draw_rectangle_outline(cell_rectangle, 1.0, cell_outline_colour)
        }
    }

    draw_circle_outline(centre, radius, 1.5, outline_colour)
}

draw_hash_grid_query_point :: proc(grid: ^Hash_Grid($T), point: Vector2, checked_empty_colour: Colour = Colour{0, 255, 0, 35}, checked_occupied_colour: Colour = Colour{255, 161, 0, 90}, outline_colour: Colour = Colour{0, 255, 0, 220}) {
    if grid == nil {
        return
    }

    column := int(math.floor(point.x * grid.inverse_cell_size))
    row := int(math.floor(point.y * grid.inverse_cell_size))

    draw_hash_grid_checked_cell_range(grid, column, row, column, row, checked_empty_colour, checked_occupied_colour, outline_colour)
    draw_crosshair(point, 8.0, 1.5, outline_colour)
}

draw_hash_grid_query :: proc {
    draw_hash_grid_query_rectangle,
    draw_hash_grid_query_circle,
    draw_hash_grid_query_point,
}

@(private = "file")
draw_hash_grid_checked_cell_range :: proc(grid: ^Hash_Grid($T), start_column, start_row, end_column, end_row: int, checked_empty_colour: Colour, checked_occupied_colour: Colour, outline_colour: Colour) {
    cell_size := grid.cell_size

    // Pass 1: Fill checked cells (distinguishing occupied cells vs empty cells)
    for row in start_row ..= end_row {
        for column in start_column ..= end_column {
            coordinate := Cell_Coordinate{i32(column), i32(row)}
            cell_entry_list, exists := grid.cells[coordinate]
            has_entries := exists && len(cell_entry_list) > 0

            cell_rectangle := Rectangle{f32(column) * cell_size, f32(row) * cell_size, cell_size, cell_size}
            draw_rectangle(cell_rectangle, has_entries ? checked_occupied_colour : checked_empty_colour)
        }
    }

    // Pass 2: Outline checked cells
    cell_outline_colour := fade(outline_colour, 0.75)
    for row in start_row ..= end_row {
        for column in start_column ..= end_column {
            cell_rectangle := Rectangle{f32(column) * cell_size, f32(row) * cell_size, cell_size, cell_size}
            draw_rectangle_outline(cell_rectangle, 1.0, cell_outline_colour)
        }
    }
}

@(private = "file")
resolve_hash_grid_debug_viewport :: proc() -> Rectangle {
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
