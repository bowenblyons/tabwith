# Steam Deck input in Gaming Mode (Godot 4.7, non-Steam shortcut)

Research for [ticket 01](../issues/01-steam-deck-input-gaming-mode.md). Researched 2026-12-01.

Source code was read from `master` branches on 2026-12-01: Godot (4.8-dev), gamescope, SDL. Behaviour in Godot 4.7 stable is assumed to match. Anything marked **[TEST ON DEVICE]** has no primary source that settles it and must be checked on a real Deck in Gaming Mode.

## TL;DR

- In Gaming Mode the Godot app is a client of gamescope's Xwayland. Godot picks X11 by default, and gamescope normally offers no Wayland socket to games. Touch therefore arrives through XInput2.
- **By default the touchscreen behaves as a mouse.** Valve's FAQ says so directly. Godot sees `InputEventMouseButton`/`InputEventMouseMotion`, single pointer only.
- **Real multi-touch is possible but has to be switched on in Steam.** gamescope has a "passthrough" touch mode that forwards every touch point by id. Godot's X11 backend turns XInput2 touch events into `InputEventScreenTouch`/`InputEventScreenDrag` with a per-finger `index`. For a Steam app, the switch is a partner-site option ("Touch API Pass-through"). For a non-Steam shortcut, the only known switch is the **"Touchscreen Native Support"** command in the Steam Input layout, and that is community-reported, not documented by Valve.
- **Steam Input in legacy mode**, which is what a Godot app without Steamworks gets, presents an Xbox-style virtual gamepad plus a synthetic mouse and keyboard. You can bind the right trackpad as a mouse, R2 as a left click and the back grips as anything. The Xbox layout has no paddle buttons, so the reliable way to get L4/L5/R4/R5 into Godot as distinct inputs is to **bind them to keyboard keys**.
- **Sharing a layout for a non-Steam shortcut:** community layouts are keyed by the shortcut's *name*. Both users name the shortcut identically (e.g. "TabWith"), one publishes a public layout, and the other picks it under Community Layouts. Copying the `.vdf` file by hand also works in principle but is undocumented.
- **With a real App ID:** you ship an official default config (an Action Manifest bundled in the depot, or a Workshop config ID set on the partner site). It auto-loads for new players. You set "Touch API Pass-through" on the partner site and can optionally adopt the Steam Input API through GodotSteam.
- **Gotchas:** the screen is 1280x800 (16:10). Godot's virtual keyboard API does nothing on Linux. Godot gets no suspend/resume notification on Linux, and Wi-Fi drops while suspended. There is an open Godot bug where the mouse is clipped to 1280x800 when the window is bigger than the screen.

---

## 1. How input reaches a Godot app in Gaming Mode

### Display path: gamescope → Xwayland → Godot X11 backend

- Godot's Linux build registers the X11 driver first and Wayland second ([`os_linuxbsd.cpp`](https://github.com/godotengine/godot/blob/master/platform/linuxbsd/os_linuxbsd.cpp)). `display/display_server/driver.linuxbsd` defaults to `"default"`, which picks the first registered driver ([`main.cpp`](https://github.com/godotengine/godot/blob/master/main/main.cpp), around lines 2809 and 3361). An exported game therefore uses X11 unless you pass `--display-driver wayland` or change that setting. The editor-only "prefer Wayland" setting is ignored when `WAYLAND_DISPLAY` is unset.
- A Godot maintainer says in [godot#77653](https://github.com/godotengine/godot/issues/77653) that the Deck "uses Wayland for direct Steam games" and X11 in Desktop Mode. Gaming Mode's compositor (gamescope) *is* a Wayland compositor, but it hosts games through Xwayland. Whether gamescope on current SteamOS exposes `WAYLAND_DISPLAY` to games is **[TEST ON DEVICE]** (`OS.get_environment("WAYLAND_DISPLAY")`, `DisplayServer.get_name()`). Either way, both Godot backends support multi-touch (see below).

### Touchscreen: mouse emulation by default, passthrough on request

**Valve (primary):** The [Steam Deck developer FAQ](https://partner.steamgames.com/doc/steamdeck/faq) says:
- "By default the touchscreen treats touch events as a mouse click at that position." It adds that touch APIs (SDL / Windows Touch) can be enabled in the Steam Input configuration.
- For multi-touch, games must pick "Touch API Pass-through" in the "Steam Deck Touchscreen" drop-down on the partner site. Without it, input is single-touch, emulated with a mouse pointer.

**gamescope source (primary):** [`src/wlserver.cpp`](https://github.com/ValveSoftware/gamescope/blob/master/src/wlserver.cpp) `wlserver_touchdown`/`wlserver_touchmotion` branch on `TouchClickMode`:
- In `Passthrough` mode, each finger becomes a `wlr_seat_touch_notify_down/motion(..., touch_id, ...)`. That is real Wayland touch with per-finger ids, which Xwayland exposes to X11 clients as XInput2 touch events.
- In `Hover`/`Left`/`Right`/`Middle` modes, the touch warps the cursor and presses the matching mouse button. One pointer only.
- In `Trackpad` mode, the touch moves the cursor relatively. In `Disabled` mode, it is dropped.
- The mode comes from the `STEAM_TOUCH_CLICK_MODE` X atom that Steam sets ([`steamcompmgr.cpp`](https://github.com/ValveSoftware/gamescope/blob/master/src/steamcompmgr.cpp)), or from `--default-touch-mode 0..4` (4 = passthrough) ([`main.cpp`](https://github.com/ValveSoftware/gamescope/blob/master/src/main.cpp)). So Steam picks the mode per game, and the Steam Input "Touchscreen Native Support" command or the partner-site setting is how Steam decides.

**Godot source (primary):** [`platform/linuxbsd/x11/display_server_x11.cpp`](https://github.com/godotengine/godot/blob/master/platform/linuxbsd/x11/display_server_x11.cpp):
- At startup Godot lists XInput2 devices of class `XIDirectTouch` into `xi.touch_devices`, logging "XInput: Using touch device: …" under `--verbose`. If any are found, it subscribes to `XI_TouchBegin/Update/End`.
- `XI_TouchBegin/End` become `InputEventScreenTouch`, with `index = event_data->detail` (the per-finger touch id). `XI_TouchUpdate` becomes `InputEventScreenDrag`. **Multi-touch is supported**, so two thumbs produce two independent indices.
- Touch support is compiled in by default (`touch=yes` → `TOUCH_ENABLED`, [`detect.py`](https://github.com/godotengine/godot/blob/master/platform/linuxbsd/detect.py)).
- The Wayland backend also handles `wl_touch` with per-id touch points ([`wayland_thread.cpp`](https://github.com/godotengine/godot/blob/master/platform/linuxbsd/wayland/wayland_thread.cpp)).

**How to switch it on for a non-Steam shortcut (community, not Valve-documented):**
- Add the **"Touchscreen Native Support"** command to the layout. People either bind it "always on" or put it on a toggle button. Users report this "convert[s] touchscreen to actual touch input instead of mouse emulation" ([Steam Deck community thread](https://steamcommunity.com/app/1675200/discussions/2/3186864498792711324); [chiaki4deck controller docs](https://streetpea.github.io/chiaki4deck/setup/controlling/), which say the same for Game Mode). Some users say it did not help in RetroArch ([AnswerOverflow thread](https://www.answeroverflow.com/m/1278467644261142548)). **[TEST ON DEVICE]**: does it give multi-touch, or only single-touch-as-touch? Valve's FAQ ties multi-touch to the partner setting.
- A Unity user reported multi-touch working with a native Linux build on Deck, while a Proton build failed ([Unity discussions](https://discussions.unity.com/t/touchscreen-on-steamdeck-not-working/896903)). This is weak but consistent evidence for the native-Linux path.

**Godot-side settings and caveats:**
- `input_devices/pointing/emulate_mouse_from_touch` defaults to `true` ([ProjectSettings.xml](https://github.com/godotengine/godot/blob/master/doc/classes/ProjectSettings.xml)). Even in passthrough mode, the first finger also produces mouse events, so UI `Control`s keep working. TabWith's input layer must not count the same tap twice, once as touch and once as mouse.
- `DisplayServer.is_touchscreen_available()` is **not** overridden on X11. It returns `false` on the Deck unless `emulate_touch_from_mouse` is on ([DisplayServer docs](https://github.com/godotengine/godot/blob/master/doc/classes/DisplayServer.xml); [godot#68518](https://github.com/godotengine/godot/issues/68518), open: "Actual touchscreen … recognition isn't implemented on Linux yet"). **Do not use it to detect the Deck.** Detect touch by the first `InputEventScreenTouch` that arrives. The Wayland backend does implement it.
- [godot#77653](https://github.com/godotengine/godot/issues/77653) (open, Linux, Steam Deck listed): touch input does not reach native Godot sub-windows/popups. Keep `display/window/subwindows/embed_subwindows` on (the default) so popups stay inside the main window. **[TEST ON DEVICE]**
- When gamescope is in a mouse mode, Godot sees a single mouse, and a tap is a warp plus a click. Hover UI will not work by touch.

### Controls: Steam Input legacy mode → virtual gamepad + synthetic mouse/keyboard

- A game that doesn't use the Steam Input API runs in **legacy mode**: Steam "spoofs low-level hardware input", and any physical input can be mapped to keyboard, mouse or gamepad output ([Steam Input concepts](https://partner.steamgames.com/doc/features/steam_controller/concepts)). The gamepad output "will show up in your game as an Xbox controller" ([gamepad emulation best practices](https://partner.steamgames.com/doc/features/steam_controller/steam_input_gamepad_emulation_bestpractices)).
- Godot (4.5+) reads joypads through bundled SDL3. Steam hides the physical Deck controller from SDL and exposes the "Steam Virtual Gamepad". A 4.8-dev6 regression where Deck built-in controls stopped working in Gaming Mode was fixed in [godot#124017](https://github.com/godotengine/godot/pull/124017) (issue [godot#123704](https://github.com/godotengine/godot/issues/123704)). That fix shows the path in use: Steam passes `SDL_GAMECONTROLLER_*` environment variables, and SDL decides whether to ignore the raw device or the virtual pad. Godot 4.7 is from before that regression. Re-test after any engine update.
- Older Steam/Godot interaction bugs are now fixed: no hot-plug events under the Steam runtime ([godot#76879](https://github.com/godotengine/godot/issues/76879)), and duplicate devices.
- Steam's concepts page puts "back paddle grips" under the catch-all "Switch" input source. The Xbox layout that the virtual gamepad imitates has **no paddle buttons**. Godot does have `JOY_BUTTON_PADDLE1..4`, but nothing shows that Steam's Linux virtual gamepad reports them **[TEST ON DEVICE]**.

---

## 2. The Steam Input layout TabWith wants

Every binding below is a standard configurator option (sources: [concepts](https://partner.steamgames.com/doc/features/steam_controller/concepts), [Arch Wiki: Steam Input Configurator](https://wiki.archlinux.org/title/Steam_Input_Configurator)). Start from the **"Gamepad with Mouse Trackpad"** template. Its right trackpad already acts as a mouse, according to community and [SteamInputDB](https://www.steaminputdb.com/app/3265700) descriptions; Valve doesn't document it.

| Physical | Steam Input binding | What Godot sees |
|---|---|---|
| Right trackpad | Style "Mouse" (relative "As Mouse"/"Trackpad As Mouse") | `InputEventMouseMotion` |
| Right trackpad click | Left mouse click (template default) or nothing | `InputEventMouseButton` |
| R2 | Change from "Right Trigger" to **Left Mouse Click** (pick a full-pull or soft-pull threshold) | `InputEventMouseButton` (left) |
| L4 / L5 / R4 / R5 | **Keyboard keys** that are otherwise unused, e.g. F13–F16 or other rarely used keys | `InputEventKey`, bindable in the InputMap like any key |
| Sticks, D-pad, ABXY, L1/R1, L2, L3/R3, Start/Select | Template default (gamepad) | `InputEventJoypadButton`/`Motion` (Xbox layout) |
| Touchscreen | Add "Touchscreen Native Support" command (always-on) | `InputEventScreenTouch`/`Drag` (multi-touch **[TEST ON DEVICE]**) |

Notes:
- **Why keys for paddles:** keyboard output always arrives as distinct, rebindable `InputEventKey`s. Binding a paddle to a gamepad button would duplicate an existing button. Godot's X11 keymap may not translate F13–F24 to `KEY_F13…` **[TEST ON DEVICE]**. A fallback is ordinary keys that TabWith reserves, or a modifier chord.
- **Mixed mouse and gamepad:** Valve warns that games must accept mouse and gamepad at the same time when trackpad-mouse is used. TabWith must not "switch input modes" and lock out the mouse when the pad is touched ([best practices](https://partner.steamgames.com/doc/features/steam_controller/steam_input_gamepad_emulation_bestpractices); also the [Agent 64 thread](https://steamcommunity.com/app/1574480/discussions/0/582805296104091480/)). This fits the plan to turn every input into a Command.
- Steam's "Steam + right trackpad" is a system-level mouse fallback in Gaming Mode. Community-reported; it is not a substitute for the layout.
- The issue in [godot#72845](https://github.com/godotengine/godot/issues/72845) (D-pad unresponsive after rebinding, Godot 3.5) was a duplicate of an old joypad bug. It is not known to affect 4.x.

---

## 3. Distributing the layout

### Now: non-Steam shortcut, two users

- **Community layouts are keyed by the shortcut's name.** "Community layouts for non-steam games are defined by the game name. It is possible to browse layouts by changing the name to match what you want to find." ([Arch Wiki](https://wiki.archlinux.org/title/Steam_Input_Configurator)) Workflow:
  1. Both users add the binary as a non-Steam game with the **exact same shortcut name**, e.g. `TabWith`.
  2. User A builds the layout, then uses Save/Export → **public** layout. For Steam games the [Workshop doc](https://partner.steamgames.com/doc/features/steam_controller/workshop_uploaded_configs) describes the same flow: "change it to a PUBLIC profile, and click the PUBLISH button".
  3. User B opens the controller settings → layout browser → **Community Layouts** and applies it.
  4. Also export it as a **personal Template**, so it can be applied to any renamed shortcut.
- **Manual file copy (undocumented):** layouts live under `~/.local/share/Steam/steamapps/common/Steam Controller Configs/<account-id>/config/<shortcut name>/*.vdf` ([community script showing the path layout](https://gist.github.com/GiovanH/c32d7e411e311de2a5db1f2b27248022)). In principle you can copy the `.vdf` into the friend's folder, but Steam may cache or overwrite it. Steam must be closed while copying. **[TEST ON DEVICE]**; treat it as a fallback only.
- A non-Steam shortcut has **no** partner-site settings. "Touch API Pass-through" is not available, so touch depends on the "Touchscreen Native Support" command inside the shared layout.
- Shortcut-name keying means renaming the shortcut "loses" the community layout. Fix the canonical shortcut name now, and pick a name that is safe for a future store release.

### Later: real Steam App ID

- **Official default config:** on the partner site go to Application → Steam Input. Either pick "Custom Configuration (Bundled with Game)" and give the relative path to an **Action Manifest** VDF in the depot, or paste the Workshop file IDs of uploaded configs. "Official configurations are automatically loaded when a player launches your game for the first time." The first ID listed is the default ([getting started for devs](https://partner.steamgames.com/doc/features/steam_controller/getting_started_for_devs); [workshop configs](https://partner.steamgames.com/doc/features/steam_controller/workshop_uploaded_configs); [action manifest](https://partner.steamgames.com/doc/features/steam_controller/action_manifest_file)). Valve wants new titles to use the bundled Action Manifest.
- **Touch:** set "Steam Deck Touchscreen" → "Touch API Pass-through" on the partner site for multi-touch ([Deck FAQ](https://partner.steamgames.com/doc/steamdeck/faq)).
- **Deck Verified** requires a default config that reaches all functionality, plus an automatic on-screen keyboard for text entry ([Deck recommendations](https://partner.steamgames.com/doc/steamdeck/recommendations)).
- **Optional upgrade:** use the native Steam Input API (action sets, glyphs) through [GodotSteam](https://godotsteam.com/) instead of legacy mode. It needs Steamworks initialised with the real App ID.
- **App type caveat:** `IsSteamInBigPictureMode` "will always return false if your app is not the 'game' application type" ([ISteamUtils](https://partner.steamgames.com/doc/api/ISteamUtils)). A community report says Software-type apps may need Valve support to enable the Steam Input settings page (not verified). Registering TabWith as a "Game" vs "Software" has knock-on effects to check at release time.
- Don't initialise Steamworks under a placeholder App ID like 480 (Spacewar) for the non-Steam build. Steam would then treat the app as that game, including its Steam Input config (inferred; not verified).

---

## 4. Godot-on-Deck gotchas

### Resolution and scaling
- The Deck panel is 1280x800 (16:10), and Steam runs games fullscreen by default ([Deck FAQ](https://partner.steamgames.com/doc/steamdeck/faq)). Valve also asks games to cope with other aspect ratios, such as external displays ([recommendations](https://partner.steamgames.com/doc/steamdeck/recommendations)).
- Godot 4.7 new-project defaults are stretch `mode = canvas_items` and `aspect = expand` ("the default for projects created starting in Godot 4.7"). The engine default is `disabled`/`keep` ([ProjectSettings.xml](https://github.com/godotengine/godot/blob/master/doc/classes/ProjectSettings.xml)). For an editor-like UI, `canvas_items` + `expand` with a base size of 1280x800 is a natural fit. The docs recommend `disabled` "for non-game applications" if you would rather handle DPI yourself.
- **Open bug [godot#102686](https://github.com/godotengine/godot/issues/102686):** if the window/viewport size is larger than the Deck screen (e.g. 1920x1080), the mouse position is clipped at 1280x800. Reported workarounds: use Maximized/Fullscreen window mode, or set the window size to 1280x800 on the Deck. Use fullscreen and don't hard-code a larger window size.

### On-screen keyboard
- `DisplayServer.virtual_keyboard_show()` "is implemented on Android, iOS and Web". **It does nothing on Linux** ([DisplayServer docs](https://github.com/godotengine/godot/blob/master/doc/classes/DisplayServer.xml)). `LineEdit`/`TextEdit` will not raise a keyboard on the Deck.
- Options, most robust first:
  1. **`steam://open/keyboard` deep link.** SDL's X11 backend shows the Steam keyboard with `steam://open/keyboard?XPosition=…&YPosition=…&Width=…&Height=…&Mode=N` and hides it with `steam://close/keyboard`. The parameters mirror `ShowFloatingGamepadTextInput` (Mode 0 single line, 1 multi line, 2 email, 3 numeric). SDL does this only when Steam sets `SDL_ENABLE_STEAM_SCREEN_KEYBOARD`, which Steam sets "via environment variable for games launched in Big Picture mode" ([SDL_x11keyboard.c](https://github.com/libsdl-org/SDL/blob/main/src/video/x11/SDL_x11keyboard.c), [SDL_x11video.c](https://github.com/libsdl-org/SDL/blob/main/src/video/x11/SDL_x11video.c), [SDL_hints.h](https://github.com/libsdl-org/SDL/blob/main/include/SDL3/SDL_hints.h)). From Godot this is `OS.shell_open("steam://open/keyboard?...")` when `OS.get_environment("SDL_ENABLE_STEAM_SCREEN_KEYBOARD") == "1"`. It needs **no Steamworks/App ID**, so it works for the non-Steam shortcut. **[TEST ON DEVICE]**: does `xdg-open` inside gamescope hand the URL to Steam? Is the env var set for non-Steam shortcuts?
  2. `ShowFloatingGamepadTextInput` through GodotSteam (`Steam.showFloatingGamepadTextInput`, signal `floating_gamepad_text_input_dismissed`) ([ISteamUtils](https://partner.steamgames.com/doc/api/ISteamUtils), [GodotSteam Utils](https://godotsteam.com/classes/utils/)). This needs Steamworks initialised, so it is realistic only once there is an App ID.
  3. The user presses **Steam + X** at any time in Gaming Mode. This is the documented shortcut in third-party guides, e.g. [MakeUseOf](https://www.makeuseof.com/steam-deck-shortcuts/). It is a fallback only, and it wouldn't count for Verified.
- TabWith mostly edits through a cursor grid with gamepad/keys. Text entry (Song/Track names, file names) is rare, so a small hook ("text field focused → open the keyboard") is enough.

### Suspend / resume
- Valve: nothing Deck-specific is required, but "Steam Deck will disconnect from Wi-Fi while suspended", so back up saves before suspend ([Deck FAQ](https://partner.steamgames.com/doc/steamdeck/faq)).
- Godot has **no suspend notification on Linux**. `NOTIFICATION_APPLICATION_PAUSED` is "Specific to the Android and iOS platforms" ([Node docs](https://github.com/godotengine/godot/blob/master/doc/classes/Node.xml)). Focus-out notifications exist on desktop, but whether gamescope sends focus-out on suspend is **[TEST ON DEVICE]**.
- Steamworks has `AppResumingFromSuspend_t` ("Sent after the device returns from sleep/suspend mode"), which GodotSteam exposes as the signal `app_resuming_from_suspend`. It is available only with Steamworks, i.e. with a real App ID.
- For TabWith this means: autosave or persist the Song continuously (don't rely on a pre-suspend hook). Treat a large wall-clock jump between frames as "resumed". Live sessions (milestone 2) must expect the socket to be dead after resume and reconnect/rejoin. That is the same path as a "disconnect" in the live-session spec.

### Other
- `display/window/energy_saving/keep_screen_on` defaults to `true`. Whether Gaming Mode honours it (Godot's screensaver inhibit) versus Steam's own dim/sleep timers is **[TEST ON DEVICE]**. For a battery-friendly editor, consider `application/run/low_processor_mode = true`. The docs say it is "intended for editors". Turn it off during playback if the playhead animation needs it.
- Graphics settings should be saved per device, not synced ([recommendations](https://partner.steamgames.com/doc/steamdeck/recommendations)). This matters if settings ever travel with shared Song files: keep them separate.
- Ship a **native Linux build**, not Windows-via-Proton. Valve has no strong preference ([FAQ](https://partner.steamgames.com/doc/steamdeck/faq)), but touch under Proton has extra failure modes ([Unity report](https://discussions.unity.com/t/steamdeck-error-in-desktop-mode-failed-to-determine-the-number-of-getpointertouchinfohistory-touch-events-call-was-not-implemented/362647)), and Godot's native path is the one read in source above.
- Detecting "running on Deck" without Steamworks: no primary-source API. `DisplayServer.is_touchscreen_available()` is unusable (see above). Candidates: the env var `SteamDeck=1`, or the presence of `SDL_ENABLE_STEAM_SCREEN_KEYBOARD`/`SteamGameId` in the environment. These are community conventions, not documented here **[TEST ON DEVICE]**. Prefer capability detection (did a touch event arrive? is a joypad connected?) over device detection, in line with Valve's "don't restrict settings by hardware".

---

## On-device test checklist

1. Launch the exported Linux build from Gaming Mode with `--verbose`. Check the log for `XInput: Using touch device:` and the display driver name. Check `WAYLAND_DISPLAY`, `SteamDeck`, `SDL_ENABLE_STEAM_SCREEN_KEYBOARD` and `SteamGameId`.
2. With the default layout, confirm touch → mouse events only.
3. Add "Touchscreen Native Support" (always-on). Confirm `InputEventScreenTouch` arrives, and with **two simultaneous indices**.
4. Bind the right trackpad as mouse, R2 as left click and L4/L5/R4/R5 as keys. Confirm the events and the keycodes (F13+ especially).
5. Publish the layout as public under shortcut name "TabWith". Confirm the second account sees it under Community Layouts.
6. Test `OS.shell_open("steam://open/keyboard?...")` and `steam://close/keyboard`.
7. Suspend/resume mid-edit: check focus notifications, the frame-time jump and network state.
8. Fullscreen at 1280x800: confirm the mouse reaches every corner (godot#102686).
