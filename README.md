# Guandan

A Godot 4 desktop card game for 掼蛋, the popular four-player partnership climbing game played with two standard decks.

![Guandan gameplay screenshot](docs/screenshot.png)

This project focuses on a playable local single-player table: you play the bottom seat, and three simple AI players fill the other seats.

## Features

- Four-player Guandan table with two-deck dealing.
- Level progression from `2` through `A`.
- Red-heart level card as wild card, shown with `*`.
- Tribute / anti-tribute handling between deals.
- Legal hand analysis for singles, pairs, triples, triple-with-pair, straights, connected pairs, connected triples, bombs, straight flushes, and joker bomb.
- Hint button that cycles through playable suggestions.
- Match save / resume.
- Table themes, simple animations, and sound effects.

## Current Rule Notes

- The current level rank is treated as trump and ranks above `A`.
- Only the red-heart level card is wild.
- Natural level cards cannot be used as ordinary cards in straights, connected pairs, or connected triples.
- A natural level card can still be played as a single, pair, triple, or bomb according to its trump strength.

## Requirements

- Godot 4.6 stable or newer.
- macOS for the bundled export preset.

## Run From Source

```bash
godot .
```

## Test

```bash
godot --headless --script tests/smoke_test.gd
```

## Build macOS App

```bash
godot --headless --export-release macOS build/Guandan.zip
```

The exported zip contains `Guandan.app`.

## Install On macOS

```bash
rm -rf /tmp/guandan-install
mkdir -p /tmp/guandan-install
ditto -x -k build/Guandan.zip /tmp/guandan-install
rm -rf /Applications/Guandan.app
ditto /tmp/guandan-install/Guandan.app /Applications/Guandan.app
xattr -dr com.apple.quarantine /Applications/Guandan.app 2>/dev/null || true
open /Applications/Guandan.app
```

## Release

Version `1.0.0` is the first playable macOS release.
