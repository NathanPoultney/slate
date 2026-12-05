---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Log Subsystem
-- =============================================================================

---Logging and console output module.
---@class slate.log
slate.log = {}

---Logs a debug level message.
---@param ... any
function slate.log.debug(...) end

---Logs an informational message.
---@param ... any
function slate.log.info(...) end

---Logs a modding system message.
---@param ... any
function slate.log.mod(...) end

---Logs a passing validation message.
---@param ... any
function slate.log.pass(...) end

---Logs a warning message.
---@param ... any
function slate.log.warn(...) end

---Logs an error message.
---@param ... any
function slate.log.error(...) end

---Logs a fatal application error.
---@param ... any
function slate.log.fatal(...) end

---Sets minimum severity filter for displayed log messages.
---@param level slate.LogLevel | integer
function slate.log.set_level(level) end

---Enables or disables ANSI colour formatting in terminal output.
---@param enabled? boolean Default is true.
function slate.log.set_colour(enabled) end

---Enables or disables timestamps on log lines.
---@param enabled? boolean Default is true.
function slate.log.set_timestamp(enabled) end

---Enables or disables file location information on log lines.
---@param enabled? boolean Default is true.
function slate.log.set_location(enabled) end

---Sets the current output indentation level.
---@param indentation_level integer
function slate.log.set_indent(indentation_level) end

---Resets log indentation to zero.
function slate.log.reset_indent() end

---Increases output indentation by one level.
function slate.log.increase_indent() end

---Decreases output indentation by one level.
function slate.log.decrease_indent() end

return slate.log
