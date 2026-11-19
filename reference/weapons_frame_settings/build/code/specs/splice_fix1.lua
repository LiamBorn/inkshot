local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.Hud:FindFirstChild("WeaponsFrameSettings.spec")
local src = m.Source
if #src ~= 22610 or sum(src) ~= 573457193 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	  * the template: the new parts (cards' faces + badge, the name's tier looks, the pill hints), their switches
	    (GunSlots CardLook = "Frames", WeaponName GradientFit, KeyBar HintLook = "Pills"), the old parts' spots kept
	    (GunSlots, WeaponName, the key row's right edge and 31 px height), AnchorPoint 0.5 (G's LightClip / Light aside);
	  * GameplayHUDNew.Cards on it: tier paint, the 144 / 115 sizes, a switch's cross-fade, the badge in the corner, a]====], [====[	  * the template: the new parts (cards' faces + badge, the name's tier looks, the pill hints), their switches
	    (GunSlots CardLook = "Frames", WeaponName GradientFit, KeyBar HintLook = "Pills"), the old parts' boxes kept
	    (GunSlots, WeaponName, the KeyBar: 31 px pills on the old row's centre line and right edge), AnchorPoint 0.5 (G's
	    LightClip / Light aside);
	  * GameplayHUDNew.Cards on it: tier paint, the 144 / 115 sizes, a switch's cross-fade, the badge in the corner, a]====] },
{ [====[end
-- a hint button's right edge in the bar's design px (its centre + half its width)]====], [====[end
-- the KeyBar's design width (the old row's box: its right edge is the row's)
local function barW(r: Rig): number
	return find(r.Screen, "KeyBar"):GetAttribute("DesignW")
end
-- a hint button's right edge in the bar's design px (its centre + half its width)]====] },
{ [====[	local b = button(r, name)
	local W = find(r.Screen, "KeyBar"):GetAttribute("DesignW")
	return b.Position.X.Scale * W + b.Size.X.Scale * W / 2]====], [====[	local b = button(r, name)
	local W = barW(r)
	return b.Position.X.Scale * W + b.Size.X.Scale * W / 2]====] },
{ [====[			t.expect(bar:GetAttribute("HintLook")).toBe("Pills")
			t.expect(bar:GetAttribute("DesignW")).toBe(720)
			t.expect(bar:GetAttribute("DesignH")).toBeCloseTo(41 * K, 1e-3)
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do]====], [====[			t.expect(bar:GetAttribute("HintLook")).toBe("Pills")
			t.expect(bar:GetAttribute("DesignW")).toBeCloseTo(bar.Size.X.Scale * 1920, 1e-3)
			t.expect(bar:GetAttribute("DesignH")).toBeCloseTo(31, 1e-3)
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do]====] },
{ [====[

		t.it("keeps the old parts' spots: GunSlots and WeaponName boxes, the key row's right edge and 31 px pills", function()
			local source, classic = framesTemplate(), classicTemplate()]====], [====[

		t.it("keeps the old parts' boxes: GunSlots, WeaponName, the KeyBar (31 px pills on its centre line, its right edge)", function()
			local source, classic = framesTemplate(), classicTemplate()]====] },
{ [====[			end
			for _, path in { "Screen.GunSlots", "Screen.GunSlots.WeaponName", "Screen.GunSlots.Slot1", "Screen.GunSlots.Slot3" } do
				t.expect(find(source, path).Position).toEqual(find(classic, path).Position)]====], [====[			end
			for _, path in { "Screen.GunSlots", "Screen.GunSlots.WeaponName", "Screen.GunSlots.Slot1", "Screen.GunSlots.Slot3", "Screen.KeyBar" } do
				t.expect(find(source, path).Position).toEqual(find(classic, path).Position)]====] },
{ [====[			t.expect(x[1] < x[2] and x[2] < x[3] and x[3] < x[4]).toBe(true)
			t.expect(rightEdge(r, "LobbyBtn")).toBeCloseTo(720, 0.05)
			-- (H6) a pad: Leaderboard / Lobby fold, Settings shows its pad button (wider), both slide to the right edge]====], [====[			t.expect(x[1] < x[2] and x[2] < x[3] and x[3] < x[4]).toBe(true)
			t.expect(rightEdge(r, "LobbyBtn")).toBeCloseTo(barW(r), 0.05)
			-- (H6) a pad: Leaderboard / Lobby fold, Settings shows its pad button (wider), both slide to the right edge]====] },
{ [====[			t.expect(i.Keys.SettingsBtn.W > 120 * K + 1).toBe(true) -- MENU is wider than K
			t.expect(rightEdge(r, "GrenadeBtn")).toBeCloseTo(720, 0.5)
			t.expect(rightEdge(r, "SettingsBtn")).toBeCloseTo(720 - i.Keys.GrenadeBtn.W - 16 * K, 0.5)
			step(r, 1.5, "KeyboardMouse")]====], [====[			t.expect(i.Keys.SettingsBtn.W > 120 * K + 1).toBe(true) -- MENU is wider than K
			t.expect(rightEdge(r, "GrenadeBtn")).toBeCloseTo(barW(r), 0.5)
			t.expect(rightEdge(r, "SettingsBtn")).toBeCloseTo(barW(r) - i.Keys.GrenadeBtn.W - 16 * K, 0.5)
			step(r, 1.5, "KeyboardMouse")]====] },
{ [====[			t.expect(i.Keys.BoardBtn.Folded).toBe(false)
			t.expect(rightEdge(r, "LobbyBtn")).toBeCloseTo(720, 0.5)
		end)]====], [====[			t.expect(i.Keys.BoardBtn.Folded).toBe(false)
			t.expect(rightEdge(r, "LobbyBtn")).toBeCloseTo(barW(r), 0.5)
		end)]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 22847 or sum(src) ~= 1823032240 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)
