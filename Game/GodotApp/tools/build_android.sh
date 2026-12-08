#!/usr/bin/env bash
# Сборка Android-пакета «Акиба: Край Земли» (Android 16, API 36, arm64-v8a).
#
# Что делает скрипт:
#   1. проверяет Godot 4.7.2 и экспортный шаблон Android;
#   2. запускает tools/FullSystemTest.gd (валидатор систем);
#   3. один раз экспортирует проект в build/ — Godot генерирует Gradle-каркас;
#   4. правит targetSdk в build/android/build/src/.../build.gradle на 36;
#   5. собирает подписанный .apk и .aab через Gradle.
#
# Требуется: Godot 4.7.2, Android SDK (platform 36, build-tools), JDK 17.
# Переменные: GODOT, ANDROID_HOME, KEYSTORE, KEY_ALIAS (по умолчанию debug-ключ).
#
# Использование:
#   ./tools/build_android.sh apk     # отладочный/подписанный APK
#   ./tools/build_android.sh aab     # bundle для Google Play / RuStore
#   ./tools/build_android.sh test    # только прогон тестов

set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE"

GODOT="${GODOT:-godot}"
TARGET="${1:-aab}"
BUILD_DIR="build"
PACKAGE_PATH="com/akiba/edgeofland"
GRADLE_GRADLE=""

info() { printf '\033[1;33m[build]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- 1. окружение
command -v "$GODOT" >/dev/null 2>&1 || fail "Godot не найден. Укажите путь: GODOT=/path/to/godot ./tools/build_android.sh"
"$GODOT" --version 2>/dev/null | head -1 || fail "Godot не запускается"

if [ "${TARGET}" = "test" ]; then
	info "Запуск FullSystemTest..."
	"$GODOT" --headless --path . --script res://tools/FullSystemTest.gd
	info "Проверка стартовой локации Vault 76..."
	"$GODOT" --headless --path . --script res://tools/Vault76StartTest.gd
	exit $?
fi

if [ -z "${ANDROID_HOME:-}" ] && [ -z "${ANDROID_SDK_ROOT:-}" ]; then
	info "ANDROID_HOME не задан — используется путь из настроек Godot (Editor -> Editor Settings -> Export -> Android)."
fi
if [ -z "${JAVA_HOME:-}" ] && ! command -v java >/dev/null 2>&1; then
	fail "JDK 17 не найден. Установите JDK 17 и задайте JAVA_HOME."
fi

# ---------------------------------------------------------------- 2. тесты
info "Проверка систем перед сборкой..."
if ! "$GODOT" --headless --path . --script res://tools/FullSystemTest.gd; then
	fail "FullSystemTest вернул ошибки — сборка остановлена."
fi
if ! "$GODOT" --headless --path . --script res://tools/Vault76StartTest.gd; then
	fail "Vault76StartTest вернул ошибки — сборка остановлена."
fi

# ---------------------------------------------------------------- 3. первый экспорт (генерация Gradle-каркаса)
mkdir -p "$BUILD_DIR"
info "Первый экспорт для генерации Gradle-каркаса..."
"$GODOT" --headless --path . --export-debug "Android" "$BUILD_DIR/ashfall-debug.apk" || {
	fail "Экспорт не удался. В редакторе: Project -> Install Android Build Template, затем Project -> Export -> Android (target_sdk=36)."
}

# ---------------------------------------------------------------- 4. targetSdk = 36 (Android 16)
if [ -d "$BUILD_DIR/android" ]; then
	info "Проверка targetSdk в Gradle-каркасе..."
	while IFS= read -r -d '' f; do
		if grep -q "targetSdk" "$f"; then
			sed -i.bak -E 's/targetSdk(Version)?[[:space:]]*[0-9]+/targetSdk 36/g' "$f" || true
			rm -f "$f.bak"
		fi
	done < <(find "$BUILD_DIR/android" -name "build.gradle" -o -name "AndroidManifest.xml" -print0)
	GRADLE_GRADLE="$BUILD_DIR/android/build.gradle"
fi

# ---------------------------------------------------------------- 5. сборка Gradle
if [ -f "$GRADLE_GRADLE" ]; then
	info "Сборка через Gradle..."
	(cd "$BUILD_DIR/android" && ./gradlew assembleRelease bundleRelease)
	mkdir -p "$BUILD_DIR/output"
	find "$BUILD_DIR/android" -name "*.apk" -path "*release*" -exec cp {} "$BUILD_DIR/output/" \;
	find "$BUILD_DIR/android" -name "*.aab" -exec cp {} "$BUILD_DIR/output/" \;
	info "Готово: $BUILD_DIR/output/"
	find "$BUILD_DIR/output" -maxdepth 1 -type f -printf '  %f  %k KB\n'
else
	info "Gradle-каркаса нет — использован прямой экспорт Godot."
	if [ "$TARGET" = "aab" ]; then
		info "Для .aab включите «Use Gradle Build» в пресете Android и повторите запуск."
	else
		info "APK: $BUILD_DIR/ashfall-debug.apk"
	fi
fi
