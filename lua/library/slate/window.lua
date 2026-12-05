---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Window Subsystem
-- =============================================================================

---Application window and frame timing module.
---@class slate.window
slate.window = {}

---Retrieves the window pixel dimensions.
---@return number width, number height
function slate.window.get_size() end

---Sets the window pixel dimensions.
---@param width integer
---@param height integer
function slate.window.set_size(width, height) end

---Retrieves the desktop screen position of the window.
---@return number position_x, number position_y
function slate.window.get_position() end

---Sets the desktop screen position of the window.
---@param position_x number
---@param position_y number
function slate.window.set_position(position_x, position_y) end

---Centres the application window on the current monitor display.
function slate.window.centre() end

---Maximises the application window.
function slate.window.maximise() end

---Minimises the application window to the taskbar.
function slate.window.minimise() end

---Toggles full-screen display mode.
---@return boolean is_fullscreen
function slate.window.toggle_fullscreen() end

---Returns whether the window is currently full-screen.
---@return boolean is_fullscreen
function slate.window.is_fullscreen() end

---Sets the title bar text of the window.
---@param title string
function slate.window.set_title(title) end

---Retrieves the High-DPI scaling factor of the current monitor.
---@return number scale_x, number scale_y
function slate.window.get_dpi_scale() end

---Retrieves the logical window dimensions adjusted for High-DPI content scaling.
---@return number width, number height
function slate.window.get_logical_size() end

---Retrieves the UI content scaling factor relative to the framebuffer scale.
---@return number scale_x, number scale_y
function slate.window.get_content_scale() end

---Retrieves the ratio between physical framebuffer pixels and logical window dimensions.
---@return number scale_x, number scale_y
function slate.window.get_framebuffer_scale() end

---Sets the target frames per second refresh cap.
---@param frames_per_second? integer Default is 60.
function slate.window.set_target_fps(frames_per_second) end

---Retrieves the current frame rate in frames per second.
---@return integer frames_per_second
function slate.window.get_fps() end

---Retrieves the frame duration elapsed in seconds since the previous frame.
---@return number delta_time
function slate.window.get_delta_time() end

---Retrieves the total elapsed running time in seconds.
---@return number time
function slate.window.get_time() end

---Signals the window to close and initiate application shutdown.
function slate.window.close() end

---Retrieves the actual framebuffer render dimensions in pixels (accounting for High-DPI).
---@return number width, number height
function slate.window.get_render_size() end

---Sets whether the application window can be resized by the user.
---@param resizable? boolean Default is true.
function slate.window.set_resizable(resizable) end

---Returns whether the application window is currently resizable.
---@return boolean is_resizable
function slate.window.is_resizable() end

---Enables or disables borderless windowed mode.
---@param borderless? boolean Default is true.
function slate.window.set_borderless(borderless) end

---Returns whether the window is currently in borderless windowed mode.
---@return boolean is_borderless
function slate.window.is_borderless() end

---Enables or disables frameless (undecorated) window mode.
---@param frameless? boolean Default is true.
function slate.window.set_frameless(frameless) end

---Returns whether the window is currently frameless (undecorated).
---@return boolean is_frameless
function slate.window.is_frameless() end

---Sets whether the window stays on top of other windows.
---@param always_on_top? boolean Default is true.
function slate.window.set_always_on_top(always_on_top) end

---Returns whether the window is currently set to stay always on top.
---@return boolean is_always_on_top
function slate.window.is_always_on_top() end

---Sets the minimum allowed window dimensions in pixels.
---@param width integer
---@param height integer
function slate.window.set_minimum_size(width, height) end

---Sets the maximum allowed window dimensions in pixels.
---@param width integer
---@param height integer
function slate.window.set_maximum_size(width, height) end

return slate.window
