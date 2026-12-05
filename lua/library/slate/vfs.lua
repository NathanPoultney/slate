---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Virtual File System Subsystem
-- =============================================================================

---Virtual file system reader module.
---@class slate.vfs
slate.vfs = {}

---Reads text content from an archive or loose asset mounted in the VFS.
---@param resource_identifier string Example: "base:dialogue/intro.json"
---@return string? content, boolean success
function slate.vfs.read_text(resource_identifier) end

---Checks if a file exists within the virtual file system.
---@param resource_identifier string
---@return boolean exists
function slate.vfs.exists(resource_identifier) end

---Retrieves a sorted list of all registered VFS namespaces.
---@return string[] namespaces
function slate.vfs.get_namespaces() end

---Returns whether a VFS namespace is currently registered.
---@param namespace string
---@return boolean is_registered
function slate.vfs.is_namespace_registered(namespace) end

return slate.vfs
