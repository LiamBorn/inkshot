--!strict
-- Lobby/FiringRangeHud (2026-11-08, reference/final_weapons/build_v2): the Test Range HUD with the user's FiringRangeUI frame (Figma
-- 1817:774): the `Firing` template inside GunPreviewScreen.Range, Hud.touchLayout on phones and tablets (on screen, buttons
-- >= 44 pt, nothing overlapping), the weapon's info, FAVORITE / EDIT only on an owned gun, the coin pill on a locked one, and the
-- 11-04 Board HUD still binding without `Firing` (the rollback). Edit mode.

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local LobbyController = (StarterPlayer :: any).StarterPlayerScripts.Client.Controllers.LobbyController

local function freshHud(): any
	local fresh = (ServerStorage :: any).DevTools.FreshRequire
	local loader = (loadstring(fresh.Source) :: any)()
	return loader.new():Require(LobbyController.Showroom.Range.Hud)
end

local function guiWith(firing: boolean): ScreenGui
	local gui = (StarterGui :: any).UI.GunPreviewScreen:Clone()
	gui.Archivable = false
	gui.Enabled = false
	if not firing then
		local f = gui.Range:FindFirstChild("Firing")
		if f ~= nil then
			f:Destroy()
		end
		gui.Range.Board.Visible = true
	end
	return gui
end

local INFO = {
	ItemName = "Ink AK", TierLabel = "COMMON", Color = Color3.fromHex("E9E9E9"), Owned = true, Price = 0,
	Description = "Full-auto, no recoil.", TypeLabel = "WEAPON", CanFavorite = true, CanEdit = true, Coins = 3620, Gems = 12,
}

return function(t: any)
	local range = (StarterGui :: any).UI.GunPreviewScreen:FindFirstChild("Range")
	if range == nil or range:FindFirstChild("Firing") == nil then
		t.skip("the FiringRangeUI frame is not swapped in yet", function() end)
		return
	end
	local Hud = freshHud()

	t.describe("the template", function()
		t.it("has the design's sections, the old Board kept hidden for rollback", function()
			local f = range.Firing
			for _, name in { "BackBtn", "FavoriteBtn", "EditBtn", "BuyBtn", "Coins", "Gems", "Info", "Keys", "NoticeHost" } do
				t.expect(f:FindFirstChild(name)).never.toBeNil()
			end
			for _, path in { "Info.ItemName", "Info.ItemNameShadow", "Info.Pill", "Info.Pill.Rarity", "Info.Pill.Icon", "Info.ItemType", "Info.Description", "FavoriteBtn.Splat", "FavoriteBtn.Shape", "FavoriteBtn.Label", "EditBtn.Shape", "EditBtn.Label", "BackBtn.Shape", "BackBtn.Label", "BuyBtn.Shape", "BuyBtn.Coin", "BuyBtn.Label" } do
				local node: Instance? = f
				for _, part in string.split(path, ".") do
					node = if node ~= nil then node:FindFirstChild(part) else nil
				end
				t.expect(node).never.toBeNil()
			end
			t.expect(range.Board.Visible).toBe(false)
			t.expect(f.BuyBtn.Visible).toBe(false)
		end)
		t.it("every section is anchored 0.5, 0.5 with an aspect lock (it scales with the screen)", function()
			local f = range.Firing
			for _, name in Hud.Sections do
				local s = f:FindFirstChild(name)
				t.expect(s.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				t.expect(s:FindFirstChildOfClass("UIAspectRatioConstraint")).never.toBeNil()
			end
			for _, d in f:GetDescendants() do
				if d:IsA("GuiObject") and not d:IsDescendantOf(f.Keys) then
					t.expect(d.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
				end
			end
		end)
	end)

	t.describe("touchLayout (phones and tablets)", function()
		local SIZES = {
			Vector2.new(667, 375), Vector2.new(812, 375), Vector2.new(844, 390), Vector2.new(932, 430), Vector2.new(734, 372),
			Vector2.new(1024, 768), Vector2.new(1180, 820), Vector2.new(1366, 1024),
		}
		local function pts(box: any, unit: number): (number, number, number, number)
			return box.x * unit, box.y * unit, (box.x + box.w) * unit, (box.y + box.h) * unit
		end
		t.it("everything on screen, buttons >= 44 pt tall, the rarity word >= 14 pt", function()
			for _, v in SIZES do
				local b = Hud.touchLayout(v)
				local unit = math.min(v.Y / 507, v.X / 901)
				for name, box in b do
					local x0, y0, x1, y1 = pts(box, unit)
					t.expect(x0 >= -0.5 and y0 >= -0.5 and x1 <= v.X + 0.5 and y1 <= v.Y + 0.5).toBe(true)
					if name == "BackBtn" or name == "FavoriteBtn" or name == "EditBtn" or name == "BuyBtn" then
						t.expect(y1 - y0 >= 43.9).toBe(true)
					end
				end
				local _, y0, _, y1 = pts(b.Info, unit)
				t.expect((y1 - y0) * 24 / 148 >= 13.9).toBe(true)
			end
		end)
		t.it("BACK, FAVORITE, EDIT, the coins and the info don't overlap", function()
			local function overlap(a: { number }, c: { number }): boolean
				return a[1] < c[3] and c[1] < a[3] and a[2] < c[4] and c[2] < a[4]
			end
			for _, v in SIZES do
				local b = Hud.touchLayout(v)
				local unit = math.min(v.Y / 507, v.X / 901)
				local names = { "BackBtn", "FavoriteBtn", "EditBtn", "Coins", "Gems", "Info" }
				for i, a in names do
					for j, c in names do
						if i < j then
							local ax0, ay0, ax1, ay1 = pts(b[a], unit)
							local cx0, cy0, cx1, cy1 = pts(b[c], unit)
							t.expect(overlap({ ax0, ay0, ax1, ay1 }, { cx0, cy0, cx1, cy1 })).toBe(false)
						end
					end
				end
			end
		end)
	end)

	t.describe("the HUD on the frame", function()
		t.it("shows the weapon's info and FAVORITE / EDIT on an owned gun", function()
			local gui = guiWith(true)
			local h = Hud.new(gui)
			h:Show(INFO)
			local f = (gui :: any).Range.Firing
			t.expect(f.Info.ItemName.Text).toBe("INK AK")
			t.expect(f.Info.Pill.Rarity.Text).toBe("COMMON")
			t.expect(f.Info.ItemType.Text).toBe("WEAPON")
			t.expect(f.Info.Description.Text).toBe("Full-auto, no recoil.")
			t.expect(f.Coins.Amount.Text).toBe("3,620")
			t.expect(f.Gems.Amount.Text).toBe("12")
			t.expect((gui :: any).Range.Board.Visible).toBe(false)
			local s = h:Inspect()
			t.expect(s.Design).toBe("Firing")
			t.expect(s.FavoriteShown).toBe(true)
			t.expect(s.EditShown).toBe(true)
			t.expect(s.Buy).toBe(false)
			h:Destroy()
			gui:Destroy()
		end)
		t.it("a locked gun: the coin pill with its price, no FAVORITE / EDIT", function()
			local gui = guiWith(true)
			local h = Hud.new(gui)
			local info = table.clone(INFO)
			info.Owned, info.Price = false, 3000
			h:Show(info)
			local s = h:Inspect()
			t.expect(s.Buy).toBe(true)
			t.expect(s.FavoriteShown).toBe(false)
			t.expect(s.EditShown).toBe(false)
			t.expect((gui :: any).Range.Firing.BuyBtn.Label.Text).toBe("3,000")
			h:SetOwned(true, 3000)
			t.expect(h:Inspect().FavoriteShown).toBe(true)
			h:Destroy()
			gui:Destroy()
		end)
		t.it("FAVORITE keeps its state and the wider pill fits LEGENDARY", function()
			local gui = guiWith(true)
			local h = Hud.new(gui)
			local info = table.clone(INFO)
			info.TierLabel, info.Favorite = "LEGENDARY", true
			h:Show(info)
			t.expect(h:Inspect().Favorite).toBe(true)
			h:SetFavorite(false)
			t.expect(h:Inspect().Favorite).toBe(false)
			local pill = (gui :: any).Range.Firing.Info.Pill
			t.expect(pill.Size.X.Scale > 153 / 470).toBe(true)
			h:Press("Favorite")
			h:Press("Edit")
			h:Destroy()
			gui:Destroy()
		end)
		t.it("Hide gives the frame back as authored and shows the PREVIEW HUD again", function()
			local gui = guiWith(true)
			local h = Hud.new(gui)
			h:Show(INFO)
			h:Hide()
			t.expect((gui :: any).Range.Visible).toBe(false)
			t.expect((gui :: any).Screen.Visible).toBe(true)
			h:Destroy()
			gui:Destroy()
		end)
	end)

	t.describe("the rollback (no Firing frame)", function()
		t.it("the 11-04 Board HUD still binds", function()
			local gui = guiWith(false)
			local h = Hud.new(gui)
			local info = table.clone(INFO)
			info.Owned, info.Price = false, 3000
			h:Show(info)
			local s = h:Inspect()
			t.expect(s.Design).toBe("Board")
			t.expect(s.Exit).toBe(true)
			t.expect(s.Buy).toBe(true)
			t.expect((gui :: any).Range.Board.Buy.Label.Text).toBe("3,000")
			h:Destroy()
			gui:Destroy()
		end)
	end)
end
