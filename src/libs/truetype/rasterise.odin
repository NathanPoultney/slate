package truetype

/*
    Native Odin port of stb_truetype (v1.28).
    Antialiased scanline software rasteriser with subpixel box filtering and bitmap rendering.
*/

import "core:math"
import "core:mem"

// =============================================================================
// Types
// =============================================================================

Active_Edge :: struct {
    fdx:       f32,
    fdy:       f32,
    fx:        f32,
    direction: f32,
    sy:        f32,
    ey:        f32,
    next:      ^Active_Edge,
}

Edge :: struct {
    x0:     f32,
    y0:     f32,
    x1:     f32,
    y1:     f32,
    invert: bool,
}

Active_Edge_Pool :: struct {
    pool:      [256]Active_Edge,
    count:     int,
    free_list: ^Active_Edge,
    extra:     [dynamic]Active_Edge,
}

// =============================================================================
// Bitmap Bounding Boxes
// =============================================================================

get_glyph_bitmap_box_subpixel :: proc(font_info: ^Font_Info, glyph_index: int, scale_x, scale_y: f32, shift_x, shift_y: f32) -> (ix0, iy0, ix1, iy1: int, found: bool) {
    x0, y0, x1, y1, box_found := get_glyph_box(font_info, glyph_index)
    if !box_found {
        return 0, 0, 0, 0, false
    }

    ix0 = int(math.floor(f32(x0) * scale_x + shift_x))
    iy0 = int(math.floor(f32(-y1) * scale_y + shift_y))
    ix1 = int(math.ceil(f32(x1) * scale_x + shift_x))
    iy1 = int(math.ceil(f32(-y0) * scale_y + shift_y))

    return ix0, iy0, ix1, iy1, true
}

get_glyph_bitmap_box :: proc(font_info: ^Font_Info, glyph_index: int, scale_x, scale_y: f32) -> (ix0, iy0, ix1, iy1: int, found: bool) {
    return get_glyph_bitmap_box_subpixel(font_info, glyph_index, scale_x, scale_y, 0, 0)
}

get_codepoint_bitmap_box_subpixel :: proc(font_info: ^Font_Info, codepoint: rune, scale_x, scale_y: f32, shift_x, shift_y: f32) -> (ix0, iy0, ix1, iy1: int, found: bool) {
    glyph_index := find_glyph_index(font_info, codepoint)

    return get_glyph_bitmap_box_subpixel(font_info, glyph_index, scale_x, scale_y, shift_x, shift_y)
}

get_codepoint_bitmap_box :: proc(font_info: ^Font_Info, codepoint: rune, scale_x, scale_y: f32) -> (ix0, iy0, ix1, iy1: int, found: bool) {
    glyph_index := find_glyph_index(font_info, codepoint)

    return get_glyph_bitmap_box(font_info, glyph_index, scale_x, scale_y)
}

// =============================================================================
// Bitmap Rendering
// =============================================================================

make_glyph_bitmap_at :: proc(font_info: ^Font_Info, output: []byte, output_width, output_height, output_stride: int, scale_x, scale_y: f32, shift_x, shift_y: f32, ix0, iy0: int, glyph_index: int) {
    effective_scale_x := scale_x
    effective_scale_y := scale_y
    if effective_scale_x == 0 {
        effective_scale_x = effective_scale_y
    }
    if effective_scale_y == 0 {
        if effective_scale_x == 0 {
            return
        }
        effective_scale_y = effective_scale_x
    }

    if output_width <= 0 || output_height <= 0 {
        return
    }

    vertices, shape_success := get_glyph_shape(font_info, glyph_index, context.temp_allocator)
    if !shape_success || len(vertices) == 0 {
        return
    }

    rasterise(output, output_width, output_height, output_stride, vertices, effective_scale_x, effective_scale_y, shift_x, shift_y, ix0, iy0)
}

make_glyph_bitmap_subpixel :: proc(font_info: ^Font_Info, output: []byte, output_width, output_height, output_stride: int, scale_x, scale_y: f32, shift_x, shift_y: f32, glyph_index: int) {
    effective_scale_x := scale_x
    effective_scale_y := scale_y
    if effective_scale_x == 0 {
        effective_scale_x = effective_scale_y
    }
    if effective_scale_y == 0 {
        if effective_scale_x == 0 {
            return
        }
        effective_scale_y = effective_scale_x
    }

    ix0, iy0, _, _, box_found := get_glyph_bitmap_box_subpixel(font_info, glyph_index, effective_scale_x, effective_scale_y, shift_x, shift_y)
    if !box_found || output_width <= 0 || output_height <= 0 {
        return
    }

    make_glyph_bitmap_at(font_info, output, output_width, output_height, output_stride, effective_scale_x, effective_scale_y, shift_x, shift_y, ix0, iy0, glyph_index)
}

make_glyph_bitmap :: proc(font_info: ^Font_Info, output: []byte, output_width, output_height, output_stride: int, scale_x, scale_y: f32, glyph_index: int) {
    make_glyph_bitmap_subpixel(font_info, output, output_width, output_height, output_stride, scale_x, scale_y, 0, 0, glyph_index)
}

make_codepoint_bitmap_subpixel :: proc(font_info: ^Font_Info, output: []byte, output_width, output_height, output_stride: int, scale_x, scale_y: f32, shift_x, shift_y: f32, codepoint: rune) {
    glyph_index := find_glyph_index(font_info, codepoint)
    make_glyph_bitmap_subpixel(font_info, output, output_width, output_height, output_stride, scale_x, scale_y, shift_x, shift_y, glyph_index)
}

make_codepoint_bitmap :: proc(font_info: ^Font_Info, output: []byte, output_width, output_height, output_stride: int, scale_x, scale_y: f32, codepoint: rune) {
    glyph_index := find_glyph_index(font_info, codepoint)
    make_glyph_bitmap(font_info, output, output_width, output_height, output_stride, scale_x, scale_y, glyph_index)
}

get_glyph_bitmap_subpixel :: proc(font_info: ^Font_Info, scale_x, scale_y: f32, shift_x, shift_y: f32, glyph_index: int, allocator := context.allocator) -> (bitmap: []byte, width, height: int, x_offset, y_offset: int, success: bool) {
    effective_scale_x := scale_x
    effective_scale_y := scale_y
    if effective_scale_x == 0 {
        effective_scale_x = effective_scale_y
    }
    if effective_scale_y == 0 {
        if effective_scale_x == 0 {
            return nil, 0, 0, 0, 0, false
        }
        effective_scale_y = effective_scale_x
    }

    ix0, iy0, ix1, iy1, box_found := get_glyph_bitmap_box_subpixel(font_info, glyph_index, effective_scale_x, effective_scale_y, shift_x, shift_y)
    if !box_found {
        return nil, 0, 0, 0, 0, false
    }

    width = ix1 - ix0
    height = iy1 - iy0
    if width <= 0 || height <= 0 {
        return nil, 0, 0, ix0, iy0, true
    }

    allocated_bitmap, allocation_error := make([]byte, width * height, allocator)
    if allocation_error != .None {
        return nil, 0, 0, 0, 0, false
    }

    make_glyph_bitmap_subpixel(font_info, allocated_bitmap, width, height, width, effective_scale_x, effective_scale_y, shift_x, shift_y, glyph_index)

    return allocated_bitmap, width, height, ix0, iy0, true
}

get_glyph_bitmap :: proc(font_info: ^Font_Info, scale_x, scale_y: f32, glyph_index: int, allocator := context.allocator) -> (bitmap: []byte, width, height: int, x_offset, y_offset: int, success: bool) {
    return get_glyph_bitmap_subpixel(font_info, scale_x, scale_y, 0, 0, glyph_index, allocator)
}

get_codepoint_bitmap :: proc(font_info: ^Font_Info, scale_x, scale_y: f32, codepoint: rune, allocator := context.allocator) -> (bitmap: []byte, width, height: int, x_offset, y_offset: int, success: bool) {
    glyph_index := find_glyph_index(font_info, codepoint)

    return get_glyph_bitmap(font_info, scale_x, scale_y, glyph_index, allocator)
}

// =============================================================================
// Analytical Scanline Rasteriser (Rasteriser v2)
// =============================================================================

@(private = "file")
sized_trapezoid_area :: #force_inline proc(height, top_width, bottom_width: f32) -> f32 {
    return (top_width + bottom_width) * 0.5 * height
}

@(private = "file")
position_trapezoid_area :: #force_inline proc(height, top_x0, top_x1, bottom_x0, bottom_x1: f32) -> f32 {
    return sized_trapezoid_area(height, top_x1 - top_x0, bottom_x1 - bottom_x0)
}

@(private = "file")
sized_triangle_area :: #force_inline proc(height, width: f32) -> f32 {
    return height * width * 0.5
}

@(private = "file")
handle_clipped_edge :: #force_inline proc(scanline: []f32, pixel_x: int, active_edge: ^Active_Edge, x0_input, y0_input, x1_input, y1_input: f32) {
    if y0_input == y1_input {
        return
    }

    x0 := x0_input
    y0 := y0_input
    x1 := x1_input
    y1 := y1_input

    if y0 > active_edge.ey || y1 < active_edge.sy {
        return
    }

    if y0 < active_edge.sy {
        x0 += (x1 - x0) * (active_edge.sy - y0) / (y1 - y0)
        y0 = active_edge.sy
    }
    if y1 > active_edge.ey {
        x1 += (x1 - x0) * (active_edge.ey - y1) / (y1 - y0)
        y1 = active_edge.ey
    }

    pixel_x_float := f32(pixel_x)
    if x0 <= pixel_x_float && x1 <= pixel_x_float {
        scanline[pixel_x] += active_edge.direction * (y1 - y0)
    } else if x0 >= pixel_x_float + 1.0 && x1 >= pixel_x_float + 1.0 {
        // Fully outside to the right
    } else {
        coverage := 1.0 - ((x0 - pixel_x_float) + (x1 - pixel_x_float)) * 0.5
        scanline[pixel_x] += active_edge.direction * (y1 - y0) * coverage
    }
}

@(private = "file")
fill_active_edges :: proc(scanline: []f32, scanline_fill: []f32, scanline_fill_base: []f32, length: int, active_list: ^Active_Edge, y_top: f32) {
    y_bottom := y_top + 1.0
    active_edge := active_list

    for active_edge != nil {
        if active_edge.fdx == 0 {
            x0 := active_edge.fx
            if x0 < f32(length) {
                if x0 >= 0 {
                    integer_x0 := int(x0)
                    handle_clipped_edge(scanline, integer_x0, active_edge, x0, y_top, x0, y_bottom)
                    handle_clipped_edge(scanline_fill_base, integer_x0 + 1, active_edge, x0, y_top, x0, y_bottom)
                } else {
                    handle_clipped_edge(scanline_fill_base, 0, active_edge, x0, y_top, x0, y_bottom)
                }
            }
        } else {
            x0 := active_edge.fx
            dx := active_edge.fdx
            x_bottom_edge := x0 + dx
            x_top, x_bottom: f32
            segment_y0, segment_y1: f32
            dy := active_edge.fdy

            if active_edge.sy > y_top {
                x_top = x0 + dx * (active_edge.sy - y_top)
                segment_y0 = active_edge.sy
            } else {
                x_top = x0
                segment_y0 = y_top
            }

            if active_edge.ey < y_bottom {
                x_bottom = x0 + dx * (active_edge.ey - y_top)
                segment_y1 = active_edge.ey
            } else {
                x_bottom = x_bottom_edge
                segment_y1 = y_bottom
            }

            if x_top >= 0 && x_bottom >= 0 && x_top < f32(length) && x_bottom < f32(length) {
                if int(x_top) == int(x_bottom) {
                    pixel_x := int(x_top)
                    height := (segment_y1 - segment_y0) * active_edge.direction
                    scanline[pixel_x] += position_trapezoid_area(height, x_top, f32(pixel_x + 1), x_bottom, f32(pixel_x + 1))
                    scanline_fill[pixel_x] += height
                } else {
                    if x_top > x_bottom {
                        segment_y0 = y_bottom - (segment_y0 - y_top)
                        segment_y1 = y_bottom - (segment_y1 - y_top)
                        segment_y0, segment_y1 = segment_y1, segment_y0
                        x_top, x_bottom = x_bottom, x_top
                        dx = -dx
                        dy = -dy
                        x0, x_bottom_edge = x_bottom_edge, x0
                    }

                    x1 := int(x_top)
                    x2 := int(x_bottom)

                    y_crossing := y_top + dy * (f32(x1 + 1) - x0)
                    y_final := y_top + dy * (f32(x2) - x0)

                    if y_crossing > y_bottom {
                        y_crossing = y_bottom
                    }

                    sign := active_edge.direction
                    area := sign * (y_crossing - segment_y0)
                    scanline[x1] += sized_triangle_area(area, f32(x1 + 1) - x_top)

                    if y_final > y_bottom {
                        denominator := x2 - (x1 + 1)
                        y_final = y_bottom
                        if denominator != 0 {
                            dy = (y_final - y_crossing) / f32(denominator)
                        }
                    }

                    step := sign * dy
                    for pixel_x in (x1 + 1) ..< x2 {
                        scanline[pixel_x] += area + step * 0.5
                        area += step
                    }

                    scanline[x2] += area + sign * position_trapezoid_area(segment_y1 - y_final, f32(x2), f32(x2 + 1), x_bottom, f32(x2 + 1))
                    scanline_fill[x2] += sign * (segment_y1 - segment_y0)
                }
            } else {
                for pixel_x in 0 ..< length {
                    px0 := f32(pixel_x)
                    px1 := f32(pixel_x + 1)
                    py0 := y_top
                    py3 := y_bottom

                    py1 := (px0 - x0) / dx + y_top
                    py2 := (px1 - x0) / dx + y_top

                    if x0 < px0 && x_bottom_edge > px1 {
                        handle_clipped_edge(scanline, pixel_x, active_edge, x0, py0, px0, py1)
                        handle_clipped_edge(scanline, pixel_x, active_edge, px0, py1, px1, py2)
                        handle_clipped_edge(scanline, pixel_x, active_edge, px1, py2, x_bottom_edge, py3)
                    } else if x_bottom_edge < px0 && x0 > px1 {
                        handle_clipped_edge(scanline, pixel_x, active_edge, x0, py0, px1, py2)
                        handle_clipped_edge(scanline, pixel_x, active_edge, px1, py2, px0, py1)
                        handle_clipped_edge(scanline, pixel_x, active_edge, px0, py1, x_bottom_edge, py3)
                    } else if x0 < px0 && x_bottom_edge > px0 {
                        handle_clipped_edge(scanline, pixel_x, active_edge, x0, py0, px0, py1)
                        handle_clipped_edge(scanline, pixel_x, active_edge, px0, py1, x_bottom_edge, py3)
                    } else if x_bottom_edge < px0 && x0 > px0 {
                        handle_clipped_edge(scanline, pixel_x, active_edge, x0, py0, px0, py1)
                        handle_clipped_edge(scanline, pixel_x, active_edge, px0, py1, x_bottom_edge, py3)
                    } else if x0 < px1 && x_bottom_edge > px1 {
                        handle_clipped_edge(scanline, pixel_x, active_edge, x0, py0, px1, py2)
                        handle_clipped_edge(scanline, pixel_x, active_edge, px1, py2, x_bottom_edge, py3)
                    } else if x_bottom_edge < px1 && x0 > px1 {
                        handle_clipped_edge(scanline, pixel_x, active_edge, x0, py0, px1, py2)
                        handle_clipped_edge(scanline, pixel_x, active_edge, px1, py2, x_bottom_edge, py3)
                    } else {
                        handle_clipped_edge(scanline, pixel_x, active_edge, x0, py0, x_bottom_edge, py3)
                    }
                }
            }
        }

        active_edge = active_edge.next
    }
}

@(private = "file")
new_active_edge :: proc(pool: ^Active_Edge_Pool, edge: ^Edge, offset_x: int, start_point: f32) -> ^Active_Edge {
    new_edge: ^Active_Edge = nil
    if pool.free_list != nil {
        new_edge = pool.free_list
        pool.free_list = pool.free_list.next
    } else if pool.count < len(pool.pool) {
        new_edge = &pool.pool[pool.count]
        pool.count += 1
    } else {
        if cap(pool.extra) == 0 {
            pool.extra = make([dynamic]Active_Edge, 0, 64, context.temp_allocator)
        }
        append(&pool.extra, Active_Edge{})
        new_edge = &pool.extra[len(pool.extra) - 1]
    }

    dxdy := (edge.x1 - edge.x0) / (edge.y1 - edge.y0)
    new_edge.fdx = dxdy
    new_edge.fdy = dxdy != 0.0 ? (1.0 / dxdy) : 0.0
    new_edge.fx = edge.x0 + dxdy * (start_point - edge.y0) - f32(offset_x)
    new_edge.direction = edge.invert ? 1.0 : -1.0
    new_edge.sy = edge.y0
    new_edge.ey = edge.y1
    new_edge.next = nil

    return new_edge
}

@(private = "file")
free_active_edge :: #force_inline proc(pool: ^Active_Edge_Pool, edge: ^Active_Edge) {
    edge.next = pool.free_list
    pool.free_list = edge
}

@(private = "file")
sort_edges_insertion :: #force_inline proc(edges: []Edge) {
    for index in 1 ..< len(edges) {
        temporary := edges[index]
        scan_index := index
        for scan_index > 0 && temporary.y0 < edges[scan_index - 1].y0 {
            edges[scan_index] = edges[scan_index - 1]
            scan_index -= 1
        }
        edges[scan_index] = temporary
    }
}

@(private = "file")
sort_edges_quick :: proc(edges: []Edge) {
    count := len(edges)
    slice_edges := edges

    for count > 16 {
        middle_index := count >> 1
        compare_01 := slice_edges[0].y0 < slice_edges[middle_index].y0
        compare_12 := slice_edges[middle_index].y0 < slice_edges[count - 1].y0
        if compare_01 != compare_12 {
            compare_02 := slice_edges[0].y0 < slice_edges[count - 1].y0
            swap_index := (compare_02 == compare_12) ? 0 : count - 1
            slice_edges[swap_index], slice_edges[middle_index] = slice_edges[middle_index], slice_edges[swap_index]
        }
        slice_edges[0], slice_edges[middle_index] = slice_edges[middle_index], slice_edges[0]

        pivot := slice_edges[0].y0
        left_index := 1
        right_index := count - 1
        for {
            for left_index < count && slice_edges[left_index].y0 < pivot {
                left_index += 1
            }
            for right_index > 0 && pivot < slice_edges[right_index].y0 {
                right_index -= 1
            }
            if left_index >= right_index {
                break
            }
            slice_edges[left_index], slice_edges[right_index] = slice_edges[right_index], slice_edges[left_index]
            left_index += 1
            right_index -= 1
        }

        if right_index < count - left_index {
            sort_edges_quick(slice_edges[:right_index])
            slice_edges = slice_edges[left_index:]
            count = count - left_index
        } else {
            sort_edges_quick(slice_edges[left_index:])
            count = right_index
        }
    }
}

@(private = "file")
sort_edges :: #force_inline proc(edges: []Edge) {
    if len(edges) <= 16 {
        sort_edges_insertion(edges)
    } else {
        sort_edges_quick(edges)
        sort_edges_insertion(edges)
    }
}

@(private)
rasterise :: proc(output: []byte, width, height, stride: int, vertices: []Vertex, scale_x, scale_y: f32, shift_x, shift_y: f32, offset_x, offset_y: int) {
    if width <= 0 || height <= 0 || len(vertices) == 0 {
        return
    }

    scale := min(abs(scale_x), abs(scale_y))
    flatness: f32 = 0.35
    if scale > 0.0 {
        flatness = 0.35 / scale
    }

    points, contour_lengths, flatten_success := flatten_curves(vertices, flatness, context.temp_allocator)
    if !flatten_success || len(points) == 0 {
        return
    }

    edge_buffer: [256]Edge
    edges: []Edge
    point_count := len(points)
    if point_count + 1 <= len(edge_buffer) {
        edges = edge_buffer[:point_count + 1]
    } else {
        edges = make([]Edge, point_count + 1, context.temp_allocator)
    }

    inverted_scale_y := -scale_y
    edge_count := 0
    point_offset := 0

    for count in contour_lengths {
        contour_points := points[point_offset:]
        point_offset += count
        previous_index := count - 1

        for current_index in 0 ..< count {
            if contour_points[previous_index].y != contour_points[current_index].y {
                start_index := current_index
                end_index := previous_index
                invert := false

                if contour_points[previous_index].y > contour_points[current_index].y {
                    invert = true
                    start_index = previous_index
                    end_index = current_index
                }

                edges[edge_count] = Edge {
                    invert = invert,
                    x0     = contour_points[start_index].x * scale_x + shift_x,
                    y0     = contour_points[start_index].y * inverted_scale_y + shift_y,
                    x1     = contour_points[end_index].x * scale_x + shift_x,
                    y1     = contour_points[end_index].y * inverted_scale_y + shift_y,
                }
                edge_count += 1
            }
            previous_index = current_index
        }
    }

    if edge_count == 0 {
        return
    }

    sort_edges(edges[:edge_count])
    edges[edge_count].y0 = f32(offset_y + height) + 1.0

    scanline_stack: [512]f32
    scanline_buffer: []f32
    needed_floats := width * 2 + 1
    if needed_floats <= len(scanline_stack) {
        scanline_buffer = scanline_stack[:needed_floats]
    } else {
        scanline_buffer = make([]f32, needed_floats, context.temp_allocator)
    }

    scanline := scanline_buffer[:width]
    scanline_fill := scanline_buffer[width:2 * width + 1]

    edge_pool: Active_Edge_Pool
    active_list: ^Active_Edge = nil
    scan_y := offset_y
    edge_index := 0

    for row in 0 ..< height {
        scan_y_top := f32(scan_y)
        scan_y_bottom := f32(scan_y + 1)

        mem.zero_slice(scanline)
        mem.zero_slice(scanline_fill)

        // 1. Remove active edges that terminate before the top of this scanline
        step_link := &active_list
        for step_link^ != nil {
            active_edge := step_link^
            if active_edge.ey <= scan_y_top {
                step_link^ = active_edge.next
                free_active_edge(&edge_pool, active_edge)
            } else {
                step_link = &active_edge.next
            }
        }

        // 2. Insert all edges that start before the bottom of this scanline
        for edge_index < edge_count && edges[edge_index].y0 <= scan_y_bottom {
            edge := &edges[edge_index]
            if edge.y0 != edge.y1 {
                active_edge := new_active_edge(&edge_pool, edge, offset_x, scan_y_top)
                if active_edge != nil {
                    if row == 0 && offset_y != 0 && active_edge.ey < scan_y_top {
                        active_edge.ey = scan_y_top
                    }
                    active_edge.next = active_list
                    active_list = active_edge
                }
            }
            edge_index += 1
        }

        // 3. Process all active edges
        if active_list != nil {
            fill_active_edges(scanline, scanline_fill[1:], scanline_fill, width, active_list, scan_y_top)
        }

        // 4. Integrate scanline_fill via prefix sum and write out row
        sum: f32 = 0
        destination_row := output[row * stride:row * stride + width]
        for column in 0 ..< width {
            sum += scanline_fill[column]
            coverage := scanline[column] + sum
            byte_value := int(math.abs(coverage) * 255.0 + 0.5)
            if byte_value > 255 {
                byte_value = 255
            }
            destination_row[column] = u8(byte_value)
        }

        // 5. Advance active edges to next scanline
        step_link = &active_list
        for step_link^ != nil {
            active_edge := step_link^
            active_edge.fx += active_edge.fdx
            step_link = &active_edge.next
        }

        scan_y += 1
    }
}
