#!/usr/bin/env bash
# Сборка Android-пакета «Акиба: Край Земли» (Android 16 / arm64-v8a).
# Требуются Godot 4.7.2 с Android export templates, Android SDK и JDK 17.
#
# apk         — debug APK, подписанный debug-ключом Godot; для установки/теста.
# release-apk — release APK, подписанный вашим локально настроенным ключом.
# aab         — release AAB для распространения; требует release-keystore.
# test        — FullSystemTest + проверка Vault76Start без экспорта.
#
# Для release задайте ANDROID_KEYSTORE, ANDROID_KEY_ALIAS и
# ANDROID_KEYSTORE_PASSWORD в текущем shell. Скрипт временно подставляет их в
# export_presets.cfg и восстанавливает исходный файл при выходе; секреты не
# сохраняются в Git. Release export без этих переменных остановится с ошибкой.

set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE"

GODOT="${GODOT:-godot}"
TARGET="${1:-apk}"
OUTPUT_DIR="${OUTPUT_DIR:-build/output}"
export TARGET

info() { printf '\033[1;33m[build]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

find_apksigner() {
	if command -v apksigner >/dev/null 2>&1; then
		command -v apksigner
		return 0
	fi
	local sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
	if [ -n "$sdk" ] && [ -d "$sdk/build-tools" ]; then
		find "$sdk/build-tools" -type f -name apksigner -perm -u+x -print 2>/dev/null \
			| sort -V | tail -1
		return 0
	fi
	return 1
}

find_jarsigner() {
	if command -v jarsigner >/dev/null 2>&1; then
		command -v jarsigner
		return 0
	fi
	if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/jarsigner" ]; then
		printf '%s\n' "$JAVA_HOME/bin/jarsigner"
		return 0
	fi
	return 1
}

command -v "$GODOT" >/dev/null 2>&1 || fail "Godot не найден. Задайте GODOT=/путь/к/godot."
GODOT_VERSION="$("$GODOT" --version 2>/dev/null | head -1)" || fail "Godot не запускается."
info "Godot $GODOT_VERSION"

case "$TARGET" in
	test)
		info "Запуск FullSystemTest..."
		"$GODOT" --headless --path . --script res://tools/FullSystemTest.gd
		info "Проверка стартовой локации Vault 76..."
		"$GODOT" --headless --path . --script res://tools/Vault76StartTest.gd
		exit 0
		;;
	apk|release-apk|aab) ;;
	*) fail "Использование: $0 {apk|release-apk|aab|test}" ;;
esac

if [ -z "${ANDROID_HOME:-}" ] && [ -z "${ANDROID_SDK_ROOT:-}" ]; then
	info "ANDROID_HOME не задан — проверьте Android SDK в Editor Settings > Export > Android."
fi
if [ -z "${JAVA_HOME:-}" ] && ! command -v java >/dev/null 2>&1; then
	fail "JDK 17 не найден. Установите JDK 17 и настройте JAVA_HOME."
fi

# Release APK/AAB требуют отдельный приватный signing key, debug-ключ не подходит.
PRESET_BACKUP=""
restore_export_preset() {
	if [ -n "$PRESET_BACKUP" ] && [ -f "$PRESET_BACKUP" ]; then
		cp "$PRESET_BACKUP" "$HERE/export_presets.cfg"
		rm -f "$PRESET_BACKUP"
	fi
}
trap restore_export_preset EXIT HUP INT TERM

if [ "$TARGET" != "apk" ]; then
	: "${ANDROID_KEYSTORE:?Для release задайте ANDROID_KEYSTORE (путь к keystore).}"
	: "${ANDROID_KEY_ALIAS:?Для release задайте ANDROID_KEY_ALIAS.}"
	: "${ANDROID_KEYSTORE_PASSWORD:?Для release задайте ANDROID_KEYSTORE_PASSWORD.}"
	[ -f "$ANDROID_KEYSTORE" ] || fail "Release-keystore не найден по заданному пути."
	ANDROID_KEYSTORE="$(cd "$(dirname "$ANDROID_KEYSTORE")" && pwd)/$(basename "$ANDROID_KEYSTORE")"
	export ANDROID_KEYSTORE
fi

# Всегда проверяем обе системные тестовые сцены до экспорта.
info "Проверка систем перед сборкой..."
"$GODOT" --headless --path . --script res://tools/FullSystemTest.gd \
	|| fail "FullSystemTest вернул ошибки — экспорт остановлен."
"$GODOT" --headless --path . --script res://tools/Vault76StartTest.gd \
	|| fail "Vault76StartTest вернул ошибки — экспорт остановлен."

# Экспортный пресет хранится как AAB для публикации; временно переключаем
# его на APK для телефонного теста. Исходный tracked preset всегда восстанавливается.
PRESET_BACKUP="$(mktemp)"
cp export_presets.cfg "$PRESET_BACKUP"
ANDROID_EXPORT_FORMAT=0
if [ "$TARGET" = "aab" ]; then ANDROID_EXPORT_FORMAT=1; fi
export ANDROID_EXPORT_FORMAT
if [ "$TARGET" != "apk" ]; then
	export ANDROID_KEY_ALIAS ANDROID_KEYSTORE_PASSWORD
fi
python3 - <<'PY' || fail "Не удалось временно настроить Android export preset."
from pathlib import Path
import json
import os
import re

path = Path("export_presets.cfg")
text = path.read_text(encoding="utf-8")
format_line = re.compile(r"^gradle_build/export_format=\d+$", re.MULTILINE)
text, count = format_line.subn(
    "gradle_build/export_format=" + os.environ["ANDROID_EXPORT_FORMAT"], text)
if count != 1:
    raise SystemExit("Expected exactly one gradle_build/export_format setting")
if os.environ.get("TARGET") != "apk":
    values = {
        "keystore/release": os.environ["ANDROID_KEYSTORE"],
        "keystore/release_user": os.environ["ANDROID_KEY_ALIAS"],
        "keystore/release_password": os.environ["ANDROID_KEYSTORE_PASSWORD"],
    }
    for key, value in values.items():
        pattern = re.compile(r"^" + re.escape(key) + r"=.*$", re.MULTILINE)
        text, count = pattern.subn(key + "=" + json.dumps(value, ensure_ascii=False), text)
        if count != 1:
            raise SystemExit("Expected exactly one export setting: " + key)
path.write_text(text, encoding="utf-8")
PY
if [ "$TARGET" = "apk" ]; then
	info "Debug export будет подписан ключом Godot; формат APK настроен временно."
else
	info "Release signing/format options are temporary; secrets will not be printed or kept."
fi

mkdir -p "$OUTPUT_DIR"
case "$TARGET" in
	apk)
		OUT="$OUTPUT_DIR/akiba-debug.apk"
		info "Экспорт debug APK (Godot подпишет debug-ключом)."
		"$GODOT" --headless --path . --export-debug "Android" "$OUT" \
			|| fail "Экспорт debug APK не удался. Проверьте Android templates и SDK."
		APKSIGNER="$(find_apksigner || true)"
		if [ -n "$APKSIGNER" ]; then
			"$APKSIGNER" verify --verbose "$OUT" || fail "APK не прошёл проверку подписи."
		else
			info "apksigner не найден; экспортированный debug APK не прошёл отдельную проверку подписи."
		fi
		;;
	release-apk)
		OUT="$OUTPUT_DIR/akiba-release.apk"
		info "Экспорт release APK с настроенным release-keystore."
		"$GODOT" --headless --path . --export-release "Android" "$OUT" \
			|| fail "Экспорт release APK не удался."
		APKSIGNER="$(find_apksigner || true)"
		[ -n "$APKSIGNER" ] || fail "Для проверки release APK не найден apksigner из Android build-tools."
		"$APKSIGNER" verify --verbose "$OUT" || fail "APK не прошёл проверку подписи."
		;;
	aab)
		OUT="$OUTPUT_DIR/akiba-release.aab"
		info "Экспорт release AAB с настроенным release-keystore."
		"$GODOT" --headless --path . --export-release "Android" "$OUT" \
			|| fail "Экспорт release AAB не удался."
		JARSIGNER="$(find_jarsigner || true)"
		[ -n "$JARSIGNER" ] || fail "jarsigner не найден; невозможно проверить release AAB."
		"$JARSIGNER" -verify "$OUT" >/dev/null \
			|| fail "AAB не прошёл проверку подписи."
		;;
esac

[ -s "$OUT" ] || fail "Экспорт завершился без выходного файла: $OUT"
info "Готово: $OUT"
ls -lh "$OUT"
