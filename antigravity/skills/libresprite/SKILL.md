---
name: libresprite
description: >-
  Automate pixel art creation, sprite manipulation, and drawing workflows in
  LibreSprite via the LibreSprite MCP server (run_script). Use this skill
  whenever the user asks to create, edit, draw, animate, or inspect pixel art,
  sprites, or animations in LibreSprite.
---

# LibreSprite MCP Integration Guide

This skill provides instructions, API guidelines, and patterns for generating and manipulating pixel art in LibreSprite via the `libresprite` MCP server (`call_mcp_tool`).

## 1. Environment & Architecture

- **Executable**: `/home/nexxo/.local/bin/libresprite` (symlink to `/home/nexxo/.local/share/libresprite/libresprite-v1.3-linux-x86_64.AppImage`)
- **Companion Script**: `/home/nexxo/.config/libresprite/scripts/mcp.js`
- **MCP Server**: Configured globally in `/home/nexxo/.gemini/config/mcp_config.json` via `/home/nexxo/.local/bin/uvx libresprite-mcp` (relay on `http://localhost:64823`).
- **Bridge Communication**:
  - When using LibreSprite, the user launches **File > Scripts > mcp.js** and clicks **Connect**.
  - The MCP server interacts with LibreSprite through the `run_script` tool (`ServerName: "libresprite"`, `ToolName: "run_script"`).

## 2. Health Check / Connection Probe

To check whether LibreSprite is open and connected to the MCP bridge:

```javascript
console.log("LibreSprite Status: " + (app.activeImage ? "Canvas Ready" : "No Active Canvas"));
```

## 3. Essential API Rules & Pitfalls

### Do's
- **Color creation**: Always use `app.pixelColor.rgba(r, g, b, a)` where components are `0-255`. Transparent is `app.pixelColor.rgba(0, 0, 0, 0)`.
- **Put pixel**: `img.putPixel(x, y, color)`.
- **Commit & Refresh**: Always end drawing operations with:
  ```javascript
  sprite.commit();
  app.command.Refresh();
  ```
- **Canvas Expansion without stretching**: To expand the canvas (add space next to existing art), modify the dimensions directly:
  ```javascript
  sprite.width = 32;
  sprite.height = 32;
  ```

### Don'ts
- **NEVER call `app.refresh()`** — It does not exist in this scripting engine and throws `TypeError: not a function`. Use `app.command.Refresh()`.
- **Do NOT call `app.yield()` or replace `onEvent`** — The `mcp.js` relay relies on the event system. Overriding it will disconnect the MCP server.
- **Do NOT call `sprite.resize(w, h)`** unless you explicitly intend to scale/resample existing pixels.

## 4. Recommended Drawing Pattern (Grid Matrix)

The most reliable way to draw sprites is using a palette dictionary and an array of strings representing rows:

```javascript
const col = app.pixelColor;

if (!app.activeSprite) {
    app.command.NewFile();
}

const sprite = app.activeSprite;
const img = app.activeImage;

const palette = {
    '.': col.rgba(0, 0, 0, 0),         // Transparent
    'k': col.rgba(20, 20, 30, 255),      // Dark outline
    'r': col.rgba(220, 50, 40, 255),     // Red
    'w': col.rgba(255, 255, 255, 255),   // White
    'g': col.rgba(100, 180, 70, 255)     // Grass
};

const art = [
    "................",
    "....rrrrrrrr....",
    "...rrrrrrrrrr...",
    "..rrkwwrrwwkrr..",
    "..rrkwwrrwwkrr..",
    "..rrrrrrrrrrrr..",
    "...rrrrrrrrrr...",
    "....rrrrrrrr....",
    "................"
];

for (var y = 0; y < art.length; y++) {
    for (var x = 0; x < art[y].length; x++) {
        var ch = art[y][x];
        if (ch !== '.') {
            img.putPixel(x, y, palette[ch]);
        }
    }
}

sprite.commit();
app.command.Refresh();
console.log("Sprite rendered successfully!");
```
