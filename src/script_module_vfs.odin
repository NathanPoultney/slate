package slate

import "base:runtime"
import lua "vendor:lua/5.5"

// =============================================================================
// Lua Procedures
// =============================================================================

@(private = "file")
lua_vfs_read_text :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    resource_id := lua_argument_string(L, 1)

    text, success := vfs_read_text(resource_id, context.temp_allocator)
    if !success {
        lua.pushnil(L)
        lua.pushboolean(L, false)

        return 2
    }

    lua_return_string(L, text)
    lua.pushboolean(L, true)

    return 2
}

@(private = "file")
lua_vfs_exists :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    resource_id := lua_argument_string(L, 1)

    return lua_return_boolean(L, vfs_exists(resource_id))
}

@(private = "file")
lua_vfs_get_namespaces :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()
    namespaces := vfs_get_namespaces(context.temp_allocator)

    lua.newtable(L)
    for namespace, index in namespaces {
        lua_push_string(L, namespace)
        lua.rawseti(L, -2, lua.Integer(index + 1))
    }

    return 1
}

@(private = "file")
lua_vfs_is_namespace_registered :: proc "c" (L: ^lua.State) -> i32 {
    context = runtime.default_context()

    return lua_return_boolean(L, vfs_is_namespace_registered(lua_argument_string(L, 1)))
}

// =============================================================================
// Function Table & Registration
// =============================================================================

@(private = "file")
MODULE_VFS_FUNCTIONS := [?]Lua_Function{{"read_text", lua_vfs_read_text}, {"exists", lua_vfs_exists}, {"get_namespaces", lua_vfs_get_namespaces}, {"is_namespace_registered", lua_vfs_is_namespace_registered}}

@(private = "file")
module_vfs := Lua_Module{"slate.vfs", MODULE_VFS_FUNCTIONS[:]}

@(private)
script_register_module_vfs :: proc() {
    script_register_module(&module_vfs)
}
