---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Storage Subsystem
-- =============================================================================

---File system and persistent storage module.
---@class slate.storage
slate.storage = {}

---Reads text content from a storage file.
---@param file_path string
---@return string? content, boolean success
function slate.storage.read_text(file_path) end

---Writes text content into a storage file.
---@param file_path string
---@param content string
---@return boolean success
function slate.storage.write_text(file_path, content) end

---Checks if a file exists in persistent storage.
---@param file_path string
---@return boolean exists
function slate.storage.exists(file_path) end

---Deletes a file from persistent storage.
---@param file_path string
---@return boolean success
function slate.storage.delete(file_path) end

---Lists files in a persistent storage subfolder matching an extension.
---@param subfolder? string Default is empty (root).
---@param extension? string File extension filter (e.g. ".json").
---@return string[]? file_paths
function slate.storage.list(subfolder, extension) end

---Reads and parses a JSON file from persistent storage into a Lua value.
---@param file_path string
---@return any? data, boolean success
function slate.storage.read_json(file_path) end

---Serialises a Lua value as JSON and writes it to a file in persistent storage.
---@param file_path string
---@param value any
---@param pretty? boolean Whether to format with indentation (default is true).
---@return boolean success
function slate.storage.write_json(file_path, value, pretty) end

return slate.storage
