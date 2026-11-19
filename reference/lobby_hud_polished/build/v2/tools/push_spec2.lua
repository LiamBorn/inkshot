local m = game.ServerStorage.Tests.Lobby["LobbyHudPolished.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return #s .. " " .. h end
local old = m.Source
assert(sum(old) == "60477 2398649770", "spec changed: " .. sum(old))
local function splice(src, find, put)
	local i = string.find(src, find, 1, true)
	assert(i ~= nil and string.find(src, find, i + 1, true) == nil, "anchor not unique")
	return string.sub(src, 1, i - 1) .. put .. string.sub(src, i + #find)
end
local OLD1 = [==[		for _, key in SIZE_KEYS do
			copy:SetAttribute(key, nil)
		end
]==]
local NEW1 = [==[		for _, key in SIZE_KEYS do
			copy:SetAttribute(key, nil)
		end
		copy:SetAttribute("BottomDrop", nil) -- (2026-11-05) the Figma spots and badges; "Badges false and BottomDrop" sets them
		copy:SetAttribute("Badges", nil)
]==]
local ANCHOR = [==[		t.it("layouts (PLAN §8): PC, 21:9, tablet, two phones, TV: inside the screen, factors, touch targets >= 44 pt", function()
]==]
local INSERT = [==[		t.it("Badges false and BottomDrop (2026-11-05): no badge ever shows; the bar, SPAWN and party drop together, the coins too, never past the bottom edge", function()
			-- badges: a count and an alert stay hidden while Badges = false and show again once it is cleared
			local gui, binder, _c, _e, clock = bind({ Badges = false })
			binder:SetBadge("Shop", 3)
			binder:SetAlert("Loadout", true)
			run(binder, clock, 1)
			for _, name in TABS do
				t.expect(at(gui, "Hotbar.Categories." .. name .. "Btn.Badge").Visible).toBe(false)
			end
			gui:SetAttribute("Badges", nil)
			run(binder, clock, 1)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge").Visible).toBe(true)
			done(gui, binder)
			-- the drop: design px at each section's own scale; SPAWN and the party move with the bar
			local function laid(attrs: { [string]: any }): any
				local g, b, _c2, _e2, c = bind(attrs)
				b:Refit(Vector2.new(1920, 1080))
				run(b, c, 0.05)
				local i = b:Inspect()
				done(g, b)
				return i
			end
			local a = laid({ HotbarSize = 1.25, SpawnSize = 1.25, PartySize = 1.25 })
			local d = laid({ HotbarSize = 1.25, SpawnSize = 1.25, PartySize = 1.25, BottomDrop = 18 })
			local u = d.Info.Unit
			local fBar = d.Sections.Hotbar.Factor
			t.expect(d.Drop.Bar).toBeCloseTo(18, 1e-6)
			for _, name in { "Hotbar", "Spawn", "Party" } do
				t.expect(d.Sections[name].Centre.Y - a.Sections[name].Centre.Y).toBeCloseTo(18 * u * fBar, 0.01)
				t.expect(d.Sections[name].Centre.X).toBeCloseTo(a.Sections[name].Centre.X, 0.01)
			end
			t.expect(d.Sections.Currency.Centre.Y - a.Sections.Currency.Centre.Y).toBeCloseTo(d.Drop.Currency * u * d.Sections.Currency.Factor, 0.01)
			t.expect(d.Drop.Currency).toBeCloseTo(18, 1e-6)
			-- capped: a huge drop stops short of the bottom edge
			local big = laid({ BottomDrop = 80 })
			t.expect(big.Drop.Bar < 80 and big.Drop.Bar >= 0).toBe(true)
			t.expect(big.Drop.Currency < 80 and big.Drop.Currency >= 0).toBe(true)
		end)

]==]
local new = splice(old, OLD1, NEW1)
new = splice(new, ANCHOR, INSERT .. ANCHOR)
if sum(new) ~= "62604 4202771887" then return "MISMATCH " .. sum(new) end
_G.V2SpecOld = old
m.Source = new
return "pushed " .. sum(m.Source)
