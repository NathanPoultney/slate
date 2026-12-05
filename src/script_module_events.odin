package slate

import "base:runtime"
import lua "vendor:lua/5.5"

// =============================================================================
// Constants
// =============================================================================

@(private = "file")
MAXIMUM_STACK_UNPACKED_EVENT_ARGUMENTS :: 8

// =============================================================================
// Lua Procedures (slate.events)
// =============================================================================

@(private = "file")
lua_events_on :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if lua.type(L, 1) != .STRING || !lua.isfunction(L, 2) {
        return 0
    }

    event_name_buffer: [128]u8
    event_name := normalise_script_event_name(lua_argument_string(L, 1), &event_name_buffer)
    if len(event_name) == 0 {
        return 0
    }

    // Push master events table from registry
    script_push_events_table(L)

    // subtable = events_table[event_name]
    lua_push_string(L, event_name)
    lua.rawget(L, -2)

    if !lua.istable(L, -1) {
        lua.pop(L, 1) // Pop nil
        lua.newtable(L)
        lua_push_string(L, event_name)
        lua.pushvalue(L, -2)
        lua.rawset(L, -4) // events_table[event_name] = new_table
    }

    listener_count := lua.rawlen(L, -1)
    lua.pushvalue(L, 2)
    lua.rawseti(L, -2, lua.Integer(listener_count + 1))

    lua.pop(L, 2)

    script_refresh_lifecycle_event_flags(L)

    lua.pushvalue(L, 2)
    return 1
}

@(private = "file")
lua_events_off :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if lua.type(L, 1) != .STRING {
        return 0
    }

    event_name_buffer: [128]u8
    event_name := normalise_script_event_name(lua_argument_string(L, 1), &event_name_buffer)
    if len(event_name) == 0 {
        return 0
    }

    script_push_events_table(L)
    lua_push_string(L, event_name)
    lua.rawget(L, -2)

    if !lua.istable(L, -1) {
        lua.pop(L, 2)
        return 0
    }

    subtable_index := lua.gettop(L)

    // If no callback function provided, unregister the entire event table
    if lua.isnoneornil(L, 2) {
        lua.pop(L, 1)
        lua_push_string(L, event_name)
        lua.pushnil(L)
        lua.rawset(L, -3)
        lua.pop(L, 1)
        script_refresh_lifecycle_event_flags(L)
        return 0
    }

    listener_count := int(lua.rawlen(L, subtable_index))
    found_index := -1

    for index := 1; index <= listener_count; index += 1 {
        lua.rawgeti(L, subtable_index, lua.Integer(index))
        if lua.rawequal(L, -1, 2) {
            found_index = index
            lua.pop(L, 1)
            break
        }
        lua.pop(L, 1)
    }

    if found_index != -1 {
        for index := found_index; index < listener_count; index += 1 {
            lua.rawgeti(L, subtable_index, lua.Integer(index + 1))
            lua.rawseti(L, subtable_index, lua.Integer(index))
        }
        lua.pushnil(L)
        lua.rawseti(L, subtable_index, lua.Integer(listener_count))
    }

    lua.pop(L, 2)
    script_refresh_lifecycle_event_flags(L)

    return 0
}

@(private = "file")
lua_events_emit :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if lua.type(L, 1) != .STRING {
        return 0
    }

    event_name_buffer: [128]u8
    event_name := normalise_script_event_name(lua_argument_string(L, 1), &event_name_buffer)
    if len(event_name) == 0 {
        return 0
    }

    payload_argument_count := lua.gettop(L) - 1

    script_dispatch_event_impl(L, event_name, proc(L: ^lua.State, user_data: rawptr) -> i32 {
            count := (^i32)(user_data)^
            for argument_index: i32 = 2; argument_index <= 1 + count; argument_index += 1 {
                lua.pushvalue(L, argument_index)
            }
            return count
        }, &payload_argument_count, expected_argument_count = payload_argument_count, deduplicate_errors = false)

    event_hash := resource_hash(event_name)
    if event_has_odin_listeners(event_hash) {
        total_arguments := int(payload_argument_count)
        if total_arguments <= 0 {
            event_dispatch_odin(event_hash, nil)
        } else {
            stack_values: [MAXIMUM_STACK_UNPACKED_EVENT_ARGUMENTS]Event_Value
            heap_values: []Event_Value
            target_slice: []Event_Value

            if total_arguments <= MAXIMUM_STACK_UNPACKED_EVENT_ARGUMENTS {
                target_slice = stack_values[:total_arguments]
            } else {
                heap_values = make([]Event_Value, total_arguments, context.temp_allocator)
                target_slice = heap_values
            }

            for slot_index in 0 ..< total_arguments {
                lua_index := i32(2 + slot_index)
                switch lua.type(L, lua_index) {
                case .BOOLEAN:
                    target_slice[slot_index] = bool(lua.toboolean(L, lua_index))
                case .NUMBER:
                    if lua.isinteger(L, lua_index) {
                        target_slice[slot_index] = int(lua.tointeger(L, lua_index))
                    } else {
                        target_slice[slot_index] = f64(lua.tonumber(L, lua_index))
                    }
                case .STRING:
                    target_slice[slot_index] = lua_argument_string(L, lua_index)
                case .NONE, .NIL, .TABLE, .FUNCTION, .USERDATA, .THREAD, .LIGHTUSERDATA:
                    target_slice[slot_index] = nil
                }
            }

            event_dispatch_odin(event_hash, target_slice)
        }
    }

    return 0
}

@(private = "file")
lua_events_clear :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    if lua.type(L, 1) == .STRING {
        // Clear listeners for a specific event
        event_name_buffer: [128]u8
        event_name := normalise_script_event_name(lua_argument_string(L, 1), &event_name_buffer)
        if len(event_name) == 0 {
            return 0
        }

        script_push_events_table(L)
        lua_push_string(L, event_name)
        lua.pushnil(L)
        lua.rawset(L, -3)
        lua.pop(L, 1)
        script_refresh_lifecycle_event_flags(L)
    } else {
        // Safely reallocate and replace the events table without modifying keys during iteration
        script_reset_events_table(L)
    }

    return 0
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_EVENTS_FUNCTIONS := [?]Lua_Function{{"on", lua_events_on}, {"off", lua_events_off}, {"emit", lua_events_emit}, {"clear", lua_events_clear}}

@(private = "file")
module_events := Lua_Module{"slate.events", MODULE_EVENTS_FUNCTIONS[:]}

@(private)
script_register_module_events :: proc() {
    script_register_module(&module_events)
}
