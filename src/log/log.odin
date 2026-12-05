package log

import "base:runtime"
import "core:fmt"
// import "core:os"
import "core:terminal/ansi"
import "core:time"

// =============================================================================
// Constants
// =============================================================================

@(private = "file")
ANSI_RESET :: ansi.CSI + ansi.RESET + ansi.SGR

@(private = "file")
COLOUR_PREFIXES := [Level]string {
    .None    = "",
    .Debug   = ansi.CSI + ansi.FG_YELLOW + ";" + ansi.BOLD + ansi.SGR + "[DEBUG] " + ANSI_RESET,
    .Info    = ansi.CSI + ansi.FG_BRIGHT_BLACK + ";" + ansi.ITALIC + ansi.SGR + "[INFO]  " + ANSI_RESET,
    .Mod     = ansi.CSI + ansi.FG_BLUE + ";" + ansi.BOLD + ansi.SGR + "[MOD]   " + ANSI_RESET,
    .Pass    = ansi.CSI + ansi.FG_GREEN + ";" + ansi.BOLD + ansi.SGR + "[PASS]  " + ANSI_RESET,
    .Warning = ansi.CSI + ansi.FG_BRIGHT_YELLOW + ";" + ansi.BOLD + ansi.SGR + "[WARN]  " + ANSI_RESET,
    .Error   = ansi.CSI + ansi.FG_RED + ";" + ansi.BOLD + ansi.SGR + "[ERROR] " + ANSI_RESET,
    .Fatal   = ansi.CSI + ansi.FG_BRIGHT_RED + ";" + ansi.BOLD + ansi.SGR + "[FATAL] " + ANSI_RESET,
}

@(private = "file")
PLAIN_PREFIXES := [Level]string {
    .None    = "        ",
    .Debug   = "[DEBUG] ",
    .Info    = "[INFO]  ",
    .Mod     = "[MOD]   ",
    .Pass    = "[PASS]  ",
    .Warning = "[WARN]  ",
    .Error   = "[ERROR] ",
    .Fatal   = "[FATAL] ",
}

// =============================================================================
// Types
// =============================================================================

Level :: distinct enum {
    None,
    Debug,
    Info,
    Mod,
    Pass,
    Warning,
    Error,
    Fatal,
}

@(private = "file")
Config :: struct {
    minimum_level:  Level,
    use_colour:     bool,
    show_timestamp: bool,
    show_location:  bool,
    // TODO: Decide whether to keep this or not
    // custom_stream:  ^os.File,
    indent:         int,
}

// =============================================================================
// State
// =============================================================================

@(private = "file")
_global_config := Config {
    minimum_level  = .None,
    use_colour     = true,
    show_timestamp = false,
    show_location  = false,
    // custom_stream  = nil,
    indent         = 0,
}

// =============================================================================
// Configuration
// =============================================================================

set_log_level :: proc(level: Level) {
    _global_config.minimum_level = level
}

set_colour_enabled :: proc(enabled: bool) {
    _global_config.use_colour = enabled
}

set_timestamp_enabled :: proc(enabled: bool) {
    _global_config.show_timestamp = enabled
}

set_location_enabled :: proc(enabled: bool) {
    _global_config.show_location = enabled
}

// set_output_stream :: proc(stream: ^os.File) {
//     _global_config.custom_stream = stream
// }

set_indent :: proc(indentation_level: int) {
    _global_config.indent = max(0, indentation_level)
}

reset_indent :: proc() {
    _global_config.indent = 0
}

increase_indent :: proc() {
    _global_config.indent += 1
}

@(deferred_out = decrease_indent)
increase_indent_temp :: proc() {
    increase_indent()
}

decrease_indent :: proc() {
    _global_config.indent = max(0, _global_config.indent - 1)
}

// =============================================================================
// Standard Loggers
// =============================================================================

println :: proc(level: Level, arguments: ..any, separator := " ", location := #caller_location) {
    formatted_message := fmt.tprint(..arguments, sep = separator)
    emit_log(level, formatted_message, location)
}

printfln :: proc(level: Level, format_string: string, arguments: ..any, location := #caller_location) {
    formatted_message := fmt.tprintf(format_string, ..arguments)
    emit_log(level, formatted_message, location)
}

// =============================================================================
// Convenience Loggers
// =============================================================================

debug :: proc(arguments: ..any, separator := " ", location := #caller_location) {
    emit_log(.Debug, fmt.tprint(..arguments, sep = separator), location)
}

debugf :: proc(format_string: string, arguments: ..any, location := #caller_location) {
    emit_log(.Debug, fmt.tprintf(format_string, ..arguments), location)
}

info :: proc(arguments: ..any, separator := " ", location := #caller_location) {
    emit_log(.Info, fmt.tprint(..arguments, sep = separator), location)
}

infof :: proc(format_string: string, arguments: ..any, location := #caller_location) {
    emit_log(.Info, fmt.tprintf(format_string, ..arguments), location)
}

mod :: proc(arguments: ..any, separator := " ", location := #caller_location) {
    emit_log(.Mod, fmt.tprint(..arguments, sep = separator), location)
}

modf :: proc(format_string: string, arguments: ..any, location := #caller_location) {
    emit_log(.Mod, fmt.tprintf(format_string, ..arguments), location)
}

pass :: proc(arguments: ..any, separator := " ", location := #caller_location) {
    emit_log(.Pass, fmt.tprint(..arguments, sep = separator), location)
}

passf :: proc(format_string: string, arguments: ..any, location := #caller_location) {
    emit_log(.Pass, fmt.tprintf(format_string, ..arguments), location)
}

warn :: proc(arguments: ..any, separator := " ", location := #caller_location) {
    emit_log(.Warning, fmt.tprint(..arguments, sep = separator), location)
}

warnf :: proc(format_string: string, arguments: ..any, location := #caller_location) {
    emit_log(.Warning, fmt.tprintf(format_string, ..arguments), location)
}

error :: proc(arguments: ..any, separator := " ", location := #caller_location) {
    emit_log(.Error, fmt.tprint(..arguments, sep = separator), location)
}

errorf :: proc(format_string: string, arguments: ..any, location := #caller_location) {
    emit_log(.Error, fmt.tprintf(format_string, ..arguments), location)
}

fatal :: proc(arguments: ..any, separator := " ", location := #caller_location) {
    emit_log(.Fatal, fmt.tprint(..arguments, sep = separator), location)
}

fatalf :: proc(format_string: string, arguments: ..any, location := #caller_location) {
    emit_log(.Fatal, fmt.tprintf(format_string, ..arguments), location)
}

// =============================================================================
// Private Implementation Helpers
// =============================================================================

@(private = "file")
emit_log :: proc(level: Level, message: string, location: runtime.Source_Code_Location) {
    if level < _global_config.minimum_level {
        return
    }

    // target_stream := _global_config.custom_stream
    // if target_stream == nil {
    //     target_stream = level >= .Error ? os.stderr : os.stdout
    // }

    timestamp_prefix := ""
    if _global_config.show_timestamp {
        hour, minute, second := time.clock_from_time(time.now())
        timestamp_prefix = fmt.tprintf("[%02d:%02d:%02d] ", hour, minute, second)
    }

    prefix := _global_config.use_colour ? COLOUR_PREFIXES[level] : PLAIN_PREFIXES[level]

    location_suffix := ""
    if _global_config.show_location && location.file_path != "" {
        location_suffix = fmt.tprintf(" (%s:%d)", location.file_path, location.line)
    }

    spaces := "                                                                "
    indentation_space_count := min(_global_config.indent * 2, len(spaces))
    indentation_string := spaces[:indentation_space_count]

    // if level == .None {
    //     fmt.fprintf(target_stream, "%s        %s%s%s\n", timestamp_prefix, indentation_string, message, location_suffix)
    // } else {
    //     fmt.fprintf(target_stream, "%s%s %s%s%s\n", timestamp_prefix, prefix, indentation_string, message, location_suffix)
    // }

    if level == .None {
        fmt.printf("%s        %s%s%s\n", timestamp_prefix, indentation_string, message, location_suffix)
    } else {
        fmt.printf("%s%s %s%s%s\n", timestamp_prefix, prefix, indentation_string, message, location_suffix)
    }

    // if level == .Fatal {
    //     os.exit(1)
    // }
}
