package slate

import "base:runtime"
import "log"
import lua "vendor:lua/5.5"

// =============================================================================
// Constants & Metatables
// =============================================================================

@(private)
SCENE_METATABLE :: "slate.Scene_Handle"

@(private = "file")
Scene_Target_Kind :: enum {
    None,
    Handle,
    Resource_ID,
}

// =============================================================================
// Implementation Helpers
// =============================================================================

@(private = "file")
read_optional_scene_flags :: proc(L: ^lua.State, table_index: i32, is_opaque: ^bool, is_blocking: ^bool) {
    if !lua.istable(L, table_index) {
        return
    }

    lua.getfield(L, table_index, "is_opaque")
    if lua.type(L, -1) == .BOOLEAN {
        is_opaque^ = bool(lua.toboolean(L, -1))
    }
    lua.pop(L, 1)

    lua.getfield(L, table_index, "is_blocking")
    if lua.type(L, -1) == .BOOLEAN {
        is_blocking^ = bool(lua.toboolean(L, -1))
    }
    lua.pop(L, 1)
}

@(private = "file")
make_lua_scene_definition :: #force_inline proc(is_opaque: bool, is_blocking: bool, script_reference: Script_Reference, is_factory: bool = false, name: string = "", owns_name: bool = false, callback_flags: Scene_Callback_Flags = {}) -> Scene {
    return Scene {
        name = name,
        owns_name = owns_name,
        is_opaque = is_opaque,
        is_blocking = is_blocking,
        script_reference = script_reference,
        script_is_factory = is_factory,
        callback_flags = callback_flags,
        on_enter = lua_scene_on_enter,
        on_exit = lua_scene_on_exit,
        on_pause = lua_scene_on_pause,
        on_resume = lua_scene_on_resume,
        on_fixed_step = lua_scene_on_fixed_step,
        on_step = lua_scene_on_step,
        on_draw = lua_scene_on_draw,
        on_draw_gui = lua_scene_on_draw_gui,
        destroy = lua_scene_destroy,
    }
}

@(private = "file")
build_lua_scene_from_stack :: proc(L: ^lua.State, caller_name: string) -> (scene: Scene, valid: bool) {
    if !lua.istable(L, 1) {
        log.errorf("%s: expected a scene table as argument 1", caller_name)
        return {}, false
    }

    scene_name := "Unnamed_Lua_Scene"
    lua.getfield(L, 1, "name")
    if lua.type(L, -1) == .STRING {
        scene_name = lua_argument_string(L, -1, scene_name)
    }
    cloned_name := scene_clone_name(scene_name)
    lua.pop(L, 1)

    is_opaque := false
    is_blocking := true
    read_optional_scene_flags(L, 1, &is_opaque, &is_blocking)

    callback_flags := script_inspect_scene_callbacks(L, 1)
    reference := script_create_reference(L, 1)

    return make_lua_scene_definition(is_opaque, is_blocking, reference, is_factory = false, name = cloned_name, owns_name = true, callback_flags = callback_flags), true
}

@(private = "file")
resolve_lua_scene_target :: #force_inline proc(L: ^lua.State, index: i32) -> (kind: Scene_Target_Kind, handle: Scene_Handle, resource_id: string) {
    if lua.isuserdata(L, index) {
        if resolved_handle, valid := script_to_handle(L, index, SCENE_METATABLE, Scene); valid {
            return .Handle, resolved_handle, ""
        }
        return .None, {}, ""
    }

    if lua.type(L, index) == .STRING {
        return .Resource_ID, {}, lua_argument_string(L, index)
    }

    return .None, {}, ""
}

@(private = "file")
dispatch_lua_scene_transition :: proc(L: ^lua.State, is_replace: bool) -> i32 {
    caller_name := is_replace ? "slate.scene.replace" : "slate.scene.push"
    arguments_reference := script_pack_arguments(L, 2)
    transferred_arguments := false
    defer if !transferred_arguments && arguments_reference != SCRIPT_REFERENCE_NIL {
        script_destroy_reference(&arguments_reference)
    }

    if lua.isuserdata(L, 1) {
        handle, valid := script_to_handle(L, 1, SCENE_METATABLE, Scene)
        if !valid {
            log.errorf("%s: invalid Scene_Handle", caller_name)
            return 0
        }

        transferred_arguments = true
        if is_replace {
            scene_replace_handle_with_script_arguments(handle, arguments_reference)
        } else {
            scene_push_handle_with_script_arguments(handle, arguments_reference)
        }
        return 0
    }

    if lua.type(L, 1) == .STRING {
        transferred_arguments = true
        resource_id := lua_argument_string(L, 1)
        if is_replace {
            scene_replace_resource_id_with_script_arguments(resource_id, arguments_reference)
        } else {
            scene_push_resource_id_with_script_arguments(resource_id, arguments_reference)
        }
        return 0
    }

    if lua.istable(L, 1) {
        inline_scene, valid := build_lua_scene_from_stack(L, caller_name)
        if !valid {
            return 0
        }

        transferred_arguments = true
        if is_replace {
            scene_replace_inline_with_script_arguments(inline_scene, arguments_reference)
        } else {
            scene_push_inline_with_script_arguments(inline_scene, arguments_reference)
        }
        return 0
    }

    log.errorf("%s: expected a Scene_Handle, resource ID string, or scene table as argument 1", caller_name)
    return 0
}

// =============================================================================
// Lua Procedures (Registration & Inspection)
// =============================================================================

@(private = "file")
lua_scene_register :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    if lua.type(L, 1) != .STRING {
        log.error("slate.scene.register: expected a resource ID string as argument 1")
        return lua_return_nil(L)
    }

    resource_id := lua_argument_string(L, 1)
    if len(resource_id) == 0 {
        log.error("slate.scene.register: resource ID cannot be empty")
        return lua_return_nil(L)
    }

    is_factory := lua.isfunction(L, 2)
    is_prototype := lua.istable(L, 2)
    if !is_factory && !is_prototype {
        log.errorf("slate.scene.register: expected a factory function or scene table for '%s'", resource_id)
        return lua_return_nil(L)
    }

    is_opaque := false
    is_blocking := true

    if is_prototype {
        read_optional_scene_flags(L, 2, &is_opaque, &is_blocking)
    }

    if lua.istable(L, 3) {
        read_optional_scene_flags(L, 3, &is_opaque, &is_blocking)
    } else {
        if lua.type(L, 3) == .BOOLEAN {
            is_opaque = bool(lua.toboolean(L, 3))
        }
        if lua.type(L, 4) == .BOOLEAN {
            is_blocking = bool(lua.toboolean(L, 4))
        }
    }

    blueprint_reference := script_create_reference(L, 2)
    definition := make_lua_scene_definition(is_opaque, is_blocking, blueprint_reference, is_factory = is_factory)

    handle := register_scene(resource_id, definition)
    if handle.generation == 0 {
        return lua_return_nil(L)
    }

    script_push_handle(L, handle, SCENE_METATABLE)
    return 1
}

@(private = "file")
lua_scene_unregister :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    switch kind, handle, resource_id := resolve_lua_scene_target(L, 1); kind {
    case .Handle:
        return lua_return_boolean(L, unregister_scene(handle))
    case .Resource_ID:
        return lua_return_boolean(L, unregister_scene(resource_id))
    case .None:
        return lua_return_boolean(L, false)
    }

    return lua_return_boolean(L, false)
}

@(private = "file")
lua_scene_get :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    handle, exists := get_scene_handle(lua_argument_string(L, 1))
    if !exists {
        return lua_return_nil(L)
    }

    script_push_handle(L, handle, SCENE_METATABLE)
    return 1
}

@(private = "file")
lua_scene_is_valid :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    switch kind, handle, resource_id := resolve_lua_scene_target(L, 1); kind {
    case .Handle:
        return lua_return_boolean(L, scene_is_valid(handle))
    case .Resource_ID:
        return lua_return_boolean(L, scene_is_valid(resource_id))
    case .None:
        return lua_return_boolean(L, false)
    }

    return lua_return_boolean(L, false)
}

@(private = "file")
lua_scene_get_id :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    handle, valid := script_to_handle(L, 1, SCENE_METATABLE, Scene)
    if !valid {
        return lua_return_nil(L)
    }

    if resource_id, exists := scene_get_id(handle); exists {
        return lua_return_string(L, resource_id)
    }

    return lua_return_nil(L)
}

// =============================================================================
// Lua Procedures (Transitions & Stack Queries)
// =============================================================================

@(private = "file")
lua_scene_push :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    return dispatch_lua_scene_transition(L, is_replace = false)
}

@(private = "file")
lua_scene_pop :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    arguments_reference := script_pack_arguments(L, 1)
    scene_pop_with_script_arguments(arguments_reference)

    return 0
}

@(private = "file")
lua_scene_replace :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    return dispatch_lua_scene_transition(L, is_replace = true)
}

@(private = "file")
lua_scene_clear :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    scene_clear()

    return 0
}

@(private = "file")
lua_scene_get_count :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_integer(L, scene_get_count())
}

@(private = "file")
lua_scene_get_active :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    active_instance, exists := scene_get_active()
    if !exists || !script_push_reference(L, active_instance.script_reference) {
        return lua_return_nil(L)
    }

    return 1
}

@(private = "file")
lua_scene_get_active_handle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    handle, exists := scene_get_active_handle()
    if !exists {
        return lua_return_nil(L)
    }

    script_push_handle(L, handle, SCENE_METATABLE)
    return 1
}

@(private = "file")
lua_scene_get_active_id :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    resource_id, exists := scene_get_active_id()
    if !exists {
        return lua_return_nil(L)
    }

    return lua_return_string(L, resource_id)
}

@(private = "file")
lua_scene_is_active :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    switch kind, handle, resource_id := resolve_lua_scene_target(L, 1); kind {
    case .Handle:
        return lua_return_boolean(L, scene_is_active(handle))
    case .Resource_ID:
        return lua_return_boolean(L, scene_is_active(resource_id))
    case .None:
        return lua_return_boolean(L, false)
    }

    return lua_return_boolean(L, false)
}

@(private = "file")
lua_scene_is_in_stack :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    switch kind, handle, resource_id := resolve_lua_scene_target(L, 1); kind {
    case .Handle:
        return lua_return_boolean(L, scene_is_in_stack(handle))
    case .Resource_ID:
        return lua_return_boolean(L, scene_is_in_stack(resource_id))
    case .None:
        return lua_return_boolean(L, false)
    }

    return lua_return_boolean(L, false)
}

// =============================================================================
// Odin Callback Relays
// =============================================================================

@(private = "file")
call_executing_scene_method :: #force_inline proc(method_name: cstring, reset_render_on_error: bool = false) {
    instance, exists := scene_get_executing_scene()
    if exists && instance.script_reference != SCRIPT_REFERENCE_NIL {
        script_call_method_cstring(instance.script_reference, method_name, reset_render_on_error = reset_render_on_error)
    }
}

@(private = "file")
call_executing_scene_method_with_script_arguments :: #force_inline proc(method_name: cstring) {
    instance, exists := scene_get_executing_scene()
    if exists && instance.script_reference != SCRIPT_REFERENCE_NIL {
        arguments_reference := scene_get_executing_script_arguments()
        script_call_method_cstring(instance.script_reference, method_name, proc(L: ^lua.State, user_data: rawptr) -> i32 {
                reference := (^Script_Reference)(user_data)^
                return script_push_packed_arguments(L, reference)
            }, &arguments_reference)
    }
}

@(private = "file")
call_executing_scene_step_method :: #force_inline proc(method_name: cstring, delta_time: f32) {
    instance, exists := scene_get_executing_scene()
    if exists && instance.script_reference != SCRIPT_REFERENCE_NIL {
        delta_copy := delta_time
        script_call_method_cstring(instance.script_reference, method_name, proc(L: ^lua.State, user_data: rawptr) -> i32 {
                delta_pointer := (^f32)(user_data)
                lua.pushnumber(L, lua.Number(delta_pointer^))
                return 1
            }, &delta_copy)
    }
}

@(private = "file")
lua_scene_on_enter :: proc() {
    call_executing_scene_method_with_script_arguments("on_enter")
}

@(private = "file")
lua_scene_on_exit :: proc() {
    call_executing_scene_method("on_exit")
}

@(private = "file")
lua_scene_on_pause :: proc() {
    call_executing_scene_method("on_pause")
}

@(private = "file")
lua_scene_on_resume :: proc() {
    call_executing_scene_method_with_script_arguments("on_resume")
}

@(private = "file")
lua_scene_on_fixed_step :: proc(fixed_delta_time: f32) {
    call_executing_scene_step_method("on_fixed_step", fixed_delta_time)
}

@(private = "file")
lua_scene_on_step :: proc(delta_time: f32) {
    call_executing_scene_step_method("on_step", delta_time)
}

@(private = "file")
lua_scene_on_draw :: proc(delta_time: f32, alpha: f32) {
    instance, exists := scene_get_executing_scene()
    if exists && instance.script_reference != SCRIPT_REFERENCE_NIL {
        Draw_Payload :: struct {
            delta_time: f32,
            alpha:      f32,
        }
        payload := Draw_Payload{delta_time, alpha}

        script_call_method_cstring(instance.script_reference, "on_draw", proc(L: ^lua.State, user_data: rawptr) -> i32 {
                payload_pointer := (^Draw_Payload)(user_data)
                lua.pushnumber(L, lua.Number(payload_pointer.delta_time))
                lua.pushnumber(L, lua.Number(payload_pointer.alpha))
                return 2
            }, &payload, reset_render_on_error = true)
    }
}

@(private = "file")
lua_scene_on_draw_gui :: proc() {
    call_executing_scene_method("on_draw_gui", reset_render_on_error = true)
}

@(private = "file")
lua_scene_destroy :: proc() {
    call_executing_scene_method("destroy")
}

// =============================================================================
// Function Tables & Registration
// =============================================================================

@(private = "file")
SCENE_HANDLE_METHODS := [?]Lua_Function {
    {"is_valid", lua_scene_is_valid},
    {"get_id", lua_scene_get_id},
    {"push", lua_scene_push},
    {"replace", lua_scene_replace},
    {"is_active", lua_scene_is_active},
    {"is_in_stack", lua_scene_is_in_stack},
    {"unregister", lua_scene_unregister},
}

@(private = "file")
MODULE_SCENE_FUNCTIONS := [?]Lua_Function {
    {"register", lua_scene_register},
    {"unregister", lua_scene_unregister},
    {"get", lua_scene_get},
    {"is_valid", lua_scene_is_valid},
    {"get_id", lua_scene_get_id},
    {"push", lua_scene_push},
    {"pop", lua_scene_pop},
    {"replace", lua_scene_replace},
    {"clear", lua_scene_clear},
    {"get_count", lua_scene_get_count},
    {"get_active", lua_scene_get_active},
    {"get_active_handle", lua_scene_get_active_handle},
    {"get_active_id", lua_scene_get_active_id},
    {"is_active", lua_scene_is_active},
    {"is_in_stack", lua_scene_is_in_stack},
}

@(private = "file")
module_scene := Lua_Module{"slate.scene", MODULE_SCENE_FUNCTIONS[:]}

@(private)
script_register_module_scene :: proc() {
    script_register_handle_metatable(SCENE_METATABLE, SCENE_HANDLE_METHODS[:])
    script_register_module(&module_scene)
}
