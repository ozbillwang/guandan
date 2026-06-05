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
- Windows, Linux, or macOS to run from source.
- Godot export templates if you want to build distributable apps.

## Run From Source

The project is a standard Godot 4 project and can run on any desktop OS supported by Godot.

### macOS / Linux

```bash
godot .
```

### Windows

Open the project folder with Godot Project Manager and press **Run**, or run this from PowerShell if `godot.exe` is on your `PATH`:

```powershell
godot.exe .
```

## Test

### macOS / Linux

```bash
godot --headless --script tests/smoke_test.gd
```

### Windows

```powershell
godot.exe --headless --script tests/smoke_test.gd
```

## Export Builds

This repository includes a ready-to-use macOS export preset. Windows and Linux are supported by Godot too; add the matching export presets in **Project > Export** after installing Godot export templates.

### macOS

```bash
godot --headless --export-release macOS build/Guandan.zip
```

The exported zip contains `Guandan.app`.

### Windows

1. Install Godot export templates.
2. Open **Project > Export**.
3. Add a **Windows Desktop** preset.
4. Export to a path such as `build/Guandan.exe`.

CLI export works after the preset exists:

```powershell
godot.exe --headless --export-release "Windows Desktop" build/Guandan.exe
```

### Linux

1. Install Godot export templates.
2. Open **Project > Export**.
3. Add a **Linux/X11** preset.
4. Export to a path such as `build/Guandan.x86_64`.

CLI export works after the preset exists:

```bash
godot --headless --export-release "Linux/X11" build/Guandan.x86_64
chmod +x build/Guandan.x86_64
```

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
