package slate

import "base:runtime"
import lua "vendor:lua/5.5"

// =============================================================================
// Lua Procedures
// =============================================================================

@(private = "file")
lua_terminal_log :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    stack_buffer: [1024]u8
    terminal_log(lua_format_arguments_buffer(L, stack_buffer[:], context.temp_allocator))

    return 0
}

@(private = "file")
lua_terminal_clear :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    terminal_clear()

    return 0
}

@(private = "file")
lua_terminal_is_open :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_boolean(L, terminal_is_open())
}

@(private = "file")
lua_terminal_set_open :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    terminal_set_open(lua_argument_boolean(L, 1, true))

    return 0
}

@(private = "file")
lua_terminal_toggle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    terminal_toggle()

    return 0
}

@(private = "file")
lua_terminal_set_scale :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    terminal_set_scale(lua_argument_float(L, 1, 1.0))

    return 0
}

@(private = "file")
lua_terminal_get_scale :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_float(L, terminal_get_scale())
}

@(private = "file")
lua_terminal_register_command :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if lua.type(L, 1) != .STRING || !lua.isfunction(L, 2) {
        return lua_return_boolean(L, false)
    }

    command_name := lua_argument_string(L, 1)
    description := lua_argument_string(L, 3, "")
    usage := lua_argument_string(L, 4, "")

    script_reference := script_create_reference(L, 2)
    terminal_register_script_command(command_name, script_reference, description, usage)

    return lua_return_boolean(L, true)
}

@(private = "file")
lua_terminal_unregister_command :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    command_name := lua_argument_string(L, 1)

    return lua_return_boolean(L, terminal_unregister_command(command_name))
}

@(private = "file")
lua_terminal_load_theme :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_boolean(L, terminal_load_theme(lua_argument_string(L, 1)))
}

@(private = "file")
lua_terminal_reset_theme :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    terminal_reset_theme()

    return 0
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_TERMINAL_FUNCTIONS := [?]Lua_Function {
    {"log", lua_terminal_log},
    {"clear", lua_terminal_clear},
    {"is_open", lua_terminal_is_open},
    {"set_open", lua_terminal_set_open},
    {"toggle", lua_terminal_toggle},
    {"set_scale", lua_terminal_set_scale},
    {"get_scale", lua_terminal_get_scale},
    {"register_command", lua_terminal_register_command},
    {"unregister_command", lua_terminal_unregister_command},
    {"load_theme", lua_terminal_load_theme},
    {"reset_theme", lua_terminal_reset_theme},
}

@(private = "file")
module_terminal := Lua_Module{"slate.terminal", MODULE_TERMINAL_FUNCTIONS[:]}

@(private)
script_register_module_terminal :: proc() {
    script_register_module(&module_terminal)
}
