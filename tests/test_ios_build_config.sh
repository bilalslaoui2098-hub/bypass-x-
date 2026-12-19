#!/bin/bash
# Regression test: the build must target the iOS SDK, not macOS.
# UIKit is only in the iPhoneOS SDK, so a macOS build fails with
# "'UIKit/UIKit.h' file not found".
set -e

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CMAKE_FILE="$ROOT/CMakeLists.txt"
WORKFLOW_FILE="$ROOT/.github/workflows/build.yml"
BUILD_SCRIPT="$ROOT/build_macos.sh"

fail() {
    echo "FAIL: $1"
    exit 1
}

# CMakeLists.txt
grep -q 'CMAKE_SYSTEM_NAME iOS' "$CMAKE_FILE" || fail "CMakeLists.txt does not set CMAKE_SYSTEM_NAME iOS"
grep -q -- '--sdk iphoneos' "$CMAKE_FILE" || fail "CMakeLists.txt does not select the iphoneos SDK"
grep -q 'UIKit' "$CMAKE_FILE" || fail "CMakeLists.txt does not link UIKit"
grep -q 'CMAKE_OSX_ARCHITECTURES "arm64"' "$CMAKE_FILE" || fail "CMakeLists.txt is not arm64-only"
grep -q 'dynamic_lookup' "$CMAKE_FILE" || fail "CMakeLists.txt does not allow runtime hook symbols"
grep -q 'LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}"' "$CMAKE_FILE" || fail "CMakeLists.txt does not output build/libbypass-x.dylib"
grep -qF '${JRMEMORY_FRAMEWORK}/JRMemory' "$CMAKE_FILE" || fail "CMakeLists.txt does not link the JRMemory archive"
grep -qF '"${JRMEMORY_LIBRARY}"' "$CMAKE_FILE" || fail "CMakeLists.txt does not pass the JRMemory archive to the linker"

# iOS settings must come before project(), or CMake configures for macOS.
system_line=$(grep -n 'set(CMAKE_SYSTEM_NAME iOS)' "$CMAKE_FILE" | cut -d: -f1)
project_line=$(grep -n '^project(' "$CMAKE_FILE" | cut -d: -f1)
if [ -z "$system_line" ] || [ -z "$project_line" ] || [ "$system_line" -gt "$project_line" ]; then
    fail "CMakeLists.txt sets CMAKE_SYSTEM_NAME after project()"
fi

if grep -q 'macosx' "$CMAKE_FILE"; then fail "CMakeLists.txt still references the macosx SDK"; fi
if grep -q 'AppKit' "$CMAKE_FILE"; then fail "CMakeLists.txt still links AppKit"; fi

# GitHub Actions workflow
grep -q -- '--sdk iphoneos' "$WORKFLOW_FILE" || fail "workflow does not select the iphoneos SDK"
grep -q 'CMAKE_SYSTEM_NAME=iOS' "$WORKFLOW_FILE" || fail "workflow does not set CMAKE_SYSTEM_NAME=iOS"
grep -q 'tests/test_ios_build_config.sh' "$WORKFLOW_FILE" || fail "workflow does not run this test"
if grep -q 'macosx' "$WORKFLOW_FILE"; then fail "workflow still references the macosx SDK"; fi

# Local build script
grep -q -- '--sdk iphoneos' "$BUILD_SCRIPT" || fail "build script does not select the iphoneos SDK"
if grep -q 'macosx' "$BUILD_SCRIPT"; then fail "build script still references the macosx SDK"; fi

# JailbreakDetection.m uses UIKit, dyld and objc runtime functions.
JB_FILE="$ROOT/Esp/JailbreakDetection.m"
for header in '<UIKit/UIKit.h>' '<objc/runtime.h>' '<mach-o/dyld.h>' '<string.h>'; do
    grep -qF "#import $header" "$JB_FILE" || fail "JailbreakDetection.m does not import $header"
done

echo "PASS: build config targets iOS with UIKit"
