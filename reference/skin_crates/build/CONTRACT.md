# Skin crates build contract (2026-10-12)

Making `reference/skin_crates/PLAN.md` live in the **WIP** place, with the user's answers below. The look and timing
are already designed and coded in JavaScript in `reference/skin_crates/preview/src/` (`session.js` = timeline +
layout, `fx.js` = effects, `crate.js` = placeholder models, `gun.js` = reveal gun + card, `ui.js` = opener overlay).
The Roblox code **ports those** (same timings, colours, sizes). The videos in `reference/skin_crates/media/` are the
target look, except where §0 changes it.

## 0. User decisions (2026-10-12) — these override PLAN.md

| | Decision |
|---|---|
| Where | **Crates open only in the lobby, and every lobby player sees it.** The lobby is now the shared walkable plate (`Workspace.LobbyPlate`, peer session "lobby plate", LIVE today; see `reference/lobby_plate/CHANGES.md`). Crates drop in front of the opener's walker on the plate. In a round: never. If the plate is off (`LobbyPlateConfig.Enabled = false`), the show plays in front of the opener's pedestal (`Workspace.InkLobbyStage.PedestalTop`) for the opener only. |
| Word | "Crate" everywhere. |
| Mythic | A crate rolls Mythic only if its pool has a Mythic skin. **None does yet**: every crate tops out at Legendary (the former Mythic skins are second Legendaries). Do **not** add Mythic to `Rarity.lua` in this build. Code must still handle a "Mythic" tier string (CrateConfig.Tiers has it) for later crates. |
| Duplicates | A skin the player already owns refunds **half the crate's Value** in coins (`CrateConfig.refundOf`). No other payout. |
| Pity | None. |
| Charge hint | Yes: the seam glow climbs to the real rarity on the last thump (`CrateMath.tierShown`). |
| ×N | All crates of one opening open together; the best gets the opener's slam text; a results strip lists all. |
| Opening | **Only admin commands give and open crates for now.** No player panel, no new client→server remote, no shop. |
| Skins | Each skin will later get **its own model and VFX** (user). This build gives each a placeholder SkinLook look (Ivory / Dark colours + materials from `CrateConfig.Skins[].Look`). |
| Schema | **v8** (Titles took v7, already live). |

## 1. Ownership (who may edit what)

| Area | Owner | Scripts |
|---|---|---|
| Shared data | **lead** (done) | `ReplicatedStorage.Shared.Config.CrateConfig` (checksum 3177756399), `ReplicatedStorage.Shared.Crates.CrateMath` (627312598). Read-only for helpers; ask the lead for changes. |
| A. Catalog + skins + data | helper **A** | `Shared.Config.ItemCatalog` (crate skins only: small hunks, the Titles build edits title cosmetics in the same file); `Server.Services.InventoryService.Ownership` (only if crate skins would auto-unlock); `ReplicatedStorage.WeaponSkins.<SkinId>` look folders (36 new); `DataService.ProfileSchema` / `Migrations` (v8 `Crates`, `CrateLog`); `Shared.Types.Player`; the fixture `Tests.Data.Fixtures.ProfileV8`; updates to pinned specs `Tests.Data.ItemCatalog.spec`, `Tests.Weapons.SkinLook.spec`, Migrations goldens; new specs `Tests.Crates.CrateConfig*` |
| B. Server + admin | helper **B** | `Server.Services.CrateService` (new unit) + children (`CrateRoll`, `CratePlacement`, …); `AdminService.Commands.crate`, `.opencrate`, `.craterig` (new); admin catalog spec pins if any; new specs `Tests.Crates.CrateRoll*`, `Tests.Crates.CrateService*`, `Tests.Crates.CrateAdmin*` |
| C1. Show renderer | helper **C1** | `StarterPlayer.StarterPlayerScripts.Client.Crates` (new Folder): `CrateShow`, `CrateModels` (placeholder builder), `CrateFx`, `CrateReveal` (gun + card); `ServerStorage.DevTools.CratePreview` (Edit-mode preview helper); specs `Tests.Crates.CrateShow*` |
| C2. Controller + opener UI | helper **C2** | `Client.Controllers.CrateController` (new unit) + children (`CrateOverlay` opener UI, `CrateFeed`, `CrateLod`); specs `Tests.Crates.CrateController*` |

Never edit another owner's script. Hot files you must NOT edit: `LobbyController`, `LobbyWalk`, `LobbyView`, `FXController`,
`MatchHud`, `CharacterVisualController`, `WeaponController`, `CameraController`, `Remotes`, `RequestSchemas`. If you
need a change there, describe it in your report and the lead does it.

## 2. Shared data (lead, live)

`CrateConfig` (read its header): `Tiers`, `List`, `ById`, `Skins`, `SkinById`, `IsCrate`, `oddsOf`, `skinsOf`,
`refundOf`, `tierOrder`, `Timing`, `RefundFraction 0.5`, `MaxOpen 10`, `MaxOwned 999`, `MaxGive 100`, `LogSize 50`,
`FeedTier 5`. Crates: `StreetPaint` (Value 1500), `NeonArcade` (3000), `CosmicVault` (6000). Skin ids
`<ItemId>_<Name>` without spaces or dashes (e.g. `InkAK_HiScore`, `InkBurstRifle_ThrowUp`).

`CrateMath`: `times(count, bestOrder)` (Drops / Falls / Lands per drop index k, Charge, Thumps, Open, Reveal,
Collect, Melt, End — seconds from StartAt), `duration`, `layout(count)` (Vector3 offsets in the opener's frame:
X = opener's right, Z = opener's forward), `dropOrder(count)` (slot indices, drop order), `seedRandom(seed)`,
`tierShown(t, times, finalOrder)`.

## 3. The broadcast (B sends, C2 receives, C1 draws)

Every opening = ONE `Net.Server.FireAll("Notify", { Kind = "CrateShow", Text = "", Data = … })`:

```lua
Data = {
  SessionId = string,         -- unique
  UserId = number, DisplayName = string,
  CrateId = string,
  StartAt = number,           -- workspace:GetServerTimeNow() + CrateConfig.Timing.StartDelay
  Place = "Plate" | "Pedestal",
  Origin = Vector3,           -- opener's feet on the floor (Plate), or nil for Pedestal (each client uses its own PedestalTop)
  Yaw = number,               -- opener's facing: forward = CFrame.fromOrientation(0, Yaw, 0).LookVector
  Best = number,              -- highest tier order in Items (1..6)
  Refund = number,            -- total coins refunded
  Items = {                   -- IN DROP ORDER (index k = CrateMath times index k)
    { Slot = number,          -- CrateMath.layout slot index
      SkinId = string, ItemId = string, Rarity = string,
      Pos = Vector3?,         -- world floor point (Plate); nil for Pedestal (client: origin + layout offset)
      Seed = number,          -- tumble / lid / spin randomness
      Dupe = boolean, Refund = number },
  },
}
```

Legendary or better (`CrateConfig.FeedTier`): also `FireAll("Notify", { Kind = "CrateFeed", Text = "<DisplayName> unboxed Ink AK | Wildstyle", Data = { UserId, SkinId, Rarity, CrateId } })`.

Late join: CrateService keeps active sessions until `StartAt + duration`; when a player enters the lobby (Player
attribute `Deployed` becomes false, or joins), it `Fire`s each active CrateShow to that player. The client starts
mid-show from `workspace:GetServerTimeNow() - StartAt` (one-shot effects already past are skipped).

## 4. APIs between helpers

**CrateService (B, server unit):**
- `:Give(player, crateId, count) -> (ok, newCount | err)`.
- `:Count(player, crateId) -> number`.
- `:Open(player, crateId, count) -> (ok, data | err)`. It checks, in this order:
  - lobby only (`Deployed ~= true`);
  - `1 ≤ count ≤ MaxOpen`, and the player owns enough;
  - not busy: one opening per player until `StartAt + duration`.
- `:Rig(player, tier, count)`: session-only, own rolls only.

`Open`:
1. **Rolls.** A server `Random.new()`. Tier by `oddsOf`, then a uniform skin of that tier.
2. **Saves atomically.** One `InventoryService:GrantCopiesAsync(player, grants, apply)`. `apply(profile)` does all of this:
   - decrements `Crates`;
   - adds refunds to coins (clamped to CurrencyMax);
   - appends `CrateLog`.

   Duplicates are not granted again.
3. **Places the crates.** Origin = the walker's feet. Yaw = the walker's facing. Each slot is raycast onto
   `Workspace.LobbyPlate`, excluding Walkers. A slot is pulled toward the opener if it lands off the floor, on a
   ledge or stair, or inside a pillar.
4. **Broadcasts** (§3).

Errors are short user-facing strings (the admin command shows them).
- `DevBridge` (BindableFunction under the unit, Studio only): `State`, `Give {UserId, CrateId, Count}`, `Open {UserId, CrateId, Count}`, `Rig {UserId, Tier, Count}`, `FakeShow {UserId?, CrateId, Count, Rarities?}` (broadcasts a CrateShow with no data change, for client tests; Studio only).

**CrateShow (C1, client module; no network):**
- `CrateShow.play(data, opts) -> handle`. `opts`:
  - `Folder`: default `Workspace.InkFx.Crates`, created if missing;
  - `IsOpener`: boolean;
  - `Lod`: `"Full" | "Lite"`;
  - `OriginCFrame`: CFrame, for Pedestal;
  - `Clock`: a function returning server time; default `workspace:GetServerTimeNow`;
  - `OnOpen(bestOrder)`, `OnEnd()`: callbacks.
- `handle:Step(now)`: driven by CrateController each PreRender; deterministic in `now - StartAt`.
- `handle:Stop()` destroys everything. `handle:IsDone()`. `handle:GetState()` (for specs / DevBridge).
- It draws marker, fall, land, charge, open, reveal, collect and melt exactly as `preview/src/session.js` and `fx.js` do.
- **The reveal gun** is `LobbyController.WeaponModels.clone(ItemId, SkinId)`. It's in `Client.Controllers.LobbyController.WeaponModels`; require it, don't edit it.
- **The card** is a BillboardGui showing the rarity pill, the stars and "Ink AK | Name".
- **Parts:**
  - all client-only, Anchored, CanCollide / CanQuery / CanTouch false;
  - Massless, CastShadow where it helps;
  - collision group `InkwaveVisual` (`Keys.CollisionGroups`);
  - no Highlight.
- **Ink colours** go through `ShotVfx.paintTint` (find it; FXController owns ShotVfx — require it, don't edit it).
- **Lite LOD:** no globs, sparkles or confetti; crate, beam and card only.

**CrateController (C2, client unit):**
- Listens to Notify Kinds `CrateShow` and `CrateFeed`.
- Plays a show for every CrateShow while the local player is in the lobby (`Deployed ~= true`). Pedestal shows play only for the opener.
- Ends shows when the player deploys.
- One PreRender step for all shows.
- **LOD:** the opener is always Full; others are Full within 110 studs (at most 3 Full shows), Lite to 220, none beyond.
- **Opener UI** (`CrateOverlay`, a code-built ScreenGui, DisplayOrder 45, not a registered UiScreen):
  - slam text for Epic+ ("EPIC!" / "LEGENDARY!");
  - a screen-edge ink burst for Legendary+;
  - the results strip for 2+ crates: sorted best first, duplicates "+<refund>", disappears at the show's End + 2 s.

  The look is in `preview/src/ui.js`.
- **CrateFeed:** in the lobby, the lobby notice; deployed, the match HUD pill. Find the existing APIs. If it needs a
  hot-file edit, report it instead.
- `DevBridge`: `State`, `Preview {CrateId, Count, Rarities?, AsGuest?}` (plays a local fake show in front of the local
  walker with no server).

## 5. Placeholder crate models (C1)

One Part-built model per crate type, as in `preview/src/crate.js`:
- **Body**: a 3.4-stud box, 0.82 high;
- 4 corner posts and a bottom band;
- **Lid**: a slab + rim, with its own pivot;
- **Seam**: a Neon strip under the lid, recoloured during the charge;
- badges, using SurfaceGui text/frames (no uploaded images needed);
- **RevealAt**: an attachment on the body top.

Looks per type:

| Crate | Look |
|---|---|
| StreetPaint | Wood planks (WoodPlanks material), dark frame, lime "?" badge, spray stripes |
| NeonArcade | Black glossy, cyan + magenta Neon edge tubes, "PRESS START" SurfaceGui screen |
| CosmicVault | Deep purple / navy, gold Foil trims, gold star badge, gold gem on the lid |

Contract for the real model later: `ReplicatedStorage.CrateModels.<CrateId>` (Model with `Body`, `Lid`, `Seam`,
`RevealAt`), used instead of the built one when present.
