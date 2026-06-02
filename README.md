# ChessGame

ChessGame is a native macOS chess app built with Swift Package Manager. It runs entirely offline at runtime and plays against a bundled local Stockfish engine.

## Prerequisites

- macOS 14 or newer.
- Xcode or Xcode Command Line Tools with Swift available on `PATH`.
- Network access only for the one-time asset fetch step.

## Build

Fetch the engine, chess pieces, sounds, and license metadata once:

```sh
bash Scripts/fetch-assets.sh
```

Assemble the app bundle:

```sh
bash Scripts/build-app.sh
```

For a no-write preview of the planned bundle layout:

```sh
bash Scripts/build-app.sh --dry-run
```

The finished app is written to `ChessGame.app`.

## Run

Open the app bundle from Finder or run:

```sh
open ChessGame.app
```

The app also includes the command-line executable at:

```sh
ChessGame.app/Contents/MacOS/ChessGame
```

## Playing

Use the side panel to start a new game, resign, flip the board, undo a move, pick the AI difficulty, and choose which side you play. Difficulty changes are applied to the bundled Stockfish engine through UCI strength settings.

## Offline Guarantee

The shipped app does not make runtime network calls. `Scripts/fetch-assets.sh` is the only networked workflow, and it runs before packaging to download local assets. `Scripts/build-app.sh` runs `Scripts/offline-check.sh` as a packaging gate, and the app bundle includes sandbox entitlements with no network client entitlement.

Engine discovery is local-only: bundled resources first, then `~/Library/Application Support`, then `PATH`. If Stockfish is missing, the app reports a local engine error instead of downloading anything.

## Licensing

The bundled Stockfish binary is licensed under GPLv3 and is included as a separate executable resource. The cburnett chess pieces are GPL-licensed assets. The bundle copies `LICENSES/` from `Sources/ChessUI/Resources/LICENSES` so the app package carries the relevant asset notices.
