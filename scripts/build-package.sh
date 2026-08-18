#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

UPSTREAM_VERSION="2.9.4"
UPSTREAM_CHECKSUM="cb6fdbdc8884f15d62a616e79face92b08322410fd2d425edc6596ccbf4ba3b0"
UPSTREAM_ARCHIVE="Sparkle-for-Swift-Package-Manager.zip"
UPSTREAM_URL="https://github.com/sparkle-project/Sparkle/releases/download/${UPSTREAM_VERSION}/${UPSTREAM_ARCHIVE}"

DIST_DIR="$PROJECT_DIR/dist"
OUTPUT_ARCHIVE="$DIST_DIR/$UPSTREAM_ARCHIVE"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/sparkle-rootshell.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

download="$WORK_DIR/upstream.zip"
payload="$WORK_DIR/payload"

echo "Downloading Sparkle ${UPSTREAM_VERSION}..."
curl --fail --location --retry 3 --output "$download" "$UPSTREAM_URL"

actual_checksum="$(shasum -a 256 "$download" | awk '{print $1}')"
if [[ "$actual_checksum" != "$UPSTREAM_CHECKSUM" ]]; then
    echo "error: upstream checksum mismatch" >&2
    echo "expected: $UPSTREAM_CHECKSUM" >&2
    echo "actual:   $actual_checksum" >&2
    exit 1
fi

mkdir -p "$payload"
ditto -x -k "$download" "$payload"

xcframework="$payload/Sparkle.xcframework"
plist="$xcframework/Info.plist"
macos_id="macos-arm64_x86_64"
catalyst_id="ios-arm64_x86_64-maccatalyst"
macos_slice="$xcframework/$macos_id"
catalyst_slice="$xcframework/$catalyst_id"

if [[ ! -d "$macos_slice/Sparkle.framework" ]]; then
    echo "error: upstream archive does not contain the expected macOS framework" >&2
    exit 1
fi

ditto "$macos_slice" "$catalyst_slice"

plist_buddy=/usr/libexec/PlistBuddy
"$plist_buddy" -c "Add :AvailableLibraries:1 dict" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:BinaryPath string Sparkle.framework/Versions/B/Sparkle" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:DebugSymbolsPath string dSYMs" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:LibraryIdentifier string $catalyst_id" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:LibraryPath string Sparkle.framework" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:SupportedArchitectures array" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:SupportedArchitectures:0 string arm64" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:SupportedArchitectures:1 string x86_64" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:SupportedPlatform string ios" "$plist"
"$plist_buddy" -c "Add :AvailableLibraries:1:SupportedPlatformVariant string maccatalyst" "$plist"

plutil -lint "$plist"
if ! diff -qr "$macos_slice" "$catalyst_slice" >/dev/null; then
    echo "error: Catalyst selector entry is not byte-identical to the macOS entry" >&2
    exit 1
fi

# Normalize timestamps so rebuilding the same package produces the same ZIP.
find "$payload" -exec touch -h -t 202607010000 {} +

mkdir -p "$DIST_DIR"
rm -f "$OUTPUT_ARCHIVE"
(
    cd "$payload"
    COPYFILE_DISABLE=1 zip -X -y -q -r "$OUTPUT_ARCHIVE" .
)

package_checksum="$(swift package compute-checksum "$OUTPUT_ARCHIVE")"
echo "Created: $OUTPUT_ARCHIVE"
echo "SwiftPM checksum: $package_checksum"
