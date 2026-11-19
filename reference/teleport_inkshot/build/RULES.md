# Teleporting build: shared rules for every session (2026-10-16)

- Studio: the WIP place (placeId 116196356143708). studio_id ec69de84-bd00-4668-ae6f-f9f4ee698be2 (re-check with
  list_roblox_studios; it changes on reconnect). Load tools: ToolSearch "select:mcp__Roblox_Studio__list_roblox_studios,
  mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,
  mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__search_game_tree".
- Read first: reference/teleport_inkshot/PLAN.md (the plan; ★ picks are approved, the teammate CARD IS REMOVED — never add
  one), reference/teleport_inkshot/code_map/MAP.md (code map from mirrors; re-check live before editing),
  ~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md (test runner, MCP limits).
- Edit existing scripts ONLY with multi_edit exact strings. Whole-file pushes only for scripts you created. Before
  editing, pull the live source to reference/teleport_inkshot/build/<stream>/before/ and note its checksum
  (h = (h*31 + byte) % 2^32); after, save to after/.
- NEVER start or stop a playtest (the coordinator does live checks, one at a time). Edit-mode previews are fine.
- Run FILTERED specs only (RunDetailed{Filter=...}), never the full suite. Run them in task.spawn and read results from
  an attribute if they may take > 20 s.
- File ownership (don't edit another stream's files; message the coordinator instead):
  * camera-input: MapController (main module), MapController.MapCamera, MapController.MapCursor,
    Shared.Config.InputConfig, Controllers.InputController(+InputBindings), PlayerConfig.SuperJump.Map, their specs
    (MapDiorama camera/lean tests, CrossPlatform, InputCamera, InspectGate).
  * mapview-motion: MapController.MapView, MapController.TargetPins, MapController.PinSpread, MapController.JumpMarkers
    (read only unless needed), MapDiorama marker tests, PinSpread spec.
  * incombat-server: server combat / damage / combatant-record code, its specs.
  * coordinator (main session): StarterGui.UI templates, UIController.MatchHud.Screens.StageMapScreen, HudScreens spec,
    Figma, the swap, full suite, playtests.
  * Hot files owned by OTHER sessions — don't touch: UIController.MatchHud, GameplayScreen, WeaponController,
    CameraController.
- Contracts between streams:
  * New template `StarterGui.UI.StageMapScreen.Screen` will contain: MapName, Description, Marker1 (same parts/size as
    today), `Close` (an ImageButton/TextButton holding the X well) with `Badge` (a key cap), `Version` (TextLabel), Weapons
    (kept hidden). No SuperJumpBar. The binder (coordinator) styles and animates Close/Badge/Version.
  * MapController (camera-input) connects `Screen.Close.Activated` (found like Marker1 is today) → close the map, and
    exposes `MapController.IsOpen()` and `MapController.Close()`.
  * Server (incombat-server) sets a boolean attribute `InCombat` on ReplicatedStorage.Combatants.<id> (true while the
    combatant dealt or took damage in the last 4 s). mapview-motion reads it through TargetPins for the red pulse.
- Keep notes: reference/teleport_inkshot/build/<stream>/CHANGES.md (what, checksums before/after, specs run, live checks
  owed). Don't write memory files. End with a short report.
