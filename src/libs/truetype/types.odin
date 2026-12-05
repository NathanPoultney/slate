package truetype

/*
    Native Odin port of stb_truetype (v1.28).
    Types and data structures for TrueType / OpenType font rendering and packing.
*/

import rect_pack "../rect_pack"
import "core:mem"

// =============================================================================
// Outline & Geometry Types
// =============================================================================

Vertex_Type :: enum u8 {
    Move  = 1,
    Line  = 2,
    Curve = 3, // Quadratic Bezier (TrueType)
    Cubic = 4, // Cubic Bezier (OpenType / CFF)
}

Vertex :: struct {
    x:                i16,
    y:                i16,
    control_x:        i16,
    control_y:        i16,
    second_control_x: i16,
    second_control_y: i16,
    type:             Vertex_Type,
}

Aligned_Quad :: struct {
    x0: f32,
    y0: f32,
    s0: f32,
    t0: f32,
    x1: f32,
    y1: f32,
    s1: f32,
    t1: f32,
}

// =============================================================================
// Atlas Baking & Packing Types
// =============================================================================

Baked_Character :: struct {
    x0:        u16,
    y0:        u16,
    x1:        u16,
    y1:        u16,
    x_offset:  f32,
    y_offset:  f32,
    x_advance: f32,
}

Packed_Character :: struct {
    x0:         u16,
    y0:         u16,
    x1:         u16,
    y1:         u16,
    x_offset:   f32,
    y_offset:   f32,
    x_advance:  f32,
    x_offset_2: f32,
    y_offset_2: f32,
}

Pack_Range :: struct {
    font_size:                        f32,
    first_unicode_codepoint_in_range: rune,
    array_of_unicode_codepoints:      []rune,
    character_data_for_range:         []Packed_Character,
    horizontal_oversample:            u8,
    vertical_oversample:              u8,
}

Pack_Context :: struct {
    pixels:                []byte,
    width:                 int,
    height:                int,
    stride_in_bytes:       int,
    padding:               int,
    skip_missing:          bool,
    horizontal_oversample: uint,
    vertical_oversample:   uint,
    packer:                rect_pack.Context,
    nodes:                 []rect_pack.Node,
    allocator:             mem.Allocator,
}

// =============================================================================
// Font & Metrics Types
// =============================================================================

Kerning_Entry :: struct {
    first_glyph:  int,
    second_glyph: int,
    advance:      int,
}

Font_Info :: struct {
    data:                []byte,
    font_start:          int,
    glyph_count:         int,

    // Table offsets from start of font data
    loca:                int,
    head:                int,
    glyf:                int,
    hhea:                int,
    hmtx:                int,
    vhea:                int,
    vmtx:                int,
    kern:                int,
    gpos:                int,
    svg:                 int,
    index_map:           int,
    index_to_loc_format: int,

    // OpenType / CFF tables
    cff:                 []byte,
    charstrings:         []byte,
    gsubrs:              []byte,
    subrs:               []byte,
    fontdicts:           []byte,
    fdselect:            []byte,
}
