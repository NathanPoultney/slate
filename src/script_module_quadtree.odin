package slate

import "base:runtime"
import "core:mem"
import lua "vendor:lua/5.5"

// =============================================================================
// Constants & Metatables
// =============================================================================

@(private)
QUADTREE_METATABLE :: "slate.Quadtree_Handle"

// =============================================================================
// Types & State
// =============================================================================

@(private = "file")
Lua_Quadtree :: struct {
    tree: Quadtree(int),
}

@(private = "file")
Lua_Quadtree_Handle :: Handle(Lua_Quadtree)

@(private = "file")
_lua_quadtree_manager: struct {
    is_initialised: bool,
    allocator:      mem.Allocator,
    registry:       Registry(Lua_Quadtree),
    next_id:        u64,
}

// =============================================================================
// Implementation Helpers
// =============================================================================

@(private = "file")
get_quadtree_instance :: #force_inline proc(L: ^lua.State) -> (^Lua_Quadtree, bool) {
    handle, valid := script_to_handle(L, 1, QUADTREE_METATABLE, Lua_Quadtree)
    if !valid {
        return nil, false
    }

    return registry_get(&_lua_quadtree_manager.registry, handle)
}

// =============================================================================
// Lifecycle
// =============================================================================

@(private = "file")
lua_quadtree_destroy_entry :: proc(entry: ^Lua_Quadtree) {
    if entry != nil {
        quadtree_destroy(&entry.tree)
    }
}

@(private)
script_shutdown_module_quadtree :: proc() {
    if !_lua_quadtree_manager.is_initialised {
        return
    }

    registry_destroy(&_lua_quadtree_manager.registry)
    _lua_quadtree_manager.is_initialised = false
}

// =============================================================================
// Lua Procedures
// =============================================================================

@(private = "file")
lua_quadtree_create :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if !_lua_quadtree_manager.is_initialised {
        return lua_return_nil(L)
    }

    cursor := lua_cursor(L, 1)
    boundary := lua_next_rectangle(&cursor)
    maximum_elements_per_node := lua_next_integer(&cursor, DEFAULT_QUADTREE_MAX_ELEMENTS)
    maximum_depth := lua_next_integer(&cursor, DEFAULT_QUADTREE_MAX_DEPTH)

    instance: Lua_Quadtree
    quadtree_init(&instance.tree, boundary, maximum_elements_per_node, maximum_depth, _lua_quadtree_manager.allocator)

    _lua_quadtree_manager.next_id += 1
    unique_hash := Resource_Hash(_lua_quadtree_manager.next_id)
    handle := registry_register(&_lua_quadtree_manager.registry, unique_hash, instance)

    script_push_handle(L, handle, QUADTREE_METATABLE)
    return 1
}

@(private = "file")
lua_quadtree_destroy :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if !_lua_quadtree_manager.is_initialised {
        return 0
    }

    if handle, valid := script_to_handle(L, 1, QUADTREE_METATABLE, Lua_Quadtree); valid {
        registry_remove(&_lua_quadtree_manager.registry, handle)
    }

    return 0
}

@(private = "file")
lua_quadtree_is_valid :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    _, exists := get_quadtree_instance(L)

    return lua_return_boolean(L, exists)
}

@(private = "file")
lua_quadtree_clear :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if instance, exists := get_quadtree_instance(L); exists {
        quadtree_clear(&instance.tree)
    }

    return 0
}

@(private = "file")
lua_quadtree_insert :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, exists := get_quadtree_instance(L)
    if !exists {
        return lua_return_boolean(L, false)
    }

    cursor := lua_cursor(L, 2)
    bounds := lua_next_rectangle(&cursor)
    value := lua_next_integer(&cursor)

    return lua_return_boolean(L, quadtree_insert(&instance.tree, bounds, value))
}

@(private = "file")
lua_quadtree_query_rectangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, exists := get_quadtree_instance(L)
    if !exists {
        lua.newtable(L)
        return 1
    }

    cursor := lua_cursor(L, 2)
    query_rectangle := lua_next_rectangle(&cursor)
    results := quadtree_query_rectangle(&instance.tree, query_rectangle, context.temp_allocator)

    return lua_return_integer_list(L, results, cursor.index)
}

@(private = "file")
lua_quadtree_query_circle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, exists := get_quadtree_instance(L)
    if !exists {
        lua.newtable(L)
        return 1
    }

    cursor := lua_cursor(L, 2)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    results := quadtree_query_circle(&instance.tree, centre, radius, context.temp_allocator)

    return lua_return_integer_list(L, results, cursor.index)
}

@(private = "file")
lua_quadtree_query_point :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, exists := get_quadtree_instance(L)
    if !exists {
        lua.newtable(L)
        return 1
    }

    cursor := lua_cursor(L, 2)
    point := lua_next_vector2(&cursor)
    results := quadtree_query_point(&instance.tree, point, context.temp_allocator)

    return lua_return_integer_list(L, results, cursor.index)
}

// =============================================================================
// Function Tables & Registration
// =============================================================================

@(private = "file")
QUADTREE_HANDLE_METHODS := [?]Lua_Function {
    {"is_valid", lua_quadtree_is_valid},
    {"destroy", lua_quadtree_destroy},
    {"clear", lua_quadtree_clear},
    {"insert", lua_quadtree_insert},
    {"query_rectangle", lua_quadtree_query_rectangle},
    {"query_circle", lua_quadtree_query_circle},
    {"query_point", lua_quadtree_query_point},
}

@(private = "file")
MODULE_QUADTREE_FUNCTIONS := [?]Lua_Function {
    {"create", lua_quadtree_create},
    {"is_valid", lua_quadtree_is_valid},
    {"destroy", lua_quadtree_destroy},
    {"clear", lua_quadtree_clear},
    {"insert", lua_quadtree_insert},
    {"query_rectangle", lua_quadtree_query_rectangle},
    {"query_circle", lua_quadtree_query_circle},
    {"query_point", lua_quadtree_query_point},
}

@(private = "file")
module_quadtree := Lua_Module{"slate.quadtree", MODULE_QUADTREE_FUNCTIONS[:]}

@(private)
script_register_module_quadtree :: proc() {
    if !_lua_quadtree_manager.is_initialised {
        _lua_quadtree_manager.allocator = context.allocator
        registry_init(&_lua_quadtree_manager.registry, lua_quadtree_destroy_entry)
        _lua_quadtree_manager.next_id = 0
        _lua_quadtree_manager.is_initialised = true
    }

    script_register_handle_metatable(QUADTREE_METATABLE, QUADTREE_HANDLE_METHODS[:], lua_quadtree_destroy)
    script_register_module(&module_quadtree)
}
