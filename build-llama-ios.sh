#!/bin/bash
# ─────────────────────────────────────────────────────────────────────
# build-llama-ios.sh
# Builds llama.cpp (with multimodal/mtmd support) as a static library
# for iOS (arm64) with Metal GPU acceleration.
#
# Usage:
#   cd /path/to/GemmaGarden
#   chmod +x build-llama-ios.sh
#   ./build-llama-ios.sh
#
# What it does:
#   1. Clones llama.cpp (if not already cloned)
#   2. Builds it for iOS arm64 with Metal + multimodal
#   3. Copies the static libraries into llama-ios-output/lib/, where the
#      Xcode project already looks for them
# ─────────────────────────────────────────────────────────────────────

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LLAMA_DIR="$SCRIPT_DIR/llama.cpp"
BUILD_DIR="$SCRIPT_DIR/llama-ios-build"
OUTPUT_DIR="$SCRIPT_DIR/llama-ios-output"

# The llama.cpp version this app was written against (9 April 2026)
LLAMA_COMMIT="c8ac02fa1b9f8a154e110b655f7f7e4907796b0c"

# iOS deployment target
IOS_DEPLOYMENT_TARGET="17.0"
# Architecture
ARCH="arm64"

echo "════════════════════════════════════════════════════════"
echo "  Building llama.cpp for iOS (arm64) with Metal + MTMD"
echo "════════════════════════════════════════════════════════"

# ── Step 1: Clone llama.cpp if needed ─────────────────────────────────
if [ ! -d "$LLAMA_DIR" ]; then
    echo ""
    echo "→ Cloning llama.cpp..."
    git init -q "$LLAMA_DIR"
    git -C "$LLAMA_DIR" fetch -q --depth 1 https://github.com/ggml-org/llama.cpp.git "$LLAMA_COMMIT"
    git -C "$LLAMA_DIR" checkout -q FETCH_HEAD
else
    echo ""
    echo "→ llama.cpp already cloned at $LLAMA_DIR"
fi

# ── Step 2: Build with CMake for iOS ──────────────────────────────────
echo ""
echo "→ Configuring CMake build for iOS..."

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

cmake -S "$LLAMA_DIR" -B "$BUILD_DIR" \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_ARCHITECTURES="$ARCH" \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$IOS_DEPLOYMENT_TARGET" \
    -DCMAKE_OSX_SYSROOT=iphoneos \
    -DCMAKE_BUILD_TYPE=Release \
    -DGGML_METAL=ON \
    -DGGML_METAL_EMBED_LIBRARY=ON \
    -DLLAMA_BUILD_TESTS=OFF \
    -DLLAMA_BUILD_EXAMPLES=OFF \
    -DLLAMA_BUILD_SERVER=OFF \
    -DLLAMA_CURL=OFF \
    -DBUILD_SHARED_LIBS=OFF

echo ""
echo "→ Building (this may take a few minutes)..."

cmake --build "$BUILD_DIR" --config Release -j "$(sysctl -n hw.ncpu)"

# ── Step 3: Collect output ────────────────────────────────────────────
echo ""
echo "→ Collecting libraries and headers..."

rm -rf "$OUTPUT_DIR"
mkdir -p "$OUTPUT_DIR/lib"
mkdir -p "$OUTPUT_DIR/include"

# Copy static libraries
find "$BUILD_DIR" -name "*.a" -exec cp {} "$OUTPUT_DIR/lib/" \;

# Copy Metal library if embedded
find "$BUILD_DIR" -name "*.metallib" -exec cp {} "$OUTPUT_DIR/lib/" \; 2>/dev/null || true

# Copy headers
cp "$LLAMA_DIR/include/llama.h" "$OUTPUT_DIR/include/"
cp "$LLAMA_DIR/ggml/include/ggml.h" "$OUTPUT_DIR/include/"
cp "$LLAMA_DIR/ggml/include/ggml-alloc.h" "$OUTPUT_DIR/include/"
cp "$LLAMA_DIR/ggml/include/ggml-backend.h" "$OUTPUT_DIR/include/"
cp "$LLAMA_DIR/ggml/include/ggml-metal.h" "$OUTPUT_DIR/include/" 2>/dev/null || true

# Copy mtmd (multimodal) headers
cp "$LLAMA_DIR/tools/mtmd/mtmd.h" "$OUTPUT_DIR/include/"
cp "$LLAMA_DIR/tools/mtmd/clip.h" "$OUTPUT_DIR/include/" 2>/dev/null || true

# Copy common headers
cp "$LLAMA_DIR/common/common.h" "$OUTPUT_DIR/include/" 2>/dev/null || true

echo ""
echo "════════════════════════════════════════════════════════"
echo "  BUILD COMPLETE!"
echo "════════════════════════════════════════════════════════"
echo ""
echo "  Output: $OUTPUT_DIR/"
echo ""
echo "  Libraries: $(ls "$OUTPUT_DIR/lib/" | wc -l | tr -d ' ') static libraries"
ls -lh "$OUTPUT_DIR/lib/"
echo ""
echo "  Headers: $(ls "$OUTPUT_DIR/include/" | wc -l | tr -d ' ') header files"
ls "$OUTPUT_DIR/include/"
echo ""
echo "  Next: open GemmaGarden.xcodeproj, pick your team, and run on an iPhone."
echo ""
