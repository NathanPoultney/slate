package slate

import "core:mem"

// =============================================================================
// Constants
// =============================================================================

EVENT_INIT :: "slate:init"
EVENT_PRE_STEP :: "slate:pre_step"
EVENT_FIXED_STEP :: "slate:fixed_step"
EVENT_STEP :: "slate:step"
EVENT_POST_STEP :: "slate:post_step"
EVENT_DRAW :: "slate:draw"
EVENT_DRAW_GUI :: "slate:draw_gui"
EVENT_SHUTDOWN :: "slate:shutdown"

EVENT_WINDOW_RESIZED :: "slate:window_resized"
EVENT_WINDOW_FOCUSED :: "slate:window_focused"
EVENT_GAMEPAD_CONNECTED :: "slate:gamepad_connected"
EVENT_GAMEPAD_DISCONNECTED :: "slate:gamepad_disconnected"
EVENT_LOCALE_CHANGED :: "slate:locale_changed"
EVENT_TERMINAL_TOGGLED :: "slate:terminal_toggled"

@(private = "file")
MAXIMUM_STACK_DISPATCH_LISTENERS :: 32

// =============================================================================
// Types & Handles
// =============================================================================

Event_Value :: union {
    bool,
    int,
    f32,
    f64,
    string,
    Vector2,
    Vector3,
    any,
}

Event_Proc :: #type proc(arguments: []Event_Value, user_data: rawptr)
Event_Simple_Proc :: #type proc()

Event_Callback :: union {
    Event_Proc,
    Event_Simple_Proc,
}

Event_Listener :: struct {
    event_hash: Resource_Hash,
    callback:   Event_Callback,
    user_data:  rawptr,
}

Event_Listener_Handle :: Handle(Event_Listener)

@(private = "file")
Lifecycle_Odin_Event_State :: struct {
    pre_step_hash:   Resource_Hash,
    fixed_step_hash: Resource_Hash,
    step_hash:       Resource_Hash,
    post_step_hash:  Resource_Hash,
    draw_hash:       Resource_Hash,
    draw_gui_hash:   Resource_Hash,
    has_pre_step:    bool,
    has_fixed_step:  bool,
    has_step:        bool,
    has_post_step:   bool,
    has_draw:        bool,
    has_draw_gui:    bool,
}

@(private = "file")
Listener_Snapshot :: struct {
    handle:    Event_Listener_Handle,
    callback:  Event_Callback,
    user_data: rawptr,
}

// =============================================================================
// State
// =============================================================================

@(private = "file")
_event_manager: struct {
    is_initialised:   bool,
    allocator:        mem.Allocator,
    registry:         Registry(Event_Listener),
    buckets:          map[Resource_Hash][dynamic]Event_Listener_Handle,
    next_listener_id: u64,
    lifecycle:        Lifecycle_Odin_Event_State,
}

// =============================================================================
// Lifecycle
// =============================================================================

@(private)
events_init :: proc(allocator := context.allocator) {
    if _event_manager.is_initialised {
        return
    }

    _event_manager.allocator = allocator
    registry_init(&_event_manager.registry)
    _event_manager.buckets = make(map[Resource_Hash][dynamic]Event_Listener_Handle, 32, allocator)
    _event_manager.next_listener_id = 0

    _event_manager.lifecycle = Lifecycle_Odin_Event_State {
        pre_step_hash   = resource_hash(EVENT_PRE_STEP),
        fixed_step_hash = resource_hash(EVENT_FIXED_STEP),
        step_hash       = resource_hash(EVENT_STEP),
        post_step_hash  = resource_hash(EVENT_POST_STEP),
        draw_hash       = resource_hash(EVENT_DRAW),
        draw_gui_hash   = resource_hash(EVENT_DRAW_GUI),
    }

    _event_manager.is_initialised = true
}

@(private)
events_shutdown :: proc() {
    if !_event_manager.is_initialised {
        return
    }

    for _, &bucket in _event_manager.buckets {
        delete(bucket)
    }
    delete(_event_manager.buckets)
    _event_manager.buckets = nil

    registry_destroy(&_event_manager.registry)
    _event_manager.lifecycle = {}
    _event_manager.is_initialised = false
}

// =============================================================================
// Subscription & Dispatch API
// =============================================================================

event_on_with_arguments :: proc(event_name: string, procedure: Event_Proc, user_data: rawptr = nil) -> Event_Listener_Handle {
    if procedure == nil {
        return {}
    }

    return register_event_listener(event_name, procedure, user_data)
}

event_on_simple :: proc(event_name: string, procedure: Event_Simple_Proc) -> Event_Listener_Handle {
    if procedure == nil {
        return {}
    }

    return register_event_listener(event_name, procedure, nil)
}

event_on :: proc {
    event_on_with_arguments,
    event_on_simple,
}

event_off_by_handle :: proc(handle: Event_Listener_Handle) -> bool {
    if !_event_manager.is_initialised {
        return false
    }

    listener, exists := registry_get(&_event_manager.registry, handle)
    if !exists {
        return false
    }

    event_hash := listener.event_hash

    if bucket, bucket_exists := &_event_manager.buckets[event_hash]; bucket_exists {
        for stored_handle, index in bucket^ {
            if stored_handle == handle {
                ordered_remove(bucket, index)
                break
            }
        }

        if len(bucket^) == 0 {
            delete(bucket^)
            delete_key(&_event_manager.buckets, event_hash)
        }
    }

    registry_remove(&_event_manager.registry, handle)
    refresh_lifecycle_odin_flags()

    return true
}

event_off_by_proc :: proc(event_name: string, procedure: Event_Proc) -> bool {
    if !_event_manager.is_initialised || procedure == nil || len(event_name) == 0 {
        return false
    }

    event_hash := resource_hash(event_name)
    bucket, exists := &_event_manager.buckets[event_hash]
    if !exists {
        return false
    }

    removed_any := false

    #reverse for handle, index in bucket^ {
        if listener, valid := registry_get(&_event_manager.registry, handle); valid {
            if matched_procedure, is_arguments_procedure := listener.callback.(Event_Proc); is_arguments_procedure && matched_procedure == procedure {
                ordered_remove(bucket, index)
                registry_remove(&_event_manager.registry, handle)
                removed_any = true
            }
        }
    }

    if len(bucket^) == 0 {
        delete(bucket^)
        delete_key(&_event_manager.buckets, event_hash)
    }

    if removed_any {
        refresh_lifecycle_odin_flags()
    }

    return removed_any
}

event_off_by_simple_proc :: proc(event_name: string, procedure: Event_Simple_Proc) -> bool {
    if !_event_manager.is_initialised || procedure == nil || len(event_name) == 0 {
        return false
    }

    event_hash := resource_hash(event_name)
    bucket, exists := &_event_manager.buckets[event_hash]
    if !exists {
        return false
    }

    removed_any := false

    #reverse for handle, index in bucket^ {
        if listener, valid := registry_get(&_event_manager.registry, handle); valid {
            if matched_procedure, is_simple_procedure := listener.callback.(Event_Simple_Proc); is_simple_procedure && matched_procedure == procedure {
                ordered_remove(bucket, index)
                registry_remove(&_event_manager.registry, handle)
                removed_any = true
            }
        }
    }

    if len(bucket^) == 0 {
        delete(bucket^)
        delete_key(&_event_manager.buckets, event_hash)
    }

    if removed_any {
        refresh_lifecycle_odin_flags()
    }

    return removed_any
}

event_off_by_event :: proc(event_name: string) -> bool {
    if !_event_manager.is_initialised || len(event_name) == 0 {
        return false
    }

    event_hash := resource_hash(event_name)
    bucket, exists := &_event_manager.buckets[event_hash]
    if !exists {
        return false
    }

    for handle in bucket^ {
        registry_remove(&_event_manager.registry, handle)
    }

    delete(bucket^)
    delete_key(&_event_manager.buckets, event_hash)
    refresh_lifecycle_odin_flags()

    return true
}

event_off :: proc {
    event_off_by_handle,
    event_off_by_proc,
    event_off_by_simple_proc,
    event_off_by_event,
}

event_clear :: proc(event_name: string = "") {
    if !_event_manager.is_initialised {
        return
    }

    if len(event_name) > 0 {
        event_off_by_event(event_name)
        return
    }

    for _, &bucket in _event_manager.buckets {
        delete(bucket)
    }
    clear(&_event_manager.buckets)
    registry_clear(&_event_manager.registry)

    _event_manager.lifecycle.has_pre_step = false
    _event_manager.lifecycle.has_fixed_step = false
    _event_manager.lifecycle.has_step = false
    _event_manager.lifecycle.has_post_step = false
    _event_manager.lifecycle.has_draw = false
    _event_manager.lifecycle.has_draw_gui = false
}

event_emit :: proc(event_name: string, arguments: ..Event_Value) {
    if len(event_name) == 0 {
        return
    }

    event_hash := resource_hash(event_name)

    if _event_manager.is_initialised {
        event_dispatch_odin(event_hash, arguments)
    }

    if script_is_ready() {
        script_dispatch_event_values(event_name, event_hash, arguments)
    }
}

// =============================================================================
// Typed Argument Extraction Helpers
// =============================================================================

event_argument_count :: #force_inline proc(arguments: []Event_Value) -> int {
    return len(arguments)
}

event_argument_bool :: #force_inline proc(arguments: []Event_Value, index: int, default_value: bool = false) -> bool {
    if index < 0 || index >= len(arguments) {
        return default_value
    }

    #partial switch variant in arguments[index] {
    case bool:
        return variant
    case int:
        return variant != 0
    }

    return default_value
}

event_argument_integer :: #force_inline proc(arguments: []Event_Value, index: int, default_value: int = 0) -> int {
    if index < 0 || index >= len(arguments) {
        return default_value
    }

    #partial switch variant in arguments[index] {
    case int:
        return variant
    case f32:
        return int(variant)
    case f64:
        return int(variant)
    }

    return default_value
}

event_argument_float :: #force_inline proc(arguments: []Event_Value, index: int, default_value: f32 = 0.0) -> f32 {
    if index < 0 || index >= len(arguments) {
        return default_value
    }

    #partial switch variant in arguments[index] {
    case f32:
        return variant
    case f64:
        return f32(variant)
    case int:
        return f32(variant)
    }

    return default_value
}

event_argument_f64 :: #force_inline proc(arguments: []Event_Value, index: int, default_value: f64 = 0.0) -> f64 {
    if index < 0 || index >= len(arguments) {
        return default_value
    }

    #partial switch variant in arguments[index] {
    case f64:
        return variant
    case f32:
        return f64(variant)
    case int:
        return f64(variant)
    }

    return default_value
}

event_argument_string :: #force_inline proc(arguments: []Event_Value, index: int, default_value: string = "") -> string {
    if index < 0 || index >= len(arguments) {
        return default_value
    }

    if text, is_string := arguments[index].(string); is_string {
        return text
    }

    return default_value
}

event_argument_vector2 :: #force_inline proc(arguments: []Event_Value, index: int, default_value := Vector2{0.0, 0.0}) -> Vector2 {
    if index < 0 || index >= len(arguments) {
        return default_value
    }

    if vector, is_vector := arguments[index].(Vector2); is_vector {
        return vector
    }

    if index + 1 < len(arguments) {
        if x, x_valid := read_numeric_event_value(arguments[index]); x_valid {
            if y, y_valid := read_numeric_event_value(arguments[index + 1]); y_valid {
                return Vector2{x, y}
            }
        }
    }

    return default_value
}

event_argument_vector3 :: #force_inline proc(arguments: []Event_Value, index: int, default_value := Vector3{0.0, 0.0, 0.0}) -> Vector3 {
    if index < 0 || index >= len(arguments) {
        return default_value
    }

    if vector, is_vector := arguments[index].(Vector3); is_vector {
        return vector
    }

    if index + 2 < len(arguments) {
        if x, x_valid := read_numeric_event_value(arguments[index]); x_valid {
            if y, y_valid := read_numeric_event_value(arguments[index + 1]); y_valid {
                if z, z_valid := read_numeric_event_value(arguments[index + 2]); z_valid {
                    return Vector3{x, y, z}
                }
            }
        }
    }

    return default_value
}

event_argument_as :: #force_inline proc(arguments: []Event_Value, index: int, $T: typeid) -> (value: T, matched: bool) {
    if index < 0 || index >= len(arguments) {
        return {}, false
    }

    if typed_value, direct_match := arguments[index].(T); direct_match {
        return typed_value, true
    }

    if any_value, is_any := arguments[index].(any); is_any && any_value.data != nil && any_value.id == T {
        return (^T)(any_value.data)^, true
    }

    return {}, false
}

// =============================================================================
// Package-Private Dispatch & Lifecycle Helpers
// =============================================================================

@(private)
event_has_odin_listeners :: #force_inline proc(event_hash: Resource_Hash) -> bool {
    if !_event_manager.is_initialised {
        return false
    }

    bucket, exists := _event_manager.buckets[event_hash]
    return exists && len(bucket) > 0
}

@(private)
event_dispatch_odin :: proc(event_hash: Resource_Hash, arguments: []Event_Value) {
    if !_event_manager.is_initialised {
        return
    }

    bucket, exists := _event_manager.buckets[event_hash]
    if !exists || len(bucket) == 0 {
        return
    }

    listener_count := len(bucket)
    stack_snapshots: [MAXIMUM_STACK_DISPATCH_LISTENERS]Listener_Snapshot
    snapshots: []Listener_Snapshot

    if listener_count <= MAXIMUM_STACK_DISPATCH_LISTENERS {
        snapshots = stack_snapshots[:listener_count]
    } else {
        snapshots = make([]Listener_Snapshot, listener_count, context.temp_allocator)
    }

    snapshot_count := 0
    for handle in bucket {
        if listener, valid := registry_get(&_event_manager.registry, handle); valid && listener.callback != nil {
            snapshots[snapshot_count] = Listener_Snapshot {
                handle    = handle,
                callback  = listener.callback,
                user_data = listener.user_data,
            }
            snapshot_count += 1
        }
    }

    for snapshot_index in 0 ..< snapshot_count {
        snapshot := snapshots[snapshot_index]
        if _, still_valid := registry_get(&_event_manager.registry, snapshot.handle); !still_valid {
            continue
        }

        switch callback in snapshot.callback {
        case Event_Proc:
            if callback != nil {
                callback(arguments, snapshot.user_data)
            }

        case Event_Simple_Proc:
            if callback != nil {
                callback()
            }
        }
    }
}

@(private)
events_emit_pre_step :: #force_inline proc(delta_time: f32) {
    if _event_manager.is_initialised && _event_manager.lifecycle.has_pre_step {
        arguments := [1]Event_Value{delta_time}
        event_dispatch_odin(_event_manager.lifecycle.pre_step_hash, arguments[:])
    }

    if script_is_ready() {
        script_dispatch_pre_step(delta_time)
    }
}

@(private)
events_emit_fixed_step :: #force_inline proc(fixed_delta_time: f32) {
    if _event_manager.is_initialised && _event_manager.lifecycle.has_fixed_step {
        arguments := [1]Event_Value{fixed_delta_time}
        event_dispatch_odin(_event_manager.lifecycle.fixed_step_hash, arguments[:])
    }

    if script_is_ready() {
        script_dispatch_fixed_step(fixed_delta_time)
    }
}

@(private)
events_emit_step :: #force_inline proc(delta_time: f32) {
    if _event_manager.is_initialised && _event_manager.lifecycle.has_step {
        arguments := [1]Event_Value{delta_time}
        event_dispatch_odin(_event_manager.lifecycle.step_hash, arguments[:])
    }

    if script_is_ready() {
        script_dispatch_step(delta_time)
    }
}

@(private)
events_emit_post_step :: #force_inline proc(delta_time: f32) {
    if _event_manager.is_initialised && _event_manager.lifecycle.has_post_step {
        arguments := [1]Event_Value{delta_time}
        event_dispatch_odin(_event_manager.lifecycle.post_step_hash, arguments[:])
    }

    if script_is_ready() {
        script_dispatch_post_step(delta_time)
    }
}

@(private)
events_emit_draw :: #force_inline proc(delta_time: f32, alpha: f32) {
    if _event_manager.is_initialised && _event_manager.lifecycle.has_draw {
        arguments := [2]Event_Value{delta_time, alpha}
        event_dispatch_odin(_event_manager.lifecycle.draw_hash, arguments[:])
    }

    if script_is_ready() {
        script_dispatch_draw(delta_time, alpha)
    }
}

@(private)
events_emit_draw_gui :: #force_inline proc() {
    if _event_manager.is_initialised && _event_manager.lifecycle.has_draw_gui {
        event_dispatch_odin(_event_manager.lifecycle.draw_gui_hash, nil)
    }

    if script_is_ready() {
        script_dispatch_draw_gui()
    }
}

// =============================================================================
// Private Helpers
// =============================================================================

@(private = "file")
register_event_listener :: proc(event_name: string, callback: Event_Callback, user_data: rawptr) -> Event_Listener_Handle {
    if !_event_manager.is_initialised || len(event_name) == 0 {
        return {}
    }

    event_hash := resource_hash(event_name)
    _event_manager.next_listener_id += 1

    listener := Event_Listener {
        event_hash = event_hash,
        callback   = callback,
        user_data  = user_data,
    }

    handle := registry_register(&_event_manager.registry, Resource_Hash(_event_manager.next_listener_id), listener)

    if event_hash not_in _event_manager.buckets {
        _event_manager.buckets[event_hash] = make([dynamic]Event_Listener_Handle, 0, 4, _event_manager.allocator)
    }
    append(&_event_manager.buckets[event_hash], handle)

    refresh_lifecycle_odin_flags()

    return handle
}

@(private = "file")
read_numeric_event_value :: #force_inline proc(value: Event_Value) -> (result: f32, valid: bool) {
    #partial switch variant in value {
    case f32:
        return variant, true
    case f64:
        return f32(variant), true
    case int:
        return f32(variant), true
    }

    return 0.0, false
}

@(private = "file")
refresh_lifecycle_odin_flags :: #force_inline proc() {
    lifecycle := &_event_manager.lifecycle

    lifecycle.has_pre_step = event_has_odin_listeners(lifecycle.pre_step_hash)
    lifecycle.has_fixed_step = event_has_odin_listeners(lifecycle.fixed_step_hash)
    lifecycle.has_step = event_has_odin_listeners(lifecycle.step_hash)
    lifecycle.has_post_step = event_has_odin_listeners(lifecycle.post_step_hash)
    lifecycle.has_draw = event_has_odin_listeners(lifecycle.draw_hash)
    lifecycle.has_draw_gui = event_has_odin_listeners(lifecycle.draw_gui_hash)
}
