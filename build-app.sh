#!/bin/bash
set -e

# ─── Configuration ───────────────────────────────────────────────
APP_NAME="WhisperApp"
BUNDLE_NAME="Whisper Dictation.app"
BUILD_DIR=".build/arm64-apple-macosx/release"
OUTPUT_DIR="build"

echo "🔨 Building in Release mode..."
swift build -c release

echo "📦 Creating app bundle..."
# Clean previous build
rm -rf "${OUTPUT_DIR}/${BUNDLE_NAME}"

# Create .app structure
mkdir -p "${OUTPUT_DIR}/${BUNDLE_NAME}/Contents/MacOS"
mkdir -p "${OUTPUT_DIR}/${BUNDLE_NAME}/Contents/Resources"

# Copy Info.plist
cp Info.plist "${OUTPUT_DIR}/${BUNDLE_NAME}/Contents/"

# Copy executable
cp "${BUILD_DIR}/${APP_NAME}" "${OUTPUT_DIR}/${BUNDLE_NAME}/Contents/MacOS/"

# Copy resource bundle (contains the Whisper model)
if [ -d "${BUILD_DIR}/${APP_NAME}_WhisperApp.bundle" ]; then
    cp -R "${BUILD_DIR}/${APP_NAME}_WhisperApp.bundle" "${OUTPUT_DIR}/${BUNDLE_NAME}/Contents/Resources/"
    echo "  ✅ Model bundle copied"
fi

# Ad-hoc code sign (required on Apple Silicon)
echo "🔏 Code signing..."
codesign --force --deep --sign - "${OUTPUT_DIR}/${BUNDLE_NAME}"

echo ""
echo "✅ Built successfully!"
echo "📍 Location: ${OUTPUT_DIR}/${BUNDLE_NAME}"
echo ""
echo "To install, run:"
echo "  cp -R \"${OUTPUT_DIR}/${BUNDLE_NAME}\" /Applications/"
echo ""
echo "To launch:"
echo "  open \"/Applications/${BUNDLE_NAME}\""
echo ""
echo "💡 On first launch, grant Accessibility and Microphone permissions"
echo "   in System Settings → Privacy & Security."
