# PM 6:06 Mobile Hub

Mobile-friendly Roblox executor hub for PM 6:06. Single-file script with a draggable panel and a floating **PM** button.

## Usage

1. Run this in your executor:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/git-commits-ship/pm6-06/refs/heads/main/pm.lua"))()
```

   Or paste the contents of `pm.lua` directly.
2. Tap the **PM** button, or press `H` on keyboard, to open or close the panel.
3. Drag the header to move the panel. Drag the **PM** button to move it.
4. **RST** in the footer resets the UI position.

Running the script again fully replaces the previous instance and restores everything it changed.

## Features

### MAIN
- **Teleport to Exit**: finds the best-scoring exit, ladder, or portal in the level and teleports you to it, triggering its prompt if it has one.

### VIS
- **ESP**: labeled markers with live distance for exits, doors, fake walls, buttons, keypads, levers, code digits, use-prompts, and smilers. Per-category filters.
- **Fullbright**
- **Tracers**: lines to ESP targets (needs an executor with the Drawing library).
- **Fake Wall X-Ray**: outlines and fades fake or hidden walls.
- **Third Person POV**
- **Hitbox Viewer**: boxes for bosses, smilers, players, NPCs, custom hitboxes, and your sword blade.
- **Pathfinder**: draws a path line to the nearest exit (needs Drawing).

### AUTO
- **Noclip**: disables collision on your own character parts.
- **Auto Interact**: fires nearby prompts and click detectors, skipping keypads, code digits, and exits.
- **Auto Haste**: uses a haste item or nearby vending prompt when a smiler is near.
- **Auto Heal**: uses a heal item or nearby vending prompt below the chosen HP.
- **Smart Auto-Sword**: swings when you or the blade are inside the boss bounds, with detect-pad and swing-delay sliders.
- **Manual Sword Reach**: lengthens the blade hit part along its longest axis.
- **Infinite Sprint**: finds stamina meters (attributes, values, and script tables) and holds them at their max. It never touches WalkSpeed.

### LEVEL
- **LOAD LIST**: calls `GetCheckpoints` and shows the real checkpoint names as buttons.
- **SAFE SCAN**: passive scan plus a `__namecall` spy on MapService/ServerService remotes. Pick a checkpoint in the game's own menu and read `[LEVEL-SPY]` in the console. AdminEvents are never touched.
- **GO**: sends the typed level to `SelectCheckpoint`.

### TOOLS
- **Keypad solver**: walks to the nearest keypad, enters the code, and retries the preset codes if the door stays closed.
- **Debug dump**: prints tagged ESP entries to the console.
- **Puzzle / lever scanner**: prints nearby puzzle parts, values, clues, remotes and script hints.
- **Sprint scan**: prints detected stamina meters and sprint-related remotes to the console.

## Executor requirements

| Feature | Needs |
| --- | --- |
| Keypad solver, click interact | `fireclickdetector` |
| Prompt interact | `fireproximityprompt` (falls back to a manual hold) |
| Tracers | `Drawing` library |
| Level spy | `hookmetamethod`, `getnamecallmethod` |
| Hidden GUI parent | `gethui` or CoreGui access (falls back to PlayerGui) |

## Configuration

Edit the tables near the top of the script:

- `CODES`: keypad presets.
- `CONFIG.ExitPatterns`: name patterns and scores used to pick an exit.
- `CONFIG.ManualExit`: set to a `Vector3` to always teleport to a fixed spot.
- `SETTINGS`: default flee speed, flee range, and heal threshold.
- `RULES` and `CATS`: name rules and colors for ESP categories.

## Troubleshooting

- **Nothing appears**: check the console for `[PM606] Using parent:`. The GUI falls back to PlayerGui if CoreGui and `gethui` are unavailable.
- **ESP shows nothing right after enabling**: the world index builds in chunks; markers fill in within a few seconds on large maps.
- **Keypad solver says "keypad not found"**: stand closer so the keypad streams in, then retry.
- **Tracers refuse to turn on**: your executor has no Drawing library.

## Notes

For entertainment use. The script only touches the local client.
