# audit-hud-ui, 2026-11-13 "keep going down the list": the StageMapScreen dead lift (lead OK) + client_ui_hud#39's real
# leak (V1's weapon disc) with its spec case. Exact, unique swaps on the bases in before/ (live sums checked 06:3xZ).
# Writes after/<file>, plan.json (Path, Base, After, Swaps) for the Studio payload.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

SMS = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.StageMapScreen"
DIO = "ServerStorage.Tests.SuperJump.Map.MapDiorama.spec"
V1 = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreenV1"
SPP = "ServerStorage.Tests.Audit.Hud.SplattedParts.spec"

EDITS = {}

EDITS[SMS] = (1132907470, [
# the header's line about the lift
("""	                drops out. The pill fits its content (a wider one shrinks to BAR_MAX) and moves up just clear of the
	                HUD's health bar / loadout where it would reach them (GameplayScreen:SetMapOpen hides the touch
	                loadout row, which sits under it there)
""",
"""	                drops out. The pill fits its content (a wider one shrinks to BAR_MAX) and sits where the designer put
	                it ((2026-11-13, audit) its lift clear of the HUD's health bar / loadout went with those parts: they
	                retired on 10-29, and the Final HUD hides its own bottom parts under the open map)
"""),
("""	_barLift: number,
""", ""),
("""local BAR_HUD_GAP = 12 -- px between the key bar and the HUD's loadout / health bar under it
""", ""),
("""		_barLift = 0,
""", ""),
# hudObstacles (the only reader of the retired Loadout / HealthBar) and the pure barLift
("""-- The HUD's loadout and health bar boxes (AbsolutePosition space, which every ScreenGui shares) while they show, for
-- the key bar to stay clear of, and their names (what the bar's placement depends on: a health bar's damage pop must
-- not move it). (2026-10-07) The death screen no longer shows under the open map (MatchHud hides it).
local function hudObstacles(gui: ScreenGui): ({ Rect }, string)
	local list: { Rect } = {}
	local names: { string } = {}
	local playerGui = gui.Parent
	local hud = if playerGui ~= nil then playerGui:FindFirstChild("GameplayHUDScreen") else nil
	local function add(screen: Instance, name: string)
		local part = (screen:FindFirstChild("Screen") or screen):FindFirstChild(name)
		if part ~= nil and part:IsA("GuiObject") and part.Visible and part.AbsoluteSize.Y > 0 then
			local min = part.AbsolutePosition
			table.insert(list, Rect.new(min, min + part.AbsoluteSize))
			table.insert(names, name)
		end
	end
	if hud ~= nil and hud:IsA("ScreenGui") and hud.Enabled then
		for _, name in { "Loadout", "HealthBar" } do
			add(hud, name)
		end
	end
	return list, table.concat(names, ",")
end

--[[
	How far (px) the key bar, centred at (`x`, `y`) with `size`, moves up to stay BAR_HUD_GAP above every HUD box
	it would reach (one it overlaps left to right whose top is within its reach); 0 when clear. Pure.
]]
function StageMapScreen.barLift(x: number, y: number, size: Vector2, obstacles: { Rect }): number
	local lift = 0
	for _, box in obstacles do
		local overlapsX = x + size.X / 2 > box.Min.X and x - size.X / 2 < box.Max.X
		local bottom = y + size.Y / 2
		if overlapsX and bottom > box.Min.Y - BAR_HUD_GAP and y - size.Y / 2 < box.Max.Y then
			lift = math.max(lift, bottom - (box.Min.Y - BAR_HUD_GAP))
		end
	end
	return lift
end

""", ""),
# the placement: no obstacles; their names were always "" in the key (equality only, so the key keeps working)
("""	local obstacles, shown = hudObstacles(self._gui)
""", ""),
("""	local key = string.format("%s|%d|%d|%s|%s|%s|%d,%d", device, screen.X, screen.Y, mapName, modeName, shown, math.round(area.X), math.round(area.Y))""",
"""	local key = string.format("%s|%d|%d|%s|%s|%d,%d", device, screen.X, screen.Y, mapName, modeName, math.round(area.X), math.round(area.Y))"""),
# the lift block: it always came to 0, so the bar sits at its home
("""	-- the bar: as authored, moved up just clear of the HUD's loadout / health bar where it would reach them (the
	-- health bar bottom left; on touch the loadout row at the bottom centre while it shows)
	local bar, home = self._bar, self._barHome
	if bar ~= nil and home ~= nil then
		local lift = 0
		local parent = bar.Parent
		if parent ~= nil and parent:IsA("GuiObject") and parent.AbsoluteSize.X > 0 and parent.AbsoluteSize.Y > 0 then
			-- the pill as Roblox fits it in its parent (AbsolutePosition space, like the HUD boxes): its scale box
			-- inside the UIAspectRatioConstraint (FitWithinMaxSize)
			local area, origin = parent.AbsoluteSize, parent.AbsolutePosition
			local width = self._barWidth * self._barScale / DESIGN.X * area.X
			local height = BAR_HEIGHT * self._barScale / DESIGN.Y * area.Y
			local ratio = if self._barWidth > 0 then self._barWidth / BAR_HEIGHT else 0
			if ratio > 0 and height > 0 then
				if width / height > ratio then
					width = height * ratio
				else
					height = width / ratio
				end
			end
			local x = origin.X + home.X.Scale * area.X + home.X.Offset
			local y = origin.Y + home.Y.Scale * area.Y + home.Y.Offset
			lift = StageMapScreen.barLift(x, y, Vector2.new(width, height), obstacles)
		end
		self._barLift = lift
		bar.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale, home.Y.Offset - lift)
	end
""",
"""	-- the bar: as authored ((2026-11-13, audit) no lift: the HUD parts it moved clear of are gone, see the header)
	local bar, home = self._bar, self._barHome
	if bar ~= nil and home ~= nil then
		bar.Position = home
	end
"""),
("""			BarLift = self._barLift,
""", ""),
])

EDITS[DIO] = (1282708157, [
("""		t.it("moves the bar up just clear of the HUD's health bar and loadout", function()
			local size = Vector2.new(1000, 84)
			-- PC: the health bar (bottom left) starts 1 px above the bar's bottom edge
			local health = Rect.new(29, 960, 580, 988)
			t.expect(StageMapScreen.barLift(962, 919, size, { health })).toBeCloseTo(961 - 948, 1e-6)
			-- beside it or higher up: no lift
			t.expect(StageMapScreen.barLift(1500, 919, size, { Rect.new(0, 960, 900, 990) })).toBe(0)
			t.expect(StageMapScreen.barLift(962, 800, size, { health })).toBe(0)
			-- a box above the bar never pushes it
			t.expect(StageMapScreen.barLift(962, 919, size, { Rect.new(0, 0, 1920, 120) })).toBe(0)
			-- the largest of several
			local loadout = Rect.new(400, 848, 1520, 1011)
			t.expect(StageMapScreen.barLift(962, 919, size, { health, loadout })).toBeCloseTo(961 - 836, 1e-6)
		end)

""",
"""		-- (2026-11-13, audit) "moves the bar up just clear of the HUD's health bar and loadout" went with
		-- StageMapScreen.barLift: those HUD parts retired on 10-29, so the lift was always 0

"""),
])

EDITS[V1] = (2467352241, [
("""	local disc = view.Disc
	local holder = view.IconHolder
	local modelWeapon = if info.SourceKind == "Bomb" then info.SubWeaponId else info.WeaponId
""",
"""	local disc = view.Disc
	local holder = view.IconHolder
	if view.Icon ~= nil and disc ~= nil then
		-- (2026-11-13, audit client_ui_hud#39) the model view and the pictogram are rebuilt below: put the disc's
		-- captured parts back to their authored transparency and forget them, so no destroyed part stays in Fade's table
		Fade.apply(disc, 0)
		Fade.forget(disc)
	end
	local modelWeapon = if info.SourceKind == "Bomb" then info.SubWeaponId else info.WeaponId
"""),
("""		-- Icons.set rebuilds the pictogram: re-record the disc's authored transparency around it.
		Fade.apply(disc, 0)
		Icons.set(view.Icon :: Frame, iconName, Create.shade(ink, 0.45), DISC_BG) -- a dark shade of the killer's ink
""",
"""		-- Icons.set rebuilds the pictogram: re-record the disc's authored transparency after it (put back above)
		Icons.set(view.Icon :: Frame, iconName, Create.shade(ink, 0.45), DISC_BG) -- a dark shade of the killer's ink
"""),
])

EDITS[SPP] = (3248843294, [
("""--     code before the move (2026-11-13); an entry still missing fails with the number to fill in.
""",
"""--     code before the move (2026-11-13); an entry still missing fails with the number to fill in.
--   * (2026-11-13, audit client_ui_hud#39) V1 forgets the weapon disc's parts it rebuilds (a new pictogram, the model
--     view dropped for a special): none of the destroyed parts stays in UI.Fade's table.
"""),
("""local Parts = require(Screens.SplattedScreenParts)
""",
"""local Parts = require(Screens.SplattedScreenParts)
local Fade = require(Controllers.UIController.UI.Fade)
"""),
("""				t.expect(first).toBe(EXPECTED[case.Name] or -1)
			end)
		end
	end)
end
""",
"""				t.expect(first).toBe(EXPECTED[case.Name] or -1)
			end)
		end

		t.it("V1 forgets the weapon disc's rebuilt parts (audit client_ui_hud#39)", function()
			local authored = draft("SplattedScreen_Group310")
			if authored == nil then
				return -- (that parked template is not in this place: nothing to check)
			end
			local host = Instance.new("Folder")
			host.Name = "SplattedPartsSpec"
			local gui = ScreenCloner.CloneScreen(authored, host, 22) :: ScreenGui
			gui.Name = "SplattedScreen"
			local api = {
				LocalColor = function(): Color3
					return LIME
				end,
				RequestRespawnNow = function() end,
				SetShown = function(shown: boolean, _instant: boolean?)
					gui.Enabled = shown
				end,
				CanRespawn = function(): boolean
					return true
				end,
				KillerHealth = function(_id: number): any
					return { HP = 120, MaxHP = 200, Alive = true, Present = true }
				end,
				RequestLeave = function(): boolean
					return true
				end,
			}
			local screen = V1.new(api, function(): ScreenGui?
				return gui
			end)
			local function death(weapon: string?, special: string?): any
				return {
					KillerName = "Juno",
					WeaponId = weapon,
					SpecialId = special,
					SourceKind = if special ~= nil then "Special" else "Weapon",
					Color = MAGENTA,
					RespawnAt = DIED + 10,
					ReadyAt = DIED + 5,
					DiedAt = DIED,
					KillerId = 4,
				}
			end
			screen:Show(death("InkSniper", nil), 0)
			local banner = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("SplatBanner")
			local disc = if banner ~= nil then banner:FindFirstChild("WeaponIcon") else nil
			t.expect(disc ~= nil).toBe(true)
			local parts: { GuiObject } = {}
			for _, d in (disc :: Instance):GetDescendants() do
				if d:IsA("GuiObject") then
					table.insert(parts, d)
				end
			end
			-- another pictogram (Charger -> Shooter: Icons.set rebuilds it), then a special (no model: WeaponIcon.Clear)
			screen:Show(death("InkAK", nil), 0)
			screen:Show(death(nil, "TidalSlam"), 0)
			local dropped = 0
			for _, part in parts do
				if not part:IsDescendantOf(disc :: Instance) then
					dropped += 1
					part.BackgroundTransparency = 0.25
					Fade.apply(part, 1) -- a part Fade still holds is written (to 1); a forgotten one is left alone
					t.expect(part.Name .. " " .. tostring(part.BackgroundTransparency)).toBe(part.Name .. " 0.25")
				end
			end
			t.expect(dropped > 0).toBe(true) -- the rebuilds really destroyed parts
			screen:Destroy()
			host:Destroy()
		end)
	end)
end
"""),
])

plan = []
for path, (base_sum, swaps) in EDITS.items():
    src = open(os.path.join(HERE, "before", path + ".lua"), "rb").read()
    assert h(src) == base_sum, (path, h(src))
    text = src.decode("utf8")
    for old, new in swaps:
        assert text.count(old) == 1, (path, text.count(old), old[:70])
        text = text.replace(old, new)
    out = text.encode("utf8")
    open(os.path.join(HERE, "after", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base_sum, "After": h(out), "Bytes": len(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-95s %10d -> %10d  %6d -> %6d B" % (path, base_sum, h(out), len(src), len(out)))
json.dump(plan, open(os.path.join(HERE, "plan.json"), "w"), indent=1)
