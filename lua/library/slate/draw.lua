---@meta
---@diagnostic disable: duplicate-set-field, unused-local

-- =============================================================================
-- Slate Draw Subsystem
-- =============================================================================

---Two-dimensional primitive drawing module.
---@class slate.draw
slate.draw = {}

---Draws a filled rectangle.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
---@param colour? slate.Colour Default is white.
function slate.draw.rectangle(position_x, position_y, width, height, colour) end

---Draws a rectangle outline with a specified border thickness.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.rectangle_outline(position_x, position_y, width, height, thickness, colour) end

---Draws a rectangle with rounded corners.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
---@param roundness? number Default is 0.25.
---@param segments? integer Default is 16.
---@param colour? slate.Colour Default is white.
function slate.draw.rectangle_rounded(position_x, position_y, width, height, roundness, segments, colour) end

---Draws a filled circle.
---@param centre_x number
---@param centre_y number
---@param radius number
---@param colour? slate.Colour Default is white.
function slate.draw.circle(centre_x, centre_y, radius, colour) end

---Draws an outlined circle with border thickness.
---@param centre_x number
---@param centre_y number
---@param radius number
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.circle_outline(centre_x, centre_y, radius, thickness, colour) end

---Draws a line segment between two points.
---@param start_position_x number
---@param start_position_y number
---@param end_position_x number
---@param end_position_y number
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.line(start_position_x, start_position_y, end_position_x, end_position_y, thickness, colour) end

---Draws a single pixel.
---@param position_x number
---@param position_y number
---@param colour? slate.Colour Default is white.
function slate.draw.pixel(position_x, position_y, colour) end

---Draws a filled triangle from three vertices.
---@param vertex_1_x number
---@param vertex_1_y number
---@param vertex_2_x number
---@param vertex_2_y number
---@param vertex_3_x number
---@param vertex_3_y number
---@param colour? slate.Colour Default is white.
function slate.draw.triangle(vertex_1_x, vertex_1_y, vertex_2_x, vertex_2_y, vertex_3_x, vertex_3_y, colour) end

---Clears the window buffer with a background colour.
---@param colour? slate.Colour Default is cornflower blue.
function slate.draw.clear(colour) end

---Begins scissor clipping to restrict rendering within a rectangle.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
function slate.draw.begin_scissor(position_x, position_y, width, height) end

---Ends active scissor clipping.
function slate.draw.end_scissor() end

---Sets the active blend mode for subsequent drawing operations.
---@param mode? slate.Blend_Mode | integer Default is Alpha.
function slate.draw.begin_blend_mode(mode) end

---Restores the default blend mode.
function slate.draw.end_blend_mode() end

---Draws a square point centred at a position.
---@param position_x number
---@param position_y number
---@param size? number Default is 2.0.
---@param colour? slate.Colour Default is white.
function slate.draw.point(position_x, position_y, size, colour) end

---Draws a cubic-in/out Bezier line between two points.
---@param start_position_x number
---@param start_position_y number
---@param end_position_x number
---@param end_position_y number
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.line_bezier(start_position_x, start_position_y, end_position_x, end_position_y, thickness, colour) end

---Draws a connected sequence of lines from a flat array of coordinates `{x1, y1, x2, y2, ...}`.
---@param points number[]
---@param colour? slate.Colour Default is white.
function slate.draw.line_strip(points, colour) end

---Draws a dashed line segment between two points.
---@param start_position_x number
---@param start_position_y number
---@param end_position_x number
---@param end_position_y number
---@param dash_length? number Default is 6.0.
---@param gap_length? number Default is 4.0.
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.line_dashed(start_position_x, start_position_y, end_position_x, end_position_y, dash_length,
                                gap_length, thickness, colour)
end

---Draws a two-dimensional ray from an origin along a direction.
---@param origin_x number
---@param origin_y number
---@param direction_x number
---@param direction_y number
---@param length? number Default is 100.0.
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.ray_2d(origin_x, origin_y, direction_x, direction_y, length, thickness, colour) end

---Draws a line with a triangular arrowhead at the end position.
---@param start_position_x number
---@param start_position_y number
---@param end_position_x number
---@param end_position_y number
---@param head_size? number Default is 8.0.
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.arrow_2d(start_position_x, start_position_y, end_position_x, end_position_y, head_size, thickness,
                             colour)
end

---Draws a rounded rectangle outline.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
---@param roundness? number Default is 0.25.
---@param segments? integer Default is 16.
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.rectangle_rounded_outline(position_x, position_y, width, height, roundness, segments, thickness,
                                              colour)
end

---Draws a filled rectangle rotated around an origin offset.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
---@param origin_x? number Default is 0.0.
---@param origin_y? number Default is 0.0.
---@param rotation? number Rotation angle in degrees (default is 0.0).
---@param colour? slate.Colour Default is white.
function slate.draw.rectangle_rotated(position_x, position_y, width, height, origin_x, origin_y, rotation, colour) end

---Draws a rectangle filled with a vertical colour gradient.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
---@param top_colour? slate.Colour Default is white.
---@param bottom_colour? slate.Colour Default is white.
function slate.draw.rectangle_gradient_vertical(position_x, position_y, width, height, top_colour, bottom_colour) end

---Draws a rectangle filled with a horizontal colour gradient.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
---@param left_colour? slate.Colour Default is white.
---@param right_colour? slate.Colour Default is white.
function slate.draw.rectangle_gradient_horizontal(position_x, position_y, width, height, left_colour, right_colour) end

---Draws a filled square.
---@param position_x number
---@param position_y number
---@param size number
---@param colour? slate.Colour Default is white.
function slate.draw.square(position_x, position_y, size, colour) end

---Draws a square outline.
---@param position_x number
---@param position_y number
---@param size number
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.square_outline(position_x, position_y, size, thickness, colour) end

---Draws a filled circle sector (pie slice).
---@param centre_x number
---@param centre_y number
---@param radius number
---@param start_angle number Start angle in degrees.
---@param end_angle number End angle in degrees.
---@param segments? integer Default is 36.
---@param colour? slate.Colour Default is white.
function slate.draw.circle_sector(centre_x, centre_y, radius, start_angle, end_angle, segments, colour) end

---Draws a circle sector outline.
---@param centre_x number
---@param centre_y number
---@param radius number
---@param start_angle number Start angle in degrees.
---@param end_angle number End angle in degrees.
---@param segments? integer Default is 36.
---@param colour? slate.Colour Default is white.
function slate.draw.circle_sector_outline(centre_x, centre_y, radius, start_angle, end_angle, segments, colour) end

---Draws a radial gradient circle.
---@param centre_x number
---@param centre_y number
---@param radius number
---@param inner_colour? slate.Colour Default is white.
---@param outer_colour? slate.Colour Default is blank.
function slate.draw.circle_gradient(centre_x, centre_y, radius, inner_colour, outer_colour) end

---Draws a filled ellipse.
---@param centre_x number
---@param centre_y number
---@param radius_horizontal number
---@param radius_vertical number
---@param colour? slate.Colour Default is white.
function slate.draw.ellipse(centre_x, centre_y, radius_horizontal, radius_vertical, colour) end

---Draws an ellipse outline.
---@param centre_x number
---@param centre_y number
---@param radius_horizontal number
---@param radius_vertical number
---@param colour? slate.Colour Default is white.
function slate.draw.ellipse_outline(centre_x, centre_y, radius_horizontal, radius_vertical, colour) end

---Draws a filled ring (annulus or arc).
---@param centre_x number
---@param centre_y number
---@param inner_radius number
---@param outer_radius number
---@param start_angle? number Default is 0.0.
---@param end_angle? number Default is 360.0.
---@param segments? integer Default is 36.
---@param colour? slate.Colour Default is white.
function slate.draw.ring(centre_x, centre_y, inner_radius, outer_radius, start_angle, end_angle, segments, colour) end

---Draws a ring outline.
---@param centre_x number
---@param centre_y number
---@param inner_radius number
---@param outer_radius number
---@param start_angle? number Default is 0.0.
---@param end_angle? number Default is 360.0.
---@param segments? integer Default is 36.
---@param colour? slate.Colour Default is white.
function slate.draw.ring_outline(centre_x, centre_y, inner_radius, outer_radius, start_angle, end_angle, segments, colour) end

---Draws a triangle outline.
---@param vertex_1_x number
---@param vertex_1_y number
---@param vertex_2_x number
---@param vertex_2_y number
---@param vertex_3_x number
---@param vertex_3_y number
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.triangle_outline(vertex_1_x, vertex_1_y, vertex_2_x, vertex_2_y, vertex_3_x, vertex_3_y,
                                     thickness, colour)
end

---Draws a triangle fan from a flat array of coordinates `{x1, y1, x2, y2, ...}`.
---@param points number[]
---@param colour? slate.Colour Default is white.
function slate.draw.triangle_fan(points, colour) end

---Draws a triangle strip from a flat array of coordinates `{x1, y1, x2, y2, ...}`.
---@param points number[]
---@param colour? slate.Colour Default is white.
function slate.draw.triangle_strip(points, colour) end

---Draws a filled regular polygon.
---@param centre_x number
---@param centre_y number
---@param sides? integer Default is 6.
---@param radius? number
---@param rotation? number Rotation angle in degrees (default is 0.0).
---@param colour? slate.Colour Default is white.
function slate.draw.polygon_regular(centre_x, centre_y, sides, radius, rotation, colour) end

---Draws a regular polygon outline.
---@param centre_x number
---@param centre_y number
---@param sides? integer Default is 6.
---@param radius? number
---@param rotation? number Rotation angle in degrees (default is 0.0).
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.polygon_regular_outline(centre_x, centre_y, sides, radius, rotation, thickness, colour) end

---Draws a filled polygon from a flat array of coordinates `{x1, y1, x2, y2, ...}`.
---@param points number[]
---@param colour? slate.Colour Default is white.
function slate.draw.polygon(points, colour) end

---Draws a polygon outline from a flat array of coordinates `{x1, y1, x2, y2, ...}`.
---@param points number[]
---@param thickness? number Default is 1.0.
---@param closed? boolean Whether to connect the last vertex back to the first (default is true).
---@param colour? slate.Colour Default is white.
function slate.draw.polygon_outline(points, thickness, closed, colour) end

---Draws a two-dimensional debug crosshair centred at a position.
---@param centre_x number
---@param centre_y number
---@param size? number Default is 8.0.
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.crosshair(centre_x, centre_y, size, thickness, colour) end

---Draws a debug bounding rectangle outline.
---@param position_x number
---@param position_y number
---@param width number
---@param height number
---@param thickness? number Default is 1.0.
---@param colour? slate.Colour Default is red.
function slate.draw.bounds(position_x, position_y, width, height, thickness, colour) end

---Draws a single point in three-dimensional space.
---@param position_x number
---@param position_y number
---@param position_z number
---@param colour? slate.Colour Default is white.
function slate.draw.point_3d(position_x, position_y, position_z, colour) end

---Draws a line segment in three-dimensional space.
---@param start_position_x number
---@param start_position_y number
---@param start_position_z number
---@param end_position_x number
---@param end_position_y number
---@param end_position_z number
---@param colour? slate.Colour Default is white.
function slate.draw.line_3d(start_position_x, start_position_y, start_position_z, end_position_x, end_position_y,
                            end_position_z, colour)
end

---Draws a filled cube in three-dimensional space.
---@param position_x number
---@param position_y number
---@param position_z number
---@param width? number Default is 1.0.
---@param height? number Default is 1.0.
---@param length? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.cube(position_x, position_y, position_z, width, height, length, colour) end

---Draws a wireframe cube in three-dimensional space.
---@param position_x number
---@param position_y number
---@param position_z number
---@param width? number Default is 1.0.
---@param height? number Default is 1.0.
---@param length? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.cube_wires(position_x, position_y, position_z, width, height, length, colour) end

---Draws a filled sphere in three-dimensional space.
---@param centre_x number
---@param centre_y number
---@param centre_z number
---@param radius? number Default is 1.0.
---@param colour? slate.Colour Default is white.
function slate.draw.sphere(centre_x, centre_y, centre_z, radius, colour) end

---Draws a wireframe sphere in three-dimensional space.
---@param centre_x number
---@param centre_y number
---@param centre_z number
---@param radius? number Default is 1.0.
---@param rings? integer Default is 16.
---@param slices? integer Default is 16.
---@param colour? slate.Colour Default is white.
function slate.draw.sphere_wires(centre_x, centre_y, centre_z, radius, rings, slices, colour) end

---Draws a filled cylinder or cone in three-dimensional space.
---@param position_x number
---@param position_y number
---@param position_z number
---@param radius_top? number Default is 1.0.
---@param radius_bottom? number Default is 1.0.
---@param height? number Default is 2.0.
---@param slices? integer Default is 16.
---@param colour? slate.Colour Default is white.
function slate.draw.cylinder(position_x, position_y, position_z, radius_top, radius_bottom, height, slices, colour) end

---Draws a wireframe cylinder or cone in three-dimensional space.
---@param position_x number
---@param position_y number
---@param position_z number
---@param radius_top? number Default is 1.0.
---@param radius_bottom? number Default is 1.0.
---@param height? number Default is 2.0.
---@param slices? integer Default is 16.
---@param colour? slate.Colour Default is white.
function slate.draw.cylinder_wires(position_x, position_y, position_z, radius_top, radius_bottom, height, slices, colour) end

---Draws a filled capsule between two three-dimensional points.
---@param start_position_x number
---@param start_position_y number
---@param start_position_z number
---@param end_position_x number
---@param end_position_y number
---@param end_position_z number
---@param radius? number Default is 0.5.
---@param slices? integer Default is 16.
---@param rings? integer Default is 8.
---@param colour? slate.Colour Default is white.
function slate.draw.capsule(start_position_x, start_position_y, start_position_z, end_position_x, end_position_y,
                            end_position_z, radius, slices, rings, colour)
end

---Draws a wireframe capsule between two three-dimensional points.
---@param start_position_x number
---@param start_position_y number
---@param start_position_z number
---@param end_position_x number
---@param end_position_y number
---@param end_position_z number
---@param radius? number Default is 0.5.
---@param slices? integer Default is 16.
---@param rings? integer Default is 8.
---@param colour? slate.Colour Default is white.
function slate.draw.capsule_wires(start_position_x, start_position_y, start_position_z, end_position_x, end_position_y,
                                  end_position_z, radius, slices, rings, colour)
end

---Draws a horizontal ground plane in three-dimensional space.
---@param centre_x number
---@param centre_y number
---@param centre_z number
---@param size_x? number Default is 10.0.
---@param size_y? number Default is 10.0.
---@param colour? slate.Colour Default is white.
function slate.draw.plane(centre_x, centre_y, centre_z, size_x, size_y, colour) end

---Draws a three-dimensional reference grid centred on the origin.
---@param slices? integer Default is 10.
---@param spacing? number Default is 1.0.
function slate.draw.grid_3d(slices, spacing) end

---Draws a three-dimensional ray line.
---@param position_x number
---@param position_y number
---@param position_z number
---@param direction_x number
---@param direction_y number
---@param direction_z number
---@param colour? slate.Colour Default is white.
function slate.draw.ray(position_x, position_y, position_z, direction_x, direction_y, direction_z, colour) end

---Draws a three-dimensional wireframe axis-aligned bounding box.
---@param minimum_x number
---@param minimum_y number
---@param minimum_z number
---@param maximum_x number
---@param maximum_y number
---@param maximum_z number
---@param colour? slate.Colour Default is white.
function slate.draw.bounding_box(minimum_x, minimum_y, minimum_z, maximum_x, maximum_y, maximum_z, colour) end

---Draws a three-dimensional line with a conical arrowhead at the end position.
---@param start_position_x number
---@param start_position_y number
---@param start_position_z number
---@param end_position_x number
---@param end_position_y number
---@param end_position_z number
---@param head_size? number Default is 0.25.
---@param colour? slate.Colour Default is white.
function slate.draw.arrow_3d(start_position_x, start_position_y, start_position_z, end_position_x, end_position_y,
                             end_position_z, head_size, colour)
end

return slate.draw
