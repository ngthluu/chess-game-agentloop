#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="ChessGame.app"
APP_BUNDLE="$ROOT/$APP_NAME"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
EXECUTABLE_NAME="ChessGame"
PRODUCT_NAME="ChessGame"
BUNDLE_IDENTIFIER="com.choscor.ChessGame"
SOURCE_RESOURCES_DIR="$ROOT/Sources/ChessUI/Resources"
MANIFEST="$SOURCE_RESOURCES_DIR/assets-manifest.json"
ENTITLEMENTS="$SOURCE_RESOURCES_DIR/ChessGame.entitlements"
LICENSES_DIR="$SOURCE_RESOURCES_DIR/LICENSES"
OFFLINE_CHECK="$ROOT/Scripts/offline-check.sh"
ICON_NAME="ChessGame"
SMOKE_SECONDS="${CHESSGAME_SMOKE_SECONDS:-3}"

DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: bash Scripts/build-app.sh [--dry-run]

Builds and assembles ChessGame.app for offline macOS use.

--dry-run  Print the planned bundle layout and validate local inputs without
           running a release build, downloading assets, or writing ChessGame.app.
EOF
}

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown argument: $arg" >&2
      usage >&2
      exit 2
      ;;
  esac
done

require_tool() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "error: required tool not found: $1" >&2
    exit 1
  fi
}

manifest_value() {
  local key="$1"
  sed -nE "s/.*\"$key\"[[:space:]]*:[[:space:]]*\"([^\"]+)\".*/\\1/p" "$MANIFEST" | head -n 1
}

stockfish_resource_path() {
  local path
  path="$(manifest_value resourcePath)"
  if [[ -z "$path" ]]; then
    echo "error: could not read stockfish.resourcePath from $MANIFEST" >&2
    exit 1
  fi
  printf '%s\n' "$path"
}

validate_common_inputs() {
  require_tool swift
  require_tool plutil
  require_tool find
  require_tool sed

  [[ -f "$ROOT/Package.swift" ]] || { echo "error: Package.swift not found" >&2; exit 1; }
  [[ -f "$MANIFEST" ]] || { echo "error: asset manifest not found: $MANIFEST" >&2; exit 1; }
  [[ -f "$ENTITLEMENTS" ]] || { echo "error: entitlements not found: $ENTITLEMENTS" >&2; exit 1; }
  [[ -d "$LICENSES_DIR" ]] || { echo "error: licenses directory not found: $LICENSES_DIR" >&2; exit 1; }
  [[ -f "$OFFLINE_CHECK" ]] || { echo "error: offline check not found: $OFFLINE_CHECK" >&2; exit 1; }
}

print_plan() {
  local stockfish_path="$1"
  local stockfish_source="$SOURCE_RESOURCES_DIR/$stockfish_path"

  cat <<EOF
ChessGame.app packaging plan:
  root: $ROOT
  release build:
    command: swift build -c release
    product: <swift build --show-bin-path>/ChessGame
    resource bundles: <swift build --show-bin-path>/*.bundle
  bundle:
    $APP_NAME/
      Contents/
        Info.plist
        MacOS/
          ChessGame
        Resources/
          ChessGame.icns
          ChessGame.entitlements
          LICENSES/
          stockfish
          *.bundle (with redundant stockfish stripped)
      ChessGame_ChessUI.bundle (with redundant stockfish stripped)

Runtime resolution:
  SwiftPM .module assets: $APP_NAME/ChessGame_ChessUI.bundle
  Bundle.main resources: $APP_NAME/Contents/Resources
  Stockfish source: $stockfish_source
  Stockfish discovery targets:
    $APP_NAME/Contents/Resources/stockfish
  SwiftPM resource-bundle copies:
    copied to $APP_NAME/ and $APP_NAME/Contents/Resources/
    redundant stockfish and stockfish.source.sha256 stripped from each copy
EOF

  if [[ -x "$stockfish_source" ]]; then
    echo "  Stockfish input: present and executable"
  elif [[ -f "$stockfish_source" ]]; then
    echo "  Stockfish input: present; build-app.sh will chmod the bundled copy"
  else
    echo "  Stockfish input: missing; run 'bash Scripts/fetch-assets.sh' before a full build"
  fi
}

write_info_plist() {
  mkdir -p "$CONTENTS_DIR"
  cat >"$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>$EXECUTABLE_NAME</string>
  <key>CFBundleIconFile</key>
  <string>$ICON_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_IDENTIFIER</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Chess</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF
  plutil -lint "$CONTENTS_DIR/Info.plist" >/dev/null
}

generate_icon() {
  require_tool iconutil

  local iconset="$RESOURCES_DIR/$ICON_NAME.iconset"
  local icns="$RESOURCES_DIR/$ICON_NAME.icns"
  rm -rf "$iconset"
  mkdir -p "$iconset"

  swift - "$iconset" <<'SWIFT'
import AppKit
import Foundation

let iconset = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let entries: [(Int, Int, String)] = [
    (16, 1, "icon_16x16.png"),
    (16, 2, "icon_16x16@2x.png"),
    (32, 1, "icon_32x32.png"),
    (32, 2, "icon_32x32@2x.png"),
    (128, 1, "icon_128x128.png"),
    (128, 2, "icon_128x128@2x.png"),
    (256, 1, "icon_256x256.png"),
    (256, 2, "icon_256x256@2x.png"),
    (512, 1, "icon_512x512.png"),
    (512, 2, "icon_512x512@2x.png"),
]

func drawIcon(pixels: Int, to url: URL) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "ChessGameIcon", code: 1)
    }

    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let bounds = NSRect(x: 0, y: 0, width: pixels, height: pixels)
    NSColor(red: 0.12, green: 0.15, blue: 0.13, alpha: 1).setFill()
    bounds.fill()

    let inset = CGFloat(pixels) * 0.12
    let board = bounds.insetBy(dx: inset, dy: inset)
    let radius = CGFloat(pixels) * 0.055
    let clip = NSBezierPath(roundedRect: board, xRadius: radius, yRadius: radius)
    clip.addClip()

    let light = NSColor(red: 0.93, green: 0.88, blue: 0.74, alpha: 1)
    let dark = NSColor(red: 0.46, green: 0.63, blue: 0.31, alpha: 1)
    let cell = board.width / 4
    for rank in 0..<4 {
        for file in 0..<4 {
            ((rank + file).isMultiple(of: 2) ? light : dark).setFill()
            NSRect(
                x: board.minX + CGFloat(file) * cell,
                y: board.minY + CGFloat(rank) * cell,
                width: cell,
                height: cell
            ).fill()
        }
    }

    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "ChessGameIcon", code: 2)
    }
    try data.write(to: url)
}

for (points, scale, name) in entries {
    try drawIcon(pixels: points * scale, to: iconset.appendingPathComponent(name))
}
SWIFT

  iconutil -c icns "$iconset" -o "$icns"
  rm -rf "$iconset"
}

copy_resource_bundles() {
  local bin_dir="$1"
  local bundle_count=0

  while IFS= read -r -d '' bundle; do
    local name
    name="$(basename "$bundle")"
    rm -rf "$APP_BUNDLE/$name" "$RESOURCES_DIR/$name"
    cp -R "$bundle" "$APP_BUNDLE/$name"
    cp -R "$bundle" "$RESOURCES_DIR/$name"
    rm -f "$APP_BUNDLE/$name/stockfish" "$APP_BUNDLE/$name/stockfish.source.sha256"
    rm -f "$RESOURCES_DIR/$name/stockfish" "$RESOURCES_DIR/$name/stockfish.source.sha256"
    bundle_count=$((bundle_count + 1))
  done < <(find "$bin_dir" -maxdepth 1 -type d -name '*.bundle' -print0)

  if [[ "$bundle_count" -eq 0 ]]; then
    echo "error: no SwiftPM resource bundles found in $bin_dir" >&2
    exit 1
  fi
}

copy_stockfish() {
  local stockfish_path="$1"
  local stockfish_source="$SOURCE_RESOURCES_DIR/$stockfish_path"

  if [[ ! -f "$stockfish_source" ]]; then
    echo "error: Stockfish binary not found at $stockfish_source" >&2
    echo "       run: bash Scripts/fetch-assets.sh" >&2
    exit 1
  fi

  install -m 755 "$stockfish_source" "$RESOURCES_DIR/stockfish"
}

validate_stockfish() {
  local stockfish_path="$1"
  local stockfish_source="$SOURCE_RESOURCES_DIR/$stockfish_path"

  if [[ ! -f "$stockfish_source" ]]; then
    echo "error: Stockfish binary not found at $stockfish_source" >&2
    echo "       run: bash Scripts/fetch-assets.sh" >&2
    exit 1
  fi
}

copy_metadata() {
  cp "$ENTITLEMENTS" "$RESOURCES_DIR/ChessGame.entitlements"
  rm -rf "$RESOURCES_DIR/LICENSES"
  cp -R "$LICENSES_DIR" "$RESOURCES_DIR/LICENSES"
}

codesign_bundle() {
  if ! command -v codesign >/dev/null 2>&1; then
    echo "warning: codesign not found; bundle is unsigned" >&2
    return
  fi

  while IFS= read -r -d '' executable; do
    if [[ "$executable" != "$MACOS_DIR/$EXECUTABLE_NAME" ]]; then
      codesign --force --sign - --timestamp=none "$executable" >/dev/null 2>&1
    fi
  done < <(find "$APP_BUNDLE" -type f -perm -111 -print0)

  if ! codesign --force --sign - --timestamp=none --entitlements "$ENTITLEMENTS" "$APP_BUNDLE" >/dev/null 2>&1; then
    echo "warning: app-level ad-hoc codesign skipped; SwiftPM .module resources require a root bundle copy" >&2
  fi
}

smoke_check() {
  local executable="$MACOS_DIR/$EXECUTABLE_NAME"
  local log_file
  log_file="$(mktemp "${TMPDIR:-/tmp}/chessgame-smoke.XXXXXX.log")"

  "$executable" >"$log_file" 2>&1 &
  local pid=$!
  sleep "$SMOKE_SECONDS"

  if kill -0 "$pid" >/dev/null 2>&1; then
    kill "$pid" >/dev/null 2>&1 || true
    wait "$pid" >/dev/null 2>&1 || true
    rm -f "$log_file"
    echo "smoke-check: OK - $executable launched and stayed running for ${SMOKE_SECONDS}s"
    return
  fi

  local status=0
  wait "$pid" || status=$?
  echo "error: smoke-check failed; $executable exited with status $status" >&2
  if [[ -s "$log_file" ]]; then
    sed -n '1,80p' "$log_file" >&2
  fi
  rm -f "$log_file"
  exit 1
}

validate_common_inputs
STOCKFISH_PATH="$(stockfish_resource_path)"

if [[ "$DRY_RUN" -eq 1 ]]; then
  print_plan "$STOCKFISH_PATH"
  echo "DRY RUN OK"
  exit 0
fi

require_tool install
require_tool cp
require_tool rm
require_tool mkdir
require_tool mktemp

validate_stockfish "$STOCKFISH_PATH"

echo "Running release build..."
cd "$ROOT"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
EXECUTABLE="$BIN_DIR/$PRODUCT_NAME"
if [[ ! -x "$EXECUTABLE" ]]; then
  echo "error: release executable not found: $EXECUTABLE" >&2
  exit 1
fi

echo "Assembling $APP_NAME..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
install -m 755 "$EXECUTABLE" "$MACOS_DIR/$EXECUTABLE_NAME"
copy_resource_bundles "$BIN_DIR"
copy_stockfish "$STOCKFISH_PATH"
copy_metadata
write_info_plist
generate_icon

echo "Running offline packaging gate..."
bash "$OFFLINE_CHECK"

codesign_bundle
smoke_check

echo "Built: $APP_BUNDLE"
