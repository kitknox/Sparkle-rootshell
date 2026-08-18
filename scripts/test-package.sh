#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
ARCHIVE="$PROJECT_DIR/dist/Sparkle-for-Swift-Package-Manager.zip"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/sparkle-rootshell-test.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

if [[ ! -f "$ARCHIVE" ]]; then
    echo "error: missing $ARCHIVE; run scripts/build-package.sh first" >&2
    exit 1
fi

payload="$WORK_DIR/payload"
mkdir -p "$payload"
ditto -x -k "$ARCHIVE" "$payload"

xcframework="$payload/Sparkle.xcframework"
macos_slice="$xcframework/macos-arm64_x86_64"
catalyst_slice="$xcframework/ios-arm64_x86_64-maccatalyst"
macos_framework="$macos_slice/Sparkle.framework"
catalyst_framework="$catalyst_slice/Sparkle.framework"

plutil -lint "$xcframework/Info.plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :AvailableLibraries:1:SupportedPlatform' "$xcframework/Info.plist")" = "ios"
test "$(/usr/libexec/PlistBuddy -c 'Print :AvailableLibraries:1:SupportedPlatformVariant' "$xcframework/Info.plist")" = "maccatalyst"
diff -qr "$macos_slice" "$catalyst_slice"
codesign --verify --deep --strict "$macos_framework"
codesign --verify --deep --strict "$catalyst_framework"

framework_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$macos_framework/Versions/B/Resources/Info.plist")"
test "$framework_version" = "2.9.4"
lipo "$macos_framework/Sparkle" -verify_arch arm64 x86_64
lipo "$catalyst_framework/Sparkle" -verify_arch arm64 x86_64

expected_checksum="$(sed -n 's/let artifactChecksum = "\([0-9a-f]*\)"/\1/p' "$PROJECT_DIR/Package.swift")"
actual_checksum="$(swift package compute-checksum "$ARCHIVE")"
if [[ -n "$expected_checksum" && "$expected_checksum" != "$actual_checksum" ]]; then
    echo "error: Package.swift checksum does not match the artifact" >&2
    echo "expected: $expected_checksum" >&2
    echo "actual:   $actual_checksum" >&2
    exit 1
fi

probe="$WORK_DIR/probe"
mkdir -p "$probe/Sources/Probe"
ditto "$xcframework" "$probe/Sparkle.xcframework"

cat > "$probe/Package.swift" <<'SWIFT'
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SparkleCatalystProbe",
    platforms: [.iOS(.v18)],
    products: [.executable(name: "Probe", targets: ["Probe"])],
    targets: [
        .binaryTarget(name: "Sparkle", path: "Sparkle.xcframework"),
        .executableTarget(name: "Probe", dependencies: ["Sparkle"]),
    ]
)
SWIFT

cat > "$probe/Sources/Probe/main.swift" <<'SWIFT'
import Sparkle

@MainActor
func createUpdater() -> SPUStandardUpdaterController {
    SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )
}

print("Sparkle Catalyst package probe")
SWIFT

for architecture in arm64 x86_64; do
    cache="$WORK_DIR/module-cache-$architecture"
    scratch="$WORK_DIR/build-$architecture"
    (
        cd "$probe"
        CLANG_MODULE_CACHE_PATH="$cache" \
        SWIFTPM_MODULECACHE_OVERRIDE="$cache" \
        swift build \
            --triple "${architecture}-apple-ios18.0-macabi" \
            --scratch-path "$scratch"
    )
done

"$WORK_DIR/build-arm64/arm64-apple-ios-macabi/debug/Probe"
echo "Sparkle package validation passed"
