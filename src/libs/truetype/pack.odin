package truetype

/*
    Native Odin port of stb_truetype (v1.28).
    Font texture atlas baking and packing APIs (integrating with rect_pack).
*/

import rect_pack "../rect_pack"
import "core:math"
import "core:mem"

// =============================================================================
// Types
// =============================================================================

@(private = "file")
Packed_Glyph_Info :: struct {
    glyph_index: int,
    x0:          int,
    y0:          int,
    advance:     int,
}

// =============================================================================
// Packing Lifecycle & Configuration
// =============================================================================

pack_begin :: proc(pack_context: ^Pack_Context, pixels: []byte, width, height: int, stride_in_bytes := 0, padding := 1, allocator := context.allocator) -> bool {
    assert(pack_context != nil, "Pack_Context pointer must not be nil")
    assert(width > 0 && height > 0, "Dimensions must be positive")

    node_count := width - padding
    if node_count <= 0 {
        return false
    }

    nodes, allocation_error := make([]rect_pack.Node, node_count, allocator)
    if allocation_error != .None {
        return false
    }

    pack_context.pixels = pixels
    pack_context.width = width
    pack_context.height = height
    pack_context.stride_in_bytes = stride_in_bytes != 0 ? stride_in_bytes : width
    pack_context.padding = padding
    pack_context.skip_missing = false
    pack_context.horizontal_oversample = 1
    pack_context.vertical_oversample = 1
    pack_context.nodes = nodes
    pack_context.allocator = allocator

    rect_pack.init_target(&pack_context.packer, width - padding, height - padding, nodes)

    if len(pixels) > 0 {
        mem.zero_slice(pixels)
    }

    return true
}

pack_end :: proc(pack_context: ^Pack_Context) {
    if len(pack_context.nodes) > 0 {
        delete(pack_context.nodes, pack_context.allocator)
        pack_context.nodes = nil
    }
}

pack_set_oversampling :: proc(pack_context: ^Pack_Context, horizontal_oversample, vertical_oversample: uint) {
    MAXIMUM_OVERSAMPLE :: 8
    pack_context.horizontal_oversample = clamp(horizontal_oversample, 1, MAXIMUM_OVERSAMPLE)
    pack_context.vertical_oversample = clamp(vertical_oversample, 1, MAXIMUM_OVERSAMPLE)
}

pack_set_skip_missing_codepoints :: proc(pack_context: ^Pack_Context, skip: bool) {
    pack_context.skip_missing = skip
}

// =============================================================================
// Atlas Packing API
// =============================================================================

pack_font_ranges :: proc(pack_context: ^Pack_Context, font_data: []byte, font_index: int, ranges: []Pack_Range) -> bool {
    font_info: Font_Info
    offset := get_font_offset_for_index(font_data, font_index)
    if offset < 0 {
        return false
    }
    if !init_font(&font_info, font_data, offset) {
        return false
    }

    total_characters := 0
    for range in ranges {
        total_characters += get_range_character_count(range)
    }
    if total_characters == 0 {
        return true
    }

    rectangles, allocation_error := make([]rect_pack.Rectangle, total_characters, context.temp_allocator)
    if allocation_error != .None {
        return false
    }

    cached := make([]Packed_Glyph_Info, total_characters, context.temp_allocator)
    gathered_count := pack_font_ranges_gather_rectangles(pack_context, &font_info, ranges, rectangles, cached)
    pack_font_ranges_pack_rectangles(pack_context, rectangles[:gathered_count])

    return pack_font_ranges_render_into_rectangles(pack_context, &font_info, ranges, rectangles[:gathered_count], cached)
}

pack_font_range :: proc(pack_context: ^Pack_Context, font_data: []byte, font_index: int, font_size: f32, first_character: rune, character_count: int, character_data: []Packed_Character) -> bool {
    if character_count <= 0 || len(character_data) == 0 {
        return true
    }

    range := Pack_Range {
        font_size                        = font_size,
        first_unicode_codepoint_in_range = first_character,
        character_data_for_range         = character_data[:min(character_count, len(character_data))],
        horizontal_oversample            = u8(pack_context.horizontal_oversample),
        vertical_oversample              = u8(pack_context.vertical_oversample),
    }
    ranges := [1]Pack_Range{range}

    return pack_font_ranges(pack_context, font_data, font_index, ranges[:])
}

pack_font_ranges_gather_rectangles :: proc(pack_context: ^Pack_Context, font_info: ^Font_Info, ranges: []Pack_Range, rectangles: []rect_pack.Rectangle, cached_glyphs: []Packed_Glyph_Info = nil) -> int {
    rectangle_index := 0
    padding := pack_context.padding

    for &range in ranges {
        font_height := range.font_size
        scale := font_height > 0 ? scale_for_pixel_height(font_info, font_height) : scale_for_mapping_em_to_pixels(font_info, -font_height)
        horizontal_oversample := range.horizontal_oversample > 0 ? uint(range.horizontal_oversample) : pack_context.horizontal_oversample
        vertical_oversample := range.vertical_oversample > 0 ? uint(range.vertical_oversample) : pack_context.vertical_oversample

        character_count := get_range_character_count(range)

        for index in 0 ..< character_count {
            codepoint := get_codepoint_in_range(range, index)
            glyph_index := find_glyph_index(font_info, codepoint)

            if glyph_index == 0 && pack_context.skip_missing {
                rectangles[rectangle_index] = {
                    identifier = rectangle_index,
                    width      = 0,
                    height     = 0,
                }
                if cached_glyphs != nil {
                    cached_glyphs[rectangle_index] = {
                        glyph_index = 0,
                    }
                }
            } else {
                x0, y0, x1, y1, _ := get_glyph_bitmap_box_subpixel(font_info, glyph_index, scale * f32(horizontal_oversample), scale * f32(vertical_oversample), 0, 0)
                rectangles[rectangle_index] = {
                    identifier = rectangle_index,
                    width      = (x1 - x0) + padding + int(horizontal_oversample) - 1,
                    height     = (y1 - y0) + padding + int(vertical_oversample) - 1,
                }
                if cached_glyphs != nil {
                    advance, _ := get_glyph_horizontal_metrics(font_info, glyph_index)
                    cached_glyphs[rectangle_index] = {
                        glyph_index = glyph_index,
                        x0          = x0,
                        y0          = y0,
                        advance     = advance,
                    }
                }
            }

            rectangle_index += 1
        }
    }

    return rectangle_index
}

pack_font_ranges_pack_rectangles :: proc(pack_context: ^Pack_Context, rectangles: []rect_pack.Rectangle) -> bool {
    return rect_pack.pack_rectangles(&pack_context.packer, rectangles)
}

pack_font_ranges_render_into_rectangles :: proc(pack_context: ^Pack_Context, font_info: ^Font_Info, ranges: []Pack_Range, rectangles: []rect_pack.Rectangle, cached_glyphs: []Packed_Glyph_Info = nil) -> bool {
    rectangle_index := 0
    padding := pack_context.padding
    all_succeeded := true

    for &range in ranges {
        font_height := range.font_size
        scale := font_height > 0 ? scale_for_pixel_height(font_info, font_height) : scale_for_mapping_em_to_pixels(font_info, -font_height)
        horizontal_oversample := range.horizontal_oversample > 0 ? uint(range.horizontal_oversample) : pack_context.horizontal_oversample
        vertical_oversample := range.vertical_oversample > 0 ? uint(range.vertical_oversample) : pack_context.vertical_oversample

        reciprocal_horizontal := 1.0 / f32(horizontal_oversample)
        reciprocal_vertical := 1.0 / f32(vertical_oversample)
        subpixel_shift_x := oversample_shift(horizontal_oversample)
        subpixel_shift_y := oversample_shift(vertical_oversample)

        character_count := get_range_character_count(range)

        for index in 0 ..< character_count {
            rectangle := &rectangles[rectangle_index]
            packed_character := &range.character_data_for_range[index]

            glyph_index: int
            x0, y0: int
            advance: int

            if cached_glyphs != nil {
                cached_glyph := &cached_glyphs[rectangle_index]
                glyph_index = cached_glyph.glyph_index
                x0 = cached_glyph.x0
                y0 = cached_glyph.y0
                advance = cached_glyph.advance
            } else {
                codepoint := get_codepoint_in_range(range, index)
                glyph_index = find_glyph_index(font_info, codepoint)
                advance, _ = get_glyph_horizontal_metrics(font_info, glyph_index)
                x0, y0, _, _, _ = get_glyph_bitmap_box_subpixel(font_info, glyph_index, scale * f32(horizontal_oversample), scale * f32(vertical_oversample), 0, 0)
            }

            if rectangle.was_packed && rectangle.width > padding && rectangle.height > padding {
                packed_x := rectangle.x + padding
                packed_y := rectangle.y + padding
                packed_width := rectangle.width - padding
                packed_height := rectangle.height - padding

                glyph_output := pack_context.pixels[packed_y * pack_context.stride_in_bytes + packed_x:]
                render_width := packed_width - int(horizontal_oversample) + 1
                render_height := packed_height - int(vertical_oversample) + 1

                if render_width > 0 && render_height > 0 {
                    make_glyph_bitmap_at(font_info, glyph_output, render_width, render_height, pack_context.stride_in_bytes, scale * f32(horizontal_oversample), scale * f32(vertical_oversample), 0, 0, x0, y0, glyph_index)

                    if horizontal_oversample > 1 {
                        box_filter_horizontal(glyph_output, packed_width, packed_height, pack_context.stride_in_bytes, horizontal_oversample)
                    }
                    if vertical_oversample > 1 {
                        box_filter_vertical(glyph_output, packed_width, packed_height, pack_context.stride_in_bytes, vertical_oversample)
                    }
                }

                packed_character.x0 = u16(packed_x)
                packed_character.y0 = u16(packed_y)
                packed_character.x1 = u16(packed_x + packed_width)
                packed_character.y1 = u16(packed_y + packed_height)
                packed_character.x_advance = scale * f32(advance)
                packed_character.x_offset = f32(x0) * reciprocal_horizontal + subpixel_shift_x
                packed_character.y_offset = f32(y0) * reciprocal_vertical + subpixel_shift_y
                packed_character.x_offset_2 = (f32(x0) + f32(packed_width)) * reciprocal_horizontal + subpixel_shift_x
                packed_character.y_offset_2 = (f32(y0) + f32(packed_height)) * reciprocal_vertical + subpixel_shift_y

            } else if rectangle.was_packed {
                // Non-rendering or skipped glyph (such as space or empty .notdef)
                packed_character.x0 = 0
                packed_character.y0 = 0
                packed_character.x1 = 0
                packed_character.y1 = 0
                packed_character.x_advance = (glyph_index == 0 && pack_context.skip_missing) ? 0.0 : (scale * f32(advance))
                packed_character.x_offset = 0
                packed_character.y_offset = 0
                packed_character.x_offset_2 = 0
                packed_character.y_offset_2 = 0

            } else {
                all_succeeded = false
            }

            rectangle_index += 1
        }
    }

    return all_succeeded
}

get_packed_quad :: proc(character_data: []Packed_Character, atlas_width, atlas_height: int, character_index: int, align_to_integer := false) -> (x_position, y_position: f32, quad: Aligned_Quad) {
    if character_index < 0 || character_index >= len(character_data) {
        return 0, 0, {}
    }

    character := &character_data[character_index]
    inverse_width := 1.0 / f32(atlas_width)
    inverse_height := 1.0 / f32(atlas_height)

    if align_to_integer {
        aligned_x := math.floor(character.x_offset + 0.5)
        aligned_y := math.floor(character.y_offset + 0.5)
        quad.x0 = aligned_x
        quad.y0 = aligned_y
        quad.x1 = aligned_x + (character.x_offset_2 - character.x_offset)
        quad.y1 = aligned_y + (character.y_offset_2 - character.y_offset)
    } else {
        quad.x0 = character.x_offset
        quad.y0 = character.y_offset
        quad.x1 = character.x_offset_2
        quad.y1 = character.y_offset_2
    }

    quad.s0 = f32(character.x0) * inverse_width
    quad.t0 = f32(character.y0) * inverse_height
    quad.s1 = f32(character.x1) * inverse_width
    quad.t1 = f32(character.y1) * inverse_height

    x_position = character.x_advance
    y_position = 0

    return
}

// =============================================================================
// Simple Legacy Baking API
// =============================================================================

bake_font_bitmap :: proc(data: []byte, offset: int, pixel_height: f32, pixels: []byte, atlas_width, atlas_height: int, first_character: rune, character_data: []Baked_Character) -> bool {
    font_info: Font_Info
    if !init_font(&font_info, data, offset) {
        return false
    }

    if len(pixels) > 0 {
        mem.zero_slice(pixels)
    }

    scale := scale_for_pixel_height(&font_info, pixel_height)
    cursor_x, cursor_y := 1, 1
    bottom_y := 1

    for index in 0 ..< len(character_data) {
        codepoint := rune(int(first_character) + index)
        glyph_index := find_glyph_index(&font_info, codepoint)

        advance, _ := get_glyph_horizontal_metrics(&font_info, glyph_index)
        x0, y0, x1, y1, _ := get_glyph_bitmap_box(&font_info, glyph_index, scale, scale)
        glyph_width := x1 - x0
        glyph_height := y1 - y0

        if cursor_x + glyph_width + 1 >= atlas_width {
            cursor_y = bottom_y
            cursor_x = 1
        }
        if cursor_y + glyph_height + 1 >= atlas_height {
            return false
        }

        if glyph_width > 0 && glyph_height > 0 {
            output_slice := pixels[cursor_y * atlas_width + cursor_x:]
            make_glyph_bitmap(&font_info, output_slice, glyph_width, glyph_height, atlas_width, scale, scale, glyph_index)
        }

        baked := &character_data[index]
        baked.x0 = u16(cursor_x)
        baked.y0 = u16(cursor_y)
        baked.x1 = u16(cursor_x + glyph_width)
        baked.y1 = u16(cursor_y + glyph_height)
        baked.x_advance = scale * f32(advance)
        baked.x_offset = f32(x0)
        baked.y_offset = f32(y0)

        cursor_x += glyph_width + 1
        if cursor_y + glyph_height + 1 > bottom_y {
            bottom_y = cursor_y + glyph_height + 1
        }
    }

    return true
}

get_baked_quad :: proc(character_data: []Baked_Character, atlas_width, atlas_height: int, character_index: int, opengl_fill_rule := true) -> (x_position, y_position: f32, quad: Aligned_Quad) {
    if character_index < 0 || character_index >= len(character_data) {
        return 0, 0, {}
    }

    character := &character_data[character_index]
    inverse_width := 1.0 / f32(atlas_width)
    inverse_height := 1.0 / f32(atlas_height)

    direct3d_bias: f32 = opengl_fill_rule ? 0.0 : -0.5

    quad.x0 = math.floor(character.x_offset + direct3d_bias)
    quad.y0 = math.floor(character.y_offset + direct3d_bias)
    quad.x1 = math.floor(character.x_offset + f32(character.x1 - character.x0) + direct3d_bias)
    quad.y1 = math.floor(character.y_offset + f32(character.y1 - character.y0) + direct3d_bias)

    quad.s0 = f32(character.x0) * inverse_width
    quad.t0 = f32(character.y0) * inverse_height
    quad.s1 = f32(character.x1) * inverse_width
    quad.t1 = f32(character.y1) * inverse_height

    x_position = character.x_advance
    y_position = 0

    return
}

// =============================================================================
// Private Implementation Helpers
// =============================================================================

@(private = "file")
get_range_character_count :: proc(range: Pack_Range) -> int {
    if len(range.array_of_unicode_codepoints) > 0 {
        return len(range.array_of_unicode_codepoints)
    }

    return len(range.character_data_for_range)
}

@(private = "file")
get_codepoint_in_range :: proc(range: Pack_Range, index: int) -> rune {
    if len(range.array_of_unicode_codepoints) > 0 {
        return range.array_of_unicode_codepoints[index]
    }

    return rune(int(range.first_unicode_codepoint_in_range) + index)
}

@(private = "file")
oversample_shift :: proc(oversample_factor: uint) -> f32 {
    if oversample_factor <= 1 {
        return 0
    }

    return -f32(oversample_factor - 1) / (2.0 * f32(oversample_factor))
}

@(private = "file")
box_filter_horizontal :: proc(pixels: []byte, width, height, stride: int, kernel_width: uint) {
    if kernel_width <= 1 {
        return
    }

    kernel := int(kernel_width)

    for row in 0 ..< height {
        row_data := pixels[row * stride:row * stride + width]
        accumulator := 0
        for index in 0 ..< min(kernel, width) {
            accumulator += int(row_data[index])
        }

        for index in 0 ..< width {
            output_value := accumulator / kernel
            accumulator -= int(row_data[index])
            if index + kernel < width {
                accumulator += int(row_data[index + kernel])
            }
            row_data[index] = u8(output_value)
        }
    }
}

@(private = "file")
box_filter_vertical :: proc(pixels: []byte, width, height, stride: int, kernel_width: uint) {
    if kernel_width <= 1 {
        return
    }

    kernel := int(kernel_width)

    for column in 0 ..< width {
        accumulator := 0
        for row in 0 ..< min(kernel, height) {
            accumulator += int(pixels[row * stride + column])
        }

        for row in 0 ..< height {
            output_value := accumulator / kernel
            accumulator -= int(pixels[row * stride + column])
            if row + kernel < height {
                accumulator += int(pixels[(row + kernel) * stride + column])
            }
            pixels[row * stride + column] = u8(output_value)
        }
    }
}
