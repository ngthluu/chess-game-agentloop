#!/usr/bin/env bash
#
# Verifies the offline asset and engine load inputs for ChessGame.
# This is a static, no-network diagnostic: it reads the bundled asset manifest,
# checks local piece/sound files, and validates the local Stockfish UCI binary.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RESOURCES_DIR="$ROOT_DIR/Sources/ChessUI/Resources"
MANIFEST="$RESOURCES_DIR/assets-manifest.json"
QUIET=false

usage() {
    echo "usage: bash Scripts/verify-assets.sh [--quiet]"
}

for arg in "$@"; do
    case "$arg" in
        --quiet|-q)
            QUIET=true
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            usage >&2
            exit 2
            ;;
    esac
done

pass_count=0
warn_count=0
fail_count=0
required_fail_count=0

report() {
    local status="$1"
    local message="$2"
    case "$status" in
        PASS)
            pass_count=$((pass_count + 1))
            if [[ "$QUIET" != true ]]; then
                printf 'PASS %s\n' "$message"
            fi
            ;;
        WARN)
            warn_count=$((warn_count + 1))
            printf 'WARN %s\n' "$message"
            ;;
        FAIL)
            fail_count=$((fail_count + 1))
            printf 'FAIL %s\n' "$message"
            ;;
    esac
}

fail_required() {
    required_fail_count=$((required_fail_count + 1))
    report FAIL "$1"
}

manifest_query() {
    local query="$1"
    python3 - "$MANIFEST" "$query" <<'PY'
import json
import sys

manifest_path, query = sys.argv[1], sys.argv[2]
with open(manifest_path, "r", encoding="utf-8") as handle:
    value = json.load(handle)

for part in query.split("."):
    value = value[part]

if isinstance(value, list):
    for item in value:
        print(item)
elif isinstance(value, dict):
    for key, item in value.items():
        print(f"{key}\t{item}")
else:
    print(value)
PY
}

if [[ ! -f "$MANIFEST" ]]; then
    fail_required "manifest missing: Sources/ChessUI/Resources/assets-manifest.json"
    echo "SUMMARY pass=$pass_count warn=$warn_count fail=$fail_count"
    echo "Required offline assets are missing; run: bash Scripts/fetch-assets.sh"
    exit 1
fi

if [[ "$QUIET" != true ]]; then
    echo "verify-assets: offline local asset/engine diagnostic"
    echo "manifest: Sources/ChessUI/Resources/assets-manifest.json"
fi

pieces_base="$(manifest_query "pieces.basePath")"
piece_files="$(manifest_query "pieces.files")"
piece_total=0
piece_present=0

while IFS= read -r piece_file; do
    [[ -n "$piece_file" ]] || continue
    piece_total=$((piece_total + 1))
    piece_path="$pieces_base/$piece_file"
    if [[ -f "$RESOURCES_DIR/$piece_path" ]]; then
        piece_present=$((piece_present + 1))
        report PASS "piece: $piece_path"
    else
        fail_required "piece missing: $piece_path"
    fi
done <<< "$piece_files"

if [[ "$piece_total" -eq 12 ]]; then
    report PASS "pieces summary: $piece_present/12 cburnett SVGs present"
else
    fail_required "pieces manifest lists $piece_total files; expected 12 cburnett SVGs"
fi

sounds_base="$(manifest_query "sounds.basePath")"
sound_entries="$(manifest_query "sounds")"
sound_total=0
sound_present=0

while IFS=$'\t' read -r sound_key sound_file; do
    case "$sound_key" in
        set|license|basePath|"")
            continue
            ;;
    esac

    sound_total=$((sound_total + 1))
    sound_path="$sounds_base/$sound_file"
    if [[ -f "$RESOURCES_DIR/$sound_path" ]]; then
        sound_present=$((sound_present + 1))
        report PASS "sound: $sound_path"
    else
        report WARN "sound missing: $sound_path (silent fallback will be used)"
    fi
done <<< "$sound_entries"

report PASS "sounds summary: $sound_present/$sound_total files present (missing sounds are non-fatal)"

stockfish_path="$(manifest_query "stockfish.resourcePath")"
stockfish_full_path="$RESOURCES_DIR/$stockfish_path"

if [[ ! -f "$stockfish_full_path" ]]; then
    fail_required "stockfish missing: $stockfish_path"
elif [[ ! -x "$stockfish_full_path" ]]; then
    fail_required "stockfish is not executable: $stockfish_path"
else
    report PASS "stockfish executable: $stockfish_path"
    set +e
    handshake_output="$(
        python3 - "$stockfish_full_path" <<'PY'
import subprocess
import sys

binary_path = sys.argv[1]
process = None
try:
    process = subprocess.Popen(
        [binary_path],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    output, _ = process.communicate("uci\nquit\n", timeout=5)
except subprocess.TimeoutExpired:
    if process is not None:
        process.kill()
        output, _ = process.communicate()
    else:
        output = ""
    sys.stdout.write(output)
    sys.exit(124)
except Exception as error:
    print(error)
    sys.exit(1)

sys.stdout.write(output)
sys.exit(0 if "uciok" in output.splitlines() else 1)
PY
    )"
    handshake_status=$?
    set -e

    if [[ "$handshake_status" -eq 0 ]]; then
        report PASS "stockfish uci handshake: uciok"
    elif [[ "$handshake_status" -eq 124 ]]; then
        fail_required "stockfish uci handshake timed out: $stockfish_path"
    else
        fail_required "stockfish uci handshake did not return uciok: $stockfish_path"
        if [[ "$QUIET" != true && -n "$handshake_output" ]]; then
            printf '%s\n' "$handshake_output" | sed 's/^/  stockfish: /'
        fi
    fi
fi

echo "SUMMARY pass=$pass_count warn=$warn_count fail=$fail_count"
echo "PIECES $piece_present/$piece_total cburnett SVGs present"
echo "SOUNDS $sound_present/$sound_total files present (warnings only)"

if [[ "$required_fail_count" -gt 0 ]]; then
    echo "Required offline assets are missing or invalid; run: bash Scripts/fetch-assets.sh"
    exit 1
fi

echo "All required offline assets are present."
