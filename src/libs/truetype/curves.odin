package truetype

/*
    Native Odin port of stb_truetype (v1.28).
    Glyph outline extraction (simple and composite TrueType glyphs) and curve flattening.
*/

import "core:math"

// =============================================================================
// Types
// =============================================================================

Point :: struct {
    x: f32,
    y: f32,
}

// =============================================================================
// Outline Extraction & Flattening
// =============================================================================

get_glyf_offset :: proc(font_info: ^Font_Info, glyph_index: int) -> int {
    if glyph_index < 0 || glyph_index >= font_info.glyph_count {
        return -1
    }
    if font_info.index_to_loc_format >= 2 {
        return -1
    }

    data := font_info.data
    loca := font_info.loca
    glyf := font_info.glyf

    start_offset, end_offset: int
    if font_info.index_to_loc_format == 0 {
        start_offset = glyf + int(read_u16(data, loca + glyph_index * 2)) * 2
        end_offset = glyf + int(read_u16(data, loca + glyph_index * 2 + 2)) * 2
    } else {
        start_offset = glyf + int(read_u32(data, loca + glyph_index * 4))
        end_offset = glyf + int(read_u32(data, loca + glyph_index * 4 + 4))
    }

    return (start_offset == end_offset) ? -1 : start_offset
}

get_glyph_shape :: proc(font_info: ^Font_Info, glyph_index: int, allocator := context.allocator) -> (vertices: []Vertex, success: bool) {
    if len(font_info.cff) > 0 {
        return get_glyph_shape_cff(font_info, glyph_index, allocator)
    }

    return get_glyph_shape_truetype(font_info, glyph_index, allocator)
}

get_codepoint_shape :: proc(font_info: ^Font_Info, codepoint: rune, allocator := context.allocator) -> (vertices: []Vertex, success: bool) {
    glyph_index := find_glyph_index(font_info, codepoint)

    return get_glyph_shape(font_info, glyph_index, allocator)
}

flatten_curves :: proc(vertices: []Vertex, object_space_flatness: f32 = 0.35, allocator := context.allocator) -> (points: []Point, contour_lengths: []int, success: bool) {
    if len(vertices) == 0 {
        return nil, nil, false
    }

    flatness_squared := object_space_flatness * object_space_flatness
    point_list := make([dynamic]Point, 0, 256, allocator)
    contour_list := make([dynamic]int, 0, 16, allocator)

    contour_start := 0
    current_x: f32 = 0
    current_y: f32 = 0

    for vertex in vertices {
        switch vertex.type {
        case .Move:
            if len(point_list) > contour_start {
                append(&contour_list, len(point_list) - contour_start)
            }
            contour_start = len(point_list)
            current_x = f32(vertex.x)
            current_y = f32(vertex.y)
            append(&point_list, Point{current_x, current_y})

        case .Line:
            current_x = f32(vertex.x)
            current_y = f32(vertex.y)
            append(&point_list, Point{current_x, current_y})

        case .Curve:
            tessellate_curve(&point_list, current_x, current_y, f32(vertex.control_x), f32(vertex.control_y), f32(vertex.x), f32(vertex.y), flatness_squared)
            current_x = f32(vertex.x)
            current_y = f32(vertex.y)

        case .Cubic:
            tessellate_cubic(&point_list, current_x, current_y, f32(vertex.control_x), f32(vertex.control_y), f32(vertex.second_control_x), f32(vertex.second_control_y), f32(vertex.x), f32(vertex.y), flatness_squared)
            current_x = f32(vertex.x)
            current_y = f32(vertex.y)
        }
    }

    if len(point_list) > contour_start {
        append(&contour_list, len(point_list) - contour_start)
    }

    return point_list[:], contour_list[:], true
}

// =============================================================================
// Private TrueType Shape Extraction & Subdivision
// =============================================================================

@(private)
get_glyph_shape_truetype :: proc(font_info: ^Font_Info, glyph_index: int, allocator := context.allocator) -> (vertices: []Vertex, success: bool) {
    glyph_offset := get_glyf_offset(font_info, glyph_index)
    if glyph_offset < 0 {
        return nil, false
    }

    data := font_info.data
    contour_count := int(read_i16(data, glyph_offset))

    if contour_count > 0 {
        end_points_offset := glyph_offset + 10
        instruction_length := int(read_u16(data, glyph_offset + 10 + contour_count * 2))
        points_offset := glyph_offset + 10 + contour_count * 2 + 2 + instruction_length

        point_count := 1 + int(read_u16(data, end_points_offset + contour_count * 2 - 2))
        if point_count <= 0 {
            return nil, false
        }

        result_vertices := make([dynamic]Vertex, 0, point_count + 2 * contour_count, allocator)

        Raw_Point :: struct {
            x:     i16,
            y:     i16,
            flags: u8,
        }

        raw_points_stack: [256]Raw_Point
        raw_points: []Raw_Point
        if point_count <= len(raw_points_stack) {
            raw_points = raw_points_stack[:point_count]
        } else {
            raw_points = make([]Raw_Point, point_count, context.temp_allocator)
        }

        // 1. Parse flags
        flag_repeat_count := 0
        current_flags: u8 = 0
        cursor := points_offset

        for index in 0 ..< point_count {
            if flag_repeat_count == 0 {
                current_flags = read_u8(data, cursor)
                cursor += 1
                if (current_flags & 8) != 0 {
                    flag_repeat_count = int(read_u8(data, cursor))
                    cursor += 1
                }
            } else {
                flag_repeat_count -= 1
            }

            raw_points[index].flags = current_flags
        }

        // 2. Parse X coordinates
        current_x: i16 = 0
        for index in 0 ..< point_count {
            point_flags := raw_points[index].flags
            if (point_flags & 2) != 0 {
                delta_x := i16(read_u8(data, cursor))
                cursor += 1
                current_x += ((point_flags & 16) != 0) ? delta_x : -delta_x
            } else if (point_flags & 16) == 0 {
                current_x += read_i16(data, cursor)
                cursor += 2
            }

            raw_points[index].x = current_x
        }

        // 3. Parse Y coordinates
        current_y: i16 = 0
        for index in 0 ..< point_count {
            point_flags := raw_points[index].flags
            if (point_flags & 4) != 0 {
                delta_y := i16(read_u8(data, cursor))
                cursor += 1
                current_y += ((point_flags & 32) != 0) ? delta_y : -delta_y
            } else if (point_flags & 32) == 0 {
                current_y += read_i16(data, cursor)
                cursor += 2
            }

            raw_points[index].y = current_y
        }

        // 4. Convert contours to outline vertices
        next_move := 0
        contour_index := 0
        was_off_curve := false
        started_off_curve := false
        start_x, start_y: i16 = 0, 0
        control_x, control_y: i16 = 0, 0
        start_control_x, start_control_y: i16 = 0, 0

        for point_index := 0; point_index < point_count; point_index += 1 {
            point_flags := raw_points[point_index].flags
            x := raw_points[point_index].x
            y := raw_points[point_index].y

            if next_move == point_index {
                if point_index != 0 {
                    close_contour(&result_vertices, was_off_curve, started_off_curve, start_x, start_y, start_control_x, start_control_y, control_x, control_y)
                }

                end_point_of_contour := int(read_u16(data, end_points_offset + contour_index * 2))
                started_off_curve = ((point_flags & 1) == 0) && (point_index < end_point_of_contour)

                if started_off_curve {
                    start_control_x = x
                    start_control_y = y
                    if (raw_points[point_index + 1].flags & 1) == 0 {
                        start_x = (x + raw_points[point_index + 1].x) >> 1
                        start_y = (y + raw_points[point_index + 1].y) >> 1
                    } else {
                        start_x = raw_points[point_index + 1].x
                        start_y = raw_points[point_index + 1].y
                        point_index += 1
                    }
                } else {
                    start_x = x
                    start_y = y
                }

                append(&result_vertices, Vertex{type = .Move, x = start_x, y = start_y})
                was_off_curve = false
                next_move = 1 + end_point_of_contour
                contour_index += 1
            } else {
                if (point_flags & 1) == 0 {
                    if was_off_curve {
                        midpoint_x := (control_x + x) >> 1
                        midpoint_y := (control_y + y) >> 1
                        append(&result_vertices, Vertex{type = .Curve, x = midpoint_x, y = midpoint_y, control_x = control_x, control_y = control_y})
                    }
                    control_x = x
                    control_y = y
                    was_off_curve = true
                } else {
                    if was_off_curve {
                        append(&result_vertices, Vertex{type = .Curve, x = x, y = y, control_x = control_x, control_y = control_y})
                    } else {
                        append(&result_vertices, Vertex{type = .Line, x = x, y = y})
                    }
                    was_off_curve = false
                }
            }
        }

        close_contour(&result_vertices, was_off_curve, started_off_curve, start_x, start_y, start_control_x, start_control_y, control_x, control_y)

        return result_vertices[:], true

    } else if contour_count < 0 {
        // Composite / compound glyph
        result_vertices := make([dynamic]Vertex, allocator)
        component_offset := glyph_offset + 10
        has_more := true

        for has_more {
            flags := read_u16(data, component_offset)
            component_offset += 2
            child_glyph_index := int(read_u16(data, component_offset))
            component_offset += 2

            matrix_values: [6]f32 = {1, 0, 0, 1, 0, 0}

            if (flags & 2) != 0 {     // ARGS_ARE_XY_VALUES
                if (flags & 1) != 0 {     // ARG_1_AND_2_ARE_WORDS
                    matrix_values[4] = f32(read_i16(data, component_offset))
                    component_offset += 2
                    matrix_values[5] = f32(read_i16(data, component_offset))
                    component_offset += 2
                } else {
                    matrix_values[4] = f32(read_i8(data, component_offset))
                    component_offset += 1
                    matrix_values[5] = f32(read_i8(data, component_offset))
                    component_offset += 1
                }
            }

            if (flags & (1 << 3)) != 0 {     // WE_HAVE_A_SCALE
                matrix_values[0] = f32(read_i16(data, component_offset)) / 16384.0
                matrix_values[3] = matrix_values[0]
                component_offset += 2
            } else if (flags & (1 << 6)) != 0 {     // WE_HAVE_AN_X_AND_Y_SCALE
                matrix_values[0] = f32(read_i16(data, component_offset)) / 16384.0
                component_offset += 2
                matrix_values[3] = f32(read_i16(data, component_offset)) / 16384.0
                component_offset += 2
            } else if (flags & (1 << 7)) != 0 {     // WE_HAVE_A_TWO_BY_TWO
                matrix_values[0] = f32(read_i16(data, component_offset)) / 16384.0
                component_offset += 2
                matrix_values[1] = f32(read_i16(data, component_offset)) / 16384.0
                component_offset += 2
                matrix_values[2] = f32(read_i16(data, component_offset)) / 16384.0
                component_offset += 2
                matrix_values[3] = f32(read_i16(data, component_offset)) / 16384.0
                component_offset += 2
            }

            // Rescale translation if SCALED_COMPONENT_OFFSET (bit 11) is set without UNSCALED (bit 12)
            if ((flags & (1 << 11)) != 0) && ((flags & (1 << 12)) == 0) {
                scale_x := math.sqrt(matrix_values[0] * matrix_values[0] + matrix_values[1] * matrix_values[1])
                scale_y := math.sqrt(matrix_values[2] * matrix_values[2] + matrix_values[3] * matrix_values[3])
                matrix_values[4] *= scale_x
                matrix_values[5] *= scale_y
            }

            child_vertices, child_success := get_glyph_shape(font_info, child_glyph_index, context.temp_allocator)
            if child_success {
                for child_vertex in child_vertices {
                    transformed_vertex := child_vertex
                    vertex_x := f32(child_vertex.x)
                    vertex_y := f32(child_vertex.y)
                    transformed_vertex.x = i16(matrix_values[0] * vertex_x + matrix_values[2] * vertex_y + matrix_values[4])
                    transformed_vertex.y = i16(matrix_values[1] * vertex_x + matrix_values[3] * vertex_y + matrix_values[5])

                    control_x_float := f32(child_vertex.control_x)
                    control_y_float := f32(child_vertex.control_y)
                    transformed_vertex.control_x = i16(matrix_values[0] * control_x_float + matrix_values[2] * control_y_float + matrix_values[4])
                    transformed_vertex.control_y = i16(matrix_values[1] * control_x_float + matrix_values[3] * control_y_float + matrix_values[5])

                    append(&result_vertices, transformed_vertex)
                }
            }

            has_more = (flags & (1 << 5)) != 0 // MORE_COMPONENTS
        }

        return result_vertices[:], true
    }

    return nil, true
}

@(private = "file")
close_contour :: proc(vertices: ^[dynamic]Vertex, was_off_curve, started_off_curve: bool, start_x, start_y, start_control_x, start_control_y, control_x, control_y: i16) {
    if started_off_curve {
        if was_off_curve {
            midpoint_x := (control_x + start_control_x) >> 1
            midpoint_y := (control_y + start_control_y) >> 1
            append(vertices, Vertex{type = .Curve, x = midpoint_x, y = midpoint_y, control_x = control_x, control_y = control_y})
        }
        append(vertices, Vertex{type = .Curve, x = start_x, y = start_y, control_x = start_control_x, control_y = start_control_y})
    } else {
        if was_off_curve {
            append(vertices, Vertex{type = .Curve, x = start_x, y = start_y, control_x = control_x, control_y = control_y})
        } else {
            append(vertices, Vertex{type = .Line, x = start_x, y = start_y})
        }
    }
}

@(private = "file")
tessellate_curve :: proc(points: ^[dynamic]Point, x0, y0, x1, y1, x2, y2: f32, flatness_squared: f32, depth: int = 0) {
    midpoint_x := (x0 + 2 * x1 + x2) * 0.25
    midpoint_y := (y0 + 2 * y1 + y2) * 0.25
    delta_x := (x0 + x2) * 0.5 - midpoint_x
    delta_y := (y0 + y2) * 0.5 - midpoint_y

    if depth > 16 || (delta_x * delta_x + delta_y * delta_y) <= flatness_squared {
        append(points, Point{x2, y2})
    } else {
        tessellate_curve(points, x0, y0, (x0 + x1) * 0.5, (y0 + y1) * 0.5, midpoint_x, midpoint_y, flatness_squared, depth + 1)
        tessellate_curve(points, midpoint_x, midpoint_y, (x1 + x2) * 0.5, (y1 + y2) * 0.5, x2, y2, flatness_squared, depth + 1)
    }
}

@(private = "file")
tessellate_cubic :: proc(points: ^[dynamic]Point, x0, y0, x1, y1, x2, y2, x3, y3: f32, flatness_squared: f32, depth: int = 0) {
    delta_x0 := x1 - x0
    delta_y0 := y1 - y0
    delta_x1 := x2 - x1
    delta_y1 := y2 - y1
    delta_x2 := x3 - x2
    delta_y2 := y3 - y2
    delta_x := x3 - x0
    delta_y := y3 - y0

    long_length := math.sqrt(delta_x0 * delta_x0 + delta_y0 * delta_y0) + math.sqrt(delta_x1 * delta_x1 + delta_y1 * delta_y1) + math.sqrt(delta_x2 * delta_x2 + delta_y2 * delta_y2)
    short_length := math.sqrt(delta_x * delta_x + delta_y * delta_y)
    flatness := long_length * long_length - short_length * short_length

    if depth > 16 || flatness <= flatness_squared {
        append(points, Point{x3, y3})
    } else {
        x01 := (x0 + x1) * 0.5
        y01 := (y0 + y1) * 0.5
        x12 := (x1 + x2) * 0.5
        y12 := (y1 + y2) * 0.5
        x23 := (x2 + x3) * 0.5
        y23 := (y2 + y3) * 0.5

        xa := (x01 + x12) * 0.5
        ya := (y01 + y12) * 0.5
        xb := (x12 + x23) * 0.5
        yb := (y12 + y23) * 0.5

        midpoint_x := (xa + xb) * 0.5
        midpoint_y := (ya + yb) * 0.5

        tessellate_cubic(points, x0, y0, x01, y01, xa, ya, midpoint_x, midpoint_y, flatness_squared, depth + 1)
        tessellate_cubic(points, midpoint_x, midpoint_y, xb, yb, x23, y23, x3, y3, flatness_squared, depth + 1)
    }
}
