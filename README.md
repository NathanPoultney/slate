<h1 align="center">Slate</h1>

> [!CAUTION]
> Slate is in early ALPHA currently and no API is final, breaking changes are to be expected.

<p align="center">
<
    <a href="#description">Description</a> |
    <a href="#getting-started">Getting Started</a> |
    <a href="#example">Example</a> |
    <a href="#supported-platforms">Platforms</a>
>
</p>

## Description

Slate is a general purpose-BYOT-data driven game engine designed to be simple and extendable through mods and user generated content; heavily inspired by Minecraft and various Bethesda RPG's.

Slate is built ontop of [Raylib](https://github.com/raysan5/raylib) using [Odin](https://github.com/odin-lang/Odin), all modules and functionality _(Bar 3D and Shaders)_ were previously scattered pieces of code I used in other projects that I decided to bring together into a more cohesive package.

Slate comes filled wth multiple subsystems to simplify development, from simple sprites and audio to scenes. Slate uses [Lua](https://www.lua.org/) as it's default scripting language and by default exposes all of the internal functionality of the game engine to Lua allowing you to develop a full game using Lua if you prefer (Script modules can be disabled on a module by module basis).

> [!IMPORTANT]
> _AI (Gemini) was used as a code assistant and used to bring together a lot of the scattered code_

## Getting Started

To get started, it is recommended to place everything from the `src` folder into your odin compiler's root as `shared/slate` to ensure the engine is globally available.

> [!WARNING]
> Slate is currently built againts Odin's latest [master branch](https://github.com/odin-lang/Odin/tree/master) so expect random things to break.

## Example

Provided you have instaled slate to your shared folder, you can copy the code for this port of [Raylib's Basic Window](https://github.com/raysan5/raylib/blob/master/examples/core/core_basic_window.c) example and run using `odin run path/to/file -file`.

More examples can be found in the [Examples Folder](examples/README.md), these can also be run using the supplied makefile.

```odin
package main

import "shared:slate"

main :: proc() {
    window_config := slate.DEFAULT_WINDOW_CONFIG
    window_config.width = 800
    window_config.height = 450

    callbacks := slate.Callbacks {
        init = init,
    }

    slate.run(callbacks, window_config)
}

init :: proc() {
    slate.event_on("slate:draw", proc() {
        font := slate.get_default_font_handle()

        slate.draw_text(font, "Congrats! You created your first window!", {190, 200}, 20)
    })
}
```

## Supported Platforms

| Platform | Support  |
| :------: | :------: |
|  Linux   |   Full   |
| Windows  | Untested |
|  MacOS   | Untested |
|   Web    | Planned  |
| Android  | Planned  |
