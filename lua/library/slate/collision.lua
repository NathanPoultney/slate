---@meta
---@diagnostic disable: duplicate-set-field, unused-local, missing-return

-- =============================================================================
-- Slate Collision Subsystem
-- =============================================================================

---Two-dimensional and three-dimensional collision and raycasting queries.
---@class slate.collision
slate.collision = {}

---Checks for intersection between two rectangles.
---@param first_x number
---@param first_y number
---@param first_width number
---@param first_height number
---@param second_x number
---@param second_y number
---@param second_width number
---@param second_height number
---@return boolean hit
function slate.collision.check_rectangles(first_x, first_y, first_width, first_height, second_x, second_y, second_width,
                                          second_height)
end

---Checks for intersection between two circles.
---@param centre_a_x number
---@param centre_a_y number
---@param radius_a number
---@param centre_b_x number
---@param centre_b_y number
---@param radius_b number
---@return boolean hit
function slate.collision.check_circles(centre_a_x, centre_a_y, radius_a, centre_b_x, centre_b_y, radius_b) end

---Checks for intersection between a circle and a rectangle.
---@param centre_x number
---@param centre_y number
---@param radius number
---@param rectangle_x number
---@param rectangle_y number
---@param rectangle_width number
---@param rectangle_height number
---@return boolean hit
function slate.collision.check_circle_rectangle(centre_x, centre_y, radius, rectangle_x, rectangle_y, rectangle_width,
                                                rectangle_height)
end

---Checks if a point lies within a rectangle.
---@param point_x number
---@param point_y number
---@param rectangle_x number
---@param rectangle_y number
---@param rectangle_width number
---@param rectangle_height number
---@return boolean hit
function slate.collision.check_point_rectangle(point_x, point_y, rectangle_x, rectangle_y, rectangle_width,
                                               rectangle_height)
end

---Checks if a point lies within a circle.
---@param point_x number
---@param point_y number
---@param centre_x number
---@param centre_y number
---@param radius number
---@return boolean hit
function slate.collision.check_point_circle(point_x, point_y, centre_x, centre_y, radius) end

---Checks for intersection between two line segments.
---@param start_a_x number
---@param start_a_y number
---@param end_a_x number
---@param end_a_y number
---@param start_b_x number
---@param start_b_y number
---@param end_b_x number
---@param end_b_y number
---@return boolean hit, number intersection_x, number intersection_y
function slate.collision.check_lines(start_a_x, start_a_y, end_a_x, end_a_y, start_b_x, start_b_y, end_b_x, end_b_y) end

---Calculates contact manifold between two colliding rectangles.
---@param first_x number
---@param first_y number
---@param first_width number
---@param first_height number
---@param second_x number
---@param second_y number
---@param second_width number
---@param second_height number
---@return boolean hit, number normal_x, number normal_y, number penetration
function slate.collision.get_manifold_rectangles(first_x, first_y, first_width, first_height, second_x, second_y,
                                                 second_width, second_height)
end

---Casts a two-dimensional ray against a rectangle.
---@param ray_position_x number
---@param ray_position_y number
---@param ray_direction_x number
---@param ray_direction_y number
---@param rectangle_x number
---@param rectangle_y number
---@param rectangle_width number
---@param rectangle_height number
---@param maximum_distance? number Default is 10000.0.
---@return boolean hit, number distance, number hit_x, number hit_y, number normal_x, number normal_y
function slate.collision.raycast_rectangle(ray_position_x, ray_position_y, ray_direction_x, ray_direction_y, rectangle_x,
                                           rectangle_y, rectangle_width, rectangle_height, maximum_distance)
end

---Casts a three-dimensional ray against an axis-aligned bounding box.
---@param ray_position_x number
---@param ray_position_y number
---@param ray_position_z number
---@param ray_direction_x number
---@param ray_direction_y number
---@param ray_direction_z number
---@param box_minimum_x number
---@param box_minimum_y number
---@param box_minimum_z number
---@param box_maximum_x number
---@param box_maximum_y number
---@param box_maximum_z number
---@param maximum_distance? number Default is 10000.0.
---@return boolean hit, number distance, number hit_x, number hit_y, number hit_z, number normal_x, number normal_y, number normal_z
function slate.collision.raycast_box(ray_position_x, ray_position_y, ray_position_z, ray_direction_x, ray_direction_y,
                                     ray_direction_z, box_minimum_x, box_minimum_y, box_minimum_z, box_maximum_x,
                                     box_maximum_y, box_maximum_z, maximum_distance)
end

---Checks for intersection between two three-dimensional axis-aligned bounding boxes.
---@param first_minimum_x number
---@param first_minimum_y number
---@param first_minimum_z number
---@param first_maximum_x number
---@param first_maximum_y number
---@param first_maximum_z number
---@param second_minimum_x number
---@param second_minimum_y number
---@param second_minimum_z number
---@param second_maximum_x number
---@param second_maximum_y number
---@param second_maximum_z number
---@return boolean hit
function slate.collision.check_boxes(first_minimum_x, first_minimum_y, first_minimum_z, first_maximum_x, first_maximum_y,
                                     first_maximum_z, second_minimum_x, second_minimum_y, second_minimum_z,
                                     second_maximum_x, second_maximum_y, second_maximum_z)
end

---Checks if a point lies within a triangle.
---@param point_x number
---@param point_y number
---@param vertex_a_x number
---@param vertex_a_y number
---@param vertex_b_x number
---@param vertex_b_y number
---@param vertex_c_x number
---@param vertex_c_y number
---@return boolean hit
function slate.collision.check_point_triangle(point_x, point_y, vertex_a_x, vertex_a_y, vertex_b_x, vertex_b_y,
                                              vertex_c_x, vertex_c_y)
end

---Checks if a point lies within a polygon defined by a flat array of coordinates `{x1, y1, x2, y2, ...}`.
---@param point_x number
---@param point_y number
---@param polygon_points number[]
---@return boolean hit
function slate.collision.check_point_polygon(point_x, point_y, polygon_points) end

---Returns the overlapping intersection rectangle between two rectangles.
---@param first_x number
---@param first_y number
---@param first_width number
---@param first_height number
---@param second_x number
---@param second_y number
---@param second_width number
---@param second_height number
---@return number x, number y, number width, number height
function slate.collision.get_overlap_rectangle(first_x, first_y, first_width, first_height, second_x, second_y,
                                               second_width, second_height)
end

---Resolves overlap between a dynamic rectangle and a static rectangle, returning the resolved position and push normal.
---@param dynamic_x number
---@param dynamic_y number
---@param dynamic_width number
---@param dynamic_height number
---@param static_x number
---@param static_y number
---@param static_width number
---@param static_height number
---@return boolean resolved, number resolved_x, number resolved_y, number normal_x, number normal_y
function slate.collision.resolve_rectangles(dynamic_x, dynamic_y, dynamic_width, dynamic_height, static_x, static_y,
                                            static_width, static_height)
end

---Casts a two-dimensional ray against a circle.
---@param ray_position_x number
---@param ray_position_y number
---@param ray_direction_x number
---@param ray_direction_y number
---@param centre_x number
---@param centre_y number
---@param radius number
---@param maximum_distance? number Default is 10000.0.
---@return boolean hit, number distance, number hit_x, number hit_y, number normal_x, number normal_y
function slate.collision.raycast_circle(ray_position_x, ray_position_y, ray_direction_x, ray_direction_y, centre_x,
                                        centre_y, radius, maximum_distance)
end

---Casts a two-dimensional ray against a line segment.
---@param ray_position_x number
---@param ray_position_y number
---@param ray_direction_x number
---@param ray_direction_y number
---@param line_start_x number
---@param line_start_y number
---@param line_end_x number
---@param line_end_y number
---@param maximum_distance? number Default is 10000.0.
---@return boolean hit, number distance, number hit_x, number hit_y, number normal_x, number normal_y
function slate.collision.raycast_line_segment(ray_position_x, ray_position_y, ray_direction_x, ray_direction_y,
                                              line_start_x, line_start_y, line_end_x, line_end_y, maximum_distance)
end

---Checks for intersection between two three-dimensional spheres.
---@param centre_a_x number
---@param centre_a_y number
---@param centre_a_z number
---@param radius_a number
---@param centre_b_x number
---@param centre_b_y number
---@param centre_b_z number
---@param radius_b number
---@return boolean hit
function slate.collision.check_spheres(centre_a_x, centre_a_y, centre_a_z, radius_a, centre_b_x, centre_b_y, centre_b_z,
                                       radius_b)
end

---Checks for intersection between a three-dimensional bounding box and a sphere.
---@param box_minimum_x number
---@param box_minimum_y number
---@param box_minimum_z number
---@param box_maximum_x number
---@param box_maximum_y number
---@param box_maximum_z number
---@param centre_x number
---@param centre_y number
---@param centre_z number
---@param radius number
---@return boolean hit
function slate.collision.check_box_sphere(box_minimum_x, box_minimum_y, box_minimum_z, box_maximum_x, box_maximum_y,
                                          box_maximum_z, centre_x, centre_y, centre_z, radius)
end

---Transforms a local axis-aligned bounding box by a world position and optional scale.
---@param local_minimum_x number
---@param local_minimum_y number
---@param local_minimum_z number
---@param local_maximum_x number
---@param local_maximum_y number
---@param local_maximum_z number
---@param position_x number
---@param position_y number
---@param position_z number
---@param scale_x? number Default is 1.0.
---@param scale_y? number Default is 1.0.
---@param scale_z? number Default is 1.0.
---@return number minimum_x, number minimum_y, number minimum_z, number maximum_x, number maximum_y, number maximum_z
function slate.collision.get_world_bounding_box(local_minimum_x, local_minimum_y, local_minimum_z, local_maximum_x,
                                                local_maximum_y, local_maximum_z, position_x, position_y, position_z,
                                                scale_x, scale_y, scale_z)
end

---Returns whether an object position lies within a maximum draw distance from a camera position.
---@param object_x number
---@param object_y number
---@param object_z number
---@param camera_x number
---@param camera_y number
---@param camera_z number
---@param maximum_distance number
---@return boolean in_distance
function slate.collision.is_in_draw_distance(object_x, object_y, object_z, camera_x, camera_y, camera_z,
                                             maximum_distance)
end

---Casts a three-dimensional ray against a sphere.
---@param ray_position_x number
---@param ray_position_y number
---@param ray_position_z number
---@param ray_direction_x number
---@param ray_direction_y number
---@param ray_direction_z number
---@param centre_x number
---@param centre_y number
---@param centre_z number
---@param radius number
---@param maximum_distance? number Default is 10000.0.
---@return boolean hit, number distance, number hit_x, number hit_y, number hit_z, number normal_x, number normal_y, number normal_z
function slate.collision.raycast_sphere(ray_position_x, ray_position_y, ray_position_z, ray_direction_x, ray_direction_y,
                                        ray_direction_z, centre_x, centre_y, centre_z, radius, maximum_distance)
end

---Casts a three-dimensional ray against a triangle.
---@param ray_position_x number
---@param ray_position_y number
---@param ray_position_z number
---@param ray_direction_x number
---@param ray_direction_y number
---@param ray_direction_z number
---@param vertex_a_x number
---@param vertex_a_y number
---@param vertex_a_z number
---@param vertex_b_x number
---@param vertex_b_y number
---@param vertex_b_z number
---@param vertex_c_x number
---@param vertex_c_y number
---@param vertex_c_z number
---@param maximum_distance? number Default is 10000.0.
---@return boolean hit, number distance, number hit_x, number hit_y, number hit_z, number normal_x, number normal_y, number normal_z
function slate.collision.raycast_triangle(ray_position_x, ray_position_y, ray_position_z, ray_direction_x,
                                          ray_direction_y, ray_direction_z, vertex_a_x, vertex_a_y, vertex_a_z,
                                          vertex_b_x, vertex_b_y, vertex_b_z, vertex_c_x, vertex_c_y, vertex_c_z,
                                          maximum_distance)
end

return slate.collision
