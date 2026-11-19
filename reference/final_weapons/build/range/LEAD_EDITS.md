# LobbyController edit wf-range asks of the lead (Test Range, 2026-11-04)

Purpose: BUY inside the Test Range (PLAN R11) and the player's real loadout on 1 / 2 / G / X (PLAN §5f "the rest of your
loadout"). Without this edit the range still opens and works; BUY stays hidden and 1 / 2 / G / X use
`LoadoutRules.Default`. No new top-level local (everything is inside `openRoom`). Needs the Showroom edit that adds the two
optional `OpenArgs` fields (`TryOutHooks`, `Loadout`) — wf-range pushes that first, so the types line up.

File: `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController`, function `openRoom` (≈ L1476).
Three exact-string `multi_edit` edits, in this order:

### Edit 1 — hoist the try-out hooks into a local

old_string:
```lua
	local start = math.clamp(index or 1, 1, math.max(1, #bundle.Items))
	local first = bundle.Items[1]
	hud:Open({
		Bundle = bundle,
		Index = start,
		View = Showroom.OpenView,
		Kills = data.WeaponKills,
		TryOut = if tryOut and first ~= nil
			then {
```
new_string:
```lua
	local start = math.clamp(index or 1, 1, math.max(1, #bundle.Items))
	local first = bundle.Items[1]
	-- (2026-11-04, FinalWeapons Test Range) the try-out hooks go to the HUD and to the room (BUY inside the range)
	local tryHooks: GunPreviewScreen.TryOutHooks? = if tryOut and first ~= nil
			then {
```

### Edit 2 — close the hoisted table, then open the HUD with it

old_string:
```lua
					end
				end,
			}
			else nil,
	})
	hud:SetDevice(device)
```
new_string:
```lua
					end
				end,
			}
			else nil
	hud:Open({
		Bundle = bundle,
		Index = start,
		View = Showroom.OpenView,
		Kills = data.WeaponKills,
		TryOut = tryHooks,
	})
	hud:SetDevice(device)
```

### Edit 3 — hand the hooks and the loadout to the room

old_string:
```lua
	room:Open({
		BundleId = if tryOut then nil else bundle.Id,
		TryOut = tryOut,
		Items = bundle.Items,
```
new_string:
```lua
	room:Open({
		BundleId = if tryOut then nil else bundle.Id,
		TryOut = tryOut,
		TryOutHooks = tryHooks, -- (2026-11-04, Test Range R11) BUY in the range
		Loadout = if tryOut then selectedLoadout() else nil, -- (Test Range) 1 / 2 / G / X
		Items = bundle.Items,
```

Check after: `Lobby/ShowroomTryOut` specs (its line-714 check looks for `Showroom.tryOutBundle(itemId, skinId,` in the
Preview action, untouched) and a compile through FreshRequire.
