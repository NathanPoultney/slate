package truetype

/*
    Native Odin port of stb_truetype (v1.28).
    OpenType Compact Font Format (CFF) and Type 2 Charstring handling.
*/

import "core:math"

// =============================================================================
// Types
// =============================================================================

@(private = "file")
CFF_Buffer :: struct {
    data:   []byte,
    cursor: int,
}

@(private = "file")
Charstring_Context :: struct {
    compute_bounds: bool,
    started:        bool,
    first_x:        f32,
    first_y:        f32,
    x:              f32,
    y:              f32,
    minimum_x:      int,
    maximum_x:      int,
    minimum_y:      int,
    maximum_y:      int,
    vertices:       ^[dynamic]Vertex,
    vertex_count:   int,
}

// =============================================================================
// CFF Buffer Helpers
// =============================================================================

@(private = "file")
cff_buffer_get_u8 :: #force_inline proc(buffer: ^CFF_Buffer) -> u8 {
    if buffer.cursor < 0 || buffer.cursor >= len(buffer.data) {
        return 0
    }

    value := buffer.data[buffer.cursor]
    buffer.cursor += 1

    return value
}

@(private = "file")
cff_buffer_peek_u8 :: #force_inline proc(buffer: ^CFF_Buffer) -> u8 {
    if buffer.cursor < 0 || buffer.cursor >= len(buffer.data) {
        return 0
    }

    return buffer.data[buffer.cursor]
}

@(private = "file")
cff_buffer_get_u16 :: #force_inline proc(buffer: ^CFF_Buffer) -> u16 {
    high_byte := u16(cff_buffer_get_u8(buffer))
    low_byte := u16(cff_buffer_get_u8(buffer))

    return (high_byte << 8) | low_byte
}

@(private = "file")
cff_buffer_get_u32 :: #force_inline proc(buffer: ^CFF_Buffer) -> u32 {
    byte_0 := u32(cff_buffer_get_u8(buffer))
    byte_1 := u32(cff_buffer_get_u8(buffer))
    byte_2 := u32(cff_buffer_get_u8(buffer))
    byte_3 := u32(cff_buffer_get_u8(buffer))

    return (byte_0 << 24) | (byte_1 << 16) | (byte_2 << 8) | byte_3
}

@(private = "file")
cff_buffer_get_uint :: #force_inline proc(buffer: ^CFF_Buffer, byte_count: int) -> u32 {
    value: u32 = 0
    for _ in 0 ..< byte_count {
        value = (value << 8) | u32(cff_buffer_get_u8(buffer))
    }

    return value
}

@(private = "file")
cff_buffer_range :: #force_inline proc(buffer: ^CFF_Buffer, start, count: int) -> CFF_Buffer {
    if start < 0 || start > len(buffer.data) {
        return {}
    }

    end := min(start + count, len(buffer.data))

    return {data = buffer.data[start:end], cursor = 0}
}

@(private = "file")
cff_buffer_seek :: #force_inline proc(buffer: ^CFF_Buffer, position: int) {
    buffer.cursor = clamp(position, 0, len(buffer.data))
}

@(private = "file")
cff_buffer_skip :: #force_inline proc(buffer: ^CFF_Buffer, count: int) {
    buffer.cursor = clamp(buffer.cursor + count, 0, len(buffer.data))
}

// =============================================================================
// CFF INDEX & DICT Parsing
// =============================================================================

@(private = "file")
cff_get_index :: proc(buffer: ^CFF_Buffer) -> CFF_Buffer {
    start := buffer.cursor
    entry_count := int(cff_buffer_get_u16(buffer))

    if entry_count > 0 {
        offset_size := int(cff_buffer_get_u8(buffer))
        if offset_size >= 1 && offset_size <= 4 {
            cff_buffer_skip(buffer, offset_size * entry_count)
            last_offset := int(cff_buffer_get_uint(buffer, offset_size))
            cff_buffer_skip(buffer, last_offset - 1)
        }
    }

    return cff_buffer_range(buffer, start, buffer.cursor - start)
}

@(private = "file")
cff_read_integer :: proc(buffer: ^CFF_Buffer) -> i32 {
    first_byte := int(cff_buffer_get_u8(buffer))

    if first_byte >= 32 && first_byte <= 246 {
        return i32(first_byte - 139)
    } else if first_byte >= 247 && first_byte <= 250 {
        return i32((first_byte - 247) * 256 + int(cff_buffer_get_u8(buffer)) + 108)
    } else if first_byte >= 251 && first_byte <= 254 {
        return i32(-(first_byte - 251) * 256 - int(cff_buffer_get_u8(buffer)) - 108)
    } else if first_byte == 28 {
        return i32(cast(i16)cff_buffer_get_u16(buffer))
    } else if first_byte == 29 {
        return i32(cff_buffer_get_u32(buffer))
    }

    return 0
}

@(private = "file")
cff_skip_operand :: proc(buffer: ^CFF_Buffer) {
    first_byte := cff_buffer_peek_u8(buffer)
    if first_byte == 30 {
        cff_buffer_skip(buffer, 1)
        for buffer.cursor < len(buffer.data) {
            nibble_byte := cff_buffer_get_u8(buffer)
            if (nibble_byte & 0x0F) == 0x0F || (nibble_byte >> 4) == 0x0F {
                break
            }
        }
    } else {
        cff_read_integer(buffer)
    }
}

@(private = "file")
dictionary_get :: proc(buffer: ^CFF_Buffer, key: int) -> CFF_Buffer {
    cff_buffer_seek(buffer, 0)

    for buffer.cursor < len(buffer.data) {
        start := buffer.cursor
        for cff_buffer_peek_u8(buffer) >= 28 {
            cff_skip_operand(buffer)
        }
        end := buffer.cursor
        operator := int(cff_buffer_get_u8(buffer))
        if operator == 12 {
            operator = int(cff_buffer_get_u8(buffer)) | 0x100
        }

        if operator == key {
            return cff_buffer_range(buffer, start, end - start)
        }
    }

    return {}
}

@(private = "file")
dictionary_get_integers :: proc(buffer: ^CFF_Buffer, key: int, out_values: []u32) {
    operands := dictionary_get(buffer, key)
    for index in 0 ..< len(out_values) {
        if operands.cursor >= len(operands.data) {
            break
        }
        out_values[index] = u32(cff_read_integer(&operands))
    }
}

@(private = "file")
cff_index_count :: proc(buffer: ^CFF_Buffer) -> int {
    cff_buffer_seek(buffer, 0)

    return int(cff_buffer_get_u16(buffer))
}

@(private = "file")
cff_index_get :: proc(input_buffer: CFF_Buffer, index: int) -> CFF_Buffer {
    buffer := input_buffer
    cff_buffer_seek(&buffer, 0)

    entry_count := int(cff_buffer_get_u16(&buffer))
    offset_size := int(cff_buffer_get_u8(&buffer))
    if index < 0 || index >= entry_count || offset_size < 1 || offset_size > 4 {
        return {}
    }

    cff_buffer_skip(&buffer, index * offset_size)
    start := int(cff_buffer_get_uint(&buffer, offset_size))
    end := int(cff_buffer_get_uint(&buffer, offset_size))

    return cff_buffer_range(&buffer, 2 + (entry_count + 1) * offset_size + start, end - start)
}

@(private = "file")
get_subroutines :: proc(cff: CFF_Buffer, font_dictionary: CFF_Buffer) -> CFF_Buffer {
    subroutines_offset: [1]u32 = {0}
    private_location: [2]u32 = {0, 0}

    dictionary_copy := font_dictionary
    dictionary_get_integers(&dictionary_copy, 18, private_location[:])
    if private_location[0] == 0 || private_location[1] == 0 {
        return {}
    }

    cff_copy := cff
    private_dictionary := cff_buffer_range(&cff_copy, int(private_location[1]), int(private_location[0]))
    dictionary_get_integers(&private_dictionary, 19, subroutines_offset[:])
    if subroutines_offset[0] == 0 {
        return {}
    }

    cff_buffer_seek(&cff_copy, int(private_location[1] + subroutines_offset[0]))

    return cff_get_index(&cff_copy)
}

@(private = "file")
get_subroutine :: proc(input_index: CFF_Buffer, subroutine_number: int) -> CFF_Buffer {
    index_buffer := input_index
    entry_count := cff_index_count(&index_buffer)

    bias := 107
    if entry_count >= 33900 {
        bias = 32768
    } else if entry_count >= 1240 {
        bias = 1131
    }

    biased_number := subroutine_number + bias
    if biased_number < 0 || biased_number >= entry_count {
        return {}
    }

    return cff_index_get(index_buffer, biased_number)
}

@(private = "file")
cid_get_glyph_subroutines :: proc(font_info: ^Font_Info, glyph_index: int) -> CFF_Buffer {
    fdselect := CFF_Buffer {
        data   = font_info.fdselect,
        cursor = 0,
    }
    font_dictionary_selector := -1

    fdselect_format := int(cff_buffer_get_u8(&fdselect))
    if fdselect_format == 0 {
        cff_buffer_skip(&fdselect, glyph_index)
        font_dictionary_selector = int(cff_buffer_get_u8(&fdselect))
    } else if fdselect_format == 3 {
        range_count := int(cff_buffer_get_u16(&fdselect))
        range_start := int(cff_buffer_get_u16(&fdselect))

        for _ in 0 ..< range_count {
            selector_value := int(cff_buffer_get_u8(&fdselect))
            range_end := int(cff_buffer_get_u16(&fdselect))
            if glyph_index >= range_start && glyph_index < range_end {
                font_dictionary_selector = selector_value
                break
            }
            range_start = range_end
        }
    }

    if font_dictionary_selector == -1 {
        return {}
    }

    font_dictionaries := CFF_Buffer {
        data   = font_info.fontdicts,
        cursor = 0,
    }
    cff := CFF_Buffer {
        data   = font_info.cff,
        cursor = 0,
    }

    return get_subroutines(cff, cff_index_get(font_dictionaries, font_dictionary_selector))
}

// =============================================================================
// Initialisation & Queries
// =============================================================================

@(private)
init_cff :: proc(font_info: ^Font_Info, cff_table: int) -> bool {
    if cff_table <= 0 || cff_table >= len(font_info.data) {
        return false
    }

    font_info.cff = font_info.data[cff_table:]

    buffer := CFF_Buffer {
        data   = font_info.cff,
        cursor = 0,
    }
    cff_buffer_skip(&buffer, 2)
    header_size := int(cff_buffer_get_u8(&buffer))
    cff_buffer_seek(&buffer, header_size)

    cff_get_index(&buffer) // Name index
    top_dictionary_index := cff_get_index(&buffer)
    top_dictionary := cff_index_get(top_dictionary_index, 0)
    cff_get_index(&buffer) // String index
    global_subroutines_buffer := cff_get_index(&buffer)
    font_info.gsubrs = global_subroutines_buffer.data

    charstring_type: [1]u32 = {2}
    charstrings_offset: [1]u32 = {0}
    fd_array_offset: [1]u32 = {0}
    fd_select_offset: [1]u32 = {0}

    dictionary_get_integers(&top_dictionary, 17, charstrings_offset[:])
    dictionary_get_integers(&top_dictionary, 0x100 | 6, charstring_type[:])
    dictionary_get_integers(&top_dictionary, 0x100 | 36, fd_array_offset[:])
    dictionary_get_integers(&top_dictionary, 0x100 | 37, fd_select_offset[:])

    subroutines_buffer := get_subroutines(buffer, top_dictionary)
    font_info.subrs = subroutines_buffer.data

    if charstring_type[0] != 2 || charstrings_offset[0] == 0 {
        return false
    }

    if fd_array_offset[0] != 0 {
        if fd_select_offset[0] == 0 {
            return false
        }

        cff_buffer_seek(&buffer, int(fd_array_offset[0]))
        font_dictionaries_buffer := cff_get_index(&buffer)
        font_info.fontdicts = font_dictionaries_buffer.data
        fd_select_buffer := cff_buffer_range(&buffer, int(fd_select_offset[0]), len(buffer.data) - int(fd_select_offset[0]))
        font_info.fdselect = fd_select_buffer.data
    }

    cff_buffer_seek(&buffer, int(charstrings_offset[0]))
    charstrings_buffer := cff_get_index(&buffer)
    font_info.charstrings = charstrings_buffer.data

    return true
}

@(private)
get_glyph_box_cff :: proc(font_info: ^Font_Info, glyph_index: int) -> (x0, y0, x1, y1: int, found: bool) {
    charstring_context := Charstring_Context {
        compute_bounds = true,
    }
    if !run_charstring(font_info, glyph_index, &charstring_context) {
        return 0, 0, 0, 0, false
    }

    return charstring_context.minimum_x, charstring_context.minimum_y, charstring_context.maximum_x, charstring_context.maximum_y, true
}

@(private)
get_glyph_shape_cff :: proc(font_info: ^Font_Info, glyph_index: int, allocator := context.allocator) -> (vertices: []Vertex, success: bool) {
    result_vertices := make([dynamic]Vertex, 0, 32, allocator)
    charstring_context := Charstring_Context {
        compute_bounds = false,
        vertices       = &result_vertices,
    }

    if !run_charstring(font_info, glyph_index, &charstring_context) {
        delete(result_vertices)
        return nil, false
    }

    return result_vertices[:], true
}

// =============================================================================
// Type 2 Charstring Interpreter
// =============================================================================

@(private = "file")
track_vertex :: #force_inline proc(charstring_context: ^Charstring_Context, x, y: int) {
    if x > charstring_context.maximum_x || !charstring_context.started {
        charstring_context.maximum_x = x
    }
    if y > charstring_context.maximum_y || !charstring_context.started {
        charstring_context.maximum_y = y
    }
    if x < charstring_context.minimum_x || !charstring_context.started {
        charstring_context.minimum_x = x
    }
    if y < charstring_context.minimum_y || !charstring_context.started {
        charstring_context.minimum_y = y
    }

    charstring_context.started = true
}

@(private = "file")
charstring_emit_vertex :: proc(charstring_context: ^Charstring_Context, type: Vertex_Type, x, y, control_x, control_y, second_control_x, second_control_y: int) {
    if charstring_context.compute_bounds {
        track_vertex(charstring_context, x, y)
        if type == .Cubic {
            track_vertex(charstring_context, control_x, control_y)
            track_vertex(charstring_context, second_control_x, second_control_y)
        }
    } else if charstring_context.vertices != nil {
        append(charstring_context.vertices, Vertex{type = type, x = i16(x), y = i16(y), control_x = i16(control_x), control_y = i16(control_y), second_control_x = i16(second_control_x), second_control_y = i16(second_control_y)})
    }

    charstring_context.vertex_count += 1
}

@(private = "file")
charstring_close_shape :: #force_inline proc(charstring_context: ^Charstring_Context) {
    if charstring_context.first_x != charstring_context.x || charstring_context.first_y != charstring_context.y {
        charstring_context.x = charstring_context.first_x
        charstring_context.y = charstring_context.first_y
        charstring_emit_vertex(charstring_context, .Line, int(charstring_context.x), int(charstring_context.y), 0, 0, 0, 0)
    }
}

@(private = "file")
charstring_relative_move_to :: #force_inline proc(charstring_context: ^Charstring_Context, delta_x, delta_y: f32) {
    charstring_close_shape(charstring_context)
    charstring_context.x += delta_x
    charstring_context.y += delta_y
    charstring_context.first_x = charstring_context.x
    charstring_context.first_y = charstring_context.y
    charstring_emit_vertex(charstring_context, .Move, int(charstring_context.x), int(charstring_context.y), 0, 0, 0, 0)
}

@(private = "file")
charstring_relative_line_to :: #force_inline proc(charstring_context: ^Charstring_Context, delta_x, delta_y: f32) {
    charstring_context.x += delta_x
    charstring_context.y += delta_y
    charstring_emit_vertex(charstring_context, .Line, int(charstring_context.x), int(charstring_context.y), 0, 0, 0, 0)
}

@(private = "file")
charstring_relative_cubic_curve_to :: #force_inline proc(charstring_context: ^Charstring_Context, delta_x1, delta_y1, delta_x2, delta_y2, delta_x3, delta_y3: f32) {
    control_x1 := charstring_context.x + delta_x1
    control_y1 := charstring_context.y + delta_y1
    control_x2 := control_x1 + delta_x2
    control_y2 := control_y1 + delta_y2
    charstring_context.x = control_x2 + delta_x3
    charstring_context.y = control_y2 + delta_y3

    charstring_emit_vertex(charstring_context, .Cubic, int(charstring_context.x), int(charstring_context.y), int(control_x1), int(control_y1), int(control_x2), int(control_y2))
}

@(private = "file")
run_charstring :: proc(font_info: ^Font_Info, glyph_index: int, charstring_context: ^Charstring_Context) -> bool {
    in_header := true
    mask_bits := 0
    subroutine_stack_height := 0
    stack_pointer := 0
    stack: [48]f32
    subroutine_stack: [10]CFF_Buffer
    subroutines := CFF_Buffer {
        data   = font_info.subrs,
        cursor = 0,
    }
    has_subroutines := false

    charstrings := CFF_Buffer {
        data   = font_info.charstrings,
        cursor = 0,
    }
    buffer := cff_index_get(charstrings, glyph_index)
    if len(buffer.data) == 0 {
        return false
    }

    for buffer.cursor < len(buffer.data) {
        operand_index := 0
        clear_stack := true
        opcode := int(cff_buffer_get_u8(&buffer))

        switch opcode {
        case 0x13, 0x14:
            // hintmask, cntrmask
            if in_header {
                mask_bits += (stack_pointer / 2)
            }
            in_header = false
            cff_buffer_skip(&buffer, (mask_bits + 7) / 8)

        case 0x01, 0x03, 0x12, 0x17:
            // hstem, vstem, hstemhm, vstemhm
            mask_bits += (stack_pointer / 2)

        case 0x15:
            // rmoveto
            in_header = false
            if stack_pointer < 2 {
                return false
            }
            charstring_relative_move_to(charstring_context, stack[stack_pointer - 2], stack[stack_pointer - 1])

        case 0x04:
            // vmoveto
            in_header = false
            if stack_pointer < 1 {
                return false
            }
            charstring_relative_move_to(charstring_context, 0, stack[stack_pointer - 1])

        case 0x16:
            // hmoveto
            in_header = false
            if stack_pointer < 1 {
                return false
            }
            charstring_relative_move_to(charstring_context, stack[stack_pointer - 1], 0)

        case 0x05:
            // rlineto
            if stack_pointer < 2 {
                return false
            }
            for ; operand_index + 1 < stack_pointer; operand_index += 2 {
                charstring_relative_line_to(charstring_context, stack[operand_index], stack[operand_index + 1])
            }

        case 0x07:
            // vlineto
            if stack_pointer < 1 {
                return false
            }
            for {
                if operand_index >= stack_pointer {
                    break
                }
                charstring_relative_line_to(charstring_context, 0, stack[operand_index])
                operand_index += 1
                if operand_index >= stack_pointer {
                    break
                }
                charstring_relative_line_to(charstring_context, stack[operand_index], 0)
                operand_index += 1
            }

        case 0x06:
            // hlineto
            if stack_pointer < 1 {
                return false
            }
            for {
                if operand_index >= stack_pointer {
                    break
                }
                charstring_relative_line_to(charstring_context, stack[operand_index], 0)
                operand_index += 1
                if operand_index >= stack_pointer {
                    break
                }
                charstring_relative_line_to(charstring_context, 0, stack[operand_index])
                operand_index += 1
            }

        case 0x1F:
            // hvcurveto
            if stack_pointer < 4 {
                return false
            }
            for {
                if operand_index + 3 >= stack_pointer {
                    break
                }
                charstring_relative_cubic_curve_to(charstring_context, stack[operand_index], 0, stack[operand_index + 1], stack[operand_index + 2], (stack_pointer - operand_index == 5) ? stack[operand_index + 4] : 0.0, stack[operand_index + 3])
                operand_index += 4
                if operand_index + 3 >= stack_pointer {
                    break
                }
                charstring_relative_cubic_curve_to(charstring_context, 0, stack[operand_index], stack[operand_index + 1], stack[operand_index + 2], stack[operand_index + 3], (stack_pointer - operand_index == 5) ? stack[operand_index + 4] : 0.0)
                operand_index += 4
            }

        case 0x1E:
            // vhcurveto
            if stack_pointer < 4 {
                return false
            }
            for {
                if operand_index + 3 >= stack_pointer {
                    break
                }
                charstring_relative_cubic_curve_to(charstring_context, 0, stack[operand_index], stack[operand_index + 1], stack[operand_index + 2], stack[operand_index + 3], (stack_pointer - operand_index == 5) ? stack[operand_index + 4] : 0.0)
                operand_index += 4
                if operand_index + 3 >= stack_pointer {
                    break
                }
                charstring_relative_cubic_curve_to(charstring_context, stack[operand_index], 0, stack[operand_index + 1], stack[operand_index + 2], (stack_pointer - operand_index == 5) ? stack[operand_index + 4] : 0.0, stack[operand_index + 3])
                operand_index += 4
            }

        case 0x08:
            // rrcurveto
            if stack_pointer < 6 {
                return false
            }
            for ; operand_index + 5 < stack_pointer; operand_index += 6 {
                charstring_relative_cubic_curve_to(charstring_context, stack[operand_index], stack[operand_index + 1], stack[operand_index + 2], stack[operand_index + 3], stack[operand_index + 4], stack[operand_index + 5])
            }

        case 0x18:
            // rcurveline
            if stack_pointer < 8 {
                return false
            }
            for ; operand_index + 5 < stack_pointer - 2; operand_index += 6 {
                charstring_relative_cubic_curve_to(charstring_context, stack[operand_index], stack[operand_index + 1], stack[operand_index + 2], stack[operand_index + 3], stack[operand_index + 4], stack[operand_index + 5])
            }
            if operand_index + 1 >= stack_pointer {
                return false
            }
            charstring_relative_line_to(charstring_context, stack[operand_index], stack[operand_index + 1])

        case 0x19:
            // rlinecurve
            if stack_pointer < 8 {
                return false
            }
            for ; operand_index + 1 < stack_pointer - 6; operand_index += 2 {
                charstring_relative_line_to(charstring_context, stack[operand_index], stack[operand_index + 1])
            }
            if operand_index + 5 >= stack_pointer {
                return false
            }
            charstring_relative_cubic_curve_to(charstring_context, stack[operand_index], stack[operand_index + 1], stack[operand_index + 2], stack[operand_index + 3], stack[operand_index + 4], stack[operand_index + 5])

        case 0x1A:
            // vvcurveto
            if stack_pointer < 4 {
                return false
            }
            skew: f32 = 0.0
            if (stack_pointer & 1) != 0 {
                skew = stack[operand_index]
                operand_index += 1
            }
            for ; operand_index + 3 < stack_pointer; operand_index += 4 {
                charstring_relative_cubic_curve_to(charstring_context, skew, stack[operand_index], stack[operand_index + 1], stack[operand_index + 2], 0.0, stack[operand_index + 3])
                skew = 0.0
            }

        case 0x1B:
            // hhcurveto
            if stack_pointer < 4 {
                return false
            }
            skew: f32 = 0.0
            if (stack_pointer & 1) != 0 {
                skew = stack[operand_index]
                operand_index += 1
            }
            for ; operand_index + 3 < stack_pointer; operand_index += 4 {
                charstring_relative_cubic_curve_to(charstring_context, stack[operand_index], skew, stack[operand_index + 1], stack[operand_index + 2], stack[operand_index + 3], 0.0)
                skew = 0.0
            }

        case 0x0A:
            // callsubr
            if !has_subroutines {
                if len(font_info.fdselect) > 0 {
                    subroutines = cid_get_glyph_subroutines(font_info, glyph_index)
                }
                has_subroutines = true
            }
            if stack_pointer < 1 {
                return false
            }
            stack_pointer -= 1
            subroutine_number := int(stack[stack_pointer])
            if subroutine_stack_height >= 10 {
                return false
            }
            subroutine_stack[subroutine_stack_height] = buffer
            subroutine_stack_height += 1
            buffer = get_subroutine(subroutines, subroutine_number)
            if len(buffer.data) == 0 {
                return false
            }
            buffer.cursor = 0
            clear_stack = false

        case 0x1D:
            // callgsubr
            if stack_pointer < 1 {
                return false
            }
            stack_pointer -= 1
            subroutine_number := int(stack[stack_pointer])
            if subroutine_stack_height >= 10 {
                return false
            }
            subroutine_stack[subroutine_stack_height] = buffer
            subroutine_stack_height += 1
            global_subroutines := CFF_Buffer {
                data   = font_info.gsubrs,
                cursor = 0,
            }
            buffer = get_subroutine(global_subroutines, subroutine_number)
            if len(buffer.data) == 0 {
                return false
            }
            buffer.cursor = 0
            clear_stack = false

        case 0x0B:
            // return
            if subroutine_stack_height <= 0 {
                return false
            }
            subroutine_stack_height -= 1
            buffer = subroutine_stack[subroutine_stack_height]
            clear_stack = false

        case 0x0E:
            // endchar
            charstring_close_shape(charstring_context)
            return true

        case 0x0C:
            // two-byte escape
            escape_opcode := int(cff_buffer_get_u8(&buffer))
            switch escape_opcode {
            case 0x22:
                // hflex
                if stack_pointer < 7 {
                    return false
                }
                charstring_relative_cubic_curve_to(charstring_context, stack[0], 0, stack[1], stack[2], stack[3], 0)
                charstring_relative_cubic_curve_to(charstring_context, stack[4], 0, stack[5], -stack[2], stack[6], 0)

            case 0x23:
                // flex
                if stack_pointer < 13 {
                    return false
                }
                charstring_relative_cubic_curve_to(charstring_context, stack[0], stack[1], stack[2], stack[3], stack[4], stack[5])
                charstring_relative_cubic_curve_to(charstring_context, stack[6], stack[7], stack[8], stack[9], stack[10], stack[11])

            case 0x24:
                // hflex1
                if stack_pointer < 9 {
                    return false
                }
                charstring_relative_cubic_curve_to(charstring_context, stack[0], stack[1], stack[2], stack[3], stack[4], 0)
                charstring_relative_cubic_curve_to(charstring_context, stack[5], 0, stack[6], stack[7], stack[8], -(stack[1] + stack[2] + stack[7]))

            case 0x25:
                // flex1
                if stack_pointer < 11 {
                    return false
                }
                delta_x := stack[0] + stack[2] + stack[4] + stack[6] + stack[8]
                delta_y := stack[1] + stack[3] + stack[5] + stack[7] + stack[9]
                final_delta_x := stack[10]
                final_delta_y := stack[10]
                if math.abs(delta_x) > math.abs(delta_y) {
                    final_delta_y = -delta_y
                } else {
                    final_delta_x = -delta_x
                }
                charstring_relative_cubic_curve_to(charstring_context, stack[0], stack[1], stack[2], stack[3], stack[4], stack[5])
                charstring_relative_cubic_curve_to(charstring_context, stack[6], stack[7], stack[8], stack[9], final_delta_x, final_delta_y)

            case:
                return false
            }

        case:
            if opcode != 255 && opcode != 28 && opcode < 32 {
                return false
            }

            operand_value: f32 = 0.0
            if opcode == 255 {
                operand_value = f32(cast(i32)cff_buffer_get_u32(&buffer)) / 65536.0
            } else {
                cff_buffer_skip(&buffer, -1)
                operand_value = f32(cff_read_integer(&buffer))
            }

            if stack_pointer >= len(stack) {
                return false
            }
            stack[stack_pointer] = operand_value
            stack_pointer += 1
            clear_stack = false
        }

        if clear_stack {
            stack_pointer = 0
        }
    }

    return false
}
