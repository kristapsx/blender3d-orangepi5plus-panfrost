#!/usr/bin/env bash
# Make Blender usable on Orange Pi 5 Plus (RK3588, Mali-G610 / Panfrost)
# under GNOME on Wayland.
#
# Problems this fixes:
#   1. Blender crashes at start: the Mali driver only offers OpenGL 3.1,
#      Blender 5.x needs 4.3  ->  start Blender with the Vulkan backend.
#   2. Blender window has no title bar/borders on GNOME Wayland
#      ->  install the libdecor GTK decoration plugin.
#   2b. Blender opens maximized, so its edges can't be dragged
#      ->  start it as a normal window (-w -p ...), resizable by its edges.
#   3. Title bars only show a close button (GNOME default)
#      ->  optional: add minimize/maximize buttons.
#
# Usage:
#   ./fix-blender-wayland.sh            apply fixes 1 and 2
#   ./fix-blender-wayland.sh --buttons  also apply fix 3
#   ./fix-blender-wayland.sh --check    only report status, change nothing
#   ./fix-blender-wayland.sh --undo     remove launcher + wrapper, restore buttons
set -euo pipefail

LAUNCHER="$HOME/.local/share/applications/blender.desktop"
SYSTEM_LAUNCHER="/usr/share/applications/blender.desktop"
WRAPPER="$HOME/.local/bin/blender"
REAL_BLENDER="/usr/bin/blender"
DECOR_PKG="libdecor-0-plugin-1-gtk"
BUTTONS_KEY="org.gnome.desktop.wm.preferences button-layout"
# Open as a normal resizable window (not maximized): -w = normal window,
# -p x y width height = start position and size (screen is 3440x1440).
WINDOW_ARGS="-w -p 860 170 1720 1100"

ok()   { printf '  \033[32mOK\033[0m   %s\n' "$*"; }
bad()  { printf '  \033[31mFIX\033[0m  %s\n' "$*"; }
info() { printf '\n== %s\n' "$*"; }

check() {
  info "Status"
  if [ -x "$REAL_BLENDER" ]; then ok "Blender installed: $("$REAL_BLENDER" --version 2>/dev/null | head -1)"
  else bad "Blender not installed (sudo apt install blender)"; fi

  if dpkg -s "$DECOR_PKG" >/dev/null 2>&1; then ok "Window decoration plugin installed ($DECOR_PKG)"
  else bad "Window decoration plugin missing ($DECOR_PKG)"; fi

  if grep -q -- '--gpu-backend vulkan' "$LAUNCHER" 2>/dev/null; then ok "App-menu launcher uses Vulkan ($LAUNCHER)"
  else bad "App-menu launcher does not use Vulkan"; fi

  if grep -q -- '--gpu-backend vulkan' "$WRAPPER" 2>/dev/null; then ok "Terminal 'blender' command uses Vulkan ($WRAPPER)"
  else bad "Terminal 'blender' command does not use Vulkan"; fi

  ok "Title bar buttons: $(gsettings get $BUTTONS_KEY 2>/dev/null || echo unknown)"
}

install_decor() {
  info "Window decorations"
  if dpkg -s "$DECOR_PKG" >/dev/null 2>&1; then ok "$DECOR_PKG already installed"
  else sudo apt-get install -y "$DECOR_PKG" && ok "installed $DECOR_PKG"; fi
}

install_launcher() {
  info "App-menu launcher (Vulkan)"
  [ -f "$SYSTEM_LAUNCHER" ] || { bad "$SYSTEM_LAUNCHER not found - is Blender installed?"; return 1; }
  mkdir -p "$(dirname "$LAUNCHER")"
  sed -E "s|^Exec=.*blender .*%f\$|Exec=$REAL_BLENDER --gpu-backend vulkan $WINDOW_ARGS %f|" \
    "$SYSTEM_LAUNCHER" > "$LAUNCHER"
  update-desktop-database "$(dirname "$LAUNCHER")" 2>/dev/null || true
  ok "wrote $LAUNCHER"
}

install_wrapper() {
  info "Terminal command (Vulkan)"
  mkdir -p "$(dirname "$WRAPPER")"
  cat > "$WRAPPER" <<EOF
#!/bin/sh
# Added by fix-blender-wayland.sh: Mali-G610 needs Blender's Vulkan backend.
# Pass your own --gpu-backend to override.
# Opens as a normal resizable window unless you pass -M, -W or -p yourself.
case " \$* " in
  *" -M "*|*" -W "*|*" -p "*|*" -b "*|*" --background "*) WIN="" ;;
  *) WIN="$WINDOW_ARGS" ;;
esac
case " \$* " in
  *" --gpu-backend "*) exec $REAL_BLENDER \$WIN "\$@" ;;
  *) exec $REAL_BLENDER --gpu-backend vulkan \$WIN "\$@" ;;
esac
EOF
  chmod +x "$WRAPPER"
  ok "wrote $WRAPPER (open a new terminal for it to take effect)"
}

set_buttons() {
  info "Title bar buttons"
  gsettings set $BUTTONS_KEY 'appmenu:minimize,maximize,close'
  ok "minimize, maximize and close buttons enabled"
}

undo() {
  info "Undo"
  rm -f "$LAUNCHER" && ok "removed $LAUNCHER"
  if grep -q 'fix-blender-wayland' "$WRAPPER" 2>/dev/null; then rm -f "$WRAPPER" && ok "removed $WRAPPER"; fi
  gsettings reset $BUTTONS_KEY && ok "title bar buttons reset to GNOME default"
  echo "  ($DECOR_PKG left installed; remove with: sudo apt remove $DECOR_PKG)"
}

case "${1:-}" in
  --check)   check ;;
  --undo)    undo ;;
  --buttons) install_decor; install_launcher; install_wrapper; set_buttons; check ;;
  "")        install_decor; install_launcher; install_wrapper; check ;;
  *) sed -n '2,19p' "$0"; exit 1 ;;
esac

echo
echo "Restart Blender for changes to apply. It now opens as a normal window"
echo "that you can resize by dragging its edges."
