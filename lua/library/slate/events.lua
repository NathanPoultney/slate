---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Events Subsystem
-- =============================================================================

---Built-in engine lifecycle and system event names.
---@alias slate.Builtin_Event
---| "slate:init"                 # Fired once after all module entry points have loaded.
---| "slate:pre_step"             # Fired every frame before fixed/variable steps with (delta_time).
---| "slate:fixed_step"           # Fired at a fixed tick rate with (fixed_delta_time).
---| "slate:step"                 # Fired every frame with (delta_time).
---| "slate:post_step"            # Fired every frame after step updates with (delta_time).
---| "slate:draw"                 # Fired every frame during world rendering with (delta_time, alpha).
---| "slate:draw_gui"             # Fired every frame during screen-space GUI rendering.
---| "slate:shutdown"             # Fired once during engine shutdown.
---| "slate:window_resized"       # Fired when the window dimensions change with (width, height).
---| "slate:window_focused"       # Fired when the window gains or loses focus with (focused).
---| "slate:gamepad_connected"    # Fired when a gamepad connects with (gamepad_index).
---| "slate:gamepad_disconnected" # Fired when a gamepad disconnects with (gamepad_index).
---| "slate:locale_changed"       # Fired when the active locale changes with (locale_code).
---| "slate:terminal_toggled"     # Fired when the developer terminal opens or closes with (is_open).

---Event subscription and dispatch module.
---@class slate.events
slate.events = {}

---Registers a callback function listener for an event.
---@overload fun(event_name: "slate:init", callback_function: fun()): fun()
---@overload fun(event_name: "slate:pre_step", callback_function: fun(delta_time: number)): fun(delta_time: number)
---@overload fun(event_name: "slate:fixed_step", callback_function: fun(fixed_delta_time: number)): fun(fixed_delta_time: number)
---@overload fun(event_name: "slate:step", callback_function: fun(delta_time: number)): fun(delta_time: number)
---@overload fun(event_name: "slate:post_step", callback_function: fun(delta_time: number)): fun(delta_time: number)
---@overload fun(event_name: "slate:draw", callback_function: fun(delta_time: number, alpha: number)): fun(delta_time: number, alpha: number)
---@overload fun(event_name: "slate:draw_gui", callback_function: fun()): fun()
---@overload fun(event_name: "slate:shutdown", callback_function: fun()): fun()
---@overload fun(event_name: "slate:window_resized", callback_function: fun(width: number, height: number)): fun(width: number, height: number)
---@overload fun(event_name: "slate:window_focused", callback_function: fun(focused: boolean)): fun(focused: boolean)
---@overload fun(event_name: "slate:gamepad_connected", callback_function: fun(gamepad_index: integer)): fun(gamepad_index: integer)
---@overload fun(event_name: "slate:gamepad_disconnected", callback_function: fun(gamepad_index: integer)): fun(gamepad_index: integer)
---@overload fun(event_name: "slate:locale_changed", callback_function: fun(locale_code: string)): fun(locale_code: string)
---@overload fun(event_name: "slate:terminal_toggled", callback_function: fun(is_open: boolean)): fun(is_open: boolean)
---@generic Callback_Function : fun(...: any): any
---@param event_name slate.Builtin_Event | string
---@param callback_function Callback_Function
---@return Callback_Function callback_function Returns the registered listener.
function slate.events.on(event_name, callback_function) end

---Unregisters a specific listener, or all listeners if no callback is supplied.
---@param event_name slate.Builtin_Event | string
---@param callback_function? fun(...: any): any
function slate.events.off(event_name, callback_function) end

---Emits an event and invokes all registered listeners with payload arguments.
---@param event_name slate.Builtin_Event | string
---@param ... any
function slate.events.emit(event_name, ...) end

---Clears all listeners for a specific event or completely resets the event table.
---@param event_name? slate.Builtin_Event | string
function slate.events.clear(event_name) end

return slate.events
