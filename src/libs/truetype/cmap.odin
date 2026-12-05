package truetype

/*
    Native Odin port of stb_truetype (v1.28).
    Character map (cmap) lookup mapping Unicode codepoints to glyph indices.
*/

// =============================================================================
// Codepoint Lookup
// =============================================================================

find_glyph_index :: proc(font_info: ^Font_Info, unicode_codepoint: rune) -> int {
    data := font_info.data
    index_map := font_info.index_map
    if index_map == 0 {
        return 0
    }

    subtable_format := read_u16(data, index_map + 0)
    codepoint := u32(unicode_codepoint)

    switch subtable_format {
    case 0:
        // Format 0: Byte encoding table (Apple)
        byte_count := int(read_u16(data, index_map + 2))
        if int(codepoint) < byte_count - 6 {
            return int(read_u8(data, index_map + 6 + int(codepoint)))
        }

        return 0

    case 6:
        // Format 6: Trimmed table mapping
        first_codepoint := u32(read_u16(data, index_map + 6))
        entry_count := u32(read_u16(data, index_map + 8))
        if codepoint >= first_codepoint && codepoint < first_codepoint + entry_count {
            return int(read_u16(data, index_map + 10 + int(codepoint - first_codepoint) * 2))
        }

        return 0

    case 4:
        // Format 4: Segment mapping to delta values (standard Windows TrueType)
        if codepoint > 0xFFFF {
            return 0
        }

        segment_count := int(read_u16(data, index_map + 6)) >> 1
        search_range := int(read_u16(data, index_map + 8)) >> 1
        entry_selector := int(read_u16(data, index_map + 10))
        range_shift := int(read_u16(data, index_map + 12)) >> 1

        end_count_offset := index_map + 14
        search_offset := end_count_offset

        if codepoint >= u32(read_u16(data, search_offset + range_shift * 2)) {
            search_offset += range_shift * 2
        }

        search_offset -= 2
        for entry_selector > 0 {
            search_range >>= 1
            end_code := u32(read_u16(data, search_offset + search_range * 2))
            if codepoint > end_code {
                search_offset += search_range * 2
            }
            entry_selector -= 1
        }
        search_offset += 2

        segment_index := (search_offset - end_count_offset) >> 1
        start_codepoint := u32(read_u16(data, index_map + 14 + segment_count * 2 + 2 + 2 * segment_index))
        end_codepoint := u32(read_u16(data, end_count_offset + 2 * segment_index))

        if codepoint < start_codepoint || codepoint > end_codepoint {
            return 0
        }

        id_range_offset := int(read_u16(data, index_map + 14 + segment_count * 6 + 2 + 2 * segment_index))
        id_delta := int(read_i16(data, index_map + 14 + segment_count * 4 + 2 + 2 * segment_index))

        if id_range_offset == 0 {
            return int(u16(int(codepoint) + id_delta))
        }

        glyph_address := id_range_offset + int(codepoint - start_codepoint) * 2 + index_map + 14 + segment_count * 6 + 2 + 2 * segment_index
        glyph_index := int(read_u16(data, glyph_address))
        if glyph_index != 0 {
            glyph_index = int(u16(glyph_index + id_delta))
        }

        return glyph_index

    case 12, 13:
        // Format 12 & 13: Segmented coverage for full 32-bit Unicode
        group_count := int(read_u32(data, index_map + 12))
        low_index := 0
        high_index := group_count

        for low_index < high_index {
            middle_index := low_index + ((high_index - low_index) >> 1)
            group_offset := index_map + 16 + middle_index * 12
            start_codepoint := read_u32(data, group_offset)
            end_codepoint := read_u32(data, group_offset + 4)

            if codepoint < start_codepoint {
                high_index = middle_index
            } else if codepoint > end_codepoint {
                low_index = middle_index + 1
            } else {
                start_glyph := int(read_u32(data, group_offset + 8))
                if subtable_format == 12 {
                    return start_glyph + int(codepoint - start_codepoint)
                }

                // Format 13 maps entire range to a constant glyph
                return start_glyph
            }
        }

        return 0
    }

    return 0
}
