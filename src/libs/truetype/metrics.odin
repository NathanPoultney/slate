package truetype

/*
    Native Odin port of stb_truetype (v1.28).
    Font and glyph metrics, kerning ('kern' and 'GPOS'), and scaling factors.
*/

// =============================================================================
// Scaling Factors
// =============================================================================

scale_for_pixel_height :: proc(font_info: ^Font_Info, pixels: f32) -> f32 {
    font_height := int(read_i16(font_info.data, font_info.hhea + 4)) - int(read_i16(font_info.data, font_info.hhea + 6))
    if font_height == 0 {
        return 0.0
    }

    return pixels / f32(font_height)
}

scale_for_pixel_width :: proc(font_info: ^Font_Info, pixels: f32) -> f32 {
    font_width := int(read_i16(font_info.data, font_info.hhea + 10)) - int(read_i16(font_info.data, font_info.hhea + 12))
    if font_width == 0 {
        return 0.0
    }

    return pixels / f32(font_width)
}

scale_for_mapping_em_to_pixels :: proc(font_info: ^Font_Info, pixels: f32) -> f32 {
    units_per_em := int(read_u16(font_info.data, font_info.head + 18))
    if units_per_em == 0 {
        return 0.0
    }

    return pixels / f32(units_per_em)
}

// =============================================================================
// Font-Wide Metrics
// =============================================================================

get_font_vertical_metrics :: proc(font_info: ^Font_Info) -> (ascent, descent, line_gap: int) {
    ascent = int(read_i16(font_info.data, font_info.hhea + 4))
    descent = int(read_i16(font_info.data, font_info.hhea + 6))
    line_gap = int(read_i16(font_info.data, font_info.hhea + 8))

    return
}

get_font_vertical_metrics_os2 :: proc(font_info: ^Font_Info) -> (typo_ascent, typo_descent, typo_line_gap: int, found: bool) {
    table_offset := find_table(font_info.data, font_info.font_start, "OS/2")
    if table_offset == 0 {
        return 0, 0, 0, false
    }

    typo_ascent = int(read_i16(font_info.data, table_offset + 68))
    typo_descent = int(read_i16(font_info.data, table_offset + 70))
    typo_line_gap = int(read_i16(font_info.data, table_offset + 72))

    return typo_ascent, typo_descent, typo_line_gap, true
}

get_font_bounding_box :: proc(font_info: ^Font_Info) -> (x0, y0, x1, y1: int) {
    x0 = int(read_i16(font_info.data, font_info.head + 36))
    y0 = int(read_i16(font_info.data, font_info.head + 38))
    x1 = int(read_i16(font_info.data, font_info.head + 40))
    y1 = int(read_i16(font_info.data, font_info.head + 42))

    return
}

get_font_underline_metrics :: proc(font_info: ^Font_Info) -> (position, thickness: int, found: bool) {
    table_offset := find_table(font_info.data, font_info.font_start, "post")
    if table_offset == 0 {
        return 0, 0, false
    }

    position = int(read_i16(font_info.data, table_offset + 8))
    thickness = int(read_i16(font_info.data, table_offset + 10))

    return position, thickness, true
}

// =============================================================================
// Glyph & Codepoint Metrics
// =============================================================================

get_glyph_horizontal_metrics :: proc(font_info: ^Font_Info, glyph_index: int) -> (advance_width, left_side_bearing: int) {
    long_horizontal_metric_count := int(read_u16(font_info.data, font_info.hhea + 34))

    if glyph_index < long_horizontal_metric_count {
        advance_width = int(read_i16(font_info.data, font_info.hmtx + 4 * glyph_index))
        left_side_bearing = int(read_i16(font_info.data, font_info.hmtx + 4 * glyph_index + 2))
    } else {
        advance_width = int(read_i16(font_info.data, font_info.hmtx + 4 * (long_horizontal_metric_count - 1)))
        left_side_bearing = int(read_i16(font_info.data, font_info.hmtx + 4 * long_horizontal_metric_count + 2 * (glyph_index - long_horizontal_metric_count)))
    }

    return
}

get_codepoint_horizontal_metrics :: proc(font_info: ^Font_Info, codepoint: rune) -> (advance_width, left_side_bearing: int) {
    glyph_index := find_glyph_index(font_info, codepoint)

    return get_glyph_horizontal_metrics(font_info, glyph_index)
}

get_glyph_vertical_metrics :: proc(font_info: ^Font_Info, glyph_index: int) -> (advance_height, top_side_bearing: int) {
    if font_info.vmtx != 0 {
        advance_height = int(read_i16(font_info.data, font_info.vmtx + 4 * glyph_index))
        top_side_bearing = int(read_i16(font_info.data, font_info.vmtx + 4 * glyph_index + 2))
    }

    return
}

get_codepoint_vertical_metrics :: proc(font_info: ^Font_Info, codepoint: rune) -> (advance_height, top_side_bearing: int) {
    glyph_index := find_glyph_index(font_info, codepoint)

    return get_glyph_vertical_metrics(font_info, glyph_index)
}

get_glyph_box :: proc(font_info: ^Font_Info, glyph_index: int) -> (x0, y0, x1, y1: int, found: bool) {
    if len(font_info.cff) > 0 {
        return get_glyph_box_cff(font_info, glyph_index)
    }

    glyph_offset := get_glyf_offset(font_info, glyph_index)
    if glyph_offset < 0 {
        return 0, 0, 0, 0, false
    }

    x0 = int(read_i16(font_info.data, glyph_offset + 2))
    y0 = int(read_i16(font_info.data, glyph_offset + 4))
    x1 = int(read_i16(font_info.data, glyph_offset + 6))
    y1 = int(read_i16(font_info.data, glyph_offset + 8))

    return x0, y0, x1, y1, true
}

get_codepoint_box :: proc(font_info: ^Font_Info, codepoint: rune) -> (x0, y0, x1, y1: int, found: bool) {
    glyph_index := find_glyph_index(font_info, codepoint)

    return get_glyph_box(font_info, glyph_index)
}

is_glyph_empty :: proc(font_info: ^Font_Info, glyph_index: int) -> bool {
    if len(font_info.cff) > 0 {
        _, _, _, _, found := get_glyph_box_cff(font_info, glyph_index)
        return !found
    }

    glyph_offset := get_glyf_offset(font_info, glyph_index)
    if glyph_offset < 0 {
        return true
    }

    contour_count := read_i16(font_info.data, glyph_offset)

    return contour_count == 0
}

// =============================================================================
// Kerning Lookup ('kern' & 'GPOS')
// =============================================================================

get_kerning_table_length :: proc(font_info: ^Font_Info) -> int {
    if font_info.kern == 0 {
        return 0
    }

    data := font_info.data
    kern := font_info.kern
    if kern + 12 > len(data) {
        return 0
    }
    if read_u16(data, kern + 2) < 1 {
        return 0
    }
    if read_u16(data, kern + 8) != 1 {
        return 0
    }

    return int(read_u16(data, kern + 10))
}

get_kerning_table_slice :: proc(font_info: ^Font_Info, table: []Kerning_Entry) -> int {
    if font_info.kern == 0 {
        return 0
    }

    data := font_info.data
    kern := font_info.kern
    if kern + 18 > len(data) {
        return 0
    }
    if read_u16(data, kern + 2) < 1 {
        return 0
    }
    if read_u16(data, kern + 8) != 1 {
        return 0
    }

    entry_count := min(int(read_u16(data, kern + 10)), len(table))

    for index in 0 ..< entry_count {
        entry_offset := kern + 18 + index * 6
        if entry_offset + 6 > len(data) {
            return index
        }

        table[index].first_glyph = int(read_u16(data, entry_offset))
        table[index].second_glyph = int(read_u16(data, entry_offset + 2))
        table[index].advance = int(read_i16(data, entry_offset + 4))
    }

    return entry_count
}

get_kerning_table_raw :: proc(font_info: ^Font_Info, table: [^]Kerning_Entry, table_length: int) -> int {
    if table == nil || table_length <= 0 {
        return 0
    }

    return get_kerning_table_slice(font_info, table[:table_length])
}

get_kerning_table :: proc {
    get_kerning_table_slice,
    get_kerning_table_raw,
}

get_glyph_kerning_advance :: proc(font_info: ^Font_Info, first_glyph, second_glyph: int) -> int {
    x_advance := 0

    if font_info.gpos != 0 {
        x_advance = get_glyph_gpos_advance(font_info, first_glyph, second_glyph)
    }

    if font_info.kern != 0 && x_advance == 0 {
        x_advance = get_glyph_kern_table_advance(font_info, first_glyph, second_glyph)
    }

    return x_advance
}

get_codepoint_kerning_advance :: proc(font_info: ^Font_Info, first_character, second_character: rune) -> int {
    if font_info.kern == 0 && font_info.gpos == 0 {
        return 0
    }

    first_glyph := find_glyph_index(font_info, first_character)
    second_glyph := find_glyph_index(font_info, second_character)

    return get_glyph_kerning_advance(font_info, first_glyph, second_glyph)
}

// =============================================================================
// Private Implementation Helpers
// =============================================================================

@(private = "file")
get_glyph_kern_table_advance :: proc(font_info: ^Font_Info, first_glyph, second_glyph: int) -> int {
    data := font_info.data
    kern := font_info.kern
    if kern == 0 {
        return 0
    }

    table_count := int(read_u16(data, kern + 2))
    if table_count < 1 {
        return 0
    }

    if read_u16(data, kern + 8) != 1 {
        return 0
    }

    low_index := 0
    high_index := int(read_u16(data, kern + 10)) - 1
    needle := (u32(first_glyph) << 16) | u32(u16(second_glyph))

    for low_index <= high_index {
        middle_index := (low_index + high_index) >> 1
        candidate := read_u32(data, kern + 18 + middle_index * 6)
        if needle < candidate {
            high_index = middle_index - 1
        } else if needle > candidate {
            low_index = middle_index + 1
        } else {
            return int(read_i16(data, kern + 22 + middle_index * 6))
        }
    }

    return 0
}

@(private = "file")
get_glyph_gpos_advance :: proc(font_info: ^Font_Info, first_glyph, second_glyph: int) -> int {
    data := font_info.data
    gpos := font_info.gpos
    if gpos == 0 {
        return 0
    }

    if read_u16(data, gpos) != 1 {
        return 0
    }
    if read_u16(data, gpos + 2) > 1 {
        return 0
    }

    lookup_list_offset := int(read_u16(data, gpos + 8))
    lookup_list := gpos + lookup_list_offset
    lookup_count := int(read_u16(data, lookup_list))

    for lookup_index in 0 ..< lookup_count {
        lookup_offset := int(read_u16(data, lookup_list + 2 + 2 * lookup_index))
        lookup_table := lookup_list + lookup_offset

        lookup_type := read_u16(data, lookup_table)
        subtable_count := int(read_u16(data, lookup_table + 4))

        if lookup_type != 2 && lookup_type != 9 {
            continue
        }

        for subtable_index in 0 ..< subtable_count {
            subtable_offset := int(read_u16(data, lookup_table + 6 + 2 * subtable_index))
            table := lookup_table + subtable_offset

            if lookup_type == 9 {
                if read_u16(data, table) != 1 || read_u16(data, table + 2) != 2 {
                    continue
                }
                table += int(read_u32(data, table + 4))
            }

            position_format := read_u16(data, table)
            coverage_offset := int(read_u16(data, table + 2))
            coverage_index := get_coverage_index(data, table + coverage_offset, first_glyph)
            if coverage_index == -1 {
                continue
            }

            value_format_1 := read_u16(data, table + 4)
            value_format_2 := read_u16(data, table + 6)
            if (value_format_1 == 4 || value_format_1 == 68) && value_format_2 == 0 {
                pair_size := (value_format_1 == 68) ? 4 : 2

                if position_format == 1 {
                    pair_set_count := int(read_u16(data, table + 8))
                    if coverage_index >= pair_set_count {
                        return 0
                    }

                    pair_position_offset := int(read_u16(data, table + 10 + 2 * coverage_index))
                    pair_value_table := table + pair_position_offset
                    pair_count := int(read_u16(data, pair_value_table))
                    pair_array := pair_value_table + 2

                    low_index := 0
                    high_index := pair_count - 1
                    for low_index <= high_index {
                        middle_index := (low_index + high_index) >> 1
                        entry := pair_array + (2 + pair_size) * middle_index
                        candidate_glyph := int(read_u16(data, entry))

                        if second_glyph < candidate_glyph {
                            high_index = middle_index - 1
                        } else if second_glyph > candidate_glyph {
                            low_index = middle_index + 1
                        } else {
                            return int(read_i16(data, entry + 2))
                        }
                    }
                } else if position_format == 2 {
                    class_1_offset := int(read_u16(data, table + 8))
                    class_2_offset := int(read_u16(data, table + 10))
                    first_glyph_class := get_glyph_class(data, table + class_1_offset, first_glyph)
                    second_glyph_class := get_glyph_class(data, table + class_2_offset, second_glyph)

                    class_1_count := int(read_u16(data, table + 12))
                    class_2_count := int(read_u16(data, table + 14))

                    if first_glyph_class < 0 || first_glyph_class >= class_1_count {
                        return 0
                    }
                    if second_glyph_class < 0 || second_glyph_class >= class_2_count {
                        return 0
                    }

                    records := table + 16
                    entry := records + pair_size * (first_glyph_class * class_2_count + second_glyph_class)

                    return int(read_i16(data, entry))
                }
            }
        }
    }

    return 0
}

@(private = "file")
get_coverage_index :: proc(data: []byte, table: int, glyph_index: int) -> int {
    coverage_format := read_u16(data, table)

    switch coverage_format {
    case 1:
        glyph_count := int(read_u16(data, table + 2))
        low_index := 0
        high_index := glyph_count - 1

        for low_index <= high_index {
            middle_index := (low_index + high_index) >> 1
            candidate_glyph := int(read_u16(data, table + 4 + 2 * middle_index))
            if glyph_index < candidate_glyph {
                high_index = middle_index - 1
            } else if glyph_index > candidate_glyph {
                low_index = middle_index + 1
            } else {
                return middle_index
            }
        }

    case 2:
        range_count := int(read_u16(data, table + 2))
        low_index := 0
        high_index := range_count - 1

        for low_index <= high_index {
            middle_index := (low_index + high_index) >> 1
            record := table + 4 + 6 * middle_index
            start_glyph := int(read_u16(data, record))
            end_glyph := int(read_u16(data, record + 2))

            if glyph_index < start_glyph {
                high_index = middle_index - 1
            } else if glyph_index > end_glyph {
                low_index = middle_index + 1
            } else {
                start_coverage_index := int(read_u16(data, record + 4))
                return start_coverage_index + glyph_index - start_glyph
            }
        }
    }

    return -1
}

@(private = "file")
get_glyph_class :: proc(data: []byte, table: int, glyph_index: int) -> int {
    class_format := read_u16(data, table)

    switch class_format {
    case 1:
        start_glyph := int(read_u16(data, table + 2))
        glyph_count := int(read_u16(data, table + 4))
        if glyph_index >= start_glyph && glyph_index < start_glyph + glyph_count {
            return int(read_u16(data, table + 6 + 2 * (glyph_index - start_glyph)))
        }

    case 2:
        range_count := int(read_u16(data, table + 2))
        low_index := 0
        high_index := range_count - 1

        for low_index <= high_index {
            middle_index := (low_index + high_index) >> 1
            record := table + 4 + 6 * middle_index
            start_glyph := int(read_u16(data, record))
            end_glyph := int(read_u16(data, record + 2))

            if glyph_index < start_glyph {
                high_index = middle_index - 1
            } else if glyph_index > end_glyph {
                low_index = middle_index + 1
            } else {
                return int(read_u16(data, record + 4))
            }
        }
    }

    return 0
}
