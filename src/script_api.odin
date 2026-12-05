package slate

import "core:fmt"
import "core:strconv"
import "core:strings"
import lua "vendor:lua/5.5"

// =============================================================================
// Types
// =============================================================================

Lua_Function :: struct {
    name:      cstring,
    procedure: lua.CFunction,
}

Lua_Module :: struct {
    identifier: cstring,
    functions:  []Lua_Function,
}

@(private)
Lua_Handle_Payload :: struct {
    index:      u32,
    generation: u32,
}

Lua_Argument_Cursor :: struct {
    state: ^lua.State,
    index: i32,
}

// =============================================================================
// Colour Packing Utilities
// =============================================================================

@(private = "file")
lua_slot_to_u32 :: #force_inline proc(L: ^lua.State, index: i32) -> u32 {
    if lua.isinteger(L, index) {
        return u32(lua.tointeger(L, index))
    }

    return u32(i64(lua.tonumber(L, index)))
}

@(private = "file")
lua_slot_to_i64 :: #force_inline proc(L: ^lua.State, index: i32) -> i64 {
    return lua.isinteger(L, index) ? i64(lua.tointeger(L, index)) : i64(lua.tonumber(L, index))
}

@(private = "file")
lua_slot_to_u64 :: #force_inline proc(L: ^lua.State, index: i32) -> u64 {
    return lua.isinteger(L, index) ? u64(lua.tointeger(L, index)) : u64(lua.tonumber(L, index))
}

@(private = "file")
lua_slot_to_u8 :: #force_inline proc(L: ^lua.State, index: i32) -> u8 {
    return u8(clamp(lua.tointeger(L, index), 0, 255))
}

@(private)
lua_number_to_buffer :: #force_inline proc(L: ^lua.State, index: i32, buffer: []u8) -> string {
    if lua.isinteger(L, index) {
        return strconv.write_int(buffer, i64(lua.tointeger(L, index)), 10)
    }

    return strconv.write_float(buffer, f64(lua.tonumber(L, index)), 'g', -1, 64)
}

// =============================================================================
// Handle Utilities (Stateless)
// =============================================================================

script_push_handle :: proc(L: ^lua.State, handle: Handle($T), metatable_name: cstring) {
    if handle.generation == 0 {
        lua.pushnil(L)
        return
    }

    payload := (^Lua_Handle_Payload)(lua.newuserdata(L, size_of(Lua_Handle_Payload)))
    payload.index = handle.index
    payload.generation = handle.generation

    lua.L_setmetatable(L, metatable_name)
}

script_to_handle :: proc(L: ^lua.State, index: i32, metatable_name: cstring, $T: typeid) -> (handle: Handle(T), valid: bool) {
    payload := (^Lua_Handle_Payload)(lua.L_testudata(L, index, metatable_name))
    if payload == nil || payload.generation == 0 {
        return {}, false
    }

    return Handle(T){index = payload.index, generation = payload.generation}, true
}

lua_opt_handle :: #force_inline proc(L: ^lua.State, index: i32, metatable_name: cstring, $T: typeid, lookup: $Lookup_Procedure) -> (Handle(T), bool) {
    if lua.isuserdata(L, index) {
        return script_to_handle(L, index, metatable_name, T)
    }

    if lua.type(L, index) == .STRING {
        return lookup(lua_argument_string(L, index))
    }

    return {}, false
}

lua_opt_active_handle :: #force_inline proc(L: ^lua.State, index: i32, metatable_name: cstring, $T: typeid, lookup: $Lookup_Procedure, get_active: $Active_Procedure) -> (handle: Handle(T), start_index: i32, valid: bool) {
    if lua.isuserdata(L, index) {
        resolved_handle, handle_valid := script_to_handle(L, index, metatable_name, T)
        return resolved_handle, index + 1, handle_valid
    }

    if lua.type(L, index) == .STRING {
        resolved_handle, exists := lookup(lua_argument_string(L, index))
        return resolved_handle, index + 1, exists
    }

    if lua.isnil(L, index) {
        return get_active(), index + 1, true
    }

    return get_active(), index, true
}

// =============================================================================
// Argument Extraction Helpers (Stateless)
// =============================================================================

lua_argument_string :: #force_inline proc(L: ^lua.State, index: i32, default_value: string = "") -> string {
    if lua.type(L, index) == .STRING {
        length: uint
        raw_pointer := lua.tolstring(L, index, &length)
        if raw_pointer != nil && length > 0 {
            return string((cast([^]u8)raw_pointer)[:length])
        }

        return ""
    }

    return default_value
}

lua_argument_text :: proc(L: ^lua.State, index: i32, default_value: string = "") -> string {
    #partial switch lua.type(L, index) {
    case .STRING:
        return lua_argument_string(L, index, default_value)

    case .NUMBER:
        if lua.isinteger(L, index) {
            return fmt.tprintf("%d", int(lua.tointeger(L, index)))
        }

        return fmt.tprintf("%v", f64(lua.tonumber(L, index)))

    case .BOOLEAN:
        return bool(lua.toboolean(L, index)) ? "true" : "false"

    case:
        return default_value
    }
}

lua_argument_text_buffer :: proc(L: ^lua.State, index: i32, buffer: []u8, default_value: string = "") -> string {
    #partial switch lua.type(L, index) {
    case .STRING:
        return lua_argument_string(L, index, default_value)

    case .NUMBER:
        return lua_number_to_buffer(L, index, buffer)

    case .BOOLEAN:
        return bool(lua.toboolean(L, index)) ? "true" : "false"

    case:
        return default_value
    }
}

lua_argument_float :: #force_inline proc(L: ^lua.State, index: i32, default_value: f32 = 0.0) -> f32 {
    if lua.type(L, index) == .NUMBER {
        return f32(lua.tonumber(L, index))
    }

    return default_value
}

lua_argument_integer :: #force_inline proc(L: ^lua.State, index: i32, default_value: int = 0) -> int {
    if lua.type(L, index) == .NUMBER {
        return int(lua.tointeger(L, index))
    }

    return default_value
}

lua_argument_boolean :: #force_inline proc(L: ^lua.State, index: i32, default_value: bool = false) -> bool {
    if lua.type(L, index) == .BOOLEAN {
        return bool(lua.toboolean(L, index))
    }

    return default_value
}

lua_argument_vector2 :: #force_inline proc(L: ^lua.State, index: i32, default_value: Vector2 = {0.0, 0.0}) -> Vector2 {
    return Vector2{lua_argument_float(L, index, default_value.x), lua_argument_float(L, index + 1, default_value.y)}
}

lua_argument_vector2_slice :: proc(L: ^lua.State, index: i32, allocator := context.temp_allocator) -> []Vector2 {
    absolute_index := lua.absindex(L, index)
    if !lua.istable(L, absolute_index) {
        return nil
    }

    table_length := int(lua.rawlen(L, absolute_index))
    point_count := table_length / 2
    if point_count == 0 {
        return nil
    }

    points := make([]Vector2, point_count, allocator)
    for point_index in 0 ..< point_count {
        lua.rawgeti(L, absolute_index, lua.Integer(point_index * 2 + 1))
        lua.rawgeti(L, absolute_index, lua.Integer(point_index * 2 + 2))
        points[point_index] = Vector2{lua_argument_float(L, -2), lua_argument_float(L, -1)}
        lua.pop(L, 2)
    }

    return points
}

lua_argument_vector3 :: #force_inline proc(L: ^lua.State, index: i32, default_value: Vector3 = {0.0, 0.0, 0.0}) -> Vector3 {
    return Vector3{lua_argument_float(L, index, default_value.x), lua_argument_float(L, index + 1, default_value.y), lua_argument_float(L, index + 2, default_value.z)}
}

lua_argument_rectangle :: #force_inline proc(L: ^lua.State, index: i32, default_value: Rectangle = {}) -> Rectangle {
    return Rectangle{lua_argument_float(L, index, default_value.x), lua_argument_float(L, index + 1, default_value.y), lua_argument_float(L, index + 2, default_value.width), lua_argument_float(L, index + 3, default_value.height)}
}

lua_argument_colour :: proc(L: ^lua.State, index: i32, default_value: Colour = WHITE) -> Colour {
    absolute_index := lua.absindex(L, index)
    argument_type := lua.type(L, absolute_index)

    if argument_type == .NUMBER {
        return colour_from_u32(lua_slot_to_u32(L, absolute_index))
    }

    if argument_type == .STRING {
        colour_string := lua_argument_string(L, absolute_index)
        parsed_colour, parsed := parse_colour(colour_string, default_value)
        if parsed {
            return parsed_colour
        }

        return default_value
    }

    if argument_type == .TABLE {
        lua.rawgeti(L, absolute_index, 1)
        if lua.type(L, -1) == .NUMBER {
            red := lua_slot_to_u8(L, -1)

            lua.rawgeti(L, absolute_index, 2)
            green := lua_slot_to_u8(L, -1)

            lua.rawgeti(L, absolute_index, 3)
            blue := lua_slot_to_u8(L, -1)

            lua.rawgeti(L, absolute_index, 4)
            alpha: u8 = lua.type(L, -1) == .NUMBER ? lua_slot_to_u8(L, -1) : 255

            lua.pop(L, 4)
            return Colour{red, green, blue, alpha}
        }
        lua.pop(L, 1)

        lua.getfield(L, absolute_index, "r")
        has_red := lua.type(L, -1) == .NUMBER
        red := has_red ? lua_slot_to_u8(L, -1) : default_value.r

        lua.getfield(L, absolute_index, "g")
        has_green := lua.type(L, -1) == .NUMBER
        green := has_green ? lua_slot_to_u8(L, -1) : default_value.g

        lua.getfield(L, absolute_index, "b")
        has_blue := lua.type(L, -1) == .NUMBER
        blue := has_blue ? lua_slot_to_u8(L, -1) : default_value.b

        lua.getfield(L, absolute_index, "a")
        has_alpha := lua.type(L, -1) == .NUMBER
        alpha: u8 = 255
        if has_alpha {
            alpha = lua_slot_to_u8(L, -1)
        } else if !has_red && !has_green && !has_blue {
            alpha = default_value.a
        }

        lua.pop(L, 4)

        if has_red || has_green || has_blue || has_alpha {
            return Colour{red, green, blue, alpha}
        }

        return default_value
    }

    return default_value
}

// =============================================================================
// Sequential Argument Cursor
// =============================================================================

lua_cursor :: #force_inline proc(L: ^lua.State, start_index: i32 = 1) -> Lua_Argument_Cursor {
    return Lua_Argument_Cursor{state = L, index = start_index}
}

lua_next_skip :: #force_inline proc(cursor: ^Lua_Argument_Cursor, count: i32 = 1) {
    cursor.index += count
}

lua_next_string :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: string = "") -> string {
    value := lua_argument_string(cursor.state, cursor.index, default_value)
    cursor.index += 1

    return value
}

lua_next_text :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: string = "") -> string {
    value := lua_argument_text(cursor.state, cursor.index, default_value)
    cursor.index += 1

    return value
}

lua_next_text_buffer :: #force_inline proc(cursor: ^Lua_Argument_Cursor, buffer: []u8, default_value: string = "") -> string {
    value := lua_argument_text_buffer(cursor.state, cursor.index, buffer, default_value)
    cursor.index += 1

    return value
}

lua_next_float :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: f32 = 0.0) -> f32 {
    value := lua_argument_float(cursor.state, cursor.index, default_value)
    cursor.index += 1

    return value
}

lua_next_integer :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: int = 0) -> int {
    value := lua_argument_integer(cursor.state, cursor.index, default_value)
    cursor.index += 1

    return value
}

lua_next_boolean :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: bool = false) -> bool {
    value := lua_argument_boolean(cursor.state, cursor.index, default_value)
    cursor.index += 1

    return value
}

lua_next_vector2 :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: Vector2 = {0.0, 0.0}) -> Vector2 {
    value := lua_argument_vector2(cursor.state, cursor.index, default_value)
    cursor.index += 2

    return value
}

lua_next_vector3 :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: Vector3 = {0.0, 0.0, 0.0}) -> Vector3 {
    value := lua_argument_vector3(cursor.state, cursor.index, default_value)
    cursor.index += 3

    return value
}

lua_next_vector4 :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: Vector4 = {0.0, 0.0, 0.0, 0.0}) -> Vector4 {
    L := cursor.state
    value := Vector4{lua_argument_float(L, cursor.index, default_value.x), lua_argument_float(L, cursor.index + 1, default_value.y), lua_argument_float(L, cursor.index + 2, default_value.z), lua_argument_float(L, cursor.index + 3, default_value.w)}
    cursor.index += 4

    return value
}

lua_next_rectangle :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: Rectangle = {}) -> Rectangle {
    value := lua_argument_rectangle(cursor.state, cursor.index, default_value)
    cursor.index += 4

    return value
}

lua_next_colour :: #force_inline proc(cursor: ^Lua_Argument_Cursor, default_value: Colour = WHITE) -> Colour {
    value := lua_argument_colour(cursor.state, cursor.index, default_value)
    cursor.index += 1

    return value
}

// =============================================================================
// Zero-Allocation String Formatting Helpers
// =============================================================================

@(private = "file")
builder_append_checked :: proc(builder: ^strings.Builder, text: string, overflowed: ^bool) -> bool {
    if len(builder.buf) + len(text) > cap(builder.buf) {
        overflowed^ = true
        return false
    }

    strings.write_string(builder, text)
    return true
}

@(private = "file")
append_builder_text :: #force_inline proc(builder: ^strings.Builder, text: string, bounded: bool, overflowed: ^bool) -> bool {
    if bounded {
        return builder_append_checked(builder, text, overflowed)
    }

    strings.write_string(builder, text)
    return true
}

@(private = "file")
write_lua_slot_to_builder :: proc(L: ^lua.State, index: i32, builder: ^strings.Builder, bounded: bool, overflowed: ^bool) -> bool {
    scratch: [64]u8

    switch lua.type(L, index) {
    case .STRING:
        return append_builder_text(builder, lua_argument_string(L, index), bounded, overflowed)

    case .NUMBER:
        return append_builder_text(builder, lua_number_to_buffer(L, index, scratch[:]), bounded, overflowed)

    case .BOOLEAN:
        rendered := bool(lua.toboolean(L, index)) ? "true" : "false"
        return append_builder_text(builder, rendered, bounded, overflowed)

    case .NIL:
        return append_builder_text(builder, "nil", bounded, overflowed)

    case .NONE:
        return true

    case .TABLE, .FUNCTION, .USERDATA, .THREAD, .LIGHTUSERDATA:
        string_length: uint
        cstring_value := lua.L_tostring(L, index, &string_length)
        defer lua.pop(L, 1)

        if cstring_value != nil && string_length > 0 {
            text := string((cast([^]u8)cstring_value)[:string_length])
            return append_builder_text(builder, text, bounded, overflowed)
        }
        return true
    }

    return true
}

lua_format_arguments_buffer :: proc(L: ^lua.State, buffer: []u8, allocator := context.temp_allocator) -> string {
    argument_count := lua.gettop(L)
    if argument_count == 0 {
        return ""
    }

    stack_top_before := argument_count
    defer lua.settop(L, stack_top_before)

    builder := strings.builder_from_bytes(buffer)
    overflowed := false

    for index: i32 = 1; index <= argument_count; index += 1 {
        if index > 1 && !builder_append_checked(&builder, " ", &overflowed) {
            break
        }

        if !write_lua_slot_to_builder(L, index, &builder, bounded = true, overflowed = &overflowed) {
            break
        }
    }

    if !overflowed {
        return strings.to_string(builder)
    }

    dynamic_builder := strings.builder_make_none(allocator)
    strings.builder_grow(&dynamic_builder, len(buffer) * 2)

    for index: i32 = 1; index <= argument_count; index += 1 {
        if index > 1 {
            strings.write_byte(&dynamic_builder, ' ')
        }

        write_lua_slot_to_builder(L, index, &dynamic_builder, bounded = false, overflowed = &overflowed)
    }

    return strings.to_string(dynamic_builder)
}

lua_format_arguments :: proc(L: ^lua.State, allocator := context.temp_allocator) -> string {
    stack_buffer: [1024]u8
    formatted := lua_format_arguments_buffer(L, stack_buffer[:], allocator)

    // Clone only when the caller's stack buffer was used directly so the returned string outlives this frame
    if len(formatted) > 0 && raw_data(formatted) == raw_data(stack_buffer[:]) {
        return strings.clone(formatted, allocator)
    }

    return formatted
}

@(private = "file")
format_pattern_pass :: proc(L: ^lua.State, format_string: string, first_argument_index: i32, builder: ^strings.Builder, bounded: bool) -> (overflowed: bool) {
    argument_count := lua.gettop(L)
    argument_index := first_argument_index
    scratch: [512]u8

    append_padded_number :: proc(builder: ^strings.Builder, rendered: string, minimum_width: int, zero_pad: bool, bounded: bool, overflowed: ^bool) -> bool {
        if len(rendered) >= minimum_width {
            return append_builder_text(builder, rendered, bounded, overflowed)
        }

        padding_count := minimum_width - len(rendered)
        pad_character := zero_pad ? "0" : " "
        start_offset := 0

        if zero_pad && len(rendered) > 0 && (rendered[0] == '-' || rendered[0] == '+') {
            if !append_builder_text(builder, rendered[:1], bounded, overflowed) {
                return false
            }
            start_offset = 1
        }

        for _ in 0 ..< padding_count {
            if !append_builder_text(builder, pad_character, bounded, overflowed) {
                return false
            }
        }

        return append_builder_text(builder, rendered[start_offset:], bounded, overflowed)
    }

    cursor := 0
    for cursor < len(format_string) {
        percent_offset := strings.index_byte(format_string[cursor:], '%')
        if percent_offset == -1 {
            if !append_builder_text(builder, format_string[cursor:], bounded, &overflowed) {
                return true
            }
            break
        }

        if percent_offset > 0 {
            if !append_builder_text(builder, format_string[cursor:cursor + percent_offset], bounded, &overflowed) {
                return true
            }
        }

        scan := cursor + percent_offset + 1
        if scan >= len(format_string) {
            if !append_builder_text(builder, "%", bounded, &overflowed) {
                return true
            }
            break
        }

        if format_string[scan] == '%' {
            if !append_builder_text(builder, "%", bounded, &overflowed) {
                return true
            }
            cursor = scan + 1
            continue
        }

        zero_pad := false
        if format_string[scan] == '0' {
            zero_pad = true
            scan += 1
        }

        minimum_width := 0
        for scan < len(format_string) && format_string[scan] >= '0' && format_string[scan] <= '9' {
            minimum_width = min(minimum_width * 10 + int(format_string[scan] - '0'), 1024)
            scan += 1
        }

        has_precision := false
        precision := 6
        if scan < len(format_string) && format_string[scan] == '.' {
            has_precision = true
            precision = 0
            scan += 1
            for scan < len(format_string) && format_string[scan] >= '0' && format_string[scan] <= '9' {
                precision = min(precision * 10 + int(format_string[scan] - '0'), 64)
                scan += 1
            }
        }

        if scan >= len(format_string) {
            if !append_builder_text(builder, format_string[cursor + percent_offset:], bounded, &overflowed) {
                return true
            }
            break
        }

        specifier := format_string[scan]
        if argument_index > argument_count {
            cursor = scan + 1
            continue
        }

        switch specifier {
        case 's', 'v':
            if !write_lua_slot_to_builder(L, argument_index, builder, bounded, &overflowed) {
                return true
            }

        case 'd', 'i':
            rendered := strconv.write_int(scratch[:], lua_slot_to_i64(L, argument_index), 10)
            if !append_padded_number(builder, rendered, minimum_width, zero_pad, bounded, &overflowed) {
                return true
            }

        case 'u':
            rendered := strconv.write_uint(scratch[:], lua_slot_to_u64(L, argument_index), 10)
            if !append_padded_number(builder, rendered, minimum_width, zero_pad, bounded, &overflowed) {
                return true
            }

        case 'x', 'X':
            rendered := strconv.write_uint(scratch[:], lua_slot_to_u64(L, argument_index), 16)
            if specifier == 'X' {
                for byte_index in 0 ..< len(rendered) {
                    if scratch[byte_index] >= 'a' && scratch[byte_index] <= 'f' {
                        scratch[byte_index] -= 32
                    }
                }
            }
            if !append_padded_number(builder, rendered, minimum_width, zero_pad, bounded, &overflowed) {
                return true
            }

        case 'f', 'g':
            float_value := f64(lua.tonumber(L, argument_index))
            effective_precision := has_precision ? precision : (specifier == 'g' ? -1 : 6)
            rendered := strconv.write_float(scratch[:], float_value, specifier, effective_precision, 64)
            if !append_padded_number(builder, rendered, minimum_width, zero_pad, bounded, &overflowed) {
                return true
            }

        case:
            if !append_builder_text(builder, format_string[cursor + percent_offset:scan + 1], bounded, &overflowed) {
                return true
            }
            cursor = scan + 1
            continue
        }

        argument_index += 1
        cursor = scan + 1
    }

    return overflowed
}

lua_format_pattern_buffer :: proc(L: ^lua.State, format_string: string, first_argument_index: i32, buffer: []u8, allocator := context.temp_allocator) -> string {
    if len(format_string) == 0 {
        return ""
    }

    if strings.index_byte(format_string, '%') == -1 {
        return format_string
    }

    builder := strings.builder_from_bytes(buffer)
    overflowed := format_pattern_pass(L, format_string, first_argument_index, &builder, bounded = true)
    if !overflowed {
        return strings.to_string(builder)
    }

    dynamic_builder := strings.builder_make_none(allocator)
    strings.builder_grow(&dynamic_builder, max(len(buffer) * 2, len(format_string) * 2))
    format_pattern_pass(L, format_string, first_argument_index, &dynamic_builder, bounded = false)

    return strings.to_string(dynamic_builder)
}

// =============================================================================
// Stack Push & Return Helpers
// =============================================================================

lua_push_string :: #force_inline proc(L: ^lua.State, value: string) {
    if len(value) == 0 {
        lua.pushlstring(L, "", 0)
    } else {
        lua.pushlstring(L, cstring(raw_data(value)), uint(len(value)))
    }
}

lua_push_colour :: #force_inline proc(L: ^lua.State, colour: Colour) {
    lua.pushinteger(L, lua.Integer(colour_to_u32(colour)))
}

lua_push_colour_table :: proc(L: ^lua.State, colour: Colour) {
    lua.newtable(L)
    lua.pushinteger(L, lua.Integer(colour.r))
    lua.rawseti(L, -2, 1)
    lua.pushinteger(L, lua.Integer(colour.g))
    lua.rawseti(L, -2, 2)
    lua.pushinteger(L, lua.Integer(colour.b))
    lua.rawseti(L, -2, 3)
    lua.pushinteger(L, lua.Integer(colour.a))
    lua.rawseti(L, -2, 4)
}

lua_return_nil :: #force_inline proc(L: ^lua.State) -> i32 {
    return 0
}

lua_return_boolean :: #force_inline proc(L: ^lua.State, value: bool) -> i32 {
    lua.pushboolean(L, b32(value))

    return 1
}

lua_return_integer :: #force_inline proc(L: ^lua.State, value: int) -> i32 {
    lua.pushinteger(L, lua.Integer(value))

    return 1
}

lua_return_float :: #force_inline proc(L: ^lua.State, value: f32) -> i32 {
    lua.pushnumber(L, lua.Number(value))

    return 1
}

lua_return_string :: #force_inline proc(L: ^lua.State, value: string) -> i32 {
    lua_push_string(L, value)

    return 1
}

lua_return_colour :: #force_inline proc(L: ^lua.State, colour: Colour) -> i32 {
    lua_push_colour(L, colour)

    return 1
}

lua_return_vector2 :: #force_inline proc(L: ^lua.State, value: Vector2) -> i32 {
    lua.pushnumber(L, lua.Number(value.x))
    lua.pushnumber(L, lua.Number(value.y))

    return 2
}

lua_return_vector3 :: #force_inline proc(L: ^lua.State, value: Vector3) -> i32 {
    lua.pushnumber(L, lua.Number(value.x))
    lua.pushnumber(L, lua.Number(value.y))
    lua.pushnumber(L, lua.Number(value.z))

    return 3
}

lua_return_rectangle :: #force_inline proc(L: ^lua.State, value: Rectangle) -> i32 {
    lua.pushnumber(L, lua.Number(value.x))
    lua.pushnumber(L, lua.Number(value.y))
    lua.pushnumber(L, lua.Number(value.width))
    lua.pushnumber(L, lua.Number(value.height))

    return 4
}

lua_return_integer_list :: proc(L: ^lua.State, values: []int, out_table_index: i32) -> i32 {
    if lua.istable(L, out_table_index) {
        absolute_index := lua.absindex(L, out_table_index)
        previous_length := int(lua.rawlen(L, absolute_index))

        for value, index in values {
            lua.pushinteger(L, lua.Integer(value))
            lua.rawseti(L, absolute_index, lua.Integer(index + 1))
        }

        for index := len(values) + 1; index <= previous_length; index += 1 {
            lua.pushnil(L)
            lua.rawseti(L, absolute_index, lua.Integer(index))
        }

        lua.pushvalue(L, absolute_index)
        return 1
    }

    lua.newtable(L)
    for value, index in values {
        lua.pushinteger(L, lua.Integer(value))
        lua.rawseti(L, -2, lua.Integer(index + 1))
    }

    return 1
}
