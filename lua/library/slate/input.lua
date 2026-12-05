---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Input Subsystem
-- =============================================================================

---Keyboard, mouse, gamepad, and action input module.
---@class slate.input
slate.input = {}

---Returns true during the single frame a key was pressed down.
---@param key slate.Key
---@return boolean is_pressed
function slate.input.is_key_pressed(key) end

---Returns true continuously while a key is held down.
---@param key slate.Key
---@return boolean is_down
function slate.input.is_key_down(key) end

---Returns true during the single frame a key was released.
---@param key slate.Key
---@return boolean is_released
function slate.input.is_key_released(key) end

---Returns true when a key is pressed down or repeated by OS key repeating.
---@param key slate.Key
---@return boolean is_repeat
function slate.input.is_key_pressed_repeat(key) end

---Retrieves the Unicode codepoint of the last character pressed.
---@return integer character_code
function slate.input.get_char_pressed() end

---Returns true during the frame a mouse button was clicked.
---@param button slate.MouseButton
---@return boolean is_pressed
function slate.input.is_mouse_button_pressed(button) end

---Returns true continuously while a mouse button is held down.
---@param button slate.MouseButton
---@return boolean is_down
function slate.input.is_mouse_button_down(button) end

---Returns true during the frame a mouse button was released.
---@param button slate.MouseButton
---@return boolean is_released
function slate.input.is_mouse_button_released(button) end

---Retrieves the current mouse position in window space.
---@return number mouse_x, number mouse_y
function slate.input.get_mouse_position() end

---Retrieves the mouse position change since the previous frame.
---@return number delta_x, number delta_y
function slate.input.get_mouse_delta() end

---Retrieves vertical mouse scroll wheel movement.
---@return number wheel_movement
function slate.input.get_mouse_wheel() end

---Locks or unlocks the mouse cursor inside the application window.
---@param locked boolean
function slate.input.set_mouse_locked(locked) end

---Returns whether the mouse cursor is currently locked.
---@return boolean is_locked
function slate.input.is_mouse_locked() end

---Sets mouse cursor visibility.
---@param visible boolean
function slate.input.set_cursor_visible(visible) end

---Returns whether the mouse cursor is visible.
---@return boolean is_visible
function slate.input.is_cursor_visible() end

---Returns whether a gamepad is currently connected.
---@param gamepad? integer Zero-based gamepad index (default is 0).
---@return boolean is_connected
function slate.input.is_gamepad_connected(gamepad) end

---Retrieves the device name of a connected gamepad.
---@param gamepad? integer Zero-based gamepad index (default is 0).
---@return string name
function slate.input.get_gamepad_name(gamepad) end

---Returns true during the single frame a gamepad button was pressed.
---@param button slate.Gamepad_Button
---@param gamepad? integer Zero-based gamepad index (default is 0).
---@return boolean is_pressed
function slate.input.is_gamepad_button_pressed(button, gamepad) end

---Returns true continuously while a gamepad button is held down.
---@param button slate.Gamepad_Button
---@param gamepad? integer Zero-based gamepad index (default is 0).
---@return boolean is_down
function slate.input.is_gamepad_button_down(button, gamepad) end

---Returns true during the single frame a gamepad button was released.
---@param button slate.Gamepad_Button
---@param gamepad? integer Zero-based gamepad index (default is 0).
---@return boolean is_released
function slate.input.is_gamepad_button_released(button, gamepad) end

---Retrieves a gamepad axis movement value with deadzone filtering.
---@param axis slate.Gamepad_Axis
---@param deadzone? number Default is 0.15.
---@param gamepad? integer Zero-based gamepad index (default is 0).
---@return number value
function slate.input.get_gamepad_axis(axis, deadzone, gamepad) end

---Triggers vibration motors on a connected gamepad.
---@param left_motor number Strength from 0.0 to 1.0.
---@param right_motor number Strength from 0.0 to 1.0.
---@param duration? number Duration in seconds (default is 0.1).
---@param gamepad? integer Zero-based gamepad index (default is 0).
function slate.input.set_gamepad_vibration(left_motor, right_motor, duration, gamepad) end

---Stops vibration motors on a connected gamepad.
---@param gamepad? integer Zero-based gamepad index (default is 0).
function slate.input.stop_gamepad_vibration(gamepad) end

---Returns true during the frame a mapped action was pressed.
---@param action_name string
---@return boolean is_pressed
function slate.input.is_action_pressed(action_name) end

---Returns true continuously while a mapped action is active.
---@param action_name string
---@return boolean is_down
function slate.input.is_action_down(action_name) end

---Returns true during the frame a mapped action was released.
---@param action_name string
---@return boolean is_released
function slate.input.is_action_released(action_name) end

---Retrieves the value of a continuous action axis.
---@param action_name string
---@return number axis_value
function slate.input.get_action_axis(action_name) end

---Retrieves UTF-8 text from the system clipboard.
---@return string clipboard_text
function slate.input.get_clipboard() end

---Stores text into the system clipboard.
---@param text string
function slate.input.set_clipboard(text) end

---Sets the active mouse cursor icon.
---@param cursor slate.Mouse_Cursor
function slate.input.set_mouse_cursor(cursor) end

---Retrieves the active mouse cursor icon index.
---@return integer cursor
function slate.input.get_mouse_cursor() end

---Retrieves the number of available axes on a connected gamepad.
---@param gamepad? integer Zero-based gamepad index (default is 0).
---@return integer axis_count
function slate.input.get_gamepad_axis_count(gamepad) end

---Binds a keyboard key to a named input action.
---@param action_name string
---@param key slate.Key
function slate.input.bind_action_key(action_name, key) end

---Binds a mouse button to a named input action.
---@param action_name string
---@param button slate.MouseButton
function slate.input.bind_action_mouse_button(action_name, button) end

---Binds a gamepad button to a named input action.
---@param action_name string
---@param button slate.Gamepad_Button
---@param gamepad? integer Zero-based gamepad index (default is 0).
function slate.input.bind_action_gamepad_button(action_name, button, gamepad) end

---Binds a negative and positive keyboard key pair to a named input axis.
---@param axis_name string
---@param negative_key slate.Key
---@param positive_key slate.Key
function slate.input.bind_axis_keys(axis_name, negative_key, positive_key) end

---Binds a gamepad analog axis to a named input axis.
---@param axis_name string
---@param gamepad_axis slate.Gamepad_Axis
---@param deadzone? number Default is 0.15.
---@param gamepad? integer Zero-based gamepad index (default is 0).
function slate.input.bind_axis_gamepad(axis_name, gamepad_axis, deadzone, gamepad) end

---Returns whether the system clipboard currently contains text.
---@return boolean has_text
function slate.input.has_clipboard() end

return slate.input
