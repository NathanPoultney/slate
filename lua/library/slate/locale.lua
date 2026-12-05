---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Locale Subsystem
-- =============================================================================

---Internationalisation and localisation module.
---@class slate.locale
slate.locale = {}

---Retrieves a localised string by resource identifier or namespace and key.
---@overload fun(namespace: string, name: string): string
---@param resource_identifier string
---@return string localised_text
function slate.locale.get(resource_identifier) end

---Alias for locale.get.
---@overload fun(namespace: string, name: string): string
---@param resource_identifier string
---@return string localised_text
function slate.locale.text(resource_identifier) end

---Checks if a localised translation key exists.
---@overload fun(namespace: string, name: string): boolean
---@param resource_identifier string
---@return boolean exists
function slate.locale.exists(resource_identifier) end

---Substitutes named placeholder tokens into a localised string.
---@param resource_identifier string
---@param tokens_table table<string, string | number | boolean>
---@return string substituted_text
function slate.locale.tokens(resource_identifier, tokens_table) end

---Formats a localised string using positional arguments.
---@param resource_identifier string
---@param ... any Arguments formatted into translation tokens.
---@return string formatted_text
function slate.locale.format(resource_identifier, ...) end

---Switches the current active locale language code.
---@param locale_code string Example: "en-AU"
---@return boolean success
function slate.locale.set(locale_code) end

---Retrieves the active locale language code.
---@return string locale_code
function slate.locale.current() end

---Sets the fallback default locale code.
---@param locale_code string
function slate.locale.set_default(locale_code) end

---Retrieves the fallback default locale code.
---@return string locale_code
function slate.locale.default() end

---Retrieves a list of all loaded and available locale codes.
---@return string[] available_locales
function slate.locale.get_available() end

---Checks if a locale code is available and loaded.
---@param locale_code string
---@return boolean is_available
function slate.locale.is_available(locale_code) end

return slate.locale
