#!/usr/bin/env bash
# Run project-context tests in an isolated copy so user:// saves/profiles are safe.
set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
TARGET="${1:-all}"

fail() { printf '\033[1;31m[test error]\033[0m %s\n' "$*" >&2; exit 1; }
info() { printf '\033[1;33m[test]\033[0m %s\n' "$*"; }

command -v "$GODOT" >/dev/null 2>&1 || [ -x "$GODOT" ] \
	|| fail "Godot не найден. Задайте GODOT=/путь/к/godot."

TEMP_ROOT="$(mktemp -d)"
TEST_PROJECT="$TEMP_ROOT/GodotApp"
cleanup() { rm -rf "$TEMP_ROOT"; }
trap cleanup EXIT HUP INT TERM

# Исключаем кеши/экспортные артефакты и даём тестовой копии отдельный user://.
python3 - "$HERE" "$TEST_PROJECT" "Akiba-Test-$$" <<'PY' || fail "Не удалось подготовить изолированную копию проекта."
from pathlib import Path
import json
import re
import shutil
import sys

source = Path(sys.argv[1])
target = Path(sys.argv[2])
shutil.copytree(source, target, ignore=shutil.ignore_patterns(
    ".godot", "build", "out", "dist", "node_modules", "__pycache__",
    "export_presets.cfg"))
settings = target / "project.godot"
text = settings.read_text(encoding="utf-8")
text, count = re.subn(
    r'^config/name=.*$',
    "config/name=" + json.dumps(sys.argv[3], ensure_ascii=False),
    text,
    count=1,
    flags=re.MULTILINE,
)
if count != 1:
    raise SystemExit("Expected exactly one application/config/name setting")
settings.write_text(text, encoding="utf-8")
PY

info "Импорт ресурсов в изолированной копии..."
"$GODOT" --headless --editor --path "$TEST_PROJECT" --quit

run_test() {
	local scene="$1"
	local scene_path="res://tools/$scene.tscn"
	local -a verbose_args=()
	if [[ "$scene" == "FullSystemTest" ]]; then
		scene_path="res://tools/FullSystemTestBootstrap.tscn"
	fi
	if [[ "${GODOT_VERBOSE:-0}" == "1" ]]; then
		verbose_args+=(--verbose)
	fi
	info "Запуск $scene в изолированном user://"
	"$GODOT" --headless "${verbose_args[@]}" --path "$TEST_PROJECT" "$scene_path"
}

case "$TARGET" in
	pre-export)
		run_test FullSystemTest
		run_test Vault76StartTest
		;;
	all)
		for scene in FullSystemTest GameplayTest Vault76StartTest SurvivalSystemsTest UiFlowTest WalkthroughTest; do
			run_test "$scene"
		done
		;;
	full) run_test FullSystemTest ;;
	gameplay) run_test GameplayTest ;;
	vault) run_test Vault76StartTest ;;
	survival) run_test SurvivalSystemsTest ;;
	ui) run_test UiFlowTest ;;
	walkthrough) run_test WalkthroughTest ;;
	*) fail "Использование: $0 {all|pre-export|full|gameplay|vault|survival|ui|walkthrough}" ;;
esac
