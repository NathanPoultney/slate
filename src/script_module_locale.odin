package slate

import "base:runtime"
import "core:strings"
import lua "vendor:lua/5.5"

// =============================================================================
// Constants & Types
// =============================================================================

@(private = "file")
MAXIMUM_STACK_LOCALE_ARGUMENTS :: 16

@(private = "file")
Locale_Format_Storage :: struct {
    integer_value: int,
    float_value:   f32,
    boolean_value: bool,
    string_value:  string,
}

// =============================================================================
// State & Lifecycle
// =============================================================================

@(private = "file")
_lua_locale_cache: struct {
    table_reference:   i32,
    cached_generation: u64,
}

@(private)
script_shutdown_module_locale :: proc() {
    _lua_locale_cache.table_reference = 0
    _lua_locale_cache.cached_generation = 0
}

// =============================================================================
// Implementation Helpers
// =============================================================================

@(private = "file")
get_locale_cache_table :: proc(L: ^lua.State) -> i32 {
    current_generation := locale_get_generation()

    if _lua_locale_cache.table_reference == 0 || _lua_locale_cache.table_reference == lua.REFNIL {
        lua.newtable(L)
        _lua_locale_cache.table_reference = lua.L_ref(L, lua.REGISTRYINDEX)
        _lua_locale_cache.cached_generation = current_generation
    } else if _lua_locale_cache.cached_generation != current_generation {
        lua.L_unref(L, lua.REGISTRYINDEX, _lua_locale_cache.table_reference)
        lua.newtable(L)
        _lua_locale_cache.table_reference = lua.L_ref(L, lua.REGISTRYINDEX)
        _lua_locale_cache.cached_generation = current_generation
    }

    lua.rawgeti(L, lua.REGISTRYINDEX, lua.Integer(_lua_locale_cache.table_reference))
    return lua.gettop(L)
}

@(private = "file")
lua_slot_to_temporary_string :: proc(L: ^lua.State, index: i32, buffer: []u8, buffer_offset: ^int) -> string {
    switch lua.type(L, index) {
    case .STRING:
        return lua_argument_string(L, index)

    case .NUMBER:
        if buffer_offset^ + 64 <= len(buffer) {
            rendered := lua_number_to_buffer(L, index, buffer[buffer_offset^:])
            buffer_offset^ += len(rendered)
            return rendered
        }

        return lua_argument_text(L, index)

    case .BOOLEAN:
        return bool(lua.toboolean(L, index)) ? "true" : "false"

    case .NIL, .NONE:
        return ""

    case .TABLE, .FUNCTION, .USERDATA, .THREAD, .LIGHTUSERDATA:
        // Duplicate onto stack top before calling lua.L_tostring so the original slot is never mutated
        lua.pushvalue(L, index)
        string_length: uint
        cstring_value := lua.L_tostring(L, -1, &string_length)
        cloned := ""
        if cstring_value != nil && string_length > 0 {
            cloned = strings.clone(string((cast([^]u8)cstring_value)[:string_length]), context.temp_allocator)
        }
        lua.pop(L, 2)
        return cloned
    }

    return ""
}

// =============================================================================
// Lua Procedures (Retrieval & Inspection)
// =============================================================================

@(private = "file")
lua_locale_get :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    argument_count := lua.gettop(L)

    hash: Resource_Hash
    if argument_count >= 2 {
        namespace := lua_argument_string(L, 1)
        name := lua_argument_string(L, 2)
        hash = resource_hash(namespace, name)
    } else {
        resource_identifier := lua_argument_string(L, 1)
        hash = resource_hash(resource_identifier)
    }

    cache_table_index := get_locale_cache_table(L)
    cache_key := lua.Integer(cast(i64)hash)

    lua.rawgeti(L, cache_table_index, cache_key)
    if lua.type(L, -1) == .STRING {
        lua.remove(L, cache_table_index)
        return 1
    }
    lua.pop(L, 1)

    if value, found := locale_resolve_by_hash(hash); found {
        lua_push_string(L, value)
        lua.pushvalue(L, -1)
        lua.rawseti(L, cache_table_index, cache_key)
        lua.remove(L, cache_table_index)
        return 1
    }

    lua.pop(L, 1)

    if argument_count >= 2 {
        return lua_return_string(L, locale_get(lua_argument_string(L, 1), lua_argument_string(L, 2)))
    }

    return lua_return_string(L, lua_argument_string(L, 1))
}

@(private = "file")
lua_locale_exists :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    argument_count := lua.gettop(L)

    if argument_count >= 2 {
        namespace := lua_argument_string(L, 1)
        name := lua_argument_string(L, 2)
        return lua_return_boolean(L, locale_exists(namespace, name))
    }

    resource_identifier := lua_argument_string(L, 1)
    return lua_return_boolean(L, locale_exists(resource_identifier))
}

@(private = "file")
lua_locale_tokens :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    resource_identifier := lua_argument_string(L, 1)

    if !lua.istable(L, 2) {
        return lua_return_string(L, locale_get(resource_identifier))
    }

    stack_tokens: [MAXIMUM_STACK_LOCALE_ARGUMENTS]Locale_Argument
    stack_buffer: [512]u8
    buffer_offset := 0
    token_count := 0
    overflow_tokens: [dynamic]Locale_Argument
    using_overflow := false

    lua.pushnil(L)
    for lua.next(L, 2) != 0 {
        key := lua_slot_to_temporary_string(L, -2, stack_buffer[:], &buffer_offset)
        value := lua_slot_to_temporary_string(L, -1, stack_buffer[:], &buffer_offset)
        entry := Locale_Argument {
            key   = key,
            value = value,
        }

        if !using_overflow && token_count < MAXIMUM_STACK_LOCALE_ARGUMENTS {
            stack_tokens[token_count] = entry
            token_count += 1
        } else {
            if !using_overflow {
                overflow_tokens = make([dynamic]Locale_Argument, 0, MAXIMUM_STACK_LOCALE_ARGUMENTS * 2, context.temp_allocator)
                append(&overflow_tokens, ..stack_tokens[:token_count])
                using_overflow = true
            }
            append(&overflow_tokens, entry)
        }

        lua.pop(L, 1)
    }

    tokens_slice := using_overflow ? overflow_tokens[:] : stack_tokens[:token_count]
    result := locale_tokens(resource_identifier, tokens_slice, context.temp_allocator)

    return lua_return_string(L, result)
}

@(private = "file")
lua_locale_format :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    resource_identifier := lua_argument_string(L, 1)
    argument_count := lua.gettop(L)

    if argument_count <= 1 {
        return lua_return_string(L, locale_get(resource_identifier))
    }

    payload_count := int(argument_count - 1)
    stack_buffer: [512]u8
    buffer_offset := 0

    stack_storage: [MAXIMUM_STACK_LOCALE_ARGUMENTS]Locale_Format_Storage
    stack_arguments: [MAXIMUM_STACK_LOCALE_ARGUMENTS]any

    overflow_storage: []Locale_Format_Storage
    overflow_arguments: []any
    storage_slice := stack_storage[:]
    arguments_slice := stack_arguments[:]

    if payload_count > MAXIMUM_STACK_LOCALE_ARGUMENTS {
        overflow_storage = make([]Locale_Format_Storage, payload_count, context.temp_allocator)
        overflow_arguments = make([]any, payload_count, context.temp_allocator)
        storage_slice = overflow_storage
        arguments_slice = overflow_arguments
    }

    for index: i32 = 2; index <= argument_count; index += 1 {
        slot_index := int(index - 2)

        switch lua.type(L, index) {
        case .NUMBER:
            if lua.isinteger(L, index) {
                storage_slice[slot_index].integer_value = int(lua.tointeger(L, index))
                arguments_slice[slot_index] = storage_slice[slot_index].integer_value
            } else {
                storage_slice[slot_index].float_value = f32(lua.tonumber(L, index))
                arguments_slice[slot_index] = storage_slice[slot_index].float_value
            }

        case .BOOLEAN:
            storage_slice[slot_index].boolean_value = bool(lua.toboolean(L, index))
            arguments_slice[slot_index] = storage_slice[slot_index].boolean_value

        case .STRING, .NONE, .NIL, .TABLE, .FUNCTION, .USERDATA, .THREAD, .LIGHTUSERDATA:
            storage_slice[slot_index].string_value = lua_slot_to_temporary_string(L, index, stack_buffer[:], &buffer_offset)
            arguments_slice[slot_index] = storage_slice[slot_index].string_value
        }
    }

    formatted_text := locale_format(resource_identifier, ..arguments_slice[:payload_count])

    return lua_return_string(L, formatted_text)
}

// =============================================================================
// Lua Procedures (Locale Switching & Diagnostics)
// =============================================================================

@(private = "file")
lua_locale_set :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    locale_code := lua_argument_string(L, 1)

    return lua_return_boolean(L, set_locale(locale_code))
}

@(private = "file")
lua_locale_get_current :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_string(L, get_locale())
}

@(private = "file")
lua_locale_set_default :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    locale_code := lua_argument_string(L, 1)
    set_default_locale(locale_code)

    return 0
}

@(private = "file")
lua_locale_get_default :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_string(L, get_default_locale())
}

@(private = "file")
lua_locale_get_available :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    locales := get_available_locales(context.temp_allocator)

    lua.newtable(L)
    for code, index in locales {
        lua_push_string(L, code)
        lua.rawseti(L, -2, lua.Integer(index + 1))
    }

    return 1
}

@(private = "file")
lua_locale_is_available :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    locale_code := lua_argument_string(L, 1)

    return lua_return_boolean(L, locale_is_available(locale_code))
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_LOCALE_FUNCTIONS := [?]Lua_Function {
    {"get", lua_locale_get},
    {"text", lua_locale_get},
    {"exists", lua_locale_exists},
    {"tokens", lua_locale_tokens},
    {"format", lua_locale_format},
    {"set", lua_locale_set},
    {"current", lua_locale_get_current},
    {"set_default", lua_locale_set_default},
    {"default", lua_locale_get_default},
    {"get_available", lua_locale_get_available},
    {"is_available", lua_locale_is_available},
}

@(private = "file")
module_locale := Lua_Module{"slate.locale", MODULE_LOCALE_FUNCTIONS[:]}

@(private)
script_register_module_locale :: proc() {
    script_register_module(&module_locale)
}
