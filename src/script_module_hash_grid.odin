package slate

import "base:runtime"
import "core:mem"
import lua "vendor:lua/5.5"

// =============================================================================
// Constants & Metatables
// =============================================================================

@(private)
HASH_GRID_METATABLE :: "slate.Hash_Grid_Handle"

// =============================================================================
// Types & State
// =============================================================================

@(private = "file")
Lua_Hash_Grid :: struct {
    grid: Hash_Grid(int),
}

@(private = "file")
Lua_Hash_Grid_Handle :: Handle(Lua_Hash_Grid)

@(private = "file")
Lua_Hash_Grid_Entry_Handle :: Handle(Hash_Grid_Entry(int))

@(private = "file")
_lua_hash_grid_manager: struct {
    is_initialised: bool,
    allocator:      mem.Allocator,
    registry:       Registry(Lua_Hash_Grid),
    next_id:        u64,
}

// =============================================================================
// Implementation Helpers
// =============================================================================

@(private = "file")
push_hash_grid_entry_handle :: #force_inline proc(L: ^lua.State, handle: Lua_Hash_Grid_Entry_Handle) {
    if handle.generation == 0 {
        lua.pushnil(L)
        return
    }

    packed := (u64(handle.generation) << 32) | u64(handle.index)
    lua.pushinteger(L, lua.Integer(packed))
}

@(private = "file")
to_hash_grid_entry_handle :: #force_inline proc(L: ^lua.State, index: i32) -> (handle: Lua_Hash_Grid_Entry_Handle, valid: bool) {
    if lua.isinteger(L, index) {
        packed := u64(lua.tointeger(L, index))
        generation := u32(packed >> 32)
        if generation == 0 {
            return {}, false
        }

        return Lua_Hash_Grid_Entry_Handle{index = u32(packed & 0xFFFFFFFF), generation = generation}, true
    }

    return {}, false
}

@(private = "file")
get_hash_grid_instance :: #force_inline proc(L: ^lua.State) -> (^Lua_Hash_Grid, bool) {
    handle, valid := script_to_handle(L, 1, HASH_GRID_METATABLE, Lua_Hash_Grid)
    if !valid {
        return nil, false
    }

    return registry_get(&_lua_hash_grid_manager.registry, handle)
}

@(private = "file")
get_hash_grid_and_entry :: #force_inline proc(L: ^lua.State) -> (^Lua_Hash_Grid, Lua_Hash_Grid_Entry_Handle, bool) {
    instance, exists := get_hash_grid_instance(L)
    if !exists {
        return nil, {}, false
    }

    entry_handle, entry_valid := to_hash_grid_entry_handle(L, 2)
    if !entry_valid {
        return nil, {}, false
    }

    return instance, entry_handle, true
}

// =============================================================================
// Lifecycle
// =============================================================================

@(private = "file")
lua_hash_grid_destroy_entry :: proc(entry: ^Lua_Hash_Grid) {
    if entry != nil {
        hash_grid_destroy(&entry.grid)
    }
}

@(private)
script_shutdown_module_hash_grid :: proc() {
    if !_lua_hash_grid_manager.is_initialised {
        return
    }

    registry_destroy(&_lua_hash_grid_manager.registry)
    _lua_hash_grid_manager.is_initialised = false
}

// =============================================================================
// Lua Procedures
// =============================================================================

@(private = "file")
lua_hash_grid_create :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if !_lua_hash_grid_manager.is_initialised {
        return lua_return_nil(L)
    }

    cell_size := lua_argument_float(L, 1, 64.0)

    instance: Lua_Hash_Grid
    hash_grid_init(&instance.grid, cell_size, _lua_hash_grid_manager.allocator)

    _lua_hash_grid_manager.next_id += 1
    unique_hash := Resource_Hash(_lua_hash_grid_manager.next_id)
    handle := registry_register(&_lua_hash_grid_manager.registry, unique_hash, instance)

    script_push_handle(L, handle, HASH_GRID_METATABLE)
    return 1
}

@(private = "file")
lua_hash_grid_destroy :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if !_lua_hash_grid_manager.is_initialised {
        return 0
    }

    if handle, valid := script_to_handle(L, 1, HASH_GRID_METATABLE, Lua_Hash_Grid); valid {
        registry_remove(&_lua_hash_grid_manager.registry, handle)
    }

    return 0
}

@(private = "file")
lua_hash_grid_is_valid :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    _, exists := get_hash_grid_instance(L)

    return lua_return_boolean(L, exists)
}

@(private = "file")
lua_hash_grid_clear :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    if instance, exists := get_hash_grid_instance(L); exists {
        hash_grid_clear(&instance.grid)
    }

    return 0
}

@(private = "file")
lua_hash_grid_insert :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, exists := get_hash_grid_instance(L)
    if !exists {
        return lua_return_nil(L)
    }

    cursor := lua_cursor(L, 2)
    bounds := lua_next_rectangle(&cursor)
    value := lua_next_integer(&cursor)

    entry_handle := hash_grid_insert(&instance.grid, bounds, value)
    push_hash_grid_entry_handle(L, entry_handle)

    return 1
}

@(private = "file")
lua_hash_grid_remove :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, entry_handle, valid := get_hash_grid_and_entry(L)
    if !valid {
        return lua_return_boolean(L, false)
    }

    return lua_return_boolean(L, hash_grid_remove(&instance.grid, entry_handle))
}

@(private = "file")
lua_hash_grid_update :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, entry_handle, valid := get_hash_grid_and_entry(L)
    if !valid {
        return lua_return_boolean(L, false)
    }

    cursor := lua_cursor(L, 3)
    new_bounds := lua_next_rectangle(&cursor)

    return lua_return_boolean(L, hash_grid_update(&instance.grid, entry_handle, new_bounds))
}

@(private = "file")
lua_hash_grid_get :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, entry_handle, valid := get_hash_grid_and_entry(L)
    if !valid {
        return lua_return_nil(L)
    }

    if value_pointer, found := hash_grid_get(&instance.grid, entry_handle); found {
        return lua_return_integer(L, value_pointer^)
    }

    return lua_return_nil(L)
}

@(private = "file")
lua_hash_grid_get_bounds :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, entry_handle, valid := get_hash_grid_and_entry(L)
    if !valid {
        return lua_return_nil(L)
    }

    if bounds, found := hash_grid_get_bounds(&instance.grid, entry_handle); found {
        return lua_return_rectangle(L, bounds)
    }

    return lua_return_nil(L)
}

@(private = "file")
lua_hash_grid_query_rectangle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, exists := get_hash_grid_instance(L)
    if !exists {
        lua.newtable(L)
        return 1
    }

    cursor := lua_cursor(L, 2)
    query_rectangle := lua_next_rectangle(&cursor)
    results := hash_grid_query_rectangle(&instance.grid, query_rectangle, context.temp_allocator)

    return lua_return_integer_list(L, results, cursor.index)
}

@(private = "file")
lua_hash_grid_query_circle :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, exists := get_hash_grid_instance(L)
    if !exists {
        lua.newtable(L)
        return 1
    }

    cursor := lua_cursor(L, 2)
    centre := lua_next_vector2(&cursor)
    radius := lua_next_float(&cursor)
    results := hash_grid_query_circle(&instance.grid, centre, radius, context.temp_allocator)

    return lua_return_integer_list(L, results, cursor.index)
}

@(private = "file")
lua_hash_grid_query_point :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    instance, exists := get_hash_grid_instance(L)
    if !exists {
        lua.newtable(L)
        return 1
    }

    cursor := lua_cursor(L, 2)
    point := lua_next_vector2(&cursor)
    results := hash_grid_query_point(&instance.grid, point, context.temp_allocator)

    return lua_return_integer_list(L, results, cursor.index)
}

// =============================================================================
// Function Tables & Registration
// =============================================================================

@(private = "file")
HASH_GRID_HANDLE_METHODS := [?]Lua_Function {
    {"is_valid", lua_hash_grid_is_valid},
    {"destroy", lua_hash_grid_destroy},
    {"clear", lua_hash_grid_clear},
    {"insert", lua_hash_grid_insert},
    {"remove", lua_hash_grid_remove},
    {"update", lua_hash_grid_update},
    {"get", lua_hash_grid_get},
    {"get_bounds", lua_hash_grid_get_bounds},
    {"query_rectangle", lua_hash_grid_query_rectangle},
    {"query_circle", lua_hash_grid_query_circle},
    {"query_point", lua_hash_grid_query_point},
}

@(private = "file")
MODULE_HASH_GRID_FUNCTIONS := [?]Lua_Function {
    {"create", lua_hash_grid_create},
    {"is_valid", lua_hash_grid_is_valid},
    {"destroy", lua_hash_grid_destroy},
    {"clear", lua_hash_grid_clear},
    {"insert", lua_hash_grid_insert},
    {"remove", lua_hash_grid_remove},
    {"update", lua_hash_grid_update},
    {"get", lua_hash_grid_get},
    {"get_bounds", lua_hash_grid_get_bounds},
    {"query_rectangle", lua_hash_grid_query_rectangle},
    {"query_circle", lua_hash_grid_query_circle},
    {"query_point", lua_hash_grid_query_point},
}

@(private = "file")
module_hash_grid := Lua_Module{"slate.hash_grid", MODULE_HASH_GRID_FUNCTIONS[:]}

@(private)
script_register_module_hash_grid :: proc() {
    if !_lua_hash_grid_manager.is_initialised {
        _lua_hash_grid_manager.allocator = context.allocator
        registry_init(&_lua_hash_grid_manager.registry, lua_hash_grid_destroy_entry)
        _lua_hash_grid_manager.next_id = 0
        _lua_hash_grid_manager.is_initialised = true
    }

    script_register_handle_metatable(HASH_GRID_METATABLE, HASH_GRID_HANDLE_METHODS[:], lua_hash_grid_destroy)
    script_register_module(&module_hash_grid)
}
