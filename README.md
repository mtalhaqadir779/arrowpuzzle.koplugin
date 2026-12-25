# Arrow puzzle for KOReader

A tap-only puzzle for e-ink readers. The board is full of arrows. Tap one and it leaves the board, but only if nothing stands in front of its head. Clear the board to reach the next level.

Nothing slides or animates. A tap redraws the screen once, which is what an e-ink screen is good at.

<p>
<img src="screenshots/level-3.png" width="30%" alt="Level 3, a small board">
<img src="screenshots/level-40-blocked.png" width="30%" alt="Level 40 with a blocked arrow shown in grey">
<img src="screenshots/level-150.png" width="30%" alt="Level 150, a full-size board">
</p>

## Rules

- An arrow leaves in the direction its head points.
- It can leave only if every square in front of the head, up to the edge, is empty. Its own tail never blocks it.
- Tapping a blocked arrow turns it grey and counts as a miss. Three misses start the level again. The limit can be changed or switched off in the menu.

## Levels

Levels are generated from the level number, so there is no fixed count and every device gets the same level 1 for a given screen shape. Every level can be cleared: the generator plays each board through before showing it.

Boards start at about 6 squares across and grow to 16 by level 133. Later levels also start with fewer arrows free. A level around 150 has 60 to 70 arrows.

The menu (top left) has a level picker, so you can jump to any level.

## Install

1. Download `arrowpuzzle.koplugin.zip` from the [latest release](../../releases/latest) and unzip it.
2. Copy the `arrowpuzzle.koplugin` folder into `koreader/plugins/` on the device.
3. Restart KOReader.
4. Open it from the tools menu (the wrench), under More tools, as Arrow puzzle.

It needs no network and stores two settings: the current level and the number of misses allowed.

## Tested on

- Kindle (11th generation, 2022), KOReader v2026.07.2.
- KOReader's desktop emulator, portrait and landscape.

It needs a touch screen. It has not been tried on Kobo, PocketBook, Android or colour screens yet. If you run it on one of those, an issue saying how it went would help.

## Checking levels

`luajit tests/check_levels.lua 500` plays the first 500 levels on six screen shapes and fails if any cannot be cleared. `game.lua` has no KOReader dependencies.

## Licence

AGPL-3.0, the same as KOReader.
