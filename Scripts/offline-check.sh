#!/usr/bin/env bash
#
# Offline guarantee:
# The shipped ChessGame runtime must be 100% offline. Stockfish is a bundled
# local process, and runtime source must not reference network APIs or external
# API clients. This static check greps Sources/ and fails with file:line output
# if forbidden networking symbols appear. Test-only mocks live outside Sources/,
# and local Process/Pipe usage for Stockfish is intentionally allowed.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [[ ! -d Sources ]]; then
    echo "offline-check: Sources/ directory not found" >&2
    exit 2
fi

patterns=(
    "URLSession"
    "URLRequest"
    "NWConnection"
    "^[[:space:]]*import[[:space:]]+Network([[:space:]]|$)"
    "URL[[:space:]]*\\([[:space:]]*string[[:space:]]*:[^)]*\\)[[:space:]]*[?!]?[[:space:]]*\\.[[:space:]]*data"
    "dataTask"
    "NSURLConnection"
    "(^|[^A-Za-z0-9_])Socket([^A-Za-z0-9_]|$)"
    "download[[:space:]]*\\([[:space:]]*from[[:space:]]*:"
)

labels=(
    "URLSession"
    "URLRequest"
    "NWConnection"
    "import Network"
    "URL(string:...).data"
    "dataTask"
    "NSURLConnection"
    "Socket"
    "download(from:)"
)

tmpfile="$(mktemp "${TMPDIR:-/tmp}/offline-check.XXXXXX")"
trap 'rm -f "$tmpfile"' EXIT

for index in "${!patterns[@]}"; do
    if matches="$(LC_ALL=C grep -RInE --include='*.swift' "${patterns[$index]}" Sources || true)"; then
        if [[ -n "$matches" ]]; then
            while IFS= read -r line; do
                printf '%s  [forbidden: %s]\n' "$line" "${labels[$index]}" >> "$tmpfile"
            done <<< "$matches"
        fi
    fi
done

if [[ -s "$tmpfile" ]]; then
    echo "offline-check: forbidden runtime networking API reference(s) found in Sources/:"
    cat "$tmpfile"
    echo "offline-check: runtime code must remain 100% offline; use only the bundled local Stockfish process."
    exit 1
fi

echo "offline-check: OK - no forbidden runtime networking APIs found in Sources/."
