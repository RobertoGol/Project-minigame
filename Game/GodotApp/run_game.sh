#!/usr/bin/env sh
# Быстрый запуск на Linux/macOS: укажите путь к Godot 4.7.2.
GODOT="${GODOT:-godot}"
exec "$GODOT" --path "$(dirname "$0")" "$@"
