---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Terminal Subsystem
-- =============================================================================

---Developer console and interactive shell subsystem module.
---@class slate.terminal
slate.terminal = {}

---Logs a message directly to the developer console log buffer (supports rich text markup).
---@param ... any
function slate.terminal.log(...) end

---Clears all log lines from the console buffer.
function slate.terminal.clear() end

---Returns whether the developer console overlay is open.
---@return boolean is_open
function slate.terminal.is_open() end

---Opens or closes the developer console overlay.
---@param open? boolean Default is true.
function slate.terminal.set_open(open) end

---Toggles developer console overlay visibility.
function slate.terminal.toggle() end

---Sets the console UI text and padding scaling factor.
---@param scale? number Default is 1.0 (clamped between 0.5 and 3.0).
function slate.terminal.set_scale(scale) end

---Retrieves the current console UI scaling factor.
---@return number scale
function slate.terminal.get_scale() end

---Registers a custom shell command executable directly from the terminal console.
---@param command_name string Command keyword.
---@param callback_procedure fun(arguments: string[]) Procedure invoked when the command is typed.
---@param description? string Helpful summary displayed in 'help'.
---@param usage? string Syntax instructions displayed in 'help <command>'.
---@return boolean success
function slate.terminal.register_command(command_name, callback_procedure, description, usage) end

---Unregisters a previously registered shell command.
---@param command_name string
---@return boolean success
function slate.terminal.unregister_command(command_name) end

---Loads and applies a terminal colour theme JSON file from the VFS.
---@param resource_identifier string
---@return boolean success
function slate.terminal.load_theme(resource_identifier) end

---Resets the terminal colour theme back to the built-in default.
function slate.terminal.reset_theme() end

return slate.terminal
