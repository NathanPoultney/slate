---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Colour Subsystem
-- =============================================================================

---Colour constants and manipulation utilities.
---@class slate.colour
---@field BLANK integer Packed 0xRRGGBBAA colour integer.
---@field WHITE integer Packed 0xRRGGBBAA colour integer.
---@field BLACK integer Packed 0xRRGGBBAA colour integer.
---@field RED integer Packed 0xRRGGBBAA colour integer.
---@field GREEN integer Packed 0xRRGGBBAA colour integer.
---@field BLUE integer Packed 0xRRGGBBAA colour integer.
---@field YELLOW integer Packed 0xRRGGBBAA colour integer.
---@field ORANGE integer Packed 0xRRGGBBAA colour integer.
---@field PURPLE integer Packed 0xRRGGBBAA colour integer.
---@field GREY integer Packed 0xRRGGBBAA colour integer.
---@field LIGHT_GREY integer Packed 0xRRGGBBAA colour integer.
---@field DARK_GREY integer Packed 0xRRGGBBAA colour integer.
---@field GOLD integer Packed 0xRRGGBBAA colour integer.
---@field PINK integer Packed 0xRRGGBBAA colour integer.
---@field CORNFLOWER_BLUE integer Packed 0xRRGGBBAA colour integer.
---@field FUCHSIA integer Packed 0xRRGGBBAA colour integer.
---@field SLATE integer Packed 0xRRGGBBAA colour integer.
---@field LIGHT_SLATE integer Packed 0xRRGGBBAA colour integer.
---@field DARK_SLATE integer Packed 0xRRGGBBAA colour integer.
slate.colour = {}

---Packs RGBA channel values (0 to 255) into a 0xRRGGBBAA colour integer.
---@param red? integer Default is 255.
---@param green? integer Default is 255.
---@param blue? integer Default is 255.
---@param alpha? integer Default is 255.
---@return integer colour
function slate.colour.rgba(red, green, blue, alpha) end

---Constructs a packed 0xRRGGBBAA colour integer from a 24-bit 0xRRGGBB integer (with optional alpha) or RGB channel values (0 to 255).
---@overload fun(packed_rgb?: integer, alpha?: integer): integer
---@param red? integer Default is 255.
---@param green? integer Default is 255.
---@param blue? integer Default is 255.
---@param alpha? integer Default is 255.
---@return integer colour
function slate.colour.rgb(red, green, blue, alpha) end

---Expands a 16-bit 0xRGBA integer into a packed 0xRRGGBBAA colour integer.
---@param packed_rgba? integer Default is 0xFFFF.
---@return integer colour
function slate.colour.rgba16(packed_rgba) end

---Parses a hex string (e.g. "#ff0055", "#f05") or named colour into a packed 0xRRGGBBAA colour integer.
---@param colour_string string
---@param fallback? slate.Colour Default is white.
---@return integer colour, boolean parsed
function slate.colour.parse(colour_string, fallback) end

---Returns a copy of a colour with its alpha channel scaled to a normalised opacity (0.0 to 1.0).
---@overload fun(red: integer, green: integer, blue: integer, fade_alpha?: number): integer
---@overload fun(red: integer, green: integer, blue: integer, source_alpha: integer, fade_alpha?: number): integer
---@param colour slate.Colour
---@param alpha? number Normalised alpha (0.0 to 1.0, default is 1.0).
---@return integer colour
function slate.colour.fade(colour, alpha) end

---Linearly interpolates between two colours.
---@param start_colour slate.Colour
---@param end_colour slate.Colour
---@param blend_factor? number Blend progress from 0.0 to 1.0 (default is 0.5).
---@return integer colour
function slate.colour.lerp(start_colour, end_colour, blend_factor) end

---Converts HSV colour components into a packed 0xRRGGBBAA colour integer.
---@param hue? number Hue in degrees (0 to 360, default is 0.0).
---@param saturation? number Saturation (0.0 to 1.0, default is 1.0).
---@param value? number Brightness value (0.0 to 1.0, default is 1.0).
---@param alpha? integer Alpha channel (0 to 255, default is 255).
---@return integer colour
function slate.colour.from_hsv(hue, saturation, value, alpha) end

---Packs a colour into an unsigned 32-bit integer (0xRRGGBBAA).
---@param colour slate.Colour
---@return integer packed
function slate.colour.to_u32(colour) end

---Unpacks an unsigned 32-bit integer (0xRRGGBBAA) into a packed 0xRRGGBBAA colour integer.
---@param value integer
---@return integer colour
function slate.colour.from_u32(value) end

---Unpacks a colour into its four integer channel values (0 to 255).
---@param colour slate.Colour
---@return integer red, integer green, integer blue, integer alpha
function slate.colour.unpack(colour) end

---Converts a colour into an `{r, g, b, a}` table.
---@param colour slate.Colour
---@return slate.Colour_Table colour_table
function slate.colour.to_table(colour) end

return slate.colour
