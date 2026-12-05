package slate

import "core:mem"
import "core:slice"

// =============================================================================
// Constants
// =============================================================================

DEFAULT_SCRIPT_PIPELINE_FORMAT :: []string{"*.lua"}
DEFAULT_JSON_PIPELINE_FORMAT :: []string{"*.json", "*.jsonc"}
DEFAULT_INI_PIPELINE_FORMAT :: []string{"*.ini"}

// =============================================================================
// Types
// =============================================================================

Pipeline_Loader_Proc :: #type proc(files: []VFS_File)

@(private = "file")
Pipeline_Loader :: struct {
    domain:        VFS_Domain,
    category_name: string,
    file_patterns: []string,
    callback:      Pipeline_Loader_Proc,
}

// =============================================================================
// State
// =============================================================================

@(private = "file")
_pipeline_manager: struct {
    loaders:   [dynamic]Pipeline_Loader,
    allocator: mem.Allocator,
}

// =============================================================================
// Lifecycle
// =============================================================================

@(private)
pipeline_init :: proc(allocator := context.allocator) {
    _pipeline_manager.allocator = allocator
    _pipeline_manager.loaders = make([dynamic]Pipeline_Loader, allocator)
}

@(private)
pipeline_shutdown :: proc() {
    for loader in _pipeline_manager.loaders {
        delete(loader.file_patterns, _pipeline_manager.allocator)
    }

    delete(_pipeline_manager.loaders)
    _pipeline_manager.loaders = nil
}

// =============================================================================
// Loader Registration API
// =============================================================================

@(private)
register_loader :: proc(domain: VFS_Domain, category: string, patterns: []string, callback: Pipeline_Loader_Proc, label: string = "") {
    _ = label
    patterns_copy := slice.clone(patterns, _pipeline_manager.allocator)

    loader := Pipeline_Loader {
        domain        = domain,
        category_name = category,
        file_patterns = patterns_copy,
        callback      = callback,
    }

    append(&_pipeline_manager.loaders, loader)
}

register_asset_loader :: #force_inline proc(category: string, patterns: []string, callback: Pipeline_Loader_Proc, label: string = "") {
    register_loader(.Assets, category, patterns, callback, label)
}

register_data_loader :: #force_inline proc(category: string, patterns: []string, callback: Pipeline_Loader_Proc, label: string = "") {
    register_loader(.Data, category, patterns, callback, label)
}

register_script_loader :: #force_inline proc(category: string, patterns: []string, callback: Pipeline_Loader_Proc, label: string = "") {
    register_loader(.Scripts, category, patterns, callback, label)
}

// =============================================================================
// Dispatching
// =============================================================================

@(private)
pipeline_dispatch_domain :: proc(domain: VFS_Domain) {
    for &loader in _pipeline_manager.loaders {
        if loader.domain != domain {
            continue
        }

        matched_files := vfs_query_category(loader.domain, loader.category_name, loader.file_patterns, context.temp_allocator)

        if len(matched_files) > 0 && loader.callback != nil {
            loader.callback(matched_files)
        }
    }
}
