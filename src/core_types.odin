package slate

import rl "vendor:raylib"

import "core:fmt"
import "core:strings"

// =============================================================================
// Types
// =============================================================================

Vector2 :: [2]f32
Vector3 :: [3]f32
Vector4 :: [4]f32

Quaternion :: quaternion128
Matrix :: #row_major matrix[4, 4]f32

Rectangle :: rl.Rectangle

Origin :: [2]f32
Colour :: rl.Color

@(private = "file")
ASCII_Case :: enum {
    Lower,
    Upper,
}

// =============================================================================
// String & Buffer Utilities
// =============================================================================

buffer_write_cstring :: #force_inline proc(buffer: ^[$N]u8, text: string, fallback_allocator := context.temp_allocator) -> cstring {
    if len(text) < N {
        copy(buffer[:], text)
        buffer[len(text)] = 0

        return cstring(raw_data(buffer[:]))
    }

    return strings.clone_to_cstring(text, fallback_allocator)
}

buffer_format_cstring :: #force_inline proc(buffer: ^[$N]u8, format_string: string, arguments: ..any) -> cstring {
    when N <= 1 {
        if N == 1 {
            buffer[0] = 0
        }
        return cstring(raw_data(buffer[:]))
    } else {
        formatted_slice := fmt.bprintf(buffer[:N - 1], format_string, ..arguments)
        written_length := len(formatted_slice)
        buffer[written_length] = 0

        return cstring(raw_data(buffer[:]))
    }
}

buffer_write_string :: #force_inline proc(buffer: ^[$N]u8, text: string) -> string {
    target_length := min(len(text), N)
    copy(buffer[:target_length], text[:target_length])

    return string(buffer[:target_length])
}

buffer_format_string :: #force_inline proc(buffer: ^[$N]u8, format_string: string, arguments: ..any) -> string {
    formatted_slice := fmt.bprintf(buffer[:N], format_string, ..arguments)

    return string(formatted_slice)
}

@(private)
ascii_to_lower_bytes :: #force_inline proc(destination: []u8, source: string) {
    for index in 0 ..< len(source) {
        character := source[index]
        destination[index] = (character >= 'A' && character <= 'Z') ? (character + 32) : character
    }
}

@(private)
ascii_to_upper_bytes :: #force_inline proc(destination: []u8, source: string) {
    for index in 0 ..< len(source) {
        character := source[index]
        destination[index] = (character >= 'a' && character <= 'z') ? (character - 32) : character
    }
}

@(private = "file")
apply_ascii_case :: #force_inline proc(destination: []u8, source: string, $case_mode: ASCII_Case) {
    when case_mode == .Lower {
        ascii_to_lower_bytes(destination, source)
    } else {
        ascii_to_upper_bytes(destination, source)
    }
}

@(private = "file")
buffer_write_cstring_transformed :: #force_inline proc(buffer: ^[$N]u8, text: string, $case_mode: ASCII_Case, fallback_allocator := context.temp_allocator) -> cstring {
    destination := len(text) < N ? buffer[:len(text) + 1] : make([]u8, len(text) + 1, fallback_allocator)
    apply_ascii_case(destination[:len(text)], text, case_mode)
    destination[len(text)] = 0

    return cstring(raw_data(destination))
}

@(private = "file")
buffer_format_cstring_transformed :: #force_inline proc(buffer: ^[$N]u8, $case_mode: ASCII_Case, format_string: string, arguments: ..any) -> cstring {
    when N <= 1 {
        if N == 1 {
            buffer[0] = 0
        }
        return cstring(raw_data(buffer[:]))
    } else {
        formatted_slice := fmt.bprintf(buffer[:N - 1], format_string, ..arguments)
        written_length := len(formatted_slice)
        apply_ascii_case(buffer[:written_length], formatted_slice, case_mode)
        buffer[written_length] = 0

        return cstring(raw_data(buffer[:]))
    }
}

buffer_write_cstring_lower :: #force_inline proc(buffer: ^[$N]u8, text: string, fallback_allocator := context.temp_allocator) -> cstring {
    return buffer_write_cstring_transformed(buffer, text, .Lower, fallback_allocator)
}

buffer_write_cstring_upper :: #force_inline proc(buffer: ^[$N]u8, text: string, fallback_allocator := context.temp_allocator) -> cstring {
    return buffer_write_cstring_transformed(buffer, text, .Upper, fallback_allocator)
}

buffer_format_cstring_lower :: #force_inline proc(buffer: ^[$N]u8, format_string: string, arguments: ..any) -> cstring {
    return buffer_format_cstring_transformed(buffer, .Lower, format_string, ..arguments)
}

buffer_format_cstring_upper :: #force_inline proc(buffer: ^[$N]u8, format_string: string, arguments: ..any) -> cstring {
    return buffer_format_cstring_transformed(buffer, .Upper, format_string, ..arguments)
}

buffer_write_string_lower :: #force_inline proc(buffer: ^[$N]u8, text: string) -> string {
    target_length := min(len(text), N)
    ascii_to_lower_bytes(buffer[:target_length], text[:target_length])

    return string(buffer[:target_length])
}

buffer_write_string_upper :: #force_inline proc(buffer: ^[$N]u8, text: string) -> string {
    target_length := min(len(text), N)
    ascii_to_upper_bytes(buffer[:target_length], text[:target_length])

    return string(buffer[:target_length])
}

buffer_format_string_lower :: #force_inline proc(buffer: ^[$N]u8, format_string: string, arguments: ..any) -> string {
    formatted_slice := fmt.bprintf(buffer[:N], format_string, ..arguments)
    ascii_to_lower_bytes(buffer[:len(formatted_slice)], formatted_slice)

    return string(formatted_slice)
}

buffer_format_string_upper :: #force_inline proc(buffer: ^[$N]u8, format_string: string, arguments: ..any) -> string {
    formatted_slice := fmt.bprintf(buffer[:N], format_string, ..arguments)
    ascii_to_upper_bytes(buffer[:len(formatted_slice)], formatted_slice)

    return string(formatted_slice)
}
