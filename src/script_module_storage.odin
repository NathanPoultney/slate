package slate

import "base:runtime"
import "core:encoding/json"
import "core:math"
import "core:strconv"
import "core:strings"

import lua "vendor:lua/5.5"

// =============================================================================
// Constants
// =============================================================================

@(private = "file")
MAXIMUM_JSON_DEPTH :: 64

// =============================================================================
// Lua Procedures
// =============================================================================

@(private = "file")
lua_storage_read_text :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    text, error := storage_read_text(lua_argument_string(L, 1), context.temp_allocator)
    if error != nil {
        lua.pushnil(L)
        lua.pushboolean(L, false)

        return 2
    }

    lua_push_string(L, text)
    lua.pushboolean(L, true)

    return 2
}

@(private = "file")
lua_storage_write_text :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    error := storage_write_text(lua_argument_string(L, 1), lua_argument_string(L, 2))

    return lua_return_boolean(L, error == nil)
}

@(private = "file")
lua_storage_exists :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_boolean(L, storage_exists(lua_argument_string(L, 1)))
}

@(private = "file")
lua_storage_delete :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_boolean(L, storage_delete(lua_argument_string(L, 1)) == nil)
}

@(private = "file")
lua_storage_list :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    subfolder := lua_argument_string(L, 1, "")
    extension := lua_argument_string(L, 2, "")

    files, error := storage_list(subfolder, extension, context.temp_allocator)
    if error != nil {
        return lua_return_nil(L)
    }

    lua.newtable(L)
    for file, index in files {
        lua_push_string(L, file)
        lua.rawseti(L, -2, lua.Integer(index + 1))
    }

    return 1
}

@(private = "file")
json_value_to_lua :: proc(L: ^lua.State, value: json.Value, depth: int = 0) {
    if depth >= MAXIMUM_JSON_DEPTH || !bool(lua.checkstack(L, 4)) {
        lua.pushnil(L)
        return
    }

    switch variant in value {
    case json.Null:
        lua.pushnil(L)

    case json.Boolean:
        lua.pushboolean(L, b32(variant))

    case json.Integer:
        lua.pushinteger(L, lua.Integer(variant))

    case json.Float:
        lua.pushnumber(L, lua.Number(variant))

    case json.String:
        lua_push_string(L, variant)

    case json.Array:
        lua.newtable(L)
        for element, index in variant {
            json_value_to_lua(L, element, depth + 1)
            lua.rawseti(L, -2, lua.Integer(index + 1))
        }

    case json.Object:
        lua.newtable(L)
        for key, element in variant {
            lua_push_string(L, key)
            json_value_to_lua(L, element, depth + 1)
            lua.rawset(L, -3)
        }
    }
}

@(private = "file")
lua_value_to_json_value :: proc(L: ^lua.State, index: i32, depth: int = 0, allocator := context.temp_allocator) -> json.Value {
    if depth >= MAXIMUM_JSON_DEPTH {
        return json.Null{}
    }

    absolute_index := lua.absindex(L, index)

    switch lua.type(L, absolute_index) {
    case .NONE, .NIL, .FUNCTION, .USERDATA, .THREAD, .LIGHTUSERDATA:
        return json.Null{}

    case .BOOLEAN:
        return json.Boolean(bool(lua.toboolean(L, absolute_index)))

    case .NUMBER:
        if lua.isinteger(L, absolute_index) {
            return json.Integer(lua.tointeger(L, absolute_index))
        }

        float_value := f64(lua.tonumber(L, absolute_index))
        if math.is_nan(float_value) || math.is_inf(float_value, 0) {
            return json.Null{}
        }

        return json.Float(float_value)

    case .STRING:
        return json.String(strings.clone(lua_argument_string(L, absolute_index), allocator))

    case .TABLE:
        array_length := int(lua.rawlen(L, absolute_index))
        entry_count := 0
        is_sequential_array := array_length > 0

        lua.pushnil(L)
        for lua.next(L, absolute_index) != 0 {
            entry_count += 1
            if is_sequential_array {
                if lua.type(L, -2) != .NUMBER || !lua.isinteger(L, -2) {
                    is_sequential_array = false
                } else {
                    integer_key := int(lua.tointeger(L, -2))
                    if integer_key < 1 || integer_key > array_length {
                        is_sequential_array = false
                    }
                }
            }
            lua.pop(L, 1)
        }

        if is_sequential_array && entry_count == array_length {
            result_array := make(json.Array, array_length, allocator)
            for item_index in 1 ..= array_length {
                lua.rawgeti(L, absolute_index, lua.Integer(item_index))
                result_array[item_index - 1] = lua_value_to_json_value(L, -1, depth + 1, allocator)
                lua.pop(L, 1)
            }

            return result_array
        }

        result_object := make(json.Object, entry_count, allocator)
        key_buffer: [64]u8

        lua.pushnil(L)
        for lua.next(L, absolute_index) != 0 {
            key_string := ""
            #partial switch lua.type(L, -2) {
            case .STRING:
                key_string = strings.clone(lua_argument_string(L, -2), allocator)

            case .NUMBER:
                if lua.isinteger(L, -2) {
                    key_string = strings.clone(strconv.write_int(key_buffer[:], i64(lua.tointeger(L, -2)), 10), allocator)
                } else {
                    key_string = strings.clone(strconv.write_float(key_buffer[:], f64(lua.tonumber(L, -2)), 'g', -1, 64), allocator)
                }
            }

            if len(key_string) > 0 {
                result_object[key_string] = lua_value_to_json_value(L, -1, depth + 1, allocator)
            }

            lua.pop(L, 1)
        }

        return result_object
    }

    return json.Null{}
}

@(private = "file")
lua_storage_read_json :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    raw_bytes, read_error := storage_read_bytes(lua_argument_string(L, 1), context.temp_allocator)
    if read_error != nil {
        lua.pushnil(L)
        lua.pushboolean(L, false)
        return 2
    }

    parsed_value, parse_error := json.parse(raw_bytes, allocator = context.temp_allocator)
    if parse_error != .None {
        lua.pushnil(L)
        lua.pushboolean(L, false)
        return 2
    }

    json_value_to_lua(L, parsed_value)
    lua.pushboolean(L, true)
    return 2
}

@(private = "file")
lua_storage_write_json :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    relative_path := lua_argument_string(L, 1)
    pretty := lua_argument_boolean(L, 3, true)

    json_value := lua_value_to_json_value(L, 2, 0, context.temp_allocator)
    write_error := storage_write_json(relative_path, json_value, pretty)

    return lua_return_boolean(L, write_error == nil)
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_STORAGE_FUNCTIONS := [?]Lua_Function {
    {"read_text", lua_storage_read_text},
    {"write_text", lua_storage_write_text},
    {"exists", lua_storage_exists},
    {"delete", lua_storage_delete},
    {"list", lua_storage_list},
    {"read_json", lua_storage_read_json},
    {"write_json", lua_storage_write_json},
}

@(private = "file")
module_storage := Lua_Module{"slate.storage", MODULE_STORAGE_FUNCTIONS[:]}

@(private)
script_register_module_storage :: proc() {
    script_register_module(&module_storage)
}
