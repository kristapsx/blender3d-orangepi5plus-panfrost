# Blender on Orange Pi 5 Plus (GNOME Wayland)

Setup notes and a fix script for Blender 5.0.1 (Ubuntu package) on an RK3588 board
with the Mali-G610 GPU (Panfrost/Panthor, Mesa 26).

## Problems and fixes

| Problem | Cause | Fix |
|---|---|---|
| Blender crashes at start | Mali driver offers only OpenGL 3.1. Blender needs 4.3, and forcing the version still crashes (missing `ARB_shader_draw_parameters`) | Start Blender with `--gpu-backend vulkan` (the panvk driver supports Vulkan 1.4) |
| Window has no title bar or borders | GNOME on Wayland expects apps to draw their own; Blender needs the libdecor GTK plugin for that | `sudo apt install libdecor-0-plugin-1-gtk` |
| Only a close button on title bars | GNOME default (`appmenu:close`) | Optional: `--buttons` adds minimize and maximize |
| Can't resize by dragging edges | Blender opens maximized | Start it as a normal window: `-w -p 860 170 1720 1100` (position and size on a 3440x1440 screen) |

## Script

```bash
./fix-blender-wayland.sh            # decorations + Vulkan launcher + Vulkan terminal command
./fix-blender-wayland.sh --buttons  # same, plus minimize/maximize buttons
./fix-blender-wayland.sh --check    # report status only
./fix-blender-wayland.sh --undo     # revert launcher, wrapper and buttons
```

Files it writes (only in your home folder):
- `~/.local/share/applications/blender.desktop`: app-menu entry that starts Blender with Vulkan in a normal, resizable window
- `~/.local/bin/blender`: so typing `blender` in a terminal does the same (pass `-M` for maximized, or your own `-p x y w h`)

To change the starting window size, edit `WINDOW_ARGS` in the script and run it again.

## Test results (2026-12-05)

- Vulkan + EEVEE: works. The first render of the default cube took about 70 s, the second about 53 s (shader compilation).
- Cycles: CPU only. The default cube rendered in about 29 s.
- OpenGL, default or forced to 4.3: crashes.
- Window opened with `-w -p ...` from the app menu: resizes by dragging its edges (confirmed).
