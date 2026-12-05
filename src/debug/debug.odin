package debug

import "../log"
import "base:runtime"
import "core:fmt"
import "core:math"
import "core:mem"
import "core:time"

// =============================================================================
// Types
// =============================================================================

Memory_Unit :: enum {
    Bytes,
    Kilobytes,
    Megabytes,
    Gigabytes,
    Adaptive,
}

Tracked_Allocator :: struct {
    label:              string,
    display_unit:       Memory_Unit,
    tracking_allocator: mem.Tracking_Allocator,
    is_initialised:     bool,
}

Stopwatch :: struct {
    starting_tick:        time.Tick,
    accumulated_duration: time.Duration,
    is_running:           bool,
}

@(private = "file")
Allocation_Location_Statistics :: struct {
    allocation_count: int,
    total_byte_count: int,
}

// =============================================================================
// State
// =============================================================================

@(private = "file")
_default_tracked_allocator: Tracked_Allocator

@(private = "file")
_registered_tracked_allocators: [dynamic]^Tracked_Allocator

// =============================================================================
// Memory Formatting Helpers
// =============================================================================

format_memory_size :: proc(byte_count: i64, unit: Memory_Unit = .Adaptive, allocator := context.temp_allocator) -> string {
    KILOBYTE :: 1024.0
    MEGABYTE :: 1024.0 * 1024.0
    GIGABYTE :: 1024.0 * 1024.0 * 1024.0

    selected_unit := unit
    if selected_unit == .Adaptive {
        absolute_bytes := math.abs(byte_count)
        if absolute_bytes >= GIGABYTE {
            selected_unit = .Gigabytes
        } else if absolute_bytes >= MEGABYTE {
            selected_unit = .Megabytes
        } else if absolute_bytes >= KILOBYTE {
            selected_unit = .Kilobytes
        } else {
            selected_unit = .Bytes
        }
    }

    switch selected_unit {
    case .Bytes:
        return fmt.aprintf("%d B", byte_count, allocator = allocator)
    case .Kilobytes:
        return fmt.aprintf("%.2f KB", f64(byte_count) / KILOBYTE, allocator = allocator)
    case .Megabytes:
        return fmt.aprintf("%.2f MB", f64(byte_count) / MEGABYTE, allocator = allocator)
    case .Gigabytes:
        return fmt.aprintf("%.2f GB", f64(byte_count) / GIGABYTE, allocator = allocator)
    case .Adaptive:
        return fmt.aprintf("%d B", byte_count, allocator = allocator)
    }

    return fmt.aprintf("%d B", byte_count, allocator = allocator)
}

// =============================================================================
// Tracked Allocator API
// =============================================================================

tracking_allocator_init :: proc(tracked_allocator: ^Tracked_Allocator, label: string = "General", backing_allocator := context.allocator, display_unit: Memory_Unit = .Adaptive) -> mem.Allocator {
    tracked_allocator.label = label
    tracked_allocator.display_unit = display_unit

    when ODIN_DEBUG {
        mem.tracking_allocator_init(&tracked_allocator.tracking_allocator, backing_allocator)
        tracked_allocator.is_initialised = true

        register_tracked_allocator(tracked_allocator)

        return mem.tracking_allocator(&tracked_allocator.tracking_allocator)
    } else {
        tracked_allocator.is_initialised = false
        return backing_allocator
    }
}

tracking_allocator_allocator :: proc(tracked_allocator: ^Tracked_Allocator) -> mem.Allocator {
    when ODIN_DEBUG {
        if tracked_allocator.is_initialised {
            return mem.tracking_allocator(&tracked_allocator.tracking_allocator)
        }
    }

    return context.allocator
}

tracking_allocator_check_leaks :: proc(tracked_allocator: ^Tracked_Allocator, unit: Maybe(Memory_Unit) = nil, caller_location := #caller_location) -> (has_detected_leaks: bool) {
    when !ODIN_DEBUG {
        return false
    }

    if !tracked_allocator.is_initialised {
        return false
    }

    backing_allocator := tracked_allocator.tracking_allocator.backing
    previous_context_allocator := context.allocator
    context.allocator = backing_allocator
    defer context.allocator = previous_context_allocator

    label := tracked_allocator.label
    active_unit := unit.? or_else tracked_allocator.display_unit

    if len(tracked_allocator.tracking_allocator.bad_free_array) > 0 {
        has_detected_leaks = true
        log.errorf("[%s] %v BAD FREES DETECTED", label, len(tracked_allocator.tracking_allocator.bad_free_array), location = caller_location)

        for bad_free_entry in tracked_allocator.tracking_allocator.bad_free_array {
            log.errorf("\t[Bad Free] at %v (pointer: %p)", bad_free_entry.location, bad_free_entry.memory, location = caller_location)
        }
    }

    if len(tracked_allocator.tracking_allocator.allocation_map) > 0 {
        has_detected_leaks = true
        total_leaked_bytes := 0

        grouped_leak_locations := make(map[runtime.Source_Code_Location]Allocation_Location_Statistics, 32, backing_allocator)
        defer delete(grouped_leak_locations)

        for _, allocation_entry in tracked_allocator.tracking_allocator.allocation_map {
            total_leaked_bytes += allocation_entry.size
            statistics := grouped_leak_locations[allocation_entry.location]
            statistics.allocation_count += 1
            statistics.total_byte_count += allocation_entry.size
            grouped_leak_locations[allocation_entry.location] = statistics
        }

        formatted_leaks := format_memory_size(i64(total_leaked_bytes), active_unit, backing_allocator)
        defer delete(formatted_leaks, backing_allocator)

        log.errorf("[%s] MEMORY LEAKS: %v allocations | %s", label, len(tracked_allocator.tracking_allocator.allocation_map), formatted_leaks, location = caller_location)

        for leak_source_location, statistics in grouped_leak_locations {
            formatted_location_bytes := format_memory_size(i64(statistics.total_byte_count), active_unit, backing_allocator)
            defer delete(formatted_location_bytes, backing_allocator)

            if statistics.allocation_count > 1 {
                log.errorf("\t%v | %v allocations | %s", leak_source_location, statistics.allocation_count, formatted_location_bytes, location = caller_location)
            } else {
                log.errorf("\t%v | 1 allocation | %s", leak_source_location, formatted_location_bytes, location = caller_location)
            }
        }
    }

    return has_detected_leaks
}

tracking_allocator_destroy :: proc(tracked_allocator: ^Tracked_Allocator, display_statistics: bool = true, unit: Maybe(Memory_Unit) = nil, caller_location := #caller_location) -> (has_detected_leaks: bool) {
    when !ODIN_DEBUG {
        return false
    }

    if !tracked_allocator.is_initialised {
        return false
    }

    backing_allocator := tracked_allocator.tracking_allocator.backing
    active_unit := unit.? or_else tracked_allocator.display_unit

    unregister_tracked_allocator(tracked_allocator)

    log.println(.None, "")
    has_detected_leaks = tracking_allocator_check_leaks(tracked_allocator, unit = active_unit, caller_location = caller_location)

    if !has_detected_leaks {
        log.passf("[%s] Memory: No leaks or bad frees detected.", tracked_allocator.label, location = caller_location)
    }

    if display_statistics {
        formatted_total := format_memory_size(tracked_allocator.tracking_allocator.total_memory_allocated, active_unit, backing_allocator)
        defer delete(formatted_total, backing_allocator)

        formatted_peak := format_memory_size(tracked_allocator.tracking_allocator.peak_memory_allocated, active_unit, backing_allocator)
        defer delete(formatted_peak, backing_allocator)

        log.infof("[%s] Allocator Statistics: %s total across %v allocations | peak: %s", tracked_allocator.label, formatted_total, tracked_allocator.tracking_allocator.total_allocation_count, formatted_peak, location = caller_location)
    }

    mem.tracking_allocator_destroy(&tracked_allocator.tracking_allocator)
    tracked_allocator.is_initialised = false

    return has_detected_leaks
}

// =============================================================================
// Engine Default Allocator Convenience Wrappers
// =============================================================================

init_allocator :: proc(label: string = "Engine", backing_allocator := context.allocator, display_unit: Memory_Unit = .Adaptive) -> mem.Allocator {
    return tracking_allocator_init(&_default_tracked_allocator, label, backing_allocator, display_unit)
}

check_leaks :: proc(unit: Maybe(Memory_Unit) = nil, caller_location := #caller_location) -> (has_detected_leaks: bool) {
    return tracking_allocator_check_leaks(&_default_tracked_allocator, unit, caller_location)
}

unload_allocator :: proc(display_statistics: bool = true, unit: Maybe(Memory_Unit) = nil, caller_location := #caller_location) {
    tracking_allocator_destroy(&_default_tracked_allocator, display_statistics, unit, caller_location)
}

// =============================================================================
// Multi-Allocator Global Registry
// =============================================================================

check_all_leaks :: proc(unit: Maybe(Memory_Unit) = nil, caller_location := #caller_location) -> (has_detected_leaks: bool) {
    when !ODIN_DEBUG {
        return false
    }

    for tracked_allocator in _registered_tracked_allocators {
        if tracking_allocator_check_leaks(tracked_allocator, unit, caller_location) {
            has_detected_leaks = true
        }
    }

    return has_detected_leaks
}

unload_all_allocators :: proc(display_statistics: bool = true, unit: Maybe(Memory_Unit) = nil, caller_location := #caller_location) {
    when !ODIN_DEBUG {
        return
    }

    #reverse for tracked_allocator in _registered_tracked_allocators {
        tracking_allocator_destroy(tracked_allocator, display_statistics, unit, caller_location)
    }

    delete(_registered_tracked_allocators)
    _registered_tracked_allocators = nil
}

@(private = "file")
register_tracked_allocator :: proc(tracked_allocator: ^Tracked_Allocator) {
    if _registered_tracked_allocators == nil {
        _registered_tracked_allocators = make([dynamic]^Tracked_Allocator, tracked_allocator.tracking_allocator.backing)
    }

    append(&_registered_tracked_allocators, tracked_allocator)
}

@(private = "file")
unregister_tracked_allocator :: proc(tracked_allocator: ^Tracked_Allocator) {
    if _registered_tracked_allocators == nil {
        return
    }

    for registered_allocator, index in _registered_tracked_allocators {
        if registered_allocator == tracked_allocator {
            ordered_remove(&_registered_tracked_allocators, index)
            break
        }
    }
}

// =============================================================================
// Stopwatch & Timing Utilities
// =============================================================================

stopwatch_start :: proc(stopwatch: ^Stopwatch = nil) -> Stopwatch {
    if stopwatch != nil {
        stopwatch.starting_tick = time.tick_now()
        stopwatch.accumulated_duration = 0
        stopwatch.is_running = true

        return stopwatch^
    }

    return Stopwatch{starting_tick = time.tick_now(), accumulated_duration = 0, is_running = true}
}

stopwatch_resume :: proc(stopwatch: ^Stopwatch) {
    if !stopwatch.is_running {
        stopwatch.starting_tick = time.tick_now()
        stopwatch.is_running = true
    }
}

stopwatch_pause :: proc(stopwatch: ^Stopwatch) -> time.Duration {
    if stopwatch.is_running {
        stopwatch.accumulated_duration += time.tick_since(stopwatch.starting_tick)
        stopwatch.is_running = false
    }

    return stopwatch.accumulated_duration
}

stopwatch_reset :: proc(stopwatch: ^Stopwatch) {
    stopwatch.accumulated_duration = 0
    stopwatch.is_running = false
}

stopwatch_restart :: proc(stopwatch: ^Stopwatch) -> time.Duration {
    elapsed_duration := stopwatch_get_elapsed_duration(stopwatch)
    stopwatch.accumulated_duration = 0
    stopwatch.starting_tick = time.tick_now()
    stopwatch.is_running = true

    return elapsed_duration
}

stopwatch_get_elapsed_duration :: proc(stopwatch: ^Stopwatch) -> time.Duration {
    total_duration := stopwatch.accumulated_duration
    if stopwatch.is_running {
        total_duration += time.tick_since(stopwatch.starting_tick)
    }

    return total_duration
}

stopwatch_lap :: proc(stopwatch: ^Stopwatch) -> time.Duration {
    if !stopwatch.is_running {
        return stopwatch.accumulated_duration
    }

    current_tick := time.tick_now()
    lap_duration := time.tick_diff(stopwatch.starting_tick, current_tick)
    stopwatch.starting_tick = current_tick

    return lap_duration
}

stopwatch_log_elapsed :: proc(stopwatch: ^Stopwatch, measurement_label: string, caller_location := #caller_location) {
    elapsed_duration := stopwatch_get_elapsed_duration(stopwatch)
    log.debugf("'%s': %v", measurement_label, elapsed_duration, location = caller_location)
}

// =============================================================================
// Scoped Block Timer
// =============================================================================

@(deferred_out = scoped_timer_end)
scoped_timer :: proc(measurement_label: string, caller_location := #caller_location) -> (string, time.Tick, runtime.Source_Code_Location) {
    return measurement_label, time.tick_now(), caller_location
}

scoped_timer_end :: proc(measurement_label: string, starting_tick: time.Tick, caller_location: runtime.Source_Code_Location) {
    elapsed_duration := time.tick_since(starting_tick)
    log.debugf("Timer '%s' completed in %v", measurement_label, elapsed_duration, location = caller_location)
}
