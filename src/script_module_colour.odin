package slate

import "base:runtime"
import lua "vendor:lua/5.5"

// =============================================================================
// Lua Procedures
// =============================================================================

@(private = "file")
lua_colour_rgba :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    red := u8(clamp(lua_argument_integer(L, 1, 255), 0, 255))
    green := u8(clamp(lua_argument_integer(L, 2, 255), 0, 255))
    blue := u8(clamp(lua_argument_integer(L, 3, 255), 0, 255))
    alpha := u8(clamp(lua_argument_integer(L, 4, 255), 0, 255))

    return lua_return_colour(L, Colour{red, green, blue, alpha})
}

@(private = "file")
lua_colour_rgb :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    argument_count := lua.gettop(L)

    if argument_count <= 2 {
        packed_rgb := u32(lua_argument_integer(L, 1, 0xFFFFFF))
        alpha := u8(clamp(lua_argument_integer(L, 2, 255), 0, 255))

        return lua_return_colour(L, Colour{u8((packed_rgb >> 16) & 0xFF), u8((packed_rgb >> 8) & 0xFF), u8(packed_rgb & 0xFF), alpha})
    }

    red := u8(clamp(lua_argument_integer(L, 1, 255), 0, 255))
    green := u8(clamp(lua_argument_integer(L, 2, 255), 0, 255))
    blue := u8(clamp(lua_argument_integer(L, 3, 255), 0, 255))
    alpha := u8(clamp(lua_argument_integer(L, 4, 255), 0, 255))

    return lua_return_colour(L, Colour{red, green, blue, alpha})
}

@(private = "file")
lua_colour_rgba16 :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    packed_rgba := u32(lua_argument_integer(L, 1, 0xFFFF))

    expand_nibble :: #force_inline proc(nibble: u32) -> u8 {
        masked := nibble & 0xF
        return u8((masked << 4) | masked)
    }

    return lua_return_colour(L, Colour{expand_nibble(packed_rgba >> 12), expand_nibble(packed_rgba >> 8), expand_nibble(packed_rgba >> 4), expand_nibble(packed_rgba)})
}

@(private = "file")
lua_colour_parse :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    colour_string := lua_argument_string(L, 1)
    fallback := lua.gettop(L) >= 2 ? lua_argument_colour(L, 2, WHITE) : WHITE

    parsed_colour, parsed := parse_colour(colour_string, fallback)
    lua_push_colour(L, parsed_colour)
    lua.pushboolean(L, b32(parsed))

    return 2
}

@(private = "file")
lua_colour_fade :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    argument_count := lua.gettop(L)

    if argument_count >= 4 && lua.type(L, 1) == .NUMBER && lua.type(L, 2) == .NUMBER && lua.type(L, 3) == .NUMBER {
        red := u8(clamp(lua_argument_integer(L, 1, 255), 0, 255))
        green := u8(clamp(lua_argument_integer(L, 2, 255), 0, 255))
        blue := u8(clamp(lua_argument_integer(L, 3, 255), 0, 255))

        if argument_count >= 5 {
            source_alpha := u8(clamp(lua_argument_integer(L, 4, 255), 0, 255))
            fade_alpha := lua_argument_float(L, 5, 1.0)
            return lua_return_colour(L, fade(Colour{red, green, blue, source_alpha}, fade_alpha))
        }

        fade_alpha := lua_argument_float(L, 4, 1.0)
        return lua_return_colour(L, fade(Colour{red, green, blue, 255}, fade_alpha))
    }

    colour := lua_argument_colour(L, 1, WHITE)
    alpha := lua_argument_float(L, 2, 1.0)

    return lua_return_colour(L, fade(colour, alpha))
}

@(private = "file")
lua_colour_lerp :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    start_colour := lua_argument_colour(L, 1, WHITE)
    end_colour := lua_argument_colour(L, 2, WHITE)
    blend_factor := lua_argument_float(L, 3, 0.5)

    return lua_return_colour(L, colour_lerp(start_colour, end_colour, blend_factor))
}

@(private = "file")
lua_colour_from_hsv :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    hue := lua_argument_float(L, 1, 0.0)
    saturation := lua_argument_float(L, 2, 1.0)
    value := lua_argument_float(L, 3, 1.0)
    alpha := u8(clamp(lua_argument_integer(L, 4, 255), 0, 255))

    return lua_return_colour(L, colour_from_hsv(hue, saturation, value, alpha))
}

@(private = "file")
lua_colour_to_u32 :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    colour := lua_argument_colour(L, 1, WHITE)

    lua.pushinteger(L, lua.Integer(colour_to_u32(colour)))
    return 1
}

@(private = "file")
lua_colour_from_u32 :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    packed := u32(lua_argument_integer(L, 1, 0))

    return lua_return_colour(L, colour_from_u32(packed))
}

@(private = "file")
lua_colour_unpack :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    colour := lua_argument_colour(L, 1, WHITE)

    lua.pushinteger(L, lua.Integer(colour.r))
    lua.pushinteger(L, lua.Integer(colour.g))
    lua.pushinteger(L, lua.Integer(colour.b))
    lua.pushinteger(L, lua.Integer(colour.a))

    return 4
}

@(private = "file")
lua_colour_to_table :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    colour := lua_argument_colour(L, 1, WHITE)
    lua_push_colour_table(L, colour)

    return 1
}

// =============================================================================
// Constants Population
// =============================================================================

@(private = "file")
lua_colour_populate_constants :: proc(L: ^lua.State) {
    Colour_Constant :: struct {
        name:  cstring,
        value: Colour,
    }

    COLOUR_CONSTANTS := [?]Colour_Constant {
        {"BLANK", BLANK},
        {"WHITE", WHITE},
        {"BLACK", BLACK},
        {"RED", RED},
        {"GREEN", GREEN},
        {"BLUE", BLUE},
        {"YELLOW", YELLOW},
        {"ORANGE", ORANGE},
        {"PURPLE", PURPLE},
        {"GREY", GREY},
        {"LIGHT_GREY", LIGHT_GREY},
        {"DARK_GREY", DARK_GREY},
        {"GOLD", GOLD},
        {"PINK", PINK},
        {"CORNFLOWER_BLUE", CORNFLOWER_BLUE},
        {"FUCHSIA", FUCHSIA},
        {"SLATE", SLATE},
        {"LIGHT_SLATE", LIGHT_SLATE},
        {"DARK_SLATE", DARK_SLATE},
    }

    for entry in COLOUR_CONSTANTS {
        lua_push_colour(L, entry.value)
        lua.setfield(L, -2, entry.name)
    }
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_COLOUR_FUNCTIONS := [?]Lua_Function {
    {"rgba", lua_colour_rgba},
    {"rgb", lua_colour_rgb},
    {"rgba16", lua_colour_rgba16},
    {"parse", lua_colour_parse},
    {"fade", lua_colour_fade},
    {"lerp", lua_colour_lerp},
    {"from_hsv", lua_colour_from_hsv},
    {"to_u32", lua_colour_to_u32},
    {"from_u32", lua_colour_from_u32},
    {"unpack", lua_colour_unpack},
    {"to_table", lua_colour_to_table},
}

@(private = "file")
lua_colour_module_loader :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    lua.newtable(L)
    for function_entry in MODULE_COLOUR_FUNCTIONS {
        lua.pushcfunction(L, function_entry.procedure)
        lua.setfield(L, -2, function_entry.name)
    }

    lua_colour_populate_constants(L)

    return 1
}

@(private)
script_register_module_colour :: proc() {
    script_register_custom_module("slate.colour", lua_colour_module_loader)
}
