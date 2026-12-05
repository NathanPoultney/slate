---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Modules Subsystem
-- =============================================================================

---Module and package inspection subsystem.
---@class slate.modules
slate.modules = {}

---Retrieves a list of all currently active and loaded module identifiers.
---@return string[] module_identifiers
function slate.modules.get_loaded() end

---Checks whether a specific module identifier is currently loaded and active.
---@param module_identifier string
---@return boolean is_loaded
function slate.modules.is_loaded(module_identifier) end

---Retrieves detailed metadata information for a registered module.
---@param module_identifier string
---@return slate.Module_Info? module_information
function slate.modules.get_info(module_identifier) end

---Retrieves metadata records for all indexed modules.
---@return slate.Module_Info[] modules
function slate.modules.get_all() end

---Retrieves hard and soft dependency lists for a specified module.
---@param module_identifier string
---@return slate.Module_Dependency_Info[]? dependencies, slate.Module_Dependency_Info[]? soft_dependencies
function slate.modules.get_dependencies(module_identifier) end

return slate.modules
