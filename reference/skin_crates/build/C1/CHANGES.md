# Skin crates build: helper C1 (show renderer), 2026-10-12

This is the client renderer for a crate opening. It has no networking. It ports `preview/src/session.js`, `fx.js`,
`crate.js` and `gun.js` to Roblox, using the same timings (from `CrateMath`), colours and sizes.

## Scripts (all new, WIP place)

| Script | Checksum | Local copy |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Crates` (Folder) | | |
| `Client.Crates.CrateShow` | 521337407 | `src/CrateShow.lua` |
| `Client.Crates.CrateFx` | 3720105154 | `src/CrateFx.lua` |
| `Client.Crates.CrateModels` | 2604979160 | `src/CrateModels.lua` |
| `Client.Crates.CrateReveal` | 3288917665 | `src/CrateReveal.lua` |
| `ServerStorage.DevTools.CratePreview` | 1206277014 | `src/CratePreview.lua` |
| `ServerStorage.Tests.Crates.CrateShow.spec` | 3428295512 | `src/CrateShow.spec.lua` |

No existing script was edited. The Bootstrap only loads `Controllers` and `Rendering`, so `Client.Crates` holds
plain modules, not units. To push again, serve `src/` on port 8874 and check the checksums with `checksum.py`.

## API (CONTRACT §4)

- `CrateShow.play(data, opts?) -> handle`. It builds every instance up front, parents the show folder
  (`CrateShow_<SessionId>`, not Archivable) and places everything for the clock's t, all in the same call.
- opts:
  - `Folder` (default `Workspace.InkFx.Crates`, created if missing);
  - `IsOpener`;
  - `Lod` `"Full"` | `"Lite"`;
  - `OriginCFrame` (Pedestal);
  - `Clock` (default `workspace:GetServerTimeNow`);
  - `OnOpen(bestOrder)`;
  - `OnEnd()`.
- Extras on opts:
  - `OpenerPosition() -> Vector3?`: where the guns fly at Collect. Default: the origin + 3.4 up.
  - `Camera() -> Vector3?`: the viewer the guns turn to. Default: `CurrentCamera`.
- `handle:Step(now?)`:
  - It is deterministic in `now - StartAt`.
  - One-shots (`Open` → OnOpen, `Sparkles`, `Confetti`, `MythicSparkles`) fire only when crossed during a Step.
  - At `t >= End` it destroys everything and calls `OnEnd` once. A show already over at play ends inside `play()`.
- `handle:Stop()` destroys everything now. It does not call OnEnd.
- `handle:IsDone()`.
- `handle:GetState()` returns:
  - `{SessionId, T, Phase, Done, Lod, Count, Best, Instances, Fired}`;
  - `Crates[k]`: `{Slot, SkinId, Tier, Pos, Shown, LidOff, SeamTier, Gun, Card, Melt}`.
  - Phase is one of Wait / Drop / Settle / Charge / Reveal / Collect / Melt / End.
- `handle:Shake(now?) -> Vector3` is the opener's camera kick from session.js. `CrateShow.shakeAt` is the pure version.
- `handle.Times`, `.StartAt`, `.SessionId`, `.Folder`.
- `CrateShow.positions(data, opts?)` returns the floor points:
  - Plate: `Items[k].Pos`.
  - Pedestal (or no Pos): `OriginCFrame` + `CrateMath.layout`, with X = right and Z = forward (LookVector).

## Look decisions

- **Ink colours** follow reference/vfx_color:
  - Floor ink (splat Decals, landing globs) is lit, in the raw colour, so it renders like the paint.
  - Unlit ink (marker SurfaceGui, fall-streak Beam) uses `ShotVfx.paintTint` at Brightness 2.
  - Light effects (beam, flash, rings, sparkles, the Neon open globs) use the raw rarity colour.
  - ShotVfx lives at `Client.Rendering.ProjectileRenderer.ShotVfx`, not under FXController. It is looked up lazily
    and protected.
- **Splats** use the group's white splat silhouettes (InkSplatterScreen Splat1–5), tinted by `Decal.Color3`. The
  glow sprite is the coin glow `133418377138852`. The particles use only `rbxasset://` textures:
  - `sparkles_main.dds` for the sparkles;
  - `whiteCircle.png` for the ink globs, and squashed into flipping confetti.
- **Seam:**
  - It shows the crate's Accent before thump 1, then `CrateMath.tierShown`.
  - Tier colours come from Rarity.lua; Mythic falls back to `#FFC93D`.
- **Lid:** it lands flat, easing from its spin to the nearest half-turn in 0.1 s. The preview snaps it upside down.
- **Gun:** `WeaponModels.clone`, scaled so it is 3.8 studs long (1 crate) or 3.4 (2+), clamped to 1.15–2.0×. The
  Ink AK comes out at about 1.4×.
- **Card:** the BillboardGui is AlwaysOnTop, with MaxDistance 260. With 5 or more crates, only Rare and better get a
  card (PLAN §5.3).
- **Lite** builds the crate, its seam, the beam and the card. It has no gun, globs, splats, marker, rings, lights or
  particles.

## Performance and the instance budget (lead: ≤ ~600 for a ×10 Full show)

- **Shared instances.** C2 measured about 1,940 instances on the first build. Effects that never overlap now share
  instances:
  - one flat part for the marker, then the landing ring, then the open ring;
  - one Beam for the fall streak, then the rarity beam, with no separate white core;
  - one glow sprite for the charge glow and the flashes; the PointLight sits in the crate's `Inner` part.
- **Particles instead of parts.**
  - Ink globs are particles: one emitter per crate, on a `Burst` attachment that the confetti shares. The bursts
    are the one-shots `LandGlobs` and `OpenGlobs`, and they move the attachment before they emit.
  - Sparkles emit from the crate's `Inner` top. There is no extra volume part.
- **Decor.** It is on the front face only (the face toward the opener), plus Street Paint's lid top. Frames have no
  corners where roundness can't be seen.
- **Card.** The card has no pill outline.
- **Per Step:**
  - one BulkMoveTo;
  - a crate or lid that hasn't moved isn't moved again;
  - sizes are rewritten only while the squash changes by more than 0.001;
  - Enabled flags are written only when they change.
- **Measured after the cut:** a ×10 Full show is 551 instances for each crate type, ×10 Lite is 318, and a ×1
  Legendary is 64.
- **Before the cut:** in Edit mode (noisy, with other sessions running), building a ×10 show took 36–210 ms, most of it
  probably Explorer overhead. A Step took 0.85–1.4 ms at p50 and 3.4–6 ms at p95. This still needs measuring in a
  live client.

## Verification

- **Specs:** `Crates/CrateShow` passed 12 / 0 / 0. The cases are:
  - the placeholder contract names;
  - a template replacing the placeholder;
  - a full timeline that builds once, never adds an instance, cleans up and fires OnOpen / OnEnd once;
  - a late start at t = 5 that skips the one-shots already past;
  - a show already over at play;
  - Lite with no particles, globs, splats or guns;
  - a ×10 Full show staying at or under 600 instances for every crate type;
  - the Pedestal layout coming from OriginCFrame;
  - the Plate positions;
  - the reveal pose;
  - the labels;
  - the shake.
- **Captures** (`captures/`): CratePreview with a manual clock in Edit mode. They were taken before the instance cut,
  so their globs are still parts and the decor is on more faces.
  - ×1 StreetPaint Legendary: fall marker, land, charge (red seam), open, reveal + card.
  - ×10 NeonArcade with mixed tiers: land, charge (seam tiers 1–5), open, reveal (4 cards: Rare+).
  - CosmicVault Epic: open and collect / melt.
- **Edit-mode capture caveats:**
  - BillboardGuis don't draw in Edit captures, so `preview:FlatCards()` copies the shown cards into a 2-D overlay at
    their projected spot.
  - Particles run on real time there, so they don't follow the manual clock.
  - The Titles helpers' StarterGui preview overlays covered several captures. Wait for their overlay to go before
    capturing.

## Left / owed

- **Live playtest checks.** Run the show through C2's CrateController on the LobbyPlate. Check it under the lobby's
  lighting, check the 3-D card, the particles' timing and client performance.
- **Template contract:** `ReplicatedStorage.CrateModels.<CrateId>` must pivot at its bottom centre. With a
  PrimaryPart, set `PrimaryPart.PivotOffset`.
- **Camera kick** (opener only, `handle:Shake`): wiring it needs CameraController, a hot file. That is for the lead
  or C2.
