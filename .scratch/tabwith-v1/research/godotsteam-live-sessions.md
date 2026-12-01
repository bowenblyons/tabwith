# GodotSteam for live sessions: the facts

Researched 2026-12-01 for [ticket 03](../issues/03-godotsteam-live-sessions.md). This file gives facts only. The decision belongs to the human.

Confidence markers: **[verified]** means read today in a primary source (the GodotSteam source and docs on Codeberg, Valve's Steamworks docs, or Godot docs). **[inference]** means my reasoning from those sources. **[uncertain]** means not confirmed, and only a test would settle it.

Note on sources: godotsteam.com returns HTTP 403 to automated fetches. GodotSteam statements below come from the **source of that site** (`codeberg.org/godotsteam/godotsteam-docs`, `docs/…` paths are linked), the GodotSteam code, and the Codeberg release API. The GitHub repo `GodotSteam/GodotSteam` is only an "overflow" mirror of the Codeberg releases ([GitHub v4.24 release note][gh-overflow]). Codeberg is the primary home.

---

## 1. Lobbies, invites and relayed P2P on App ID 480

### What the Steam APIs give you

- **[verified] Lobbies.** Lobbies live on Steam's back end and are identified by a Steam ID. "A single lobby can have up to 250 users in it". Only the lobby owner can set lobby data. ([Steamworks: Matchmaking & Lobbies][sw-mm])
- **[verified] Friend invites.** `ISteamMatchmaking::InviteUserToLobby` sends an invite. The overlay has "a dialog designed for inviting friends to the current lobby". If the friend is already in the game, `GameLobbyJoinRequested_t` fires. If not, Steam **launches the game** with `+connect_lobby <64-bit lobby id>`. ([sw-mm]) GodotSteam's lobby tutorial covers the same `+connect_lobby` flow ([gs lobbies tutorial][gs-lobbies]).
- **[verified] Lobby types.** GodotSteam exposes private, friends only, public and invisible (`Steam.LOBBY_TYPE_*`) ([gs-lobbies], [gs friends-lobbies tutorial][gs-friends-lobbies]).
- **[verified] P2P networking.** The current APIs are `ISteamNetworkingSockets` (connection-oriented) and `ISteamNetworkingMessages` (UDP-like, no connection handles, built "on top of the ISteamNetworkingSockets code"). The old `ISteamNetworking` is deprecated and "may [be removed] from the SDK in a future release". ([Steamworks: Networking][sw-net], [ISteamNetworkingMessages][sw-msgs])
- **[verified] Relaying.** The new APIs "relay packets through the Valve network by default", and "All P2P connections are automatically relayed over the Valve backbone when appropriate". Direct connections can still be used when appropriate. ([sw-net]) On Steam, "all you need to do to take advantage of SDR is to use APIs such as" `CreateListenSocketP2P` / `ConnectP2P`. Relaying means "IP addresses are never revealed", and traffic is "authenticated, encrypted, and rate-limited". ([Steam Datagram Relay][sw-sdr])
- **[verified] Reliability.** Reliable messages on one channel arrive exactly once, in order. Unreliable ones can drop, reorder or duplicate. Channels to the same user share one connection, with no ordering across channels. ([sw-msgs])
- **[verified] Message size.** `SteamMultiplayerPeer` reports `k_cbMaxSteamNetworkingSocketsMessageSizeSend` ("512 KB") as its max packet size ([godotsteam_multiplayer_peer.cpp][gs-mp-cpp]). A Song snapshot for joining mid-Song would need chunking only if it exceeds that.

### What App ID 480 changes

- **[verified]** 480 is Valve's SpaceWar example. GodotSteam recommends it for development "if you do not already have an app ID", or "the app ID of any game you currently own" ([gs initializing tutorial][gs-init]). Valve's example page confirms "the example game's AppID is 480" and that SpaceWar shows lobbies, networking, and stats and achievements ([Steamworks: SpaceWar example][sw-example]).
- **[verified] Restrictions stated by GodotSteam:** "without your own app ID, you are very limited in what you can test. For instance, you cannot use the Inventory or Workshop features, anything that requires Steamworks back-end settings, and any lobbies you create get lost in a sea of SpaceWar demo lobby results." ([gs introduction][gs-intro]) The lobby tutorial suggests tagging lobbies with lobby data (for example `Game:My Cool Game`) and filtering searches, because 480 "will often be flooded with lots of other lobbies that are not yours" ([gs-lobbies]).
- **[verified]** Valve does not publish a list of 480 restrictions. The SpaceWar page "doesn't state any usage restrictions" ([sw-example]). The SDR page needs no partner-site configuration for P2P on Steam ([sw-sdr]).
- **[inference] Expected to work on 480:** Steam init, invisible or friends-only lobbies, overlay invites, `InviteUserToLobby`, and relayed P2P through Sockets or Messages. None of these needs back-end settings. **[uncertain]** I found no Valve document that says this outright for 480. It rests on the SpaceWar feature list, the SDR "no config needed" statement, and the wide use of 480 by GodotSteam tutorials.
- **[inference] Expected to be wrong or broken on 480:**
  - Both friends appear in Steam as playing **"Spacewar"**, and invites and overlay text name Spacewar.
  - **Invite while TabWith is not running:** Steam launches *the app registered for App ID 480*, which is SpaceWar, not TabWith ([sw-mm] launch-on-invite behaviour). In practice both friends must already have TabWith open, and joins have to come through `GameLobbyJoinRequested_t` or an in-app lobby list or code. **[uncertain]** I have not tested this.
  - Rich Presence localisation tokens, launch options and "Join Game" configuration all need back-end settings, so they are unavailable ([gs-intro]).
  - Public lobby search is polluted, so use invisible or friends-only lobbies plus invites, or a lobby-data filter.
- **[verified] Public release path:** your own App ID costs the Steam Direct fee of "$100.00 per product", recoupable after $1,000 adjusted gross revenue ([Steam Direct][sw-direct]). Moving from 480 to a real ID is one setting (Project Settings › Steam › Initialization, or the `steamInitEx(app_id)` argument) ([gs-init]). **[inference]** Shipping a public build on 480 is not a real path. Keep the App ID in one config value so the switch blocks nothing.

## 2. Godot 4.7 compatibility and prebuilt binaries

- **[verified]** Godot 4.7.2-stable is the current stable (2026-08-18). 4.8 is at rc1 (2026-11-27). (GitHub API, `godotengine/godot` and `godotengine/godot-builds` releases)
- **[verified] Current GodotSteam is v4.24** (2026-11-08), built against **Steamworks SDK 1.65**. Releases come in two flavours ([Codeberg releases][gs-rels]):
  - **Module** (a custom-built editor plus matching export templates): assets `*-g472-s165-gs424-*` for **Godot 4.7.2** (and 4.5.2). Editors exist for linux64, linuxarm64, macos, win32 and win64. The templates tarball contains `linux64/godotsteam.472.template.x86_64` (+ debug), linuxarm64, `macos/macos.zip`, win32 and win64, each with `libsteam_api` / `steam_api64.dll` alongside (I listed the tarball today).
  - **GDExtension plug-in** `v4.24-gde` (2026-11-07), `godotsteam-4.24-gdextension-plugin-4.4.zip`. Its `.gdextension` has `compatibility_minimum = "4.4"` and ships ([inspected the zip][gs-rels]):
    - `linux.x86_64`, `linux.arm64`, `linux.x86_32`
    - `windows.x86_64`, `windows.x86_32`
    - `macos` → `libgodotsteam.macos.template_{debug,release}.universal.dylib` plus `libsteam_api.dylib` (**universal, ARM + Intel**)
    - `android.arm64`
- **[verified]** The GDExtension branch was merged into the main `godot4` branch in 4.22. Both flavours now share one code base ([gs changelog][gs-changelog]). The docs say both "behave exactly the same using the same code-base underneath". The plug-in works with stock Godot editors and templates, while the module needs its own templates ([gs-intro]).
- **[verified] Godot 4.7-specific breaks:** "4.20 | Godot 4.7 changed callable_method_pointer.h to callable_mp.h which will break backwards compatibility" (module builds). 4.23 fixed compiling and GDExtension crashes on versions older than 4.7 and 4.6. ([readme in plug-in zip / gs-changelog])
- **[verified] Steam Deck.** There is no separate Deck build. The Deck runs the Linux x86_64 binaries. 4.21 removed `isSteamRunningOnSteamDeck()` in favour of SDK 1.65's `isRunningOnSteamHardware()` / `isRunningUnderProton()` ([gs-changelog], [gs utils class][gs-utils]). The Windows-build-under-Proton caveat (SDK 1.63+ needs Proton 10.0-4 or newer) applies only if you ship Windows builds to the Deck ([gs windows issues][gs-win-issues]).
- **[verified] macOS signing.** Notarization means codesigning the GodotSteam library in `addons/godotsteam/osx/` before export ([gs mac export][gs-mac-export]). **[uncertain]** That doc names `libgodotsteam.macos.template_release.framework`, but the 4.24 zip ships a `.universal.dylib`, so the doc lags the artifact.
- **[verified] Licence:** MIT ("Copyright (c) 2015-Current | GP Garcia, Chris Ridenour, and Contributors"), from `license.md` in the plug-in zip.
- **[verified] Language:** there is no official C# build. Use GDExtension plus community bindings, and the C# wrapper for SteamMultiplayerPeer is an unmerged PR ([gs C# tutorial][gs-cs]). This is relevant to [ticket 05](../issues/05-gdscript-vs-csharp.md).
- **[uncertain]** The module's `macos.zip` template should be universal, like Godot's own macOS templates, but I did not unzip it. The GDExtension's universal dylib is confirmed.

## 3. Running as a non-Steam game shortcut

- **[verified] How Steam needs the App ID.** `SteamAPI_Init` fails if the Steam client is not running, and "will not initialize if it does not know the App ID of your game". Outside a Steam launch, the App ID comes from `steam_appid.txt`, which "allows you to develop and test without launching your game through the Steam client". ([Steamworks: API overview][sw-api])
- **[verified] What GodotSteam does.** When an App ID is passed to `steamInit` / `steamInitEx`, or set in Project Settings, GodotSteam calls `OS.set_environment("SteamAppId", …)` and `("SteamGameId", …)` and then `SteamAPI_InitEx` ([godotsteam.cpp, lines ~487-545][gs-cpp]; [gs-init]). The App ID is therefore baked into the app, not taken from how Steam launched it.
- **[verified]** `SteamAPI_RestartAppIfNecessary` relaunches the executable through Steam if Steam did not launch it ([sw-api]). **[inference]** TabWith must not call it while on 480, or it would try to launch SpaceWar.
- **[verified]** GodotSteam says the overlay "should work fine when the exported game is run through the Steam client … This should also work when the game is run as a non-Steam game." Overlay from the *editor* is unreliable ([gs common issues][gs-common]).
- **[inference] Answer: yes, it should work.** A non-Steam shortcut with Steam running is the same case as "running outside Steam with an App ID supplied". GodotSteam supplies 480 through environment variables before init, and that overrides the shortcut's own `SteamGameId`. Lobbies and P2P need only an initialised, logged-in Steam client.
- **[uncertain] Test on real hardware:**
  1. Deck Game Mode, where non-Steam shortcuts are the only launch path. Check whether overriding `SteamGameId` affects overlay injection, the per-shortcut Steam Input controller config, or how the Deck attributes the running app.
  2. Whether each friend's Steam account needs SpaceWar "in the library". The Steamworks overview says "Your game must show up in your Steam library" ([sw-api]), and 480 is free, but I found no doc on how it gets there.

## 4. SteamMultiplayerPeer vs raw messages

- **[verified]** `SteamMultiplayerPeer` is part of the main GodotSteam build from **4.17** onward. The standalone `multiplayerpeer` repo is retired, and its last release, v4.16.2, targeted Godot 4.5.1. ([gs MP how-to (deprecated)][gs-mp-howto], [gs MP changelog][gs-mp-changelog]) It ships in both the module and the GDExtension (`godotsteam_multiplayer_peer.cpp` in both `godot4` and `gdextension` branch trees).
- **[verified] What it is.** A `MultiplayerPeer` "that connects Steam Networking Sockets to Godot's high level multiplayer API". You assign it to `multiplayer.multiplayer_peer`, after which `@rpc`, `rpc_id`, `MultiplayerSpawner` and `MultiplayerSynchronizer` work as they do with ENet. API ([SteamMultiplayerPeer.xml][gs-mp-xml]):
  - `create_host(virtual_port)` gives peer ID 1 and uses `CreateListenSocketP2P` plus a poll group.
  - `create_client(host_steam_id, virtual_port)`, `add_peer(steam_id)` (`connectP2P` under the hood).
  - Lobby helpers `host_with_lobby(lobby_id)` and `connect_to_lobby(lobby_id)`, which connect to all members.
  - `get_peer_id_for_steam_id` / `get_steam_id_for_peer_id`.
  - Flags `no_nagle`, `no_delay` and `server_relay`.
- **[verified]** The tutorial flow: the host calls `create_host` in `lobby_created`, and the joiner calls `create_client(Steam.getLobbyOwner(lobby))` in `lobby_joined`. `server_relay = true` routes client-to-client traffic through the host ([gs MP tutorial][gs-mp-tut]). The tutorial says the code is "intentionally simplified; it should not be used for production".
- **[verified] Still maturing.** Recent MP fixes:
  - 4.20: crash when a lobby member leaves.
  - 4.22.1: wrong singleton check in `close`.
  - 4.23.2: "poisoned client" bug.
  - 4.24: "peer ID claim during setup and bad peer rejection".
  ([gs-changelog])
- **[verified] Raw alternative.** GodotSteam binds `ISteamNetworkingMessages` (`sendMessageToUser`, `receiveMessagesOnChannel`, `acceptSessionWithUser`, `network_messages_session_request` signal) and `ISteamNetworkingSockets` ([gs networking messages tutorial][gs-nm-tut], [sw-msgs]). You then do your own serialisation, peer bookkeeping and session-accept handling.
- **[inference] Trade-off for TabWith's host-authoritative Command relay:**
  - **SteamMultiplayerPeer** keeps the transport behind Godot's `MultiplayerPeer` seam. ENet or WebSocket fallbacks (section 5) become a swap of the peer object, with the same RPCs or the same Command messages. You inherit the MultiplayerAPI's peer-ID model and its recent bug history.
  - **Raw Messages** are simpler to reason about for two people and small reliable Commands. They tie the session code to Steam unless you write your own transport interface.
  - Either way, Commands should travel as reliable messages on one channel to keep ordering.

## 5. Fallbacks

**ENet over Tailscale.** Godot's default `ENetMultiplayerPeer` needs the host reachable over UDP. Godot's docs say internet play otherwise needs a forwarded UDP port and a shared public IP ([Godot high-level multiplayer, 4.7][godot-hlm]). Tailscale removes that: both friends join one tailnet, and the client connects to the host's stable `100.x` address. Tailscale "tr[ies] various NAT traversal strategies to establish a direct UDP tunnel". If hard NAT or blocked UDP prevents that, it falls back to peer relays or DERP relays, which are "reliable but have limited quality of service". All paths are WireGuard-encrypted ([Tailscale: connection types][ts-conn]). The upside: no Steam dependency, the same MultiplayerAPI code, and a lag-tolerant tab editor would barely notice relay latency. The downsides: both people must install and sign in to Tailscale, it is unusable for a public release (strangers will not share a tailnet), and **[uncertain]** Tailscale on the Deck's read-only SteamOS needs a community or manual install. I found no official Tailscale SteamOS page.

**Small WebSocket relay.** Godot's `WebSocketMultiplayerPeer` plugs into the same MultiplayerAPI: `create_server(port, bind, tls_options)` / `create_client("wss://…")`, with TLS through `TLSOptions` ([Godot WebSocketMultiplayerPeer][godot-ws]). A tiny always-on server (a headless Godot export, or any WebSocket relay that forwards messages within a "room") would be the rendezvous point. Both friends connect *outbound* over TCP/443, which survives any NAT or firewall. The upside: it works everywhere with no Steam and no VPN, and it is the natural shape for a public release. The downsides: you host and pay for a server, and you need room codes or auth, TLS certificates and abuse limits. TCP head-of-line blocking is irrelevant for small Command traffic. **[inference]** If the session protocol is written against `MultiplayerPeer` (or a thin own interface), Steam, ENet and WebSocket stay interchangeable.

---

## Sources

[gh-overflow]: https://github.com/GodotSteam/GodotSteam/releases/tag/v4.24
[gs-rels]: https://codeberg.org/godotsteam/godotsteam/releases
[gs-cpp]: https://codeberg.org/godotsteam/godotsteam/src/branch/godot4/godotsteam.cpp
[gs-mp-cpp]: https://codeberg.org/godotsteam/godotsteam/src/branch/godot4/godotsteam_multiplayer_peer.cpp
[gs-mp-xml]: https://codeberg.org/godotsteam/godotsteam/src/branch/godot4/doc_classes/SteamMultiplayerPeer.xml
[gs-changelog]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/changelog/godot4.md
[gs-mp-changelog]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/changelog/multiplayer_peer.md
[gs-mp-howto]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/howto/multiplayer_peer.md
[gs-mp-tut]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/tutorials/multiplayer_peer.md
[gs-nm-tut]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/tutorials/networking_messages.md
[gs-init]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/tutorials/initializing.md
[gs-intro]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/getting_started/introduction.md
[gs-lobbies]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/tutorials/lobbies.md
[gs-friends-lobbies]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/tutorials/friends_lobbies.md
[gs-common]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/issues/common_issues.md
[gs-win-issues]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/issues/windows_issues.md
[gs-utils]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/classes/utils.md
[gs-mac-export]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/tutorials/mac_export.md
[gs-cs]: https://codeberg.org/godotsteam/godotsteam-docs/src/branch/master/docs/tutorials/c-sharp.md
[sw-api]: https://partner.steamgames.com/doc/sdk/api
[sw-example]: https://partner.steamgames.com/doc/sdk/api/example
[sw-net]: https://partner.steamgames.com/doc/features/multiplayer/networking
[sw-msgs]: https://partner.steamgames.com/doc/api/ISteamNetworkingMessages
[sw-sdr]: https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay
[sw-mm]: https://partner.steamgames.com/doc/features/multiplayer/matchmaking
[sw-direct]: https://partner.steamgames.com/steamdirect
[godot-hlm]: https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html
[godot-ws]: https://docs.godotengine.org/en/stable/classes/class_websocketmultiplayerpeer.html
[ts-conn]: https://tailscale.com/kb/1257/connection-types

- GodotSteam releases (Codeberg, primary): <https://codeberg.org/godotsteam/godotsteam/releases>
- GodotSteam source, `godot4` branch: <https://codeberg.org/godotsteam/godotsteam/src/branch/godot4>
- GodotSteam docs source: <https://codeberg.org/godotsteam/godotsteam-docs> (rendered at <https://godotsteam.com>, which blocked fetching)
- Steamworks: <https://partner.steamgames.com/doc/sdk/api>, <https://partner.steamgames.com/doc/features/multiplayer/networking>, <https://partner.steamgames.com/doc/api/ISteamNetworkingMessages>, <https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay>, <https://partner.steamgames.com/doc/features/multiplayer/matchmaking>, <https://partner.steamgames.com/doc/sdk/api/example>, <https://partner.steamgames.com/steamdirect>
- Godot 4.7 docs: <https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html>, <https://docs.godotengine.org/en/stable/classes/class_websocketmultiplayerpeer.html>
- Tailscale: <https://tailscale.com/kb/1257/connection-types>
