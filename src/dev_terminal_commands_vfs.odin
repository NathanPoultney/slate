package slate

import "core:fmt"
import "core:slice"
import "core:strings"

// =============================================================================
// Constants
// =============================================================================

@(private = "file")
MAX_TERMINAL_PREVIEW_LINES :: 100

@(private = "file")
MAX_VFS_LIST_RESULTS :: 100

// =============================================================================
// VFS Inspection & Navigation Command
// =============================================================================

@(private)
command_vfs :: proc(arguments: []string) {
    if len(arguments) == 0 {
        print_vfs_stats()
        return
    }

    subcommand_buffer: [32]u8
    subcommand := normalise_command_name(arguments[0], &subcommand_buffer)

    switch subcommand {
    case "help":
        print_vfs_command_usage()

    case "stats", "status":
        print_vfs_stats()

    case "namespaces", "ns":
        terminal_namespaces()

    case "cd":
        target := len(arguments) >= 2 ? arguments[1] : ""
        terminal_cd(target)

    case "ls":
        target := len(arguments) >= 2 ? arguments[1] : ""
        terminal_ls(target)

    case "cat":
        if len(arguments) < 2 {
            terminal_log("usage: vfs cat <filename>")
            return
        }
        terminal_cat(arguments[1])

    case "pwd":
        terminal_pwd()

    case "info":
        if len(arguments) < 2 {
            terminal_log("usage: vfs info <resource_id>")
            return
        }

        resource_id := arguments[1]
        in_files := vfs_exists(resource_id, .Files)
        in_assets := vfs_exists(resource_id, .Assets)
        in_data := vfs_exists(resource_id, .Data)
        in_scripts := vfs_exists(resource_id, .Scripts)

        if !in_files && !in_assets && !in_data && !in_scripts {
            terminal_log("vfs: '%s' was not found in any domain", resource_id)
            return
        }

        terminal_log("VFS Resource: %s", resource_id)
        terminal_log("  Files:\t%v", in_files)
        terminal_log("  Assets:\t%v", in_assets)
        terminal_log("  Data:\t%v", in_data)
        terminal_log("  Scripts:\t%v", in_scripts)

    case "find", "search":
        if len(arguments) < 2 {
            terminal_log("usage: vfs find <query>")
            return
        }

        query_buffer: [256]u8
        lower_query := normalise_command_name(arguments[1], &query_buffer)
        total_files := vfs_get_file_count()
        match_count := 0
        size_buffer: [32]u8

        for index in 0 ..< total_files {
            file, exists := vfs_get_file_by_index(index)
            if !exists {
                continue
            }

            identifier := vfs_file_identifier(file, context.temp_allocator)
            extension := vfs_file_extension(file)

            if strings.contains(identifier, lower_query) || strings.contains(extension, lower_query) {
                if match_count < MAX_VFS_LIST_RESULTS {
                    domain_label := format_vfs_domain(vfs_file_domain(file))
                    size_string := format_file_size(vfs_file_size(file), &size_buffer)
                    terminal_log("  [%s] %s%s\t%s", domain_label, identifier, extension, size_string)
                }
                match_count += 1
            }
        }

        if match_count == 0 {
            terminal_log("No VFS entries matching '%s'.", arguments[1])
        } else if match_count > MAX_VFS_LIST_RESULTS {
            terminal_log("Showing %d of %d matches for '%s'", MAX_VFS_LIST_RESULTS, match_count, arguments[1])
        } else {
            terminal_log("Total: %d match(es)", match_count)
        }

    case "entries", "list":
        has_domain_filter := len(arguments) >= 2
        filter_domain: VFS_Domain

        if has_domain_filter {
            valid: bool
            filter_domain, valid = parse_vfs_domain(arguments[1])
            if !valid {
                terminal_log("vfs: unknown domain '%s' (expected files|assets|data|scripts)", arguments[1])
                return
            }
        }

        size_buffer: [32]u8

        if len(arguments) >= 3 {
            category := arguments[2]
            matched_files := vfs_query_category(filter_domain, category)
            if len(matched_files) == 0 {
                terminal_log("No entries in %s/%s.", format_vfs_domain(filter_domain), category)
                return
            }

            displayed := min(len(matched_files), MAX_VFS_LIST_RESULTS)
            for index in 0 ..< displayed {
                file := matched_files[index]
                size_string := format_file_size(vfs_file_size(file), &size_buffer)
                terminal_log("  %s%s\t%s", vfs_file_identifier(file, context.temp_allocator), vfs_file_extension(file), size_string)
            }

            if len(matched_files) > MAX_VFS_LIST_RESULTS {
                terminal_log("Showing %d of %d entries in %s/%s", MAX_VFS_LIST_RESULTS, len(matched_files), format_vfs_domain(filter_domain), category)
            } else {
                terminal_log("Total: %d file(s)", len(matched_files))
            }
            return
        }

        total_files := vfs_get_file_count()
        listed_count := 0

        for index in 0 ..< total_files {
            file, exists := vfs_get_file_by_index(index)
            if !exists {
                continue
            }

            domain := vfs_file_domain(file)
            if has_domain_filter && domain != filter_domain {
                continue
            }

            if listed_count < MAX_VFS_LIST_RESULTS {
                size_string := format_file_size(vfs_file_size(file), &size_buffer)
                terminal_log("  [%s] %s%s\t%s", format_vfs_domain(domain), vfs_file_identifier(file, context.temp_allocator), vfs_file_extension(file), size_string)
            }
            listed_count += 1
        }

        if listed_count == 0 {
            terminal_log("No VFS entries found.")
        } else if listed_count > MAX_VFS_LIST_RESULTS {
            terminal_log("Showing %d of %d entries", MAX_VFS_LIST_RESULTS, listed_count)
        } else {
            terminal_log("Total: %d file(s)", listed_count)
        }

    case:
        terminal_log("Unknown vfs subcommand '%s'", arguments[0])
        print_vfs_command_usage()
    }
}

@(private = "file")
print_vfs_stats :: proc() {
    total_files := vfs_get_file_count()
    files_count := 0
    assets_count := 0
    data_count := 0
    scripts_count := 0

    for index in 0 ..< total_files {
        file, exists := vfs_get_file_by_index(index)
        if !exists {
            continue
        }

        switch vfs_file_domain(file) {
        case .Files:
            files_count += 1
        case .Assets:
            assets_count += 1
        case .Data:
            data_count += 1
        case .Scripts:
            scripts_count += 1
        }
    }

    namespaces := vfs_get_namespaces(context.temp_allocator)
    terminal_log("VFS Overview:")
    terminal_log("  Total Indexed:\t%d", total_files)
    terminal_log("  Files:\t%d", files_count)
    terminal_log("  Assets:\t%d", assets_count)
    terminal_log("  Data:\t%d", data_count)
    terminal_log("  Scripts:\t%d", scripts_count)
    terminal_log("  Namespaces:\t%d", len(namespaces))
}

@(private = "file")
print_vfs_command_usage :: proc() {
    terminal_log("VFS Subcommands:")
    terminal_log("  vfs [stats]\tShow indexed VFS counts by domain")
    terminal_log("  vfs namespaces\tList registered VFS namespaces (alias: ns)")
    terminal_log("  vfs cd [path]\tChange working directory or namespace (alias: cd)")
    terminal_log("  vfs ls [path]\tList files and subdirectories in working path (alias: ls)")
    terminal_log("  vfs cat <file>\tDisplay text file contents (alias: cat)")
    terminal_log("  vfs pwd\tPrint current working directory (alias: pwd)")
    terminal_log("  vfs entries [domain] [category]\tList indexed files (files|assets|data|scripts)")
    terminal_log("  vfs find <query>\tSearch all VFS entries by substring")
    terminal_log("  vfs info <resource_id>\tCheck domain availability for a resource ID")
}

@(private = "file")
parse_vfs_domain :: proc(name: string) -> (domain: VFS_Domain, valid: bool) {
    buffer: [32]u8
    normalised := normalise_command_name(name, &buffer)

    switch normalised {
    case "files", "file":
        return .Files, true
    case "assets", "asset":
        return .Assets, true
    case "data":
        return .Data, true
    case "scripts", "script":
        return .Scripts, true
    }

    return .Files, false
}

@(private = "file")
format_vfs_domain :: #force_inline proc(domain: VFS_Domain) -> string {
    switch domain {
    case .Files:
        return "Files"
    case .Assets:
        return "Assets"
    case .Data:
        return "Data"
    case .Scripts:
        return "Scripts"
    }

    return "Unknown"
}

// =============================================================================
// Persistent Storage Command
// =============================================================================

@(private)
command_storage :: proc(arguments: []string) {
    if len(arguments) == 0 {
        terminal_log("Storage Root: %s", storage_get_root_path())
        return
    }

    subcommand_buffer: [32]u8
    subcommand := normalise_command_name(arguments[0], &subcommand_buffer)

    switch subcommand {
    case "help":
        print_storage_command_usage()

    case "path", "root":
        terminal_log("Storage Root: %s", storage_get_root_path())

    case "list", "ls":
        subfolder := len(arguments) >= 2 ? arguments[1] : ""
        extension := len(arguments) >= 3 ? arguments[2] : ""

        files, list_error := storage_list(subfolder, extension, context.temp_allocator)
        if list_error != nil {
            terminal_log("storage: failed to list '%s': %v", subfolder, list_error)
            return
        }

        if len(files) == 0 {
            terminal_log("(no saved files found)")
            return
        }

        slice.sort(files)
        terminal_log("Saved Files (%d):", len(files))
        for file_path in files {
            terminal_log("  %s", file_path)
        }

    case "exists":
        if len(arguments) < 2 {
            terminal_log("usage: storage exists <relative_path>")
            return
        }

        exists := storage_exists(arguments[1])
        terminal_log("storage: '%s' %s", arguments[1], exists ? "exists" : "does not exist")

    case "cat", "read":
        if len(arguments) < 2 {
            terminal_log("usage: storage cat <relative_path>")
            return
        }

        text_content, read_error := storage_read_text(arguments[1], context.temp_allocator)
        if read_error != nil {
            terminal_log("storage: failed to read '%s': %v", arguments[1], read_error)
            return
        }

        display_text_preview(arguments[1], text_content)

    case "delete", "rm":
        if len(arguments) < 2 {
            terminal_log("usage: storage delete <relative_path>")
            return
        }

        if delete_error := storage_delete(arguments[1]); delete_error != nil {
            terminal_log("storage: failed to delete '%s': %v", arguments[1], delete_error)
        } else {
            terminal_log("Deleted '%s' from persistent storage", arguments[1])
        }

    case:
        terminal_log("Unknown storage subcommand '%s'", arguments[0])
        print_storage_command_usage()
    }
}

@(private = "file")
print_storage_command_usage :: proc() {
    terminal_log("Storage Subcommands:")
    terminal_log("  storage [path]\tPrint the persistent save root directory")
    terminal_log("  storage list [subfolder] [extension]\tList files in persistent storage")
    terminal_log("  storage exists <path>\tCheck if a save file exists")
    terminal_log("  storage cat <path>\tPrint text contents of a save file")
    terminal_log("  storage delete <path>\tDelete a file from persistent storage")
}

// =============================================================================
// Public Shell Navigation Utilities
// =============================================================================

@(private = "file")
set_terminal_working_directory :: proc(namespace: string, path: string) {
    new_namespace := strings.clone(namespace, _terminal_manager.allocator)
    new_path := strings.clone(path, _terminal_manager.allocator)

    delete(_terminal_manager.current_namespace, _terminal_manager.allocator)
    delete(_terminal_manager.current_path, _terminal_manager.allocator)
    delete(_terminal_manager.current_prompt, _terminal_manager.allocator)

    _terminal_manager.current_namespace = new_namespace
    _terminal_manager.current_path = new_path

    prompt_buffer: [512]u8
    prompt_text := len(new_path) == 0 ? buffer_format_string(&prompt_buffer, "%s:/ >", new_namespace) : buffer_format_string(&prompt_buffer, "%s:/%s >", new_namespace, new_path)
    _terminal_manager.current_prompt = strings.clone(prompt_text, _terminal_manager.allocator)
}

@(private)
terminal_cd :: proc(target := "") {
    clean_target := strings.trim_space(target)

    if len(clean_target) == 0 || clean_target == "~" {
        set_terminal_working_directory(_terminal_manager.current_namespace, "")
        return
    }

    namespace, path, success, error_message := resolve_vfs_path(_terminal_manager.current_namespace, _terminal_manager.current_path, clean_target)
    if !success {
        terminal_log("cd: %s", error_message)
        return
    }

    if !is_vfs_directory(namespace, path) {
        path_buffer: [512]u8
        file_check := buffer_format_string(&path_buffer, "%s:%s", namespace, path)
        if vfs_exists(file_check, .Files) {
            terminal_log("cd: '%s': Not a directory", clean_target)
        } else {
            terminal_log("cd: '%s': Not a valid directory", clean_target)
        }
        return
    }

    set_terminal_working_directory(namespace, path)
}

@(private)
terminal_ls :: proc(target := "") {
    clean_target := strings.trim_space(target)
    namespace := _terminal_manager.current_namespace
    path := _terminal_manager.current_path

    if len(clean_target) > 0 {
        resolved_namespace, resolved_path, success, error_message := resolve_vfs_path(namespace, path, clean_target)
        if !success {
            terminal_log("ls: %s", error_message)
            return
        }
        namespace = resolved_namespace
        path = resolved_path
    }

    if !is_vfs_directory(namespace, path) {
        display_name := len(clean_target) > 0 ? clean_target : (len(path) > 0 ? path : "/")
        terminal_log("ls: '%s': No such directory", display_name)
        return
    }

    prefix_buffer: [512]u8
    prefix := len(path) > 0 ? buffer_format_string(&prefix_buffer, "%s/", strings.trim_right(path, "/")) : ""
    prefix_length := len(prefix)

    directories_map := make(map[string]string, 16, context.temp_allocator)

    File_Item :: struct {
        name: string,
        size: int,
    }
    files_list := make([dynamic]File_Item, context.temp_allocator)

    for file in vfs_query_category(.Files, "files") {
        if !strings.equal_fold(vfs_file_namespace(file), namespace) {
            continue
        }

        file_name := vfs_file_name(file)
        if prefix_length > 0 {
            if len(file_name) < prefix_length || !strings.equal_fold(file_name[:prefix_length], prefix) {
                continue
            }
        }

        remaining := file_name[prefix_length:]
        if len(remaining) == 0 {
            continue
        }

        if slash_index := strings.index_byte(remaining, '/'); slash_index != -1 {
            directory_name := remaining[:slash_index]
            lower_directory_name := strings.to_lower(directory_name, context.temp_allocator)
            if lower_directory_name not_in directories_map {
                directories_map[lower_directory_name] = directory_name
            }
        } else {
            full_filename := vfs_file_filename(file, context.temp_allocator)
            append(&files_list, File_Item{name = full_filename, size = vfs_file_size(file)})
        }
    }

    directories_list := make([dynamic]string, context.temp_allocator)
    for _, display_name in directories_map {
        append(&directories_list, display_name)
    }
    slice.sort(directories_list[:])

    slice.sort_by(files_list[:], proc(first_file, second_file: File_Item) -> bool {
        return first_file.name < second_file.name
    })

    if len(directories_list) == 0 && len(files_list) == 0 {
        terminal_log("(directory is empty)")
        return
    }

    for directory_name in directories_list {
        terminal_log("%s/\t<DIR>", directory_name)
    }

    size_buffer: [32]u8
    for file_entry in files_list {
        size_string := format_file_size(file_entry.size, &size_buffer)
        terminal_log("%s\t%s", file_entry.name, size_string)
    }

    total_items := len(directories_list) + len(files_list)
    terminal_log("Total: %d item(s) (%d directory(s), %d file(s))", total_items, len(directories_list), len(files_list))
}

@(private)
terminal_cat :: proc(target: string) {
    trimmed := strings.trim_space(target)
    if len(trimmed) == 0 {
        terminal_log("usage: cat <filename>")
        return
    }

    namespace, path, success, error_message := resolve_vfs_path(_terminal_manager.current_namespace, _terminal_manager.current_path, trimmed)
    if !success {
        terminal_log("cat: %s", error_message)
        return
    }

    identifier_buffer: [512]u8
    full_identifier := buffer_format_string(&identifier_buffer, "%s:%s", namespace, path)
    text_content, read_success := vfs_read_text(full_identifier, .Files, allocator = context.temp_allocator)
    if !read_success {
        terminal_log("cat: '%s': No such file", full_identifier)
        return
    }

    display_text_preview(full_identifier, text_content)
}

@(private)
terminal_pwd :: proc() {
    path_buffer: [512]u8
    path_display := len(_terminal_manager.current_path) > 0 ? buffer_format_string(&path_buffer, "/%s", _terminal_manager.current_path) : "/"
    terminal_log("%s:%s", _terminal_manager.current_namespace, path_display)
}

@(private)
terminal_namespaces :: proc() {
    terminal_log("Registered VFS Namespaces:")
    namespaces := vfs_get_namespaces(context.temp_allocator)

    for namespace in namespaces {
        is_current := (namespace == _terminal_manager.current_namespace) ? " (current)" : ""
        terminal_log("- %s%s", namespace, is_current)
    }
}

// =============================================================================
// Internal VFS & Formatting Helpers
// =============================================================================

@(private = "file")
display_text_preview :: proc(label: string, text_content: string) {
    is_binary := false
    check_length := min(len(text_content), 512)
    for byte_value in transmute([]u8)text_content[:check_length] {
        if byte_value == 0 {
            is_binary = true
            break
        }
    }

    if is_binary {
        size_buffer: [32]u8
        size_string := format_file_size(len(text_content), &size_buffer)
        terminal_log("'%s': Cannot display binary file (%s)", label, size_string)
        return
    }

    if len(text_content) == 0 {
        terminal_log("(file '%s' is empty)", label)
        return
    }

    line_count := 0
    iterator := text_content

    for line in strings.split_lines_iterator(&iterator) {
        if line_count >= MAX_TERMINAL_PREVIEW_LINES {
            terminal_log("... [truncated at %d lines]", MAX_TERMINAL_PREVIEW_LINES)
            break
        }
        terminal_log(strings.trim_right(line, "\r"))
        line_count += 1
    }
}

@(private = "file")
format_file_size :: proc(bytes: int, buffer: ^[$N]u8) -> string {
    if bytes < 1024 {
        return buffer_format_string(buffer, "%d B", bytes)
    } else if bytes < 1024 * 1024 {
        return buffer_format_string(buffer, "%.1f KB", f32(bytes) / 1024.0)
    } else {
        return buffer_format_string(buffer, "%.1f MB", f32(bytes) / (1024.0 * 1024.0))
    }
}

@(private = "file")
is_vfs_directory :: proc(namespace, path: string) -> bool {
    if path == "" {
        return vfs_is_namespace_registered(namespace)
    }

    prefix_buffer: [512]u8
    directory_prefix := buffer_format_string(&prefix_buffer, "%s/", strings.trim_right(path, "/"))
    directory_prefix_length := len(directory_prefix)

    for file in vfs_query_category(.Files, "files") {
        if !strings.equal_fold(vfs_file_namespace(file), namespace) {
            continue
        }

        file_name := vfs_file_name(file)
        if len(file_name) >= directory_prefix_length && strings.equal_fold(file_name[:directory_prefix_length], directory_prefix) {
            return true
        }
    }

    return false
}

@(private)
resolve_vfs_path :: proc(current_namespace, current_path, input: string) -> (target_namespace: string, target_path: string, success: bool, error_message: string) {
    clean_input := strings.trim_space(input)
    if (strings.has_prefix(clean_input, "\"") && strings.ends_with(clean_input, "\"")) || (strings.has_prefix(clean_input, "'") && strings.ends_with(clean_input, "'")) {
        if len(clean_input) >= 2 {
            clean_input = strings.trim_space(clean_input[1:len(clean_input) - 1])
        }
    }

    if len(clean_input) == 0 || clean_input == "~" {
        return current_namespace, "", true, ""
    }

    raw_namespace := current_namespace
    raw_path := clean_input
    has_explicit_namespace := false

    if colon_index := strings.index_byte(clean_input, ':'); colon_index != -1 {
        parsed_namespace := strings.trim_space(clean_input[:colon_index])
        raw_path = strings.trim_space(clean_input[colon_index + 1:])
        has_explicit_namespace = true

        if len(parsed_namespace) > 0 {
            if !vfs_is_namespace_registered(parsed_namespace) {
                return current_namespace, current_path, false, fmt.tprintf("Namespace '%s' is not registered", parsed_namespace)
            }

            canonical_namespace := parsed_namespace
            for registered_namespace in vfs_get_namespaces(context.temp_allocator) {
                if strings.equal_fold(registered_namespace, parsed_namespace) {
                    canonical_namespace = registered_namespace
                    break
                }
            }
            raw_namespace = canonical_namespace
        }
    }

    raw_path = strings.trim_space(raw_path)
    full_path_buffer: [512]u8
    full_path: string

    if has_explicit_namespace || strings.has_prefix(raw_path, "/") {
        full_path = strings.trim_left(raw_path, "/")
    } else {
        if len(current_path) > 0 && len(raw_path) > 0 {
            full_path = buffer_format_string(&full_path_buffer, "%s/%s", current_path, raw_path)
        } else if len(current_path) > 0 {
            full_path = current_path
        } else {
            full_path = raw_path
        }
    }

    segments := make([dynamic]string, context.temp_allocator)
    iterator := full_path

    for segment in strings.split_iterator(&iterator, "/") {
        trimmed_segment := strings.trim_space(segment)
        if len(trimmed_segment) == 0 || trimmed_segment == "." {
            continue
        } else if trimmed_segment == ".." {
            if len(segments) > 0 {
                pop(&segments)
            }
        } else {
            append(&segments, trimmed_segment)
        }
    }

    normalised := strings.to_lower(strings.join(segments[:], "/", context.temp_allocator), context.temp_allocator)
    return raw_namespace, normalised, true, ""
}
