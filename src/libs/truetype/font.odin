package truetype

/*
    Native Odin port of stb_truetype (v1.28).
    Font directory parsing, table lookup, and initialisation.
*/

// =============================================================================
// Big-Endian Binary Deserialisation Helpers
// =============================================================================

@(private)
read_u8 :: #force_inline proc(data: []byte, offset: int) -> u8 {
    if offset < 0 || offset >= len(data) {
        return 0
    }

    return data[offset]
}

@(private)
read_i8 :: #force_inline proc(data: []byte, offset: int) -> i8 {
    return cast(i8)read_u8(data, offset)
}

@(private)
read_u16 :: #force_inline proc(data: []byte, offset: int) -> u16 {
    if offset < 0 || offset + 1 >= len(data) {
        return 0
    }

    return (u16(data[offset]) << 8) | u16(data[offset + 1])
}

@(private)
read_i16 :: #force_inline proc(data: []byte, offset: int) -> i16 {
    return cast(i16)read_u16(data, offset)
}

@(private)
read_u32 :: #force_inline proc(data: []byte, offset: int) -> u32 {
    if offset < 0 || offset + 3 >= len(data) {
        return 0
    }

    return (u32(data[offset]) << 24) | (u32(data[offset + 1]) << 16) | (u32(data[offset + 2]) << 8) | u32(data[offset + 3])
}

@(private)
read_i32 :: #force_inline proc(data: []byte, offset: int) -> i32 {
    return cast(i32)read_u32(data, offset)
}

@(private)
tag_match_bytes :: proc(data: []byte, offset: int, byte_0, byte_1, byte_2, byte_3: byte) -> bool {
    if offset < 0 || offset + 3 >= len(data) {
        return false
    }

    return data[offset] == byte_0 && data[offset + 1] == byte_1 && data[offset + 2] == byte_2 && data[offset + 3] == byte_3
}

@(private)
tag_match :: proc(data: []byte, offset: int, tag: string) -> bool {
    if len(tag) != 4 || offset < 0 || offset + 3 >= len(data) {
        return false
    }

    return data[offset] == tag[0] && data[offset + 1] == tag[1] && data[offset + 2] == tag[2] && data[offset + 3] == tag[3]
}

// =============================================================================
// Font Discovery & Initialisation
// =============================================================================

is_font :: proc(data: []byte, offset: int = 0) -> bool {
    if tag_match_bytes(data, offset, '1', 0, 0, 0) {
        return true // TrueType 1
    }
    if tag_match(data, offset, "typ1") {
        return true // TrueType with Type 1
    }
    if tag_match(data, offset, "OTTO") {
        return true // OpenType with CFF
    }
    if tag_match_bytes(data, offset, 0, 1, 0, 0) {
        return true // OpenType 1.0
    }
    if tag_match(data, offset, "true") {
        return true // Apple TrueType
    }

    return false
}

find_table :: proc(data: []byte, font_start: int, tag: string) -> int {
    table_count := int(read_u16(data, font_start + 4))
    table_directory := font_start + 12

    for index in 0 ..< table_count {
        location := table_directory + 16 * index
        if tag_match(data, location, tag) {
            return int(read_u32(data, location + 8))
        }
    }

    return 0
}

get_number_of_fonts :: proc(data: []byte) -> int {
    if is_font(data) {
        return 1
    }

    if tag_match(data, 0, "ttcf") {
        version := read_u32(data, 4)
        if version == 0x00010000 || version == 0x00020000 {
            return int(read_i32(data, 8))
        }
    }

    return 0
}

get_font_offset_for_index :: proc(data: []byte, index: int) -> int {
    if is_font(data) {
        return index == 0 ? 0 : -1
    }

    if tag_match(data, 0, "ttcf") {
        version := read_u32(data, 4)
        if version == 0x00010000 || version == 0x00020000 {
            font_count := int(read_i32(data, 8))
            if index < 0 || index >= font_count {
                return -1
            }

            return int(read_u32(data, 12 + index * 4))
        }
    }

    return -1
}

init_font :: proc(font_info: ^Font_Info, data: []byte, offset: int = 0) -> bool {
    assert(font_info != nil, "Font_Info pointer must not be nil")

    font_info^ = {}
    font_info.data = data
    font_info.font_start = offset

    cmap := find_table(data, offset, "cmap")
    font_info.loca = find_table(data, offset, "loca")
    font_info.head = find_table(data, offset, "head")
    font_info.glyf = find_table(data, offset, "glyf")
    font_info.hhea = find_table(data, offset, "hhea")
    font_info.hmtx = find_table(data, offset, "hmtx")
    font_info.vhea = find_table(data, offset, "vhea")
    font_info.vmtx = find_table(data, offset, "vmtx")
    font_info.kern = find_table(data, offset, "kern")
    font_info.gpos = find_table(data, offset, "GPOS")

    if cmap == 0 || font_info.head == 0 || font_info.hhea == 0 || font_info.hmtx == 0 {
        return false
    }

    if font_info.glyf != 0 {
        if font_info.loca == 0 {
            return false
        }
    } else {
        cff_table := find_table(data, offset, "CFF ")
        if cff_table == 0 {
            return false
        }

        if !init_cff(font_info, cff_table) {
            return false
        }
    }

    maxp := find_table(data, offset, "maxp")
    if maxp != 0 {
        font_info.glyph_count = int(read_u16(data, maxp + 4))
    } else {
        font_info.glyph_count = 0xFFFF
    }

    svg_table := find_table(data, offset, "SVG ")
    if svg_table != 0 && svg_table + 6 <= len(data) {
        svg_document_list_offset := int(read_u32(data, svg_table + 2))
        font_info.svg = svg_table + svg_document_list_offset
    } else {
        font_info.svg = 0
    }

    // Discover the best cmap encoding table
    table_count := int(read_u16(data, cmap + 2))
    symbol_map := 0

    PLATFORM_UNICODE :: 0
    PLATFORM_MICROSOFT :: 3

    MICROSOFT_ENCODING_SYMBOL :: 0
    MICROSOFT_ENCODING_UNICODE_BMP :: 1
    MICROSOFT_ENCODING_UNICODE_FULL :: 10

    for index in 0 ..< table_count {
        record_offset := cmap + 4 + 8 * index
        platform_identifier := read_u16(data, record_offset)
        encoding_identifier := read_u16(data, record_offset + 2)
        subtable_offset := int(read_u32(data, record_offset + 4))

        switch platform_identifier {
        case PLATFORM_MICROSOFT:
            switch encoding_identifier {
            case MICROSOFT_ENCODING_UNICODE_BMP, MICROSOFT_ENCODING_UNICODE_FULL:
                font_info.index_map = cmap + subtable_offset
            case MICROSOFT_ENCODING_SYMBOL:
                symbol_map = cmap + subtable_offset
            }

        case PLATFORM_UNICODE:
            font_info.index_map = cmap + subtable_offset
        }
    }

    if font_info.index_map == 0 {
        font_info.index_map = symbol_map
    }

    if font_info.index_map == 0 {
        return false
    }

    font_info.index_to_loc_format = int(read_u16(data, font_info.head + 50))

    return true
}

// =============================================================================
// SVG Table Extraction
// =============================================================================

get_glyph_svg :: proc(font_info: ^Font_Info, glyph_index: int) -> (svg_document: []byte, found: bool) {
    if font_info.svg <= 0 || font_info.svg + 2 > len(font_info.data) {
        return nil, false
    }

    svg_document_list := font_info.data[font_info.svg:]
    entry_count := int(read_u16(svg_document_list, 0))

    for index in 0 ..< entry_count {
        entry_offset := 2 + 12 * index
        if entry_offset + 12 > len(svg_document_list) {
            break
        }

        start_glyph := int(read_u16(svg_document_list, entry_offset))
        end_glyph := int(read_u16(svg_document_list, entry_offset + 2))
        if glyph_index >= start_glyph && glyph_index <= end_glyph {
            document_offset := int(read_u32(svg_document_list, entry_offset + 4))
            document_length := int(read_u32(svg_document_list, entry_offset + 8))
            data_start := font_info.svg + document_offset

            if data_start + document_length <= len(font_info.data) {
                return font_info.data[data_start:data_start + document_length], true
            }
        }
    }

    return nil, false
}

get_codepoint_svg :: proc(font_info: ^Font_Info, codepoint: rune) -> (svg_document: []byte, found: bool) {
    glyph_index := find_glyph_index(font_info, codepoint)

    return get_glyph_svg(font_info, glyph_index)
}
