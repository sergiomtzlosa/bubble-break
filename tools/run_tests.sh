#!/bin/bash
# Builds Bubble Break and runs the in-app UI test suite (`--uitest`).
# Exits 0 only when every check passes.
set -uo pipefail

cd "$(dirname "$0")/.."
BIN="./build/Build/Products/Debug/BubbleBreak.app/Contents/MacOS/BubbleBreak"

for tool in xcodegen xcodebuild; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "error: $tool is required (xcodegen: brew install xcodegen)" >&2
        exit 2
    fi
done

echo "== Generating project =="
xcodegen generate >/dev/null || { echo "xcodegen generate failed" >&2; exit 2; }

echo "== Building (Debug) =="
BUILD_LOG="$(mktemp -t bubblebreak-build)"
xcodebuild -project BubbleBreak.xcodeproj -scheme BubbleBreak -configuration Debug \
    -derivedDataPath build CODE_SIGNING_ALLOWED=NO build >"$BUILD_LOG" 2>&1
BUILD_STATUS=$?
if [ $BUILD_STATUS -ne 0 ] || ! grep -q "BUILD SUCCEEDED" "$BUILD_LOG"; then
    grep -E "error:|BUILD FAILED|ld: " "$BUILD_LOG" | tail -20 >&2
    rm -f "$BUILD_LOG"
    echo "Build failed." >&2
    exit 1
fi
# Surface compiler warnings (ignoring the harmless CoreAudioTypes auto-link note).
grep -E "^/.*warning:" "$BUILD_LOG" | grep -v "CoreAudioTypes" || true
rm -f "$BUILD_LOG"

if [ ! -x "$BIN" ]; then
    echo "error: built binary not found at $BIN" >&2
    exit 1
fi

# Make sure a previous run isn't holding the audio device.
pkill -x BubbleBreak 2>/dev/null || true

echo "== Running UI tests =="
ERR_LOG="$(mktemp -t bubblebreak-uitest-err)"
"$BIN" --uitest 2>"$ERR_LOG"
CODE=$?
if [ $CODE -ne 0 ]; then
    echo "--- stderr (tail) ---" >&2
    tail -n 12 "$ERR_LOG" >&2
fi
rm -f "$ERR_LOG"

if [ $CODE -eq 0 ]; then
    echo "RESULT: UI tests passed."
else
    echo "RESULT: UI tests FAILED (exit $CODE)." >&2
fi
exit $CODE
