#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RESOURCES_DIR="$ROOT/Sources/ChessUI/Resources"
ENGINE_DIR="$RESOURCES_DIR/Engine"
PIECES_DIR="$RESOURCES_DIR/Pieces/cburnett"
SOUNDS_DIR="$RESOURCES_DIR/Sounds/standard"
LICENSES_DIR="$RESOURCES_DIR/LICENSES"
MANIFEST="$RESOURCES_DIR/assets-manifest.json"

STOCKFISH_VERSION="18"
STOCKFISH_ARCHIVE="stockfish-macos-m1-apple-silicon.tar"
STOCKFISH_URL="https://github.com/official-stockfish/Stockfish/releases/download/sf_18/${STOCKFISH_ARCHIVE}"
STOCKFISH_SHA256="4d77c4aa3ad9bd1ea8111f2ac5a4620fe7ebf998d6893bf828d49ccd579c8cb0"
STOCKFISH_BINARY_SHA256="bc0cac905ecdf2147fe22055c733bcd999b1e3f7c399fbaf7fb9055786563590"
STOCKFISH_DEST="$ENGINE_DIR/stockfish"
STOCKFISH_MARKER="$ENGINE_DIR/stockfish.source.sha256"

PIECE_SOURCE_BASE="https://raw.githubusercontent.com/lichess-org/lila/master/public/piece/cburnett"
SOUND_SOURCE_BASE="https://raw.githubusercontent.com/lichess-org/lila/master/public/sound/standard"

usage() {
  cat <<'EOF'
Usage: bash Scripts/fetch-assets.sh [--dry-run]

Downloads and verifies:
  - Stockfish 18 macOS Apple Silicon binary archive
  - cburnett chess SVG pieces
  - standard move/capture sounds

--dry-run validates source URLs and prints planned files/checksums without
downloading the large Stockfish archive.
EOF
}

DRY_RUN=0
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

sha256_file() {
  shasum -a 256 "$1" | awk '{print $1}'
}

check_url() {
  local url="$1"
  curl --fail --silent --show-error --location --head "$url" >/dev/null
}

verify_file() {
  local file="$1"
  local expected="$2"
  local actual
  actual="$(sha256_file "$file")"
  if [[ "$actual" != "$expected" ]]; then
    echo "error: checksum mismatch for $file" >&2
    echo "       expected: $expected" >&2
    echo "       actual:   $actual" >&2
    exit 1
  fi
}

download_verified() {
  local url="$1"
  local destination="$2"
  local expected_sha="$3"
  local tmp
  tmp="$(mktemp "${destination}.download.XXXXXX")"
  trap 'rm -f "$tmp"' RETURN

  curl --fail --location --show-error --output "$tmp" "$url"
  verify_file "$tmp" "$expected_sha"
  mv "$tmp" "$destination"
  trap - RETURN
}

ASSETS=(
  "piece|bB|Pieces/cburnett/bB.svg|$PIECE_SOURCE_BASE/bB.svg|77e9debfa5cb8052a096affd49d5d4d842313ccd5194d5a85e38b8a7831885bf"
  "piece|bK|Pieces/cburnett/bK.svg|$PIECE_SOURCE_BASE/bK.svg|b83f0a15002eefcd30137d17042894f2ed821f6a85bd6eb41b5c85ce733359ed"
  "piece|bN|Pieces/cburnett/bN.svg|$PIECE_SOURCE_BASE/bN.svg|28c70309f34653625d8d1aa40b82387a5aa3a68cd55dbacee438a3d0c74269ea"
  "piece|bP|Pieces/cburnett/bP.svg|$PIECE_SOURCE_BASE/bP.svg|09539f32260765e6626c4653978aeeb166c7107854a03de37cd23c77f5ec6e6a"
  "piece|bQ|Pieces/cburnett/bQ.svg|$PIECE_SOURCE_BASE/bQ.svg|b60573d7b225da00537368c9e20ff8d725f4edf3d5e3f93ce87e7d119aae8922"
  "piece|bR|Pieces/cburnett/bR.svg|$PIECE_SOURCE_BASE/bR.svg|7b4fa825748a9f9a19580353b4a57f57ed66b829f6aecd745d9e9752991dc843"
  "piece|wB|Pieces/cburnett/wB.svg|$PIECE_SOURCE_BASE/wB.svg|b7d1a118f4cfa74190ebf7f68dd88f4020072821e2c49236b0796766b34e159d"
  "piece|wK|Pieces/cburnett/wK.svg|$PIECE_SOURCE_BASE/wK.svg|6a015951fb9ec986212164038e03008ae36d3438c2d4550d3ec1da76b172fa04"
  "piece|wN|Pieces/cburnett/wN.svg|$PIECE_SOURCE_BASE/wN.svg|ef4cde0a7b40914c436b8966767cbfa960a6a4ed2d3bfbe9aa9986a9214cb8e0"
  "piece|wP|Pieces/cburnett/wP.svg|$PIECE_SOURCE_BASE/wP.svg|0596b7ce6f71517800b5103f4ab0370d479e6d66e69c1411f27490d20772e8d6"
  "piece|wQ|Pieces/cburnett/wQ.svg|$PIECE_SOURCE_BASE/wQ.svg|c3dc7fceb7ac157dda1fbcafbc2fcc58911a0a392cb671cbe50dbd4ea099e6c0"
  "piece|wR|Pieces/cburnett/wR.svg|$PIECE_SOURCE_BASE/wR.svg|53013fc8920647f3f3d0509f22ca16a67a8f320e6a6a55f2f05b30b9940566d9"
  "sound|move|Sounds/standard/move.mp3|$SOUND_SOURCE_BASE/Move.mp3|3dd52fa3657d876cf40194d2005eddef3364e3b65bc0c508288529ae7bde8485"
  "sound|capture|Sounds/standard/capture.mp3|$SOUND_SOURCE_BASE/Capture.mp3|60c4c6066989a85089c68d8ea43a084044e2a2fa9b20ab786690b8e1f9e9205b"
)

print_plan() {
  echo "Asset fetch plan:"
  echo "  Stockfish archive:"
  echo "    url: $STOCKFISH_URL"
  echo "    archive sha256: $STOCKFISH_SHA256"
  echo "    binary sha256:  $STOCKFISH_BINARY_SHA256"
  echo "    installs: Sources/ChessUI/Resources/Engine/stockfish"
  echo "  Asset files:"
  local entry kind name relative_path url sha
  for entry in "${ASSETS[@]}"; do
    IFS='|' read -r kind name relative_path url sha <<<"$entry"
    echo "    Sources/ChessUI/Resources/$relative_path"
    echo "      source: $url"
    echo "      sha256: $sha"
  done
  echo "  Metadata:"
  echo "    Sources/ChessUI/Resources/assets-manifest.json"
  echo "    Sources/ChessUI/Resources/LICENSES/ASSETS.md"
}

write_manifest() {
  mkdir -p "$RESOURCES_DIR"
  cat >"$MANIFEST" <<EOF
{
  "stockfish": {
    "version": "$STOCKFISH_VERSION",
    "resourcePath": "Engine/stockfish",
    "sourceArchive": "$STOCKFISH_URL",
    "sourceArchiveSHA256": "$STOCKFISH_SHA256",
    "binarySHA256": "$STOCKFISH_BINARY_SHA256"
  },
  "pieces": {
    "set": "cburnett",
    "license": "GPL-2.0-or-later",
    "basePath": "Pieces/cburnett",
    "files": ["bB.svg", "bK.svg", "bN.svg", "bP.svg", "bQ.svg", "bR.svg", "wB.svg", "wK.svg", "wN.svg", "wP.svg", "wQ.svg", "wR.svg"]
  },
  "sounds": {
    "set": "lichess-standard",
    "license": "AGPL-3.0-or-later",
    "basePath": "Sounds/standard",
    "move": "move.mp3",
    "capture": "capture.mp3"
  }
}
EOF
}

write_licenses() {
  mkdir -p "$LICENSES_DIR"
  cat >"$LICENSES_DIR/ASSETS.md" <<'EOF'
# Asset Licenses

This directory is populated by `Scripts/fetch-assets.sh`.

## Stockfish

- Asset: `Engine/stockfish`
- Source: https://github.com/official-stockfish/Stockfish/releases/tag/sf_18
- Download: `stockfish-macos-m1-apple-silicon.tar`
- License: GNU General Public License v3.0
- Notes: the script verifies both the official release archive SHA-256 and the
  extracted binary SHA-256 before installing.

## Chess Pieces

- Assets: `Pieces/cburnett/*.svg`
- Source: https://github.com/lichess-org/lila/tree/master/public/piece/cburnett
- Author: Colin M.L. Burnett
- License: GPL-2.0-or-later, as listed in Lichess `COPYING.md`

## Sounds

- Assets: `Sounds/standard/move.mp3`, `Sounds/standard/capture.mp3`
- Source: https://github.com/lichess-org/lila/tree/master/public/sound/standard
- License: AGPL-3.0-or-later unless otherwise stated by Lichess `COPYING.md`
EOF
}

fetch_stockfish() {
  mkdir -p "$ENGINE_DIR"
  if [[ -f "$STOCKFISH_DEST" && -f "$STOCKFISH_MARKER" ]] &&
     [[ "$(cat "$STOCKFISH_MARKER")" == "$STOCKFISH_SHA256" ]]; then
    verify_file "$STOCKFISH_DEST" "$STOCKFISH_BINARY_SHA256"
    echo "ok: Stockfish already installed at $STOCKFISH_DEST"
    return
  fi

  local tmp archive extract_dir binary
  tmp="$(mktemp -d)"
  archive="$tmp/$STOCKFISH_ARCHIVE"
  extract_dir="$tmp/extract"
  mkdir -p "$extract_dir"
  trap 'rm -rf "$tmp"' RETURN

  echo "downloading: $STOCKFISH_URL"
  curl --fail --location --show-error --output "$archive" "$STOCKFISH_URL"
  verify_file "$archive" "$STOCKFISH_SHA256"

  tar -xf "$archive" -C "$extract_dir"
  binary="$(find "$extract_dir" -type f -name 'stockfish*' -perm -111 | head -n 1)"
  if [[ -z "$binary" ]]; then
    binary="$(find "$extract_dir" -type f -name 'stockfish*' | head -n 1)"
  fi
  if [[ -z "$binary" ]]; then
    echo "error: no Stockfish binary found in $STOCKFISH_ARCHIVE" >&2
    exit 1
  fi

  verify_file "$binary" "$STOCKFISH_BINARY_SHA256"
  install -m 755 "$binary" "$STOCKFISH_DEST"
  printf '%s' "$STOCKFISH_SHA256" >"$STOCKFISH_MARKER"
  echo "installed: $STOCKFISH_DEST"
  trap - RETURN
  rm -rf "$tmp"
}

fetch_assets() {
  mkdir -p "$PIECES_DIR" "$SOUNDS_DIR"
  local entry kind name relative_path url sha destination
  for entry in "${ASSETS[@]}"; do
    IFS='|' read -r kind name relative_path url sha <<<"$entry"
    destination="$RESOURCES_DIR/$relative_path"
    if [[ -f "$destination" ]]; then
      verify_file "$destination" "$sha"
      echo "ok: $relative_path"
      continue
    fi
    echo "downloading: $relative_path"
    download_verified "$url" "$destination" "$sha"
  done
}

dry_run() {
  print_plan
  echo
  echo "Validating source URLs..."
  check_url "$STOCKFISH_URL"
  local entry kind name relative_path url sha
  for entry in "${ASSETS[@]}"; do
    IFS='|' read -r kind name relative_path url sha <<<"$entry"
    check_url "$url"
  done
  echo "DRY RUN OK"
}

require_tool curl
require_tool shasum
require_tool awk
require_tool tar
require_tool find
require_tool install

if [[ "$DRY_RUN" -eq 1 ]]; then
  dry_run
  exit 0
fi

fetch_stockfish
fetch_assets
write_manifest
write_licenses
echo "ASSETS OK"
