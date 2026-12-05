package icon_gen

import "core:fmt"
import "core:os"

import rl "vendor:raylib"

import "../../src/log"

Colour :: rl.Color

MODULE_PATH :: "modules"

BLACK :: Colour{0, 0, 0, 255}

CORNFLOWER_BLUE :: Colour{100, 149, 237, 255}
RAYWHITE :: Colour{245, 245, 245, 255}
FUCHSIA :: Colour{255, 0, 220, 255}
RED :: Colour{255, 0, 0, 255}
GREEN :: Colour{0, 255, 0, 255}
BLUE :: Colour{0, 0, 255, 255}

ICON_SIZE :: 32

main :: proc() {
    rl.SetTraceLogLevel(.NONE)

    module_directories, err := os.read_all_directory_by_path(MODULE_PATH, context.temp_allocator)
    icon_colours := [?]Colour{FUCHSIA, CORNFLOWER_BLUE, RAYWHITE, RED, GREEN, BLUE}

    for directory, index in module_directories {
        icon_path := fmt.ctprintf("%s/%s/icon.png", MODULE_PATH, directory.name)

        image := rl.GenImageChecked(ICON_SIZE, ICON_SIZE, ICON_SIZE / 2, ICON_SIZE / 2, icon_colours[index % len(icon_colours)], BLACK)
        defer rl.UnloadImage(image)

        if rl.ExportImage(image, icon_path) {
            log.pass("Exported icon:", icon_path)
        } else {
            log.error("Failed to export icon:", icon_path)
        }
    }
}
