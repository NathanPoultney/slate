---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Hash Grid Entry & Handle Metatables
-- =============================================================================

---Packed 64-bit integer handle representing an entry inserted into a spatial hash grid.
---@alias slate.Hash_Grid_Entry_Handle integer

---Handle to a spatial hash grid storing integer identifiers.
---@class slate.Hash_Grid_Handle : userdata
local Hash_Grid_Handle = {}

---Returns whether this hash grid handle is still valid.
---@return boolean is_valid
function Hash_Grid_Handle:is_valid() end

---Destroys this hash grid immediately and releases its memory.
function Hash_Grid_Handle:destroy() end

---Removes all entries from this hash grid while keeping allocated capacity.
function Hash_Grid_Handle:clear() end

---Inserts an integer identifier with a bounding rectangle into this hash grid.
---@param x number
---@param y number
---@param width number
---@param height number
---@param value integer
---@return slate.Hash_Grid_Entry_Handle? entry_handle
function Hash_Grid_Handle:insert(x, y, width, height, value) end

---Removes an entry from this hash grid.
---@param entry_handle slate.Hash_Grid_Entry_Handle
---@return boolean removed
function Hash_Grid_Handle:remove(entry_handle) end

---Updates an existing entry's bounding rectangle in this hash grid.
---@param entry_handle slate.Hash_Grid_Entry_Handle
---@param x number
---@param y number
---@param width number
---@param height number
---@return boolean updated
function Hash_Grid_Handle:update(entry_handle, x, y, width, height) end

---Retrieves the stored integer value for an entry handle.
---@param entry_handle slate.Hash_Grid_Entry_Handle
---@return integer? value
function Hash_Grid_Handle:get(entry_handle) end

---Retrieves the bounding rectangle for an entry handle.
---@param entry_handle slate.Hash_Grid_Entry_Handle
---@return number? x, number? y, number? width, number? height
function Hash_Grid_Handle:get_bounds(entry_handle) end

---Queries all entries overlapping a rectangle.
---@param x number
---@param y number
---@param width number
---@param height number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function Hash_Grid_Handle:query_rectangle(x, y, width, height, out_table) end

---Queries all entries overlapping a circle.
---@param centre_x number
---@param centre_y number
---@param radius number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function Hash_Grid_Handle:query_circle(centre_x, centre_y, radius, out_table) end

---Queries all entries containing a two-dimensional point.
---@param point_x number
---@param point_y number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function Hash_Grid_Handle:query_point(point_x, point_y, out_table) end

-- =============================================================================
-- Slate Hash Grid Subsystem
-- =============================================================================

---Uniform spatial hash grid module for broad-phase two-dimensional queries.
---@class slate.hash_grid
slate.hash_grid = {}

---Creates a new spatial hash grid.
---@param cell_size? number Cell dimension in world units (default is 64.0).
---@return slate.Hash_Grid_Handle? grid_handle
function slate.hash_grid.create(cell_size) end

---Returns whether a hash grid handle is valid.
---@param grid_handle slate.Hash_Grid_Handle
---@return boolean is_valid
function slate.hash_grid.is_valid(grid_handle) end

---Destroys a hash grid immediately and releases its memory.
---@param grid_handle slate.Hash_Grid_Handle
function slate.hash_grid.destroy(grid_handle) end

---Clears all entries from a hash grid.
---@param grid_handle slate.Hash_Grid_Handle
function slate.hash_grid.clear(grid_handle) end

---Inserts an integer identifier with a bounding rectangle into a hash grid.
---@param grid_handle slate.Hash_Grid_Handle
---@param x number
---@param y number
---@param width number
---@param height number
---@param value integer
---@return slate.Hash_Grid_Entry_Handle? entry_handle
function slate.hash_grid.insert(grid_handle, x, y, width, height, value) end

---Removes an entry from a hash grid.
---@param grid_handle slate.Hash_Grid_Handle
---@param entry_handle slate.Hash_Grid_Entry_Handle
---@return boolean removed
function slate.hash_grid.remove(grid_handle, entry_handle) end

---Updates an existing entry's bounding rectangle in a hash grid.
---@param grid_handle slate.Hash_Grid_Handle
---@param entry_handle slate.Hash_Grid_Entry_Handle
---@param x number
---@param y number
---@param width number
---@param height number
---@return boolean updated
function slate.hash_grid.update(grid_handle, entry_handle, x, y, width, height) end

---Retrieves the stored integer value for an entry handle.
---@param grid_handle slate.Hash_Grid_Handle
---@param entry_handle slate.Hash_Grid_Entry_Handle
---@return integer? value
function slate.hash_grid.get(grid_handle, entry_handle) end

---Retrieves the bounding rectangle for an entry handle.
---@param grid_handle slate.Hash_Grid_Handle
---@param entry_handle slate.Hash_Grid_Entry_Handle
---@return number? x, number? y, number? width, number? height
function slate.hash_grid.get_bounds(grid_handle, entry_handle) end

---Queries all entries overlapping a rectangle.
---@param grid_handle slate.Hash_Grid_Handle
---@param x number
---@param y number
---@param width number
---@param height number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function slate.hash_grid.query_rectangle(grid_handle, x, y, width, height, out_table) end

---Queries all entries overlapping a circle.
---@param grid_handle slate.Hash_Grid_Handle
---@param centre_x number
---@param centre_y number
---@param radius number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function slate.hash_grid.query_circle(grid_handle, centre_x, centre_y, radius, out_table) end

---Queries all entries containing a two-dimensional point.
---@param grid_handle slate.Hash_Grid_Handle
---@param point_x number
---@param point_y number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function slate.hash_grid.query_point(grid_handle, point_x, point_y, out_table) end

return slate.hash_grid
