# 0001: Build TabWith in Godot rather than a web stack

Status: accepted (2026-12-01)

## Context

TabWith is a grid-and-text-heavy tab editor, which on its face suits HTML. The options considered were a web app, Electron, Tauri and Godot. The two users run Linux, Windows, an Intel Mac and an ARM Mac, and both have Steam Decks. First-class Steam Deck controls and live sessions between two cities are core goals, not extras.

## Decision

Use Godot 4.7. Web export is not a target for v1.

## Consequences

- Controller input is first-class, and the app runs as a non-Steam game under Steam Input on the Deck. Electron covered this too, but Tauri's WebKitGTK gamepad support is unreliable.
- Steam networking (GodotSteam) is available for live sessions, with relayed connections that need no NAT setup.
- The grid UI is drawn in-engine with custom drawing instead of HTML, which costs more UI effort.
- There's no off-the-shelf notation or playback library like alphaTab, so audio is a gap we have to fill ourselves.
