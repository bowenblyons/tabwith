# 0005: GDScript over C#, typed and tested with GUT

Status: accepted (2026-12-01)

## Context

Godot 4.7 supports both GDScript and C#. C# offers compile-time types, IDE refactoring and the .NET ecosystem. The research for [GDScript vs C# on Godot 4.7](https://github.com/bowenblyons/tabwith/issues/6) found:
- GodotSteam's C# bindings are a community open beta that lags upstream (4.22 vs 4.24), and the C# wrapper for SteamMultiplayerPeer, which live sessions depend on, is an unmerged PR. GDScript has first-class GodotSteam support.
- C# test tooling for 4.7 is release-candidate only (gdUnit4Net 5.1.0-rc7), while GUT and gdUnit4 both run headless on 4.7.
- C# needs the .NET editor build and the .NET SDK on every machine, the Deck included.
- Performance is not a deciding factor at this scale.

## Decision

TabWith is written in GDScript.

- **Typed GDScript is required.** Untyped declarations and unsafe calls are errors project-wide. This brings back most of the compile-time checking C# would have given, which matters most for the Song and Command code, where a wrong type quietly corrupts a file. Throwaway code under `prototypes/` may opt out per file.
- **Tests use GUT**, run headless from the CLI, so they work the same in CI and from an agent session.

## Consequences

- Live sessions can use GodotSteam's SteamMultiplayerPeer directly, with no bindings to maintain.
- Every machine runs the stock Godot 4.7 editor. There is no .NET SDK to install.
- The Song and Command core is not reusable outside Godot. Nothing in v1 needs that.
- Native work (such as a SoundFont synth) is still written as a C++ GDExtension, whichever scripting language is used.
- Switching to C# later would mean rewriting every script, so this is effectively permanent.
