# Asset Licenses

This directory is populated by `Scripts/fetch-assets.sh`.

## Stockfish

- Asset: `Engine/stockfish`
- Source: https://github.com/official-stockfish/Stockfish/releases/tag/sf_18
- Download: `stockfish-macos-m1-apple-silicon.tar`
- License: GNU General Public License v3.0
- Notes: the script verifies the official release archive SHA-256 before
  extracting and installing the binary.

## Chess Pieces

- Assets: `Pieces/cburnett/*.svg`
- Source: https://github.com/lichess-org/lila/tree/master/public/piece/cburnett
- Author: Colin M.L. Burnett
- License: GPL-2.0-or-later, as listed in Lichess `COPYING.md`

## Sounds

- Assets: `Sounds/standard/move.mp3`, `Sounds/standard/capture.mp3`
- Source: https://github.com/lichess-org/lila/tree/master/public/sound/standard
- License: AGPL-3.0-or-later unless otherwise stated by Lichess `COPYING.md`
