package slate

// =============================================================================
// Types
// =============================================================================

Grid :: struct($T: typeid) {
    width:  int,
    height: int,
    data:   []T,
}

// =============================================================================
// Lifecycle
// =============================================================================

grid_init :: proc(grid: ^Grid($T), width, height: int, allocator := context.allocator) {
    grid.width = width
    grid.height = height
    grid.data = make([]T, width * height, allocator)
}

grid_destroy :: proc(grid: ^Grid($T), allocator := context.allocator) {
    if grid == nil {
        return
    }

    delete(grid.data, allocator)
    grid.data = nil
    grid.width = 0
    grid.height = 0
}

// =============================================================================
// Accessors & Queries
// =============================================================================

grid_in_bounds :: #force_inline proc(grid: ^Grid($T), x, y: int) -> bool {
    return x >= 0 && x < grid.width && y >= 0 && y < grid.height
}

grid_get :: #force_inline proc(grid: ^Grid($T), x, y: int) -> (^T, bool) #optional_ok {
    if !grid_in_bounds(grid, x, y) {
        return nil, false
    }

    return &grid.data[y * grid.width + x], true
}

grid_set :: #force_inline proc(grid: ^Grid($T), x, y: int, value: T) -> bool {
    if !grid_in_bounds(grid, x, y) {
        return false
    }

    grid.data[y * grid.width + x] = value

    return true
}

grid_fill :: proc(grid: ^Grid($T), value: T) {
    for index in 0 ..< len(grid.data) {
        grid.data[index] = value
    }
}
