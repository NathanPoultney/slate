package slate

import "base:runtime"
import "core:strings"
import "log"
import lua "vendor:lua/5.5"

// =============================================================================
// Lua Procedures
// =============================================================================

@(private = "file")
lua_log_debug :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    stack_buffer: [1024]u8
    log.debug(lua_format_arguments_buffer(L, stack_buffer[:], context.temp_allocator))

    return 0
}

@(private = "file")
lua_log_info :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    stack_buffer: [1024]u8
    log.info(lua_format_arguments_buffer(L, stack_buffer[:], context.temp_allocator))

    return 0
}

@(private = "file")
lua_log_mod :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    stack_buffer: [1024]u8
    log.mod(lua_format_arguments_buffer(L, stack_buffer[:], context.temp_allocator))

    return 0
}

@(private = "file")
lua_log_pass :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    stack_buffer: [1024]u8
    log.pass(lua_format_arguments_buffer(L, stack_buffer[:], context.temp_allocator))

    return 0
}

@(private = "file")
lua_log_warn :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    stack_buffer: [1024]u8
    log.warn(lua_format_arguments_buffer(L, stack_buffer[:], context.temp_allocator))

    return 0
}

@(private = "file")
lua_log_error :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    stack_buffer: [1024]u8
    log.error(lua_format_arguments_buffer(L, stack_buffer[:], context.temp_allocator))

    return 0
}

@(private = "file")
lua_log_fatal :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    stack_buffer: [1024]u8
    log.fatal(lua_format_arguments_buffer(L, stack_buffer[:], context.temp_allocator))

    return 0
}

@(private = "file")
lua_log_set_level :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if lua.isnumber(L, 1) {
        log.set_log_level(log.Level(lua_argument_integer(L, 1)))
    } else if lua.isstring(L, 1) {
        level_string := strings.to_lower(lua_argument_string(L, 1), context.temp_allocator)
        switch level_string {
        case "none":
            log.set_log_level(.None)
        case "debug":
            log.set_log_level(.Debug)
        case "info":
            log.set_log_level(.Info)
        case "mod":
            log.set_log_level(.Mod)
        case "pass":
            log.set_log_level(.Pass)
        case "warn", "warning":
            log.set_log_level(.Warning)
        case "error":
            log.set_log_level(.Error)
        case "fatal":
            log.set_log_level(.Fatal)
        }
    }

    return 0
}

@(private = "file")
lua_log_set_colour :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    log.set_colour_enabled(lua_argument_boolean(L, 1, true))

    return 0
}

@(private = "file")
lua_log_set_timestamp :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    log.set_timestamp_enabled(lua_argument_boolean(L, 1, true))

    return 0
}

@(private = "file")
lua_log_set_location :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    log.set_location_enabled(lua_argument_boolean(L, 1, true))

    return 0
}

@(private = "file")
lua_log_set_indent :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    log.set_indent(lua_argument_integer(L, 1))

    return 0
}

@(private = "file")
lua_log_reset_indent :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    log.reset_indent()

    return 0
}

@(private = "file")
lua_log_increase_indent :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    log.increase_indent()

    return 0
}

@(private = "file")
lua_log_decrease_indent :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    log.decrease_indent()

    return 0
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_LOG_FUNCTIONS := [?]Lua_Function {
    {"debug", lua_log_debug},
    {"info", lua_log_info},
    {"mod", lua_log_mod},
    {"pass", lua_log_pass},
    {"warn", lua_log_warn},
    {"error", lua_log_error},
    {"fatal", lua_log_fatal},
    {"set_level", lua_log_set_level},
    {"set_colour", lua_log_set_colour},
    {"set_timestamp", lua_log_set_timestamp},
    {"set_location", lua_log_set_location},
    {"set_indent", lua_log_set_indent},
    {"reset_indent", lua_log_reset_indent},
    {"increase_indent", lua_log_increase_indent},
    {"decrease_indent", lua_log_decrease_indent},
}

@(private = "file")
module_log := Lua_Module{"slate.log", MODULE_LOG_FUNCTIONS[:]}

@(private)
script_register_module_log :: proc() {
    script_register_module(&module_log)
}
