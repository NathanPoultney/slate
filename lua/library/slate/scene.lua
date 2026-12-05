---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Scene Descriptor, Options & Factory Definitions
-- =============================================================================

---Descriptor table defining a scene and its lifecycle callbacks.
---@class slate.Scene
---@field name? string Optional identifying title for inline/anonymous scenes.
---@field is_opaque? boolean Whether this scene completely obscures scenes underneath it (default is false).
---@field is_blocking? boolean Whether this scene blocks update propagation to scenes underneath it (default is true).
---@field on_enter? fun(self: any, ...: any) Invoked when this scene becomes the active top of the stack. Receives any extra arguments passed to `push` or `replace`.
---@field on_exit? fun(self: any) Invoked when this scene is removed from the stack.
---@field on_pause? fun(self: any) Invoked when another scene is pushed on top of this one.
---@field on_resume? fun(self: any, ...: any) Invoked when the scene covering this one is popped off the stack. Receives any extra arguments passed to `pop`.
---@field on_fixed_step? fun(self: any, fixed_delta_time: number) Fixed-rate simulation step callback.
---@field on_step? fun(self: any, delta_time: number) Per-frame update and input callback.
---@field on_draw? fun(self: any, delta_time: number, alpha: number) Main scene rendering callback.
---@field on_draw_gui? fun(self: any) Screen-space interface rendering callback.
---@field destroy? fun(self: any) Final cleanup callback invoked upon scene disposal.

---Optional behaviour flags for scene registration.
---@class slate.Scene_Options
---@field is_opaque? boolean Whether this scene completely obscures scenes underneath it (default is false).
---@field is_blocking? boolean Whether this scene blocks update propagation to scenes underneath it (default is true).

---Factory function that creates and returns a fresh `slate.Scene` instance table on push or replace.
---@alias slate.Scene_Factory fun(...: any): slate.Scene

-- =============================================================================
-- Scene Handle
-- =============================================================================

---Generational handle referencing a registered scene definition.
---@class slate.Scene_Handle : userdata
local Scene_Handle = {}

---Checks whether this scene handle refers to a currently registered scene definition.
---@return boolean valid
function Scene_Handle:is_valid() end

---Retrieves the registered `"namespace:path/to/scene"` resource ID for this handle.
---@return string? resource_id
function Scene_Handle:get_id() end

---Pushes an instance of this scene onto the top of the stack.
---@param ... any Optional transition arguments forwarded to the factory and `on_enter`.
function Scene_Handle:push(...) end

---Replaces the topmost scene with an instance of this scene.
---@param ... any Optional transition arguments forwarded to the factory and `on_enter`.
function Scene_Handle:replace(...) end

---Checks whether this scene is currently the active top of the stack.
---@return boolean active
function Scene_Handle:is_active() end

---Checks whether an instance of this scene is currently anywhere on the stack.
---@return boolean in_stack
function Scene_Handle:is_in_stack() end

---Unregisters this scene definition from the registry.
---@return boolean removed
function Scene_Handle:unregister() end

-- =============================================================================
-- Slate Scene Subsystem
-- =============================================================================

---Scene registry, stack management, and pushdown automaton subsystem.
---@class slate.scene
slate.scene = {}

---Registers a scene factory function or prototype table under a `"namespace:path/to/scene"` resource ID.
---@overload fun(resource_id: string, target: slate.Scene | slate.Scene_Factory, options?: slate.Scene_Options): slate.Scene_Handle?
---@param resource_id string Resource identifier following `"namespace:path/to/scene"`.
---@param target slate.Scene | slate.Scene_Factory Factory function or prototype scene table.
---@param is_opaque? boolean Whether this scene obscures scenes underneath it (default is false).
---@param is_blocking? boolean Whether this scene blocks updates to scenes underneath it (default is true).
---@return slate.Scene_Handle? handle
function slate.scene.register(resource_id, target, is_opaque, is_blocking) end

---Unregisters a scene definition by handle or resource ID.
---@param target slate.Scene_Handle | string
---@return boolean removed
function slate.scene.unregister(target) end

---Retrieves the handle for a registered scene by its `"namespace:path/to/scene"` resource ID.
---@param resource_id string
---@return slate.Scene_Handle? handle
function slate.scene.get(resource_id) end

---Checks whether a scene handle or resource ID refers to a valid registered scene.
---@param target slate.Scene_Handle | string
---@return boolean valid
function slate.scene.is_valid(target) end

---Retrieves the `"namespace:path/to/scene"` resource ID for a scene handle.
---@param handle slate.Scene_Handle
---@return string? resource_id
function slate.scene.get_id(handle) end

---Pushes a registered scene (by handle or resource ID) or an inline scene table onto the top of the stack.
---@param target slate.Scene_Handle | string | slate.Scene
---@param ... any Optional transition arguments forwarded to the factory and `on_enter`.
function slate.scene.push(target, ...) end

---Pops the topmost scene from the stack, resuming the scene beneath it.
---@param ... any Optional return arguments forwarded to the underlying scene's `on_resume`.
function slate.scene.pop(...) end

---Replaces the topmost scene with a registered scene (by handle or resource ID) or an inline scene table.
---@param target slate.Scene_Handle | string | slate.Scene
---@param ... any Optional transition arguments forwarded to the factory and `on_enter`.
function slate.scene.replace(target, ...) end

---Removes all scenes from the stack, invoking exit and destroy callbacks from top to bottom.
function slate.scene.clear() end

---Retrieves the current number of scenes residing on the stack.
---@return integer scene_count
function slate.scene.get_count() end

---Retrieves the currently active Lua scene instance table from the top of the stack.
---@return slate.Scene? active_scene
function slate.scene.get_active() end

---Retrieves the definition handle for the currently active scene, if it was pushed from a registered scene.
---@return slate.Scene_Handle? active_handle
function slate.scene.get_active_handle() end

---Retrieves the `"namespace:path/to/scene"` resource ID for the currently active scene, if it was pushed from a registered scene.
---@return string? active_id
function slate.scene.get_active_id() end

---Checks whether the specified scene handle or resource ID is currently the active top of the stack.
---@param target slate.Scene_Handle | string
---@return boolean active
function slate.scene.is_active(target) end

---Checks whether the specified scene handle or resource ID is currently anywhere on the stack.
---@param target slate.Scene_Handle | string
---@return boolean in_stack
function slate.scene.is_in_stack(target) end

return slate.scene
