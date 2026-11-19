# Team outlines (red enemies / green teammates): changes to the WIP place

Done on 2026-10-03, in Studio only. Revised the same day: the user asked to remove the solid green fill that teammates got when out of sight, so the line-of-sight check that drove it is gone too. Teammates now get only the green outline, drawn through walls.

If an InkSync or Rojo sync overwrites these scripts, re-apply the edits below. New files are kept here in full.

## What it does (client only)

Each puppet already had one `Highlight` named "Accent" (the ink-coloured team outline). It now changes style with the combatant's **relation** to the local player. Relations apply only in the gameplay `MatchPhase` values: Intro, Playing, FinalPhase and Ended.

| Relation | Outline | Depth | Fill |
|---|---|---|---|
| Enemy | red `rgb(255,36,36)` | `Occluded`: visible only with a clear view | solid red `rgb(255,28,28)` for 0.12 s after each hit, then fades out over 0.2 s |
| Ally | green `rgb(52,235,74)` | `AlwaysOnTop`: drawn through walls and terrain | none (outline only) |
| Self / None | ink colour, 0.35 transparency (unchanged) | `Occluded` | unchanged (special glow, spawn flash) |

- **Who counts as an enemy** is the same rule as `CameraController.AimTargets`: team 0 (free-for-all) is hostile to everyone; otherwise different `TeamId` means enemy. An unknown team gets "None".
- **Submerged teammates:** a teammate swimming in ink (squid hidden) gets the green outline on its swim mound. A submerged enemy stays hidden.
- **Hit triggers:**
  - `WeaponController` `OnLocalImpact` with `HitCombatantId` (predicted, instant).
  - The server's `CombatFeedback` with Amount > 0 and not Blocked (confirmed).
- No server changes, no new remotes, no new Highlight instances: the count stays at one per combatant, under the 31-Highlight cap.
- All tunables are in `CharacterVisualConfig.TeamOutline`.

## New files

- `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline` (ModuleScript): `TeamOutline.lua`
- `ServerStorage.Tests.Characters.TeamOutline.spec` (ModuleScript): `TeamOutline.spec.lua`. Create it under a plain name, then rename it (MCP sandbox).

## Edits

### ReplicatedStorage.Shared.Config.CharacterVisualConfig
Inserted before the `-- Kid <-> squid gesture` block:
```lua
	-- Team outlines during a match (client only; CharacterVisualController/TeamOutline), drawn on the
	-- same Accent highlight: enemies red and only in clear view, teammates a green outline seen through
	-- the map, a solid red fill on an enemy the local player is hitting.
	TeamOutline = {
		Phases = { "Intro", "Playing", "FinalPhase", "Ended" }, -- MatchPhase values that show them
		EnemyColor = rgb(255, 36, 36),
		AllyColor = rgb(52, 235, 74),
		OutlineTransparency = 0,
		-- Each hit on an enemy (predicted or confirmed): the solid fill is held, then faded out.
		HitColor = rgb(255, 28, 28),
		HitFillTransparency = 0,
		HitHold = 0.12,
		HitFade = 0.2,
	},
```

### CharacterVisualController.Puppet
1. Header comment: added 3 lines about relation styles.
2. `local TeamOutline = require(script.Parent.TeamOutline)` after the AvatarKid require; `local OUTLINE = CharacterVisualConfig.TeamOutline` after `local AVATAR`.
3. Type: public `Relation: TeamOutline.Relation` (after `WeaponHidden`); private `_accentStyle: string`, `_hitT: number` (after `_accentFill`).
4. `Puppet.new`: `self.Relation = "None"`; `self._accentStyle = "Ink"`, `self._hitT = 0`.
5. `SetInkColor`: no longer writes `accent.OutlineColor`. It sets `_accentStyle = "Dirty"` and `_accentFill = "Dirty"` when an accent exists.
6. New methods after `SetInkColor`:
```lua
function Puppet.SetRelation(self: Puppet, relation: TeamOutline.Relation)
	if self.Relation == relation then
		return
	end
	self.Relation = relation
	if relation ~= "Enemy" then
		self._hitT = 0
	end
end

function Puppet.FlashHit(self: Puppet)
	if self.Relation == "Enemy" then
		self._hitT = OUTLINE.HitHold + OUTLINE.HitFade
	end
end
```
7. `ensureAccent`: also sets `self._accentStyle = "Ink"`.
8. `updateAccent(self, kidShown, squidShown, moundShown, ghost, flash, culled)` (new `moundShown` parameter):
   - **Target:** a mound target for an Ally.
   - **Wanted:** also true for any team relation.
   - **Style block:** keyed by relation; writes DepthMode, OutlineColor and OutlineTransparency on change.
   - **Fill priority:** Hit > Flash > Glow > None.
   - **Per frame:** Hit writes `1 - (1 - HitFillTransparency) * min(_hitT / HitFade, 1)`.
9. `Step`: before the ghost/accent block, `_hitT` counts down. `updateAccent` gets `anim.MoundVisible and not culled`.
10. `Release`: `self:SetRelation("None")`.

### CharacterVisualController (init)
1. Header: added lines about team outlines and `:FlashHit(id)` in the API list.
2. `local TeamOutline = require(script.TeamOutline)`; `MATCH_PHASE = Keys.MatchAttributes.MatchPhase`.
3. State: `outlinesActive`.
4. New functions before `applySpawnProtection`: `refreshRelations`, `flashHit`, `onCombatFeedback`.
5. `onAttribute`: a TeamId change also calls `refreshRelations()`.
6. `onBind`: after `active[binding.Id] = entry`, it calls `refreshRelations()`.
7. Hide-enforce tick (0.5 s): also calls `refreshRelations()`.
8. `readLocalId`: also calls `refreshLocalFlags()` then `refreshRelations()`.
9. `Start`, after the flights cleanup:
    - `readPhase` sets `outlinesActive` from the MatchPhase attribute, then refreshes relations. It runs now and on every change.
    - `Net.Client.On("CombatFeedback", onCombatFeedback)` (pcall, added to the maid).
10. Public: `function CharacterVisualController:FlashHit(combatantId: number)` before `SetQuality`.

### WeaponController
In the weapon context's `OnLocalImpact`, after `WeaponController.LocalImpact:Fire(impact)`:
```lua
		-- a predicted hit on a combatant: an enemy's team outline fills solid red at once
		if impact.HitCombatantId ~= nil then
			CharacterVisualController:FlashHit(impact.HitCombatantId)
		end
```

### ServerStorage.Tests.Characters.Puppet.spec
Three tests were inserted before "keeps the weapon grip in the right hand…":
- relation styles (allies stay outline-only);
- the hit fill, held then faded, and ignored on allies;
- a submerged ally's outline on the mound, and a submerged enemy hidden.

## Verified
- **Edit mode, first version:** the full TestRunner suite passed, 2656 passed, 0 failed. The re-run after removing the fill: see the end of this file.
- **Playtest, DEV Turf War vs bots:**
  - In Playing, 3 bots got green AlwaysOnTop outlines and 4 got red Occluded ones. The local player kept the ink outline.
  - While shooting, enemy accents reached FillTransparency 0 with HitColor (7 frames).
  - No console errors.
- Screen captures of the 3D view came back black in both Edit and Play mode that day, so the look itself was not screenshot-verified.

## After removing the green fill (same day)
- Full TestRunner suite: 2655 passed, 0 failed, 69 skipped. That is one test fewer: the line-of-sight test was deleted with the feature.
- The Workspace.OutlinePreview demo scene was rebuilt. The teammate behind the wall now shows the green outline only (FillTransparency 1).
