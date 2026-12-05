---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Quadtree Handle Metatable
-- =============================================================================

---Handle to a spatial quadtree storing integer identifiers.
---@class slate.Quadtree_Handle : userdata
local Quadtree_Handle = {}

---Returns whether this quadtree handle is still valid.
---@return boolean is_valid
function Quadtree_Handle:is_valid() end

---Destroys this quadtree immediately and releases its memory.
function Quadtree_Handle:destroy() end

---Removes all elements and resets this quadtree to its root node.
function Quadtree_Handle:clear() end

---Inserts an integer identifier with a bounding rectangle into this quadtree.
---@param x number
---@param y number
---@param width number
---@param height number
---@param value integer
---@return boolean inserted
function Quadtree_Handle:insert(x, y, width, height, value) end

---Queries all elements overlapping a rectangle.
---@param x number
---@param y number
---@param width number
---@param height number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function Quadtree_Handle:query_rectangle(x, y, width, height, out_table) end

---Queries all elements overlapping a circle.
---@param centre_x number
---@param centre_y number
---@param radius number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function Quadtree_Handle:query_circle(centre_x, centre_y, radius, out_table) end

---Queries all elements containing a two-dimensional point.
---@param point_x number
---@param point_y number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function Quadtree_Handle:query_point(point_x, point_y, out_table) end

-- =============================================================================
-- Slate Quadtree Subsystem
-- =============================================================================

---Hierarchical spatial quadtree module for two-dimensional region queries.
---@class slate.quadtree
slate.quadtree = {}

---Creates a new spatial quadtree covering a boundary rectangle.
---@param x number
---@param y number
---@param width number
---@param height number
---@param maximum_elements_per_node? integer Default is 8.
---@param maximum_depth? integer Default is 6.
---@return slate.Quadtree_Handle? quadtree_handle
function slate.quadtree.create(x, y, width, height, maximum_elements_per_node, maximum_depth) end

---Returns whether a quadtree handle is valid.
---@param quadtree_handle slate.Quadtree_Handle
---@return boolean is_valid
function slate.quadtree.is_valid(quadtree_handle) end

---Destroys a quadtree immediately and releases its memory.
---@param quadtree_handle slate.Quadtree_Handle
function slate.quadtree.destroy(quadtree_handle) end

---Removes all elements and resets a quadtree to its root node.
---@param quadtree_handle slate.Quadtree_Handle
function slate.quadtree.clear(quadtree_handle) end

---Inserts an integer identifier with a bounding rectangle into a quadtree.
---@param quadtree_handle slate.Quadtree_Handle
---@param x number
---@param y number
---@param width number
---@param height number
---@param value integer
---@return boolean inserted
function slate.quadtree.insert(quadtree_handle, x, y, width, height, value) end

---Queries all elements overlapping a rectangle.
---@param quadtree_handle slate.Quadtree_Handle
---@param x number
---@param y number
---@param width number
---@param height number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function slate.quadtree.query_rectangle(quadtree_handle, x, y, width, height, out_table) end

---Queries all elements overlapping a circle.
---@param quadtree_handle slate.Quadtree_Handle
---@param centre_x number
---@param centre_y number
---@param radius number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function slate.quadtree.query_circle(quadtree_handle, centre_x, centre_y, radius, out_table) end

---Queries all elements containing a two-dimensional point.
---@param quadtree_handle slate.Quadtree_Handle
---@param point_x number
---@param point_y number
---@param out_table? integer[] Optional reusable table to populate in-place.
---@return integer[] values
function slate.quadtree.query_point(quadtree_handle, point_x, point_y, out_table) end

return slate.quadtree
