# Lobby Minimal — BUILD contract (read first; binding for every session)

**User, 2026-10-29:** "After the plan is completely finished please look everything over and implement all of the
UI, make sure everything is scaled for Mobile, Console, and PC." → build **every ★ pick** of `../PLAN.md` and each
screen's `NOTES.md` (no question is open: unanswered = ★). Go-live skill: `~/.claude/skills/roblox-ui-go-live`
(read its SKILL.md + references/gotchas.md once). Place: WIP (`list_roblox_studios` → "WIP (placeId 116196356143708)").

## Shape (same for every screen)

- **One switch:** `ReplicatedStorage.Shared.Config.MinimalStyle` attribute `LobbyStyle` = `"Minimal"` (default) or
  `"Current"` (rollback: every screen binds today's design; no code change). Read it with `MinimalStyle.isMinimal()`.
- **The minimal frame is a Frame named `Minimal` inside the live ScreenGui** (beside today's `Screen`), built in Edit by
  your builder script with `MinimalKit`, anchored 0.5 / 0.5 everywhere. Each screen's existing dispatcher binds your
  new binder when `MinimalStyle.isMinimal() and gui:FindFirstChild("Minimal")`, else today's binder (unchanged). When
  the minimal binder binds it hides `gui.Screen` (and today's binder never sees `Minimal`). New screens (SoonScreen,
  CrateOpenScreen) are whole ScreenGuis.
- **Build into Drafts first:** `StarterGui.UI.Drafts.LobbyMinimal.<ScreenName>` (a Folder holding your `Minimal`
  Frame; new screens: the whole ScreenGui). Nothing changes live until the lead's swap moves it into
  `StarterGui.UI.<ScreenName>` (and registers new screens). Your dispatcher edit is harmless before that (no `Minimal`
  child → today's binder).
- **Scaling (the user's "Mobile, Console, and PC"):** `MinimalKit.screen(gui)` → `Minimal > Scrim + Canvas (UIScale
  "Fit")`; `MinimalKit.fit(root, canvas, onMode)` sets Desktop 1920 × 1080 (Fit = min(W/1920, H/1080)) or Phone
  1097 × 507 when the screen is < 500 pt tall (Fit = min(W/1097, H/507)). Children are placed in Scale of their parent
  from design px (`Kit.place`). Your screen's layout is CODE (a `Layout(refs, mode)` function in your binder or model)
  so the phone layout from your NOTES can re-place the same parts: the builder calls it with "Desktop", the binder
  calls it again from `onMode`. Touch targets ≥ 44 px design in phone mode (≈ 34 pt at 0.77); primary ≥ 56.
  Console: a default gamepad selection, NextSelection links (or `UiFx.LinkSelection / LinkGrid`), LB / RB tabs, B back,
  the K6 ring (`Ring` child) on `SelectionGained`.
- **Motion:** only the kit's K1–K10 through `Kit.motion()` driven by your binder's `Step(dt)` (deterministic; Edit
  tweens never move). No goo, drips, glows, splat wipes.
- **Kit API:** the header of `build/lead/code/MinimalKit.lua` (builders + runtime fx). In Edit:
  `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()`
  `local Kit = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.MinimalKit)`.
  Need something the kit lacks? Message the lead with the exact ask; don't fork it. Icons: `Kit.Icons.<name>` (ids
  filled by the lead's upload; names = the HTML kit's list + `spinner`, `chevron`, `dot`).
- **Picture assets you need** (guns, skins, crates): reuse ids already in the place (WeaponModels.icon viewports,
  LoadoutStage.picture, InventoryModel.CrateIcons, ItemCatalog, the Loadout card art). No new uploads unless you ask.

## Who owns what

| Session | Scripts / instances it may write | Server work (★) |
|---|---|---|
| **lead** | `Shared.Config.MinimalStyle`, `Client.UI.MinimalKit`, icon uploads, **SoonScreen** (Shop + Pass), PassController / LobbyFlow / LobbyController routing for Shop + Pass, `Keys.UiScreens`, `ScreenPolicy`, `OpenWipe`, `UiScreens`, UIKit + Lobby count specs, the swap, full suite, the playtest | — |
| **lm-weapons** | `LobbyController.Screens.WeaponsScreen` (dispatcher), new `WeaponsScreenMin` (+ its model/specs), `LoadoutStage` (`Calm` option), Drafts.LobbyMinimal.WeaponsScreen | **W3** `SkinByGun` (schema v13 + migration + Types.Player), `RequestWearSkin` (+ RequestSchemas validator, RemoteFuzz/Contracts counts: tell the lead the new counts) |
| **lm-inventory** | `InventoryController.InventoryScreen` (dispatcher), new `InventoryScreenMin` (+ model section / specs), the one controller line (Quests in State), Drafts.LobbyMinimal.InventoryScreen | — |
| **lm-crates** | `CrateController` (`OpenerUi` switch), new opener-frame binder + **CrateOpenScreen** draft (whole ScreenGui), `InventoryController.CrateHandoff` switch (agree the code with lm-inventory: one owner per file; lm-crates writes the Flow/handoff part, lm-inventory the binder), CrateFeed restyle, specs | **C11** CrateCore `StartAt` queue + `CrateConfig.QueueMax` |
| **lm-gamemodes** | `GamemodesController` (dispatcher + StayOpen / Cancel / FoundHold / default pick / binds), new `GamemodesMinimal` binder + model section, `MatchmakingController` (`HideUnder` only), Drafts.LobbyMinimal.GamemodesScreen | — |

Anything else (Keys, ScreenPolicy, LobbyFlow, LobbyController's main module, UiScreens, InputRouting, OpenWipe,
UIKit specs, LobbyHud): **ask the lead** with the exact edit. One owner per script; if two of you need one file,
agree by message who writes it, and say so in both CHANGES.md files.

## Studio rules (shared Studio; other builds run in it too)

- **Edit only.** Never start or stop a playtest (the lead does the one playtest). Before each batch of Edit calls,
  `get_studio_state`; if it is in Play, it's someone's playtest: wait (read-only `script_read` / `script_grep` still
  work). The shared playtest lock is `reference/admin_dashboard/build/.playtest_lock/owner` (a peer's, until its
  `until`).
- **Pull → push with checksums** (skill `gen_pull.py` / `gen_push.py`; `expect` the pulled checksum, `"new"` for new
  modules). Never overwrite a script that changed since your pull: re-pull and merge. `loadstring`-compile big
  sources before pushing. Your own `serve.py` port: lead 8901, lm-weapons 8903, lm-inventory 8905, lm-crates 8907,
  lm-gamemodes 8909 (check `lsof -ti tcp:<port> -sTCP:LISTEN` first; stop it when done).
- **Specs:** filtered runs only (your spec + your feature folder, e.g. `{ Filter = "Inventory" }`); never the full
  suite (the lead runs it). Spec names: `<YourBinder>.spec` in the feature's Tests folder.
- **Records:** `reference/lobby_minimal/build/<screen>/` with `pull/ before/ code/ captures/ CHANGES.md` (what's
  built, bytes + checksums, specs, previews, device check, not done). Don't write memory files.

## Done means (per screen)

1. Template builder run → `Drafts.LobbyMinimal.<ScreenName>` (desktop), every anchor 0.5 (asserted).
2. Binder + dispatcher + model/specs pushed, compiled, checksum-verified; filtered specs green (both binders).
3. Edit preview through FreshRequire on a non-Archivable clone: `screen_capture` desktop, phone (force the root to
   844 × 390 / 1097 × 507 by setting `Minimal.Size = UDim2.fromOffset(w, h)` on the clone), and gamepad focus.
4. **Device check at 11 sizes** (resize the clone's `Minimal` root, `Fit:Refresh()`, Step, then dump every visible
   GuiObject's AbsolutePosition/Size): nothing off the root, nothing overlapping that shouldn't, touch targets ≥ 44
   design px on phones, text ≥ 13 design px. Sizes: 1920×1080, 2560×1440, 3840×2160, 1366×768, 1280×720, 1024×768,
   1180×820, 932×430, 844×390, 800×360, 667×375 (the last four = phone mode).
5. Server work (W3 / C11) pushed with its specs, and the counts you changed sent to the lead.
6. A short report to the lead (`InkShot Lobby Frames redesign`): what's in Drafts, scripts + checksums, spec
   numbers, device check result, what the swap must do (moves, registrations, switches), anything not done.

## Timeline

- Studio is in a peer's playtest until ~01:21Z. Until then: pull read-only, write code + builder + specs locally.
- The lead pushes MinimalStyle + MinimalKit (+ icons) first and messages "kit pushed". Build templates after that.
- The lead swaps everything together, runs the full suite and one playtest, then reports to the user.

## Kit updates log (read this when you resume; messages to sessions are rate-limited)

- **01:03Z kit v1 pushed:** MinimalStyle 6002 / 1501666347, MinimalKit 49384 → 49766 / 524458077 (comingSoon fix).
  Rule: place a container (Kit.place) BEFORE building its children (Kit.place reads the parent's DesignW / DesignH).
- **01:15Z MinimalKit 50595 / 75935393:** BUG FIX in `Kit.fader` — Refresh used to re-capture bases, so a reveal hidden
  with `Set(false)` captured transparency 1 and never showed again. Now bases are captured once, `Refresh` only adds new
  instances, `fader:Capture(inst)` re-bases one you changed on purpose. New button Kind **"Quiet"** (S1 + line, hover S2;
  the shell's Back). Icons: `Kit.Icons.<name>`, `Kit.Coin`, `Kit.Gem` are real asset ids now.
- **01:40Z MinimalKit 51133 / 4225262318:** `Kit.reveal` owns `Visible` but now respects the attribute
  **`LayoutHidden = true`** (set it on parts your layout hides: phone drops, topic-only parts) — don't fight it in Step.
  `reveal:Rebase()` now means "the layout just re-placed obj" (base = obj.Position); call it after every re-layout
  (same for `fxButton:Rebase()`). Phone shell: Back is 112 × 56 (≥ 34 pt on a 667 × 375 phone), title after it; the
  footer hints get LayoutHidden on phones.
- **11:50Z MinimalKit 52084 / 3124902407 (live playtest fix):** `Kit.wire` sets `SelectionImageObject`: blank when
  you pass `OnFocus` (you draw the focus), else the K6 lime ring. Roblox's blue selection box no longer shows.
- **Device check without screen_capture** (Studio stops drawing when it's in the background): `build/tools/dump_layout.lua`
  (bind your preview, `D.dump(root, binder, sizes, "http://127.0.0.1:<your port>/save?dir=dumps&name=<screen>")`;
  your binder needs `:Refit()` = fitter:Refresh(), because AbsoluteSize signals don't fire in Edit) +
  `build/tools/render_dump.py <dump.json> <out.html>` (prints off-root / small text / small phone targets; screenshot
  with `node kit/record.mjs <out.html> <port> page <out.jpg> <w> <h>`). Copy dump_layout.lua under your serve root.

## Decisions log (lead answers; read when you resume — direct messages are paused until the user types)

- **W3 (lm-weapons, 01:40Z): (b)** — additive `SkinByGun` with NO schema version bump (known field, default {}, no
  migration; reversible). Keep the fallback when `actions.WearSkin` is missing. Before pushing server code, write the
  RequestSchemas validator / Contracts / RemoteFuzz count changes into `build/weapons/CHANGES.md` "for the lead".
