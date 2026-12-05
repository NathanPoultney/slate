package slate

import rl "vendor:raylib"

// =============================================================================
// Types
// =============================================================================

Billboard_Mode :: enum {
    Spherical,
    Cylindrical,
}

// =============================================================================
// Public Drawing API
// =============================================================================

draw_billboard :: proc(
    handle: Sprite_Handle,
    position: Vector3,
    size: Vector2 = {0.0, 0.0},
    frame_index: int = 0,
    origin: Vector2 = {0.5, 0.5},
    rotation: f32 = 0.0,
    tint: Colour = WHITE,
    mode: Billboard_Mode = .Spherical,
    camera_handle: Camera_Handle = {},
) {
    sprite_frame, frame_found := sprite_get_frame(handle, frame_index)
    if !frame_found || sprite_frame.bounds.width <= 0.0 || sprite_frame.bounds.height <= 0.0 {
        return
    }

    raylib_camera, camera_found := camera_get_raylib_camera(camera_handle)
    if !camera_found {
        return
    }

    page_texture, page_found := atlas_get_page_texture(sprite_frame.page)
    if !page_found {
        return
    }

    world_size := size
    if world_size.x <= 0.0 && world_size.y > 0.0 {
        aspect_ratio := sprite_frame.bounds.width / sprite_frame.bounds.height
        world_size.x = world_size.y * aspect_ratio
    } else if world_size.y <= 0.0 && world_size.x > 0.0 {
        aspect_ratio := sprite_frame.bounds.height / sprite_frame.bounds.width
        world_size.y = world_size.x * aspect_ratio
    } else if world_size.x <= 0.0 && world_size.y <= 0.0 {
        world_size = Vector2{sprite_frame.bounds.width / 16.0, sprite_frame.bounds.height / 16.0}
    }

    billboard_origin := Vector2{world_size.x * origin.x, world_size.y * origin.y}

    switch mode {
    case .Spherical:
        rl.DrawBillboardPro(raylib_camera, page_texture, sprite_frame.bounds, position, raylib_camera.up, world_size, billboard_origin, rotation, tint)

    case .Cylindrical:
        world_up := Vector3{0.0, 1.0, 0.0}
        rl.DrawBillboardPro(raylib_camera, page_texture, sprite_frame.bounds, position, world_up, world_size, billboard_origin, rotation, tint)
    }
}

draw_billboard_clip :: proc(
    handle: Sprite_Handle,
    clip_name: string,
    position: Vector3,
    time: f32 = -1.0,
    size: Vector2 = {0.0, 0.0},
    origin: Vector2 = {0.5, 0.5},
    rotation: f32 = 0.0,
    tint: Colour = WHITE,
    mode: Billboard_Mode = .Spherical,
    camera_handle: Camera_Handle = {},
) {
    frame_index, _ := sprite_evaluate_clip(handle, clip_name, time)
    draw_billboard(handle, position, size, frame_index, origin, rotation, tint, mode, camera_handle)
}
