package slate

import "core:math"
import "core:strconv"
import "core:strings"

// =============================================================================
// Constants
// =============================================================================

BLANK :: Colour{0, 0, 0, 0}
WHITE :: Colour{255, 255, 255, 255}
BLACK :: Colour{0, 0, 0, 255}
RED :: Colour{255, 0, 0, 255}
GREEN :: Colour{0, 255, 0, 255}
BLUE :: Colour{0, 0, 255, 255}
YELLOW :: Colour{253, 249, 0, 255}
ORANGE :: Colour{255, 161, 0, 255}
PURPLE :: Colour{200, 122, 255, 255}
GREY :: Colour{130, 130, 130, 255}
LIGHT_GREY :: Colour{200, 200, 200, 255}
DARK_GREY :: Colour{80, 80, 80, 255}
GOLD :: Colour{255, 203, 0, 255}
PINK :: Colour{255, 109, 194, 255}

CORNFLOWER_BLUE :: Colour{100, 149, 237, 255}
FUCHSIA :: Colour{255, 0, 220, 255}

SLATE :: Colour{118, 136, 153, 255}
LIGHT_SLATE :: Colour{174, 183, 194, 255}
DARK_SLATE :: Colour{71, 81, 91, 255}

// =============================================================================
// Colour Manipulation
// =============================================================================

fade :: #force_inline proc(colour: Colour, alpha: f32) -> Colour {
    result := colour
    result.a = u8(clamp(alpha, 0.0, 1.0) * 255.0 + 0.5)

    return result
}

colour_lerp :: #force_inline proc(start_colour, end_colour: Colour, blend_factor: f32) -> Colour {
    progress := clamp(blend_factor, 0.0, 1.0)
    remaining := 1.0 - progress

    return Colour {
        u8(f32(start_colour.r) * remaining + f32(end_colour.r) * progress + 0.5),
        u8(f32(start_colour.g) * remaining + f32(end_colour.g) * progress + 0.5),
        u8(f32(start_colour.b) * remaining + f32(end_colour.b) * progress + 0.5),
        u8(f32(start_colour.a) * remaining + f32(end_colour.a) * progress + 0.5),
    }
}

colour_to_u32 :: #force_inline proc(colour: Colour) -> u32 {
    return (u32(colour.r) << 24) | (u32(colour.g) << 16) | (u32(colour.b) << 8) | u32(colour.a)
}

colour_from_u32 :: #force_inline proc(value: u32) -> Colour {
    return Colour{u8((value >> 24) & 0xFF), u8((value >> 16) & 0xFF), u8((value >> 8) & 0xFF), u8(value & 0xFF)}
}

// =============================================================================
// Parsing & Colour Space Conversion
// =============================================================================

parse_colour :: proc(colour_string: string, fallback: Colour = WHITE) -> (Colour, bool) {
    trimmed_string := strings.trim_space(colour_string)
    if len(trimmed_string) == 0 {
        return fallback, false
    }

    if trimmed_string[0] == '#' {
        hex_digits := trimmed_string[1:]
        numeric_value, parse_success := strconv.parse_u64_of_base(hex_digits, 16)
        if !parse_success {
            return fallback, false
        }

        switch len(hex_digits) {
        case 3:
            red := u8((numeric_value >> 8) & 0xF) * 17
            green := u8((numeric_value >> 4) & 0xF) * 17
            blue := u8(numeric_value & 0xF) * 17

            return Colour{red, green, blue, 255}, true

        case 4:
            red := u8((numeric_value >> 12) & 0xF) * 17
            green := u8((numeric_value >> 8) & 0xF) * 17
            blue := u8((numeric_value >> 4) & 0xF) * 17
            alpha := u8(numeric_value & 0xF) * 17

            return Colour{red, green, blue, alpha}, true

        case 6:
            red := u8((numeric_value >> 16) & 0xFF)
            green := u8((numeric_value >> 8) & 0xFF)
            blue := u8(numeric_value & 0xFF)

            return Colour{red, green, blue, 255}, true

        case 8:
            red := u8((numeric_value >> 24) & 0xFF)
            green := u8((numeric_value >> 16) & 0xFF)
            blue := u8((numeric_value >> 8) & 0xFF)
            alpha := u8(numeric_value & 0xFF)

            return Colour{red, green, blue, alpha}, true
        }

        return fallback, false
    }

    colour_name_buffer: [32]u8
    if len(trimmed_string) < len(colour_name_buffer) {
        ascii_to_lower_bytes(colour_name_buffer[:len(trimmed_string)], trimmed_string)
        normalised_colour_name := string(colour_name_buffer[:len(trimmed_string)])

        switch normalised_colour_name {
        case "white":
            return WHITE, true
        case "black":
            return BLACK, true
        case "red":
            return RED, true
        case "green":
            return GREEN, true
        case "blue":
            return BLUE, true
        case "yellow":
            return YELLOW, true
        case "orange":
            return ORANGE, true
        case "purple":
            return PURPLE, true
        case "grey":
            return GREY, true
        case "light_grey":
            return LIGHT_GREY, true
        case "dark_grey":
            return DARK_GREY, true
        case "gold":
            return GOLD, true
        case "pink":
            return PINK, true
        case "cornflower_blue":
            return CORNFLOWER_BLUE, true
        case "fuchsia":
            return FUCHSIA, true
        case "slate":
            return SLATE, true
        case "light_slate":
            return LIGHT_SLATE, true
        case "dark_slate":
            return DARK_SLATE, true
        case "blank":
            return BLANK, true
        }
    }

    return fallback, false
}

colour_from_hsv :: proc(hue, saturation, value: f32, alpha: u8 = 255) -> Colour {
    to_colour_channel :: #force_inline proc(component, match_value: f32) -> u8 {
        return u8(clamp((component + match_value) * 255.0 + 0.5, 0.0, 255.0))
    }

    normalised_hue := math.mod(hue, 360.0)
    if normalised_hue < 0.0 {
        normalised_hue += 360.0
    }

    hue_sector := normalised_hue / 60.0
    chroma := value * saturation
    intermediate_component := chroma * (1.0 - math.abs(math.mod(hue_sector, 2.0) - 1.0))
    match_value := value - chroma

    red, green, blue: f32
    switch int(hue_sector) {
    case 0:
        red, green, blue = chroma, intermediate_component, 0
    case 1:
        red, green, blue = intermediate_component, chroma, 0
    case 2:
        red, green, blue = 0, chroma, intermediate_component
    case 3:
        red, green, blue = 0, intermediate_component, chroma
    case 4:
        red, green, blue = intermediate_component, 0, chroma
    case:
        red, green, blue = chroma, 0, intermediate_component
    }

    return Colour{to_colour_channel(red, match_value), to_colour_channel(green, match_value), to_colour_channel(blue, match_value), alpha}
}
