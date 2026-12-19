#!/bin/bash
# macOS build workflow for bypass-x
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "[==] bypass-x macOS Build Workflow"
echo "[==] SDK: $(xcrun --sdk iphoneos --show-sdk-path)"
echo "[==] Arch: $(uname -m)"
echo ""

# ── Step 1: Verify JRMemory framework ────────────────────────
if [ ! -d "JRMemory.framework" ]; then
    echo "[ERR] JRMemory.framework not found in project root"
    echo "    Place JRMemory.framework here before building."
    exit 1
fi
echo "[OK] JRMemory.framework found"

# ── Step 2: Configure CMake ──────────────────────────────────
BUILD_DIR="$SCRIPT_DIR/build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

cd "$BUILD_DIR"

cmake .. \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_ARCHITECTURES="arm64" \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="15.0" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_OSX_SYSROOT="$(xcrun --sdk iphoneos --show-sdk-path)" \
    2>&1

echo "[OK] CMake configured"

# ── Step 3: Build ────────────────────────────────────────────
cmake --build . -j"$(sysctl -n hw.ncpu)" 2>&1

echo "[OK] Build complete"
echo "[==] Output: $BUILD_DIR/libbypass-x.dylib"

# ── Step 3b: Copy artifacts ──────────────────────────────────
cp "$BUILD_DIR/libbypass-x.dylib" "$SCRIPT_DIR/build/" 2>/dev/null || true

echo "[==] Done."
