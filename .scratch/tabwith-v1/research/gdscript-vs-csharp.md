# GDScript vs C# on Godot 4.7: the facts

Researched 2026-12-01 for [ticket 05](../issues/05-gdscript-vs-csharp.md). This file gives facts only. The decision belongs to the human.

**Local environment:** `/usr/bin/godot` is Arch package `godot` 4.7.2-2 (`4.7.2.stable.arch_linux.ed1daf0bf`). That is the standard build, not the .NET build. `dotnet` is not installed. `project.godot` has `config/features=PackedStringArray("4.7", "Forward Plus")` and contains no C# settings. Choosing C# would mean installing a .NET-enabled Godot editor and a .NET SDK.

Confidence markers: **[verified]** means read in a primary source today. **[inference]** means my reasoning from those sources. **[uncertain]** means not confirmed.

---

## 1. C# export support per target

| Target | GDScript | C# (.NET) | Source |
|---|---|---|---|
| Linux x86_64 | Yes | Yes | [C# basics][cs-basics], [C# index][cs-index] |
| Windows | Yes | Yes | same |
| macOS universal | Yes (Universal 2 `.app`) | Yes, desktop export is supported | same, plus [macOS export][mac] |
| Steam Deck | Yes (it runs the Linux x86_64 build) | Yes (same Linux build) | [inference] The Deck runs SteamOS, which is Linux x86_64 |
| Web (for the record) | Yes | **No** in 4.7 | [C# basics][cs-basics], [FAQ][faq] |

- **[verified]** The Godot 4.7 docs say: "exporting .NET projects is supported for desktop platforms (Linux, Windows and macOS)" and "Projects written in C# using Godot 4 currently cannot be exported to the web platform." ([cs-basics]). The FAQ says: "C# support is also currently missing on the web platform." ([faq])
- **[verified]** C# needs a separate .NET-enabled editor build plus an installed .NET SDK, because "Godot does not bundle the tools required to build and compile games, such as MSBuild and the C# compiler." The page states the SDK floor as ".NET 8 or later" (in a sentence still worded for 4.5). ([cs-basics])
- **[verified]** On NuGet, `GodotSharp` already has `4.8.0-rc.1`. The gdUnit4.api packages that require GodotSharp 4.7 target `net8.0` and `net10.0`. ([NuGet GodotSharp][nuget-godotsharp])
- **[verified]** macOS exports from official templates produce one "Universal 2" `.app` containing x86_64 and arm64. Signing and notarization can be done from Linux with `rcodesign`, but notarization requires an Apple Developer ID. For Mono/.NET exports, the JIT, unsigned-executable-memory and DYLD entitlements "are always enabled … and are not visible in the export options." ([mac])
- **[verified]** C# web export is still not shipped. PR [godotengine/godot#118976][pr-web] ("[.NET] Add support for web export using static LibGodot") is **closed, not merged** (GitHub API, checked today). Background on the blockers is in [Live from GodotCon Boston: web .NET prototype][blog-web]. Web is already out of scope per ADR 0001.
- **[uncertain]** I found no official per-platform statement about Steam Deck and C#. The Deck runs ordinary Linux x86_64 exports, so .NET should behave as on any Linux desktop, but I have not tested it.

## 2. GodotSteam bindings per language

- **[verified] GDScript has first-class support.** GodotSteam ships in two flavours:
  - **Pre-compiled module** (a custom editor plus export templates). The latest release is **v4.24** (2026-11-08, Steamworks 1.65), "In Godot 4.7.2 and 4.5.2 variants". It is built for Linux 64/ARM64, macOS and Windows 64/32, and the zips include the Steam API libraries. ([Codeberg v4.24][gs-rel])
  - **GDExtension** `v4.24-gde` (2026-11-07). It "Works on any Godot version 4.4 and up." ([Codeberg releases][gs-rels])
- **[verified] C# has no official GodotSteam build.** The GodotSteam C# tutorial says: "GodotSteam does not have a C# version currently." It points GDExtension users to the community **GodotSteam C# Bindings** by LauraWebdev. ([GodotSteam C# tutorial][gs-cs])
  - From the bindings README: status **"Open Beta"**, MIT licence, "Currently, we support Godot 4.4+ with the GodotSteam 4.22 plugin." The code started as auto-generated output with manual patches applied on top. There are no tagged releases. The last commit is 2026-09-02 ("Update to GodotSteam 4.22"). ([bindings repo][gs-cs-bind])
  - **[inference]** The bindings target GodotSteam 4.22, while upstream is at 4.24. C# users should expect to trail upstream GodotSteam.
  - **[verified]** The C# wrapper for **SteamMultiplayerPeer** (the networking piece most relevant to live sessions) is an **unmerged pull request**, according to the GodotSteam C# tutorial. ([gs-cs])
  - **[inference]** The C# route therefore means GDExtension GodotSteam (not the pre-compiled module, which has no .NET editor) plus community bindings.
- **[verified] Other C# options:** generic .NET Steam wrappers such as Steamworks.NET and Facepunch.Steamworks exist. The GodotSteam docs do not cover them. A Godot forum thread reports problems with both: one is "pretty outdated" and the other "doesn't work correctly with NativeAOT". That is a community source. ([forum][forum-steam])
- **[uncertain]** I could not load godotsteam.com directly (HTTP 403). The GodotSteam statements above come from its Cloudflare Pages mirror (`godotsteam.pages.dev`) and the Codeberg release API.

## 3. Testing: headless unit-test frameworks

The song model and Command layer are the main things to test.

**GDScript**
- **[verified] GUT** (bitwes/Gut) is GDScript only. The README says "GUT versions 9.x are for Godot 4.x". **9.7.1** (2026-07-10) is on the `godot_4_7` branch for 4.7.x. 9.7.0 lists a breaking change caused by 4.7's stricter return-type checking for doubles. Command line: `godot -d -s --path "$PWD" addons/gut/gut_cmdln.gd`. It returns exit code 0 when all tests pass and 1 on any failure. ([GUT README][gut-readme], [GUT releases][gut-rel], [GUT CLI][gut-cli])
  - **[inference]** Add `--headless` for CI. The CLI docs do not mention it explicitly.
- **[verified] gdUnit4** (now `godot-gdunit-labs/gdUnit4`) is described as "supporting GDScript and C#". The latest release is **v6.2.3** (2026-11-01), which includes Godot 4.7 fixes. It runs with `addons/gdUnit4/runtest.sh -a <test dir>`, with exit codes 0 (pass), 100 (failures) and 101 (warnings), and it writes an HTML report and JUnit `results.xml`. ([gdUnit4 repo][gdunit4], [releases][gdunit4-rel], [CLI docs][gdunit4-cli])

**C#**
- **[verified] gdUnit4Net** is the official C# implementation. It provides a VSTest adapter for Visual Studio, VS Code and Rider. The last stable `gdUnit4.api` is **5.0.0**. The current line, `5.1.0-rc7` (2026-11-07), requires `GodotSharp >= 4.7.0` and targets net8.0/net10.0, so **4.7 support is release-candidate only**. The v5.0.0 notes say the test engine "no longer requires the Godot runtime by default", which allows CI without Godot installed. ([gdUnit4Net releases][gdunit4net], [NuGet gdUnit4.api][nuget-gdunit])
- **[inference]** Model and Command code written as plain C# with no `Godot.*` types can be tested with standard xUnit/NUnit/MSTest via `dotnet test`, with no engine involved. That is a strong testing option, but it only holds if the model stays Godot-free.
- **[verified]** GUT is not an option for C# tests. I found no GUT C# support.

## 4. Performance: a custom-drawn grid of a few thousand Cells

- **[verified]** Godot FAQ: "In general, the performance of C# and GDScript is within the same order of magnitude, and C++ is faster than both." Also: "C# can be slower than GDScript when making many Godot API calls, due to the cost of marshalling." Also: "All languages supported by Godot are fast enough for general-purpose scripting." ([faq])
- **[verified]** C# collections docs: "every operation on a Godot collection requires marshaling which can be expensive especially inside a loop." Converting a collection marshals every element. Use .NET collections (`List<T>`, `T[]`) for data that never reaches the engine. ([cs-collections])
- **[verified]** Typed GDScript "improves performance by using optimized opcodes when operand/argument types are known at compile time." ([static typing][gd-typing])
- **[verified]** General optimization docs: measure first ("Always use profiling and timing to guide your efforts"). Bottlenecks are often on the GPU as a result of CPU instructions. ([optimization][opt])
- **[inference]** For a grid of a few thousand Cells redrawn on edit or scroll:
  - The cost is dominated by engine calls (`draw_rect`, `draw_string` and similar, one or more per visible Cell). That is exactly where C#'s marshalling overhead applies and where GDScript does not lose.
  - C# would be faster for heavy pure-logic work such as large Song transforms or MIDI export math. Neither language is likely to be the bottleneck at a few thousand items if only visible Cells are drawn and redraws happen on change rather than every frame.
  - I found no benchmark specific to this workload. A quick prototype on the Deck would settle it.

---

## Sources

[cs-basics]: https://docs.godotengine.org/en/stable/tutorials/scripting/c_sharp/c_sharp_basics.html
[cs-index]: https://docs.godotengine.org/en/stable/tutorials/scripting/c_sharp/index.html
[cs-collections]: https://docs.godotengine.org/en/stable/tutorials/scripting/c_sharp/c_sharp_collections.html
[faq]: https://docs.godotengine.org/en/stable/about/faq.html
[mac]: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html
[gd-typing]: https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html
[opt]: https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html
[pr-web]: https://github.com/godotengine/godot/pull/118976
[blog-web]: https://godotengine.org/article/live-from-godotcon-boston-web-dotnet-prototype/
[gs-rel]: https://codeberg.org/godotsteam/godotsteam/releases/tag/v4.24
[gs-rels]: https://codeberg.org/godotsteam/godotsteam/releases
[gs-cs]: https://godotsteam.pages.dev/tutorials/c-sharp
[gs-cs-bind]: https://github.com/LauraWebdev/GodotSteam_CSharpBindings
[forum-steam]: https://forum.godotengine.org/t/c-unable-to-find-an-entry-named-steamapi-init-in-dll-steam-api64-despite-having-both/83143
[gut-readme]: https://github.com/bitwes/Gut
[gut-rel]: https://github.com/bitwes/Gut/releases
[gut-cli]: https://gut.readthedocs.io/en/latest/Command-Line.html
[gdunit4]: https://github.com/godot-gdunit-labs/gdUnit4
[gdunit4-rel]: https://github.com/godot-gdunit-labs/gdUnit4/releases
[gdunit4-cli]: https://godot-gdunit-labs.github.io/gdUnit4/latest/advanced_testing/cmd/
[gdunit4net]: https://github.com/godot-gdunit-labs/gdUnit4Net/releases
[nuget-gdunit]: https://www.nuget.org/packages/gdUnit4.api
[nuget-godotsharp]: https://www.nuget.org/packages/GodotSharp

- Godot 4.7 docs: [C# basics][cs-basics], [C# index][cs-index], [C# collections][cs-collections], [FAQ][faq], [macOS export][mac], [GDScript static typing][gd-typing], [General optimization][opt]
- Godot: [PR #118976][pr-web], [GodotCon Boston web .NET prototype][blog-web]
- GodotSteam: [v4.24 release][gs-rel], [all releases][gs-rels], [C# tutorial][gs-cs], [LauraWebdev C# bindings][gs-cs-bind]
- Tests: [GUT][gut-readme], [GUT releases][gut-rel], [GUT CLI][gut-cli], [gdUnit4][gdunit4], [gdUnit4 releases][gdunit4-rel], [gdUnit4 CLI][gdunit4-cli], [gdUnit4Net releases][gdunit4net], [NuGet gdUnit4.api][nuget-gdunit], [NuGet GodotSharp][nuget-godotsharp]
- Community, lower trust: [Godot forum thread on Steam wrappers in C#][forum-steam]
