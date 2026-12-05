package slate

import "core:mem"
import "core:slice"
import "core:strings"

import "log"

// =============================================================================
// Types & Handles
// =============================================================================

Scene_Create_Proc :: #type proc() -> rawptr

Scene_Callback_Flag :: enum {
    On_Enter,
    On_Exit,
    On_Pause,
    On_Resume,
    On_Fixed_Step,
    On_Step,
    On_Draw,
    On_Draw_Gui,
    Destroy,
}

Scene_Callback_Flags :: bit_set[Scene_Callback_Flag]

Scene :: struct {
    name:              string,
    owns_name:         bool,
    is_opaque:         bool,
    is_blocking:       bool,
    create:            Scene_Create_Proc,
    on_enter:          proc(),
    on_exit:           proc(),
    on_pause:          proc(),
    on_resume:         proc(),
    on_fixed_step:     proc(delta_time: f32),
    on_step:           proc(delta_time: f32),
    on_draw:           proc(delta_time: f32, alpha: f32),
    on_draw_gui:       proc(),
    destroy:           proc(),
    script_reference:  Script_Reference, // Defaults to SCRIPT_REFERENCE_NIL for native Odin scenes
    script_is_factory: bool,
    callback_flags:    Scene_Callback_Flags,
}

Scene_Handle :: Handle(Scene)

Scene_Instance :: struct {
    definition_handle: Scene_Handle,
    resource_hash:     Resource_Hash,
    name:              string,
    owns_name:         bool,
    is_opaque:         bool,
    is_blocking:       bool,
    user_data:         rawptr,
    script_reference:  Script_Reference,
    on_enter:          proc(),
    on_exit:           proc(),
    on_pause:          proc(),
    on_resume:         proc(),
    on_fixed_step:     proc(delta_time: f32),
    on_step:           proc(delta_time: f32),
    on_draw:           proc(delta_time: f32, alpha: f32),
    on_draw_gui:       proc(),
    destroy:           proc(),
}

Scene_Info :: struct {
    resource_id: string,
    is_opaque:   bool,
    is_blocking: bool,
    is_script:   bool,
    is_factory:  bool,
    is_active:   bool,
    is_in_stack: bool,
}

Scene_Stack_Entry_Info :: struct {
    index:       int,
    name:        string,
    resource_id: string,
    is_opaque:   bool,
    is_blocking: bool,
    is_script:   bool,
    is_top:      bool,
}

@(private = "file")
Scene_Transition_Kind :: enum {
    Push,
    Pop,
    Replace,
    Clear,
}

@(private = "file")
Scene_Transition_Command :: struct {
    kind:                       Scene_Transition_Kind,
    has_definition:             bool,
    definition_handle:          Scene_Handle,
    resource_hash:              Resource_Hash,
    inline_scene:               Scene,
    payload:                    any,
    owns_payload:               bool,
    script_arguments_reference: Script_Reference,
}

// =============================================================================
// State
// =============================================================================

@(private = "file")
_scene_manager: struct {
    is_initialised:           bool,
    is_shutting_down:         bool,
    registry:                 Registry(Scene),
    stack:                    [dynamic]Scene_Instance,
    pending_commands:         [dynamic]Scene_Transition_Command,
    allocator:                mem.Allocator,
    executing_instance:       ^Scene_Instance,
    current_payload:          any,
    current_script_arguments: Script_Reference,
}

// =============================================================================
// Subsystem Descriptor & Lifecycle
// =============================================================================

@(private)
SCENE_SUBSYSTEM :: Subsystem {
    label      = "Scene",
    init       = scene_subsystem_init,
    register   = nil,
    pre_step   = scene_subsystem_pre_step,
    fixed_step = scene_subsystem_fixed_step,
    step       = scene_subsystem_step,
    draw       = scene_subsystem_draw,
    draw_gui   = scene_subsystem_draw_gui,
    shutdown   = scene_manager_shutdown,
}

@(private = "file")
scene_subsystem_init :: proc() -> bool {
    return scene_manager_init()
}

@(private)
scene_manager_init :: proc(allocator := context.allocator) -> bool {
    if _scene_manager.is_initialised {
        return true
    }

    _scene_manager.allocator = allocator
    registry_init(&_scene_manager.registry, scene_release_definition_resources)
    _scene_manager.stack = make([dynamic]Scene_Instance, allocator)
    _scene_manager.pending_commands = make([dynamic]Scene_Transition_Command, allocator)
    _scene_manager.executing_instance = nil
    _scene_manager.current_payload = nil
    _scene_manager.current_script_arguments = SCRIPT_REFERENCE_NIL
    _scene_manager.is_initialised = true

    return true
}

@(private)
scene_manager_shutdown :: proc() {
    if !_scene_manager.is_initialised {
        return
    }

    _scene_manager.is_shutting_down = true

    // Release pending transition commands that never entered the stack without calling on_exit()
    for &command in _scene_manager.pending_commands {
        if (command.kind == .Push || command.kind == .Replace) && !command.has_definition {
            scene_release_definition_resources(&command.inline_scene)
        }

        scene_release_transition_command(&command)
    }

    // Teardown the active scene stack in reverse order while definitions and Lua state are still valid
    clear_scene_stack()

    registry_destroy(&_scene_manager.registry)
    delete(_scene_manager.stack)
    delete(_scene_manager.pending_commands)

    _scene_manager.stack = nil
    _scene_manager.pending_commands = nil
    _scene_manager.executing_instance = nil
    _scene_manager.current_payload = nil
    _scene_manager.current_script_arguments = SCRIPT_REFERENCE_NIL
    _scene_manager.is_shutting_down = false
    _scene_manager.is_initialised = false
}

// =============================================================================
// Registration & Handle Retrieval
// =============================================================================

register_scene :: proc(resource_id: string, scene: Scene) -> Scene_Handle {
    clean_resource_id := strings.trim_space(resource_id)
    if !_scene_manager.is_initialised || _scene_manager.is_shutting_down || len(clean_resource_id) == 0 {
        discarded_scene := scene
        scene_release_definition_resources(&discarded_scene)
        return {}
    }

    scene_hash := register_resource_id(clean_resource_id)
    persistent_name, _ := get_resource_id(scene_hash)

    registered_scene := scene
    if registered_scene.owns_name && len(registered_scene.name) > 0 {
        delete(registered_scene.name, _scene_manager.allocator)
    }
    registered_scene.name = persistent_name
    registered_scene.owns_name = false

    return registry_register(&_scene_manager.registry, scene_hash, registered_scene)
}

unregister_scene_by_handle :: proc(handle: Scene_Handle) -> bool {
    if !_scene_manager.is_initialised || _scene_manager.is_shutting_down {
        return false
    }

    return registry_remove(&_scene_manager.registry, handle)
}

unregister_scene_by_resource_id :: proc(resource_id: string) -> bool {
    if !_scene_manager.is_initialised || _scene_manager.is_shutting_down {
        return false
    }

    return registry_remove(&_scene_manager.registry, resource_hash(resource_id))
}

unregister_scene :: proc {
    unregister_scene_by_handle,
    unregister_scene_by_resource_id,
}

get_scene_handle :: #force_inline proc(resource_id: string) -> (Scene_Handle, bool) #optional_ok {
    return registry_get_handle(&_scene_manager.registry, resource_id)
}

scene_is_valid_by_handle :: #force_inline proc(handle: Scene_Handle) -> bool {
    _, exists := registry_get(&_scene_manager.registry, handle)
    return exists
}

scene_is_valid_by_resource_id :: #force_inline proc(resource_id: string) -> bool {
    _, exists := registry_get(&_scene_manager.registry, resource_id)
    return exists
}

scene_is_valid :: proc {
    scene_is_valid_by_handle,
    scene_is_valid_by_resource_id,
}

scene_get_id :: proc(handle: Scene_Handle) -> (resource_id: string, exists: bool) #optional_ok {
    scene_hash, hash_exists := registry_get_hash_by_handle(&_scene_manager.registry, handle)
    if !hash_exists {
        return "", false
    }

    return get_resource_id(scene_hash)
}

// =============================================================================
// Public Command API
// =============================================================================

scene_push_by_handle :: proc(handle: Scene_Handle, payload: any = nil) {
    queue_scene_handle_transition(.Push, handle, SCRIPT_REFERENCE_NIL, payload)
}

scene_push_by_resource_id :: proc(resource_id: string, payload: any = nil) {
    queue_scene_resource_id_transition(.Push, resource_id, SCRIPT_REFERENCE_NIL, payload)
}

scene_push_inline :: proc(scene: Scene, payload: any = nil) {
    queue_scene_inline_transition(.Push, scene, SCRIPT_REFERENCE_NIL, payload)
}

scene_push :: proc {
    scene_push_by_handle,
    scene_push_by_resource_id,
    scene_push_inline,
}

scene_pop :: proc(payload: any = nil) {
    scene_pop_with_script_arguments(SCRIPT_REFERENCE_NIL, payload)
}

scene_replace_by_handle :: proc(handle: Scene_Handle, payload: any = nil) {
    queue_scene_handle_transition(.Replace, handle, SCRIPT_REFERENCE_NIL, payload)
}

scene_replace_by_resource_id :: proc(resource_id: string, payload: any = nil) {
    queue_scene_resource_id_transition(.Replace, resource_id, SCRIPT_REFERENCE_NIL, payload)
}

scene_replace_inline :: proc(scene: Scene, payload: any = nil) {
    queue_scene_inline_transition(.Replace, scene, SCRIPT_REFERENCE_NIL, payload)
}

scene_replace :: proc {
    scene_replace_by_handle,
    scene_replace_by_resource_id,
    scene_replace_inline,
}

scene_clear :: proc() {
    if !_scene_manager.is_initialised || _scene_manager.is_shutting_down {
        return
    }

    append(&_scene_manager.pending_commands, Scene_Transition_Command{kind = .Clear})
}

// =============================================================================
// Stack Inspection & Executing Context Queries
// =============================================================================

scene_get_count :: #force_inline proc() -> int {
    return len(_scene_manager.stack)
}

scene_get_active :: proc() -> (active_instance: ^Scene_Instance, exists: bool) {
    stack_depth := len(_scene_manager.stack)
    if stack_depth == 0 {
        return nil, false
    }

    return &_scene_manager.stack[stack_depth - 1], true
}

scene_get_active_handle :: proc() -> (handle: Scene_Handle, exists: bool) {
    active_instance, has_active := scene_get_active()
    if !has_active || active_instance.definition_handle.generation == 0 {
        return {}, false
    }

    return active_instance.definition_handle, true
}

scene_get_active_id :: proc() -> (resource_id: string, exists: bool) {
    active_instance, has_active := scene_get_active()
    if !has_active || active_instance.resource_hash == 0 {
        return "", false
    }

    return get_resource_id(active_instance.resource_hash)
}

scene_is_active_by_handle :: proc(handle: Scene_Handle) -> bool {
    if !scene_is_valid(handle) || len(_scene_manager.stack) == 0 {
        return false
    }

    top_instance := &_scene_manager.stack[len(_scene_manager.stack) - 1]
    return top_instance.definition_handle == handle
}

scene_is_active_by_resource_id :: proc(resource_id: string) -> bool {
    scene_hash := resource_hash(resource_id)
    if scene_hash == 0 || len(_scene_manager.stack) == 0 {
        return false
    }

    top_instance := &_scene_manager.stack[len(_scene_manager.stack) - 1]
    return top_instance.resource_hash == scene_hash
}

scene_is_active :: proc {
    scene_is_active_by_handle,
    scene_is_active_by_resource_id,
}

scene_is_in_stack_by_handle :: proc(handle: Scene_Handle) -> bool {
    if !scene_is_valid(handle) {
        return false
    }

    for &instance in _scene_manager.stack {
        if instance.definition_handle == handle {
            return true
        }
    }

    return false
}

scene_is_in_stack_by_resource_id :: proc(resource_id: string) -> bool {
    scene_hash := resource_hash(resource_id)
    if scene_hash == 0 {
        return false
    }

    for &instance in _scene_manager.stack {
        if instance.resource_hash == scene_hash {
            return true
        }
    }

    return false
}

scene_is_in_stack :: proc {
    scene_is_in_stack_by_handle,
    scene_is_in_stack_by_resource_id,
}

scene_get_executing_scene :: #force_inline proc() -> (executing_instance: ^Scene_Instance, exists: bool) {
    if _scene_manager.executing_instance != nil {
        return _scene_manager.executing_instance, true
    }

    return nil, false
}

scene_get_user_data :: #force_inline proc($T: typeid) -> (pointer: ^T, exists: bool) {
    if _scene_manager.executing_instance != nil && _scene_manager.executing_instance.user_data != nil {
        return (^T)(_scene_manager.executing_instance.user_data), true
    }

    return nil, false
}

scene_get_executing_user_data :: #force_inline proc() -> rawptr {
    if _scene_manager.executing_instance != nil {
        return _scene_manager.executing_instance.user_data
    }

    return nil
}

scene_set_executing_user_data :: #force_inline proc(user_data: rawptr) {
    if _scene_manager.executing_instance != nil {
        _scene_manager.executing_instance.user_data = user_data
    }
}

scene_get_payload :: #force_inline proc() -> any {
    return _scene_manager.current_payload
}

scene_get_payload_as :: #force_inline proc($T: typeid) -> (value: T, exists: bool) {
    if _scene_manager.current_payload == nil {
        return {}, false
    }

    typed_value, matched := _scene_manager.current_payload.(T)
    return typed_value, matched
}

scene_get_registered_ids :: proc(allocator := context.temp_allocator) -> []string {
    if !_scene_manager.is_initialised {
        return nil
    }

    identifiers := registry_list_resource_ids(&_scene_manager.registry, allocator)
    slice.sort(identifiers)

    return identifiers
}

scene_get_info_by_handle :: proc(handle: Scene_Handle) -> (information: Scene_Info, exists: bool) {
    if !_scene_manager.is_initialised {
        return {}, false
    }

    definition, found := registry_get(&_scene_manager.registry, handle)
    if !found {
        return {}, false
    }

    scene_hash, _ := registry_get_hash_by_handle(&_scene_manager.registry, handle)
    return build_scene_info(handle, scene_hash, definition), true
}

scene_get_info_by_resource_id :: proc(resource_id: string) -> (information: Scene_Info, exists: bool) {
    handle, found := get_scene_handle(resource_id)
    if !found {
        return {}, false
    }

    return scene_get_info_by_handle(handle)
}

scene_get_info :: proc {
    scene_get_info_by_handle,
    scene_get_info_by_resource_id,
}

scene_get_all_info :: proc(allocator := context.temp_allocator) -> []Scene_Info {
    if !_scene_manager.is_initialised {
        return nil
    }

    results := make([dynamic]Scene_Info, 0, registry_len(&_scene_manager.registry), allocator)

    for &slot, slot_index in _scene_manager.registry.slots {
        if !slot.occupied {
            continue
        }

        handle := Scene_Handle {
            index      = u32(slot_index),
            generation = slot.generation,
        }
        append(&results, build_scene_info(handle, slot.hash, &slot.value))
    }

    slice.sort_by(results[:], proc(first_scene, second_scene: Scene_Info) -> bool {
        return first_scene.resource_id < second_scene.resource_id
    })

    return results[:]
}

scene_get_stack_info :: proc(allocator := context.temp_allocator) -> []Scene_Stack_Entry_Info {
    if !_scene_manager.is_initialised || len(_scene_manager.stack) == 0 {
        return nil
    }

    stack_depth := len(_scene_manager.stack)
    results := make([]Scene_Stack_Entry_Info, stack_depth, allocator)

    for &instance, index in _scene_manager.stack {
        resource_id := ""
        if instance.resource_hash != 0 {
            resource_id, _ = get_resource_id(instance.resource_hash)
        }

        display_name := len(instance.name) > 0 ? instance.name : "<anonymous>"
        if len(resource_id) > 0 {
            display_name = resource_id
        }

        results[index] = Scene_Stack_Entry_Info {
            index       = index,
            name        = display_name,
            resource_id = resource_id,
            is_opaque   = instance.is_opaque,
            is_blocking = instance.is_blocking,
            is_script   = instance.script_reference != SCRIPT_REFERENCE_NIL,
            is_top      = (index == stack_depth - 1),
        }
    }

    return results
}

// =============================================================================
// Package-Private Script Support Helpers
// =============================================================================

@(private)
scene_clone_name :: proc(name: string) -> string {
    target_allocator := _scene_manager.is_initialised ? _scene_manager.allocator : context.allocator
    return strings.clone(name, target_allocator)
}

@(private)
scene_get_executing_script_arguments :: #force_inline proc() -> Script_Reference {
    return _scene_manager.current_script_arguments
}

@(private)
scene_push_handle_with_script_arguments :: proc(handle: Scene_Handle, script_arguments_reference: Script_Reference, payload: any = nil) {
    queue_scene_handle_transition(.Push, handle, script_arguments_reference, payload)
}

@(private)
scene_push_resource_id_with_script_arguments :: proc(resource_id: string, script_arguments_reference: Script_Reference, payload: any = nil) {
    queue_scene_resource_id_transition(.Push, resource_id, script_arguments_reference, payload)
}

@(private)
scene_push_inline_with_script_arguments :: proc(scene: Scene, script_arguments_reference: Script_Reference, payload: any = nil) {
    queue_scene_inline_transition(.Push, scene, script_arguments_reference, payload)
}

@(private)
scene_pop_with_script_arguments :: proc(script_arguments_reference: Script_Reference, payload: any = nil) {
    if !_scene_manager.is_initialised || _scene_manager.is_shutting_down {
        discard_script_arguments(script_arguments_reference)
        return
    }

    queue_transition_command(.Pop, payload, script_arguments_reference)
}

@(private)
scene_replace_handle_with_script_arguments :: proc(handle: Scene_Handle, script_arguments_reference: Script_Reference, payload: any = nil) {
    queue_scene_handle_transition(.Replace, handle, script_arguments_reference, payload)
}

@(private)
scene_replace_resource_id_with_script_arguments :: proc(resource_id: string, script_arguments_reference: Script_Reference, payload: any = nil) {
    queue_scene_resource_id_transition(.Replace, resource_id, script_arguments_reference, payload)
}

@(private)
scene_replace_inline_with_script_arguments :: proc(scene: Scene, script_arguments_reference: Script_Reference, payload: any = nil) {
    queue_scene_inline_transition(.Replace, scene, script_arguments_reference, payload)
}

// =============================================================================
// Subsystem Execution
// =============================================================================

@(private = "file")
scene_subsystem_pre_step :: proc(delta_time: f32) {
    scene_process_pending_transitions()
}

@(private = "file")
scene_subsystem_step :: proc(delta_time: f32) {
    start_index, stack_depth := find_stack_dispatch_start(stop_on_opaque = false)
    if stack_depth == 0 {
        return
    }

    for index in start_index ..< stack_depth {
        instance := &_scene_manager.stack[index]
        if instance.on_step != nil {
            _scene_manager.executing_instance = instance
            instance.on_step(delta_time)
        }
    }

    _scene_manager.executing_instance = nil
}

@(private = "file")
scene_subsystem_fixed_step :: proc(fixed_delta_time: f32) {
    start_index, stack_depth := find_stack_dispatch_start(stop_on_opaque = false)
    if stack_depth == 0 {
        return
    }

    for index in start_index ..< stack_depth {
        instance := &_scene_manager.stack[index]
        if instance.on_fixed_step != nil {
            _scene_manager.executing_instance = instance
            instance.on_fixed_step(fixed_delta_time)
        }
    }

    _scene_manager.executing_instance = nil
}

@(private = "file")
scene_subsystem_draw :: proc(delta_time: f32, alpha: f32) {
    start_index, stack_depth := find_stack_dispatch_start(stop_on_opaque = true)
    if stack_depth == 0 {
        return
    }

    for index in start_index ..< stack_depth {
        instance := &_scene_manager.stack[index]
        if instance.on_draw != nil {
            _scene_manager.executing_instance = instance
            instance.on_draw(delta_time, alpha)
        }
    }

    _scene_manager.executing_instance = nil
}

@(private = "file")
scene_subsystem_draw_gui :: proc() {
    start_index, stack_depth := find_stack_dispatch_start(stop_on_opaque = true)
    if stack_depth == 0 {
        return
    }

    for index in start_index ..< stack_depth {
        instance := &_scene_manager.stack[index]
        if instance.on_draw_gui != nil {
            _scene_manager.executing_instance = instance
            instance.on_draw_gui()
        }
    }

    _scene_manager.executing_instance = nil
}

// =============================================================================
// Private Transitions & Lifecycle Helpers
// =============================================================================

@(private = "file")
find_stack_dispatch_start :: #force_inline proc(stop_on_opaque: bool) -> (start_index: int, stack_depth: int) {
    stack_depth = len(_scene_manager.stack)
    if stack_depth == 0 {
        return 0, 0
    }

    for index := stack_depth - 1; index >= 0; index -= 1 {
        instance := &_scene_manager.stack[index]
        should_stop := stop_on_opaque ? instance.is_opaque : instance.is_blocking
        if should_stop {
            return index, stack_depth
        }
    }

    return 0, stack_depth
}

@(private = "file")
build_scene_info :: #force_inline proc(handle: Scene_Handle, scene_hash: Resource_Hash, definition: ^Scene) -> Scene_Info {
    resource_id, _ := get_resource_id(scene_hash)
    is_script := definition.script_reference != SCRIPT_REFERENCE_NIL

    return Scene_Info {
        resource_id = len(resource_id) > 0 ? resource_id : definition.name,
        is_opaque = definition.is_opaque,
        is_blocking = definition.is_blocking,
        is_script = is_script,
        is_factory = is_script ? definition.script_is_factory : (definition.create != nil),
        is_active = scene_is_active_by_handle(handle),
        is_in_stack = scene_is_in_stack_by_handle(handle),
    }
}

@(private = "file")
discard_script_arguments :: #force_inline proc(script_arguments_reference: Script_Reference) {
    if script_arguments_reference != SCRIPT_REFERENCE_NIL {
        reference_copy := script_arguments_reference
        script_destroy_reference(&reference_copy)
    }
}

@(private = "file")
clone_transition_payload :: proc(payload: any, allocator: mem.Allocator) -> (cloned: any, owned: bool) {
    if payload == nil || payload.data == nil || payload.id == nil {
        return nil, false
    }

    information := type_info_of(payload.id)
    if information == nil {
        return nil, false
    }

    if information.size <= 0 {
        return any{data = nil, id = payload.id}, false
    }

    allocated_memory, allocation_error := mem.alloc(information.size, max(1, information.align), allocator)
    if allocation_error != nil || allocated_memory == nil {
        log.errorf("Failed to allocate scene transition payload (%d bytes): %v", information.size, allocation_error)
        return nil, false
    }

    mem.copy(allocated_memory, payload.data, information.size)

    return any{data = allocated_memory, id = payload.id}, true
}

@(private = "file")
free_transition_payload :: proc(payload: ^any, owns_payload: ^bool, allocator: mem.Allocator) {
    if owns_payload^ && payload.data != nil {
        mem.free(payload.data, allocator)
    }

    payload^ = nil
    owns_payload^ = false
}

@(private = "file")
scene_release_transition_command :: proc(command: ^Scene_Transition_Command) {
    free_transition_payload(&command.payload, &command.owns_payload, _scene_manager.allocator)
    if command.script_arguments_reference != SCRIPT_REFERENCE_NIL {
        script_destroy_reference(&command.script_arguments_reference)
    }
}

@(private = "file")
queue_transition_command :: proc(kind: Scene_Transition_Kind, payload: any, script_arguments_reference: Script_Reference, has_definition: bool = false, handle: Scene_Handle = {}, scene_hash: Resource_Hash = 0, inline_scene: Scene = {}) {
    cloned_payload, owns_payload := clone_transition_payload(payload, _scene_manager.allocator)
    command := Scene_Transition_Command {
        kind                       = kind,
        has_definition             = has_definition,
        definition_handle          = handle,
        resource_hash              = scene_hash,
        inline_scene               = inline_scene,
        payload                    = cloned_payload,
        owns_payload               = owns_payload,
        script_arguments_reference = script_arguments_reference,
    }

    append(&_scene_manager.pending_commands, command)
}

@(private = "file")
queue_scene_handle_transition :: proc(kind: Scene_Transition_Kind, handle: Scene_Handle, script_arguments_reference: Script_Reference, payload: any) {
    if !_scene_manager.is_initialised || _scene_manager.is_shutting_down {
        discard_script_arguments(script_arguments_reference)
        return
    }

    scene_hash, exists := registry_get_hash_by_handle(&_scene_manager.registry, handle)
    if !exists {
        log.errorf("Scene handle %v is invalid or stale", handle)
        discard_script_arguments(script_arguments_reference)
        return
    }

    queue_transition_command(kind, payload, script_arguments_reference, has_definition = true, handle = handle, scene_hash = scene_hash)
}

@(private = "file")
queue_scene_resource_id_transition :: proc(kind: Scene_Transition_Kind, resource_id: string, script_arguments_reference: Script_Reference, payload: any) {
    if !_scene_manager.is_initialised || _scene_manager.is_shutting_down {
        discard_script_arguments(script_arguments_reference)
        return
    }

    scene_hash := resource_hash(resource_id)
    handle, exists := registry_get_handle(&_scene_manager.registry, scene_hash)
    if !exists {
        log.errorf("Scene '%s' not found", resource_id)
        discard_script_arguments(script_arguments_reference)
        return
    }

    queue_transition_command(kind, payload, script_arguments_reference, has_definition = true, handle = handle, scene_hash = scene_hash)
}

@(private = "file")
queue_scene_inline_transition :: proc(kind: Scene_Transition_Kind, scene: Scene, script_arguments_reference: Script_Reference, payload: any) {
    if !_scene_manager.is_initialised || _scene_manager.is_shutting_down {
        discarded_scene := scene
        scene_release_definition_resources(&discarded_scene)
        discard_script_arguments(script_arguments_reference)
        return
    }

    queue_transition_command(kind, payload, script_arguments_reference, has_definition = false, inline_scene = scene)
}

@(private = "file")
scene_release_definition_resources :: proc(definition: ^Scene) {
    if definition == nil {
        return
    }

    if definition.script_reference != SCRIPT_REFERENCE_NIL {
        script_destroy_reference(&definition.script_reference)
    }

    if definition.owns_name && len(definition.name) > 0 {
        target_allocator := _scene_manager.is_initialised ? _scene_manager.allocator : context.allocator
        delete(definition.name, target_allocator)
        definition.name = ""
        definition.owns_name = false
    }
}

@(private = "file")
scene_release_instance_resources :: proc(instance: ^Scene_Instance) {
    if instance == nil {
        return
    }

    if instance.script_reference != SCRIPT_REFERENCE_NIL {
        script_destroy_reference(&instance.script_reference)
    }

    if instance.owns_name && len(instance.name) > 0 {
        target_allocator := _scene_manager.is_initialised ? _scene_manager.allocator : context.allocator
        delete(instance.name, target_allocator)
        instance.name = ""
        instance.owns_name = false
    }

    instance.user_data = nil
}

@(private = "file")
scene_destroy_instance :: proc(instance: ^Scene_Instance) {
    if instance == nil {
        return
    }

    if instance.on_exit != nil {
        instance.on_exit()
    }

    if instance.destroy != nil {
        instance.destroy()
    }

    scene_release_instance_resources(instance)
}

@(private = "file")
clear_scene_stack :: proc() {
    for len(_scene_manager.stack) > 0 {
        active_instance := pop(&_scene_manager.stack)
        _scene_manager.executing_instance = &active_instance
        scene_destroy_instance(&active_instance)
    }

    _scene_manager.executing_instance = nil
}

@(private = "file")
instantiate_scene_from_command :: proc(command: ^Scene_Transition_Command) -> (instance: Scene_Instance, valid: bool) {
    definition: ^Scene
    definition_handle: Scene_Handle
    resource_hash_value: Resource_Hash
    owns_name: bool
    instance_script_reference: Script_Reference
    callback_flags: Scene_Callback_Flags

    if command.has_definition {
        exists: bool
        definition, exists = registry_get(&_scene_manager.registry, command.definition_handle)
        if !exists {
            log.errorf("Cannot transition to scene handle %v: definition is no longer registered", command.definition_handle)
            return {}, false
        }

        definition_handle = command.definition_handle
        resource_hash_value = command.resource_hash
        owns_name = false
        instance_script_reference = SCRIPT_REFERENCE_NIL
        callback_flags = definition.callback_flags
    } else {
        definition = &command.inline_scene
        definition_handle = {}
        resource_hash_value = 0
        owns_name = definition.owns_name
        instance_script_reference = definition.script_reference
        callback_flags = definition.callback_flags
    }

    instance_is_opaque := definition.is_opaque
    instance_is_blocking := definition.is_blocking

    if command.has_definition && definition.script_reference != SCRIPT_REFERENCE_NIL {
        created_reference, inspected_flags, opaque_override, blocking_override, instantiated := script_instantiate_scene_blueprint(definition.script_reference, definition.script_is_factory, command.script_arguments_reference)
        if !instantiated {
            return {}, false
        }

        instance_script_reference = created_reference
        callback_flags = inspected_flags
        if opaque_value, has_opaque := opaque_override.?; has_opaque {
            instance_is_opaque = opaque_value
        }
        if blocking_value, has_blocking := blocking_override.?; has_blocking {
            instance_is_blocking = blocking_value
        }
    }

    is_script_instance := instance_script_reference != SCRIPT_REFERENCE_NIL

    user_data: rawptr = nil
    if definition.create != nil {
        _scene_manager.executing_instance = nil
        _scene_manager.current_payload = command.payload
        user_data = definition.create()
        _scene_manager.current_payload = nil
    }

    return Scene_Instance {
            definition_handle = definition_handle,
            resource_hash = resource_hash_value,
            name = definition.name,
            owns_name = owns_name,
            is_opaque = instance_is_opaque,
            is_blocking = instance_is_blocking,
            user_data = user_data,
            script_reference = instance_script_reference,
            on_enter = (!is_script_instance || .On_Enter in callback_flags) ? definition.on_enter : nil,
            on_exit = (!is_script_instance || .On_Exit in callback_flags) ? definition.on_exit : nil,
            on_pause = (!is_script_instance || .On_Pause in callback_flags) ? definition.on_pause : nil,
            on_resume = (!is_script_instance || .On_Resume in callback_flags) ? definition.on_resume : nil,
            on_fixed_step = (!is_script_instance || .On_Fixed_Step in callback_flags) ? definition.on_fixed_step : nil,
            on_step = (!is_script_instance || .On_Step in callback_flags) ? definition.on_step : nil,
            on_draw = (!is_script_instance || .On_Draw in callback_flags) ? definition.on_draw : nil,
            on_draw_gui = (!is_script_instance || .On_Draw_Gui in callback_flags) ? definition.on_draw_gui : nil,
            destroy = (!is_script_instance || .Destroy in callback_flags) ? definition.destroy : nil,
        },
        true
}

@(private = "file")
enter_scene_instance :: proc(instance: Scene_Instance, command: ^Scene_Transition_Command) -> ^Scene_Instance {
    append(&_scene_manager.stack, instance)
    new_top := &_scene_manager.stack[len(_scene_manager.stack) - 1]

    _scene_manager.executing_instance = new_top
    _scene_manager.current_payload = command.payload
    _scene_manager.current_script_arguments = command.script_arguments_reference

    if new_top.on_enter != nil {
        new_top.on_enter()
    }

    _scene_manager.current_payload = nil
    _scene_manager.current_script_arguments = SCRIPT_REFERENCE_NIL

    return new_top
}

@(private = "file")
execute_transition_command :: proc(command: ^Scene_Transition_Command) {
    defer scene_release_transition_command(command)

    switch command.kind {
    case .Push:
        new_instance, valid := instantiate_scene_from_command(command)
        if !valid {
            return
        }

        if stack_depth := len(_scene_manager.stack); stack_depth > 0 {
            current_top := &_scene_manager.stack[stack_depth - 1]
            _scene_manager.executing_instance = current_top
            if current_top.on_pause != nil {
                current_top.on_pause()
            }
        }

        new_top := enter_scene_instance(new_instance, command)
        log.infof("Scene pushed: '%s' (depth: %d)", new_top.name, len(_scene_manager.stack))

    case .Pop:
        if len(_scene_manager.stack) == 0 {
            log.warn("Attempted to pop from an empty scene stack")
            return
        }

        popped_instance := pop(&_scene_manager.stack)
        _scene_manager.executing_instance = &popped_instance

        log.infof("Scene popped: '%s' (depth: %d)", popped_instance.name, len(_scene_manager.stack))
        scene_destroy_instance(&popped_instance)

        if new_depth := len(_scene_manager.stack); new_depth > 0 {
            resumed_instance := &_scene_manager.stack[new_depth - 1]
            _scene_manager.executing_instance = resumed_instance
            _scene_manager.current_payload = command.payload
            _scene_manager.current_script_arguments = command.script_arguments_reference

            if resumed_instance.on_resume != nil {
                resumed_instance.on_resume()
            }

            _scene_manager.current_payload = nil
            _scene_manager.current_script_arguments = SCRIPT_REFERENCE_NIL
        }

    case .Replace:
        new_instance, valid := instantiate_scene_from_command(command)
        if !valid {
            return
        }

        if len(_scene_manager.stack) > 0 {
            old_instance := pop(&_scene_manager.stack)
            _scene_manager.executing_instance = &old_instance
            scene_destroy_instance(&old_instance)
        }

        new_top := enter_scene_instance(new_instance, command)
        log.infof("Scene replaced with: '%s'", new_top.name)

    case .Clear:
        clear_scene_stack()
        log.info("Scene stack cleared")
    }
}

@(private = "file")
scene_process_pending_transitions :: proc() {
    if len(_scene_manager.pending_commands) == 0 {
        return
    }

    commands_to_execute := slice.clone(_scene_manager.pending_commands[:], context.temp_allocator)
    clear(&_scene_manager.pending_commands)

    for &command in commands_to_execute {
        execute_transition_command(&command)
    }

    _scene_manager.executing_instance = nil
    _scene_manager.current_payload = nil
    _scene_manager.current_script_arguments = SCRIPT_REFERENCE_NIL
}
