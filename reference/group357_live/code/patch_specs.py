"""Group 357 live: exact-text edits to the Lobby specs (received/ = Studio before)."""
import sys
from patch_controller import apply

SCREENS = [
# the lobby's settings button wears a close button's art: the shop's since Group 357
("""		t.it("(Group 367) shows GAMEMODES / PASS as soon, labels SPAWN, counts coins, follows the deploy state and routes every button", function()
			local gui = clone("LobbyScreen") :: ScreenGui
			local close = clone("LoadoutScreen") :: ScreenGui
""", """		t.it("(Group 367) shows GAMEMODES / PASS as soon, labels SPAWN, counts coins, follows the deploy state and routes every button", function()
			local gui = clone("LobbyScreen") :: ScreenGui
			local close = clone("WeaponShopScreen") :: ScreenGui -- (Group 357) the close art now comes from the shop
"""),
("""	t.describe("LoadoutScreen", function()
		t.it("shows the four loadouts with weapon renders, glows the equipped one, equips and edits", function()
			local gui = clone("LoadoutScreen") :: ScreenGui
			local selected: { number } = {}
			local edited: { number } = {}
			local backs = 0
			local binder = LoadoutScreen.new(gui, {
				Select = function(index: number)
					table.insert(selected, index)
				end,
				Edit = function(index: number)
					table.insert(edited, index)
				end,
				Back = function()
					backs += 1
				end,
			})
			local data = mockData()
			binder:Refresh(data, CATALOG)
			local info = binder:Inspect()
			t.expect(info.Rows).toBe(4)
			t.expect(info.Selected).toBe(2)
			t.expect(info.Tags).toEqual({ false, true, false, false })
			t.expect(info.PrimaryIcons[1]).toBe("InkAK/Gold")
			t.expect(info.PrimaryIcons[2]).toBe("InkSniper/Default")
			t.expect((Common.find(gui, "Screen.EquipBtn") :: GuiObject).Visible).toBe(false)
			UiFx.Activate(Common.find(gui, "Screen.Loadouts.Loadout3.Panel.WideSlot2") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Loadouts.Loadout1.EditBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.CloseBtn") :: Instance)
			t.expect(selected).toEqual({ 3 })
			t.expect(edited).toEqual({ 1 })
			t.expect(backs).toBe(1)
			t.expect(binder:GetDefault()).toBe(Common.find(gui, "Screen.Loadouts.Loadout2.Panel.WideSlot1"))
			binder:Destroy()
			gui:Destroy()
		end)
	end)
""", """	t.describe("LoadoutScreen", function()
		t.it("(Group 357) shows the four loadouts with weapon renders and specials, marks the equipped one, equips and edits", function()
			local gui = clone("LoadoutScreen") :: ScreenGui
			local selected: { number } = {}
			local edited: { number } = {}
			local soonFor: { string } = {}
			local backs = 0
			local binder = LoadoutScreen.new(gui, {
				Select = function(index: number)
					table.insert(selected, index)
				end,
				Edit = function(index: number)
					table.insert(edited, index)
				end,
				Back = function()
					backs += 1
				end,
				Soon = function(_button: GuiObject, what: string)
					table.insert(soonFor, what)
				end,
			})
			local data = mockData()
			binder:Refresh(data, CATALOG)
			local info = binder:Inspect()
			t.expect(info.Design).toBe("Group357")
			t.expect(binder.HasPreview).toBe(true) -- the lobby's avatar steps out on this screen
			t.expect(info.Rows).toBe(4)
			t.expect(info.Selected).toBe(2)
			t.expect(info.Tags).toEqual({ false, true, false, false })
			t.expect(info.PrimaryIcons[1]).toBe("InkAK/Gold")
			t.expect(info.PrimaryIcons[2]).toBe("InkSniper/Default")
			t.expect(info.Specials[1]).toBe("TidalSlam")
			t.expect(info.Specials[2]).toBe("InkTempest")
			t.expect(info.Render).toBe("InkSniper/Default") -- the equipped loadout's primary, big
			t.expect(info.Currency).toEqual({ Coins = ShopModel.formatCoins(data.Coins), Gems = "0" })
			t.expect(info.Page).toBe("PAGE 1/1")
			-- the designer's placeholder art is hidden under the models
			t.expect((Common.find(gui, "Screen.Render") :: ImageLabel).ImageTransparency).toBe(1)
			t.expect((Common.find(gui, "Screen.Loadouts.Loadout1Btn.Primary.Render") :: ImageLabel).ImageTransparency).toBe(1)
			-- the selected look (card 2 / Edit2 as authored) follows the equipped loadout; the others look like card 1
			local template = (templates() :: Instance):FindFirstChild("LoadoutScreen") :: Instance
			local function glow(root: Instance, path: string): number
				return (Common.find(root, "Screen.Loadouts." .. path .. ".Glow") :: any).Transparency
			end
			local function firstColour(root: Instance, path: string): Color3
				local gradient = (Common.find(root, "Screen.Loadouts." .. path) :: Instance):FindFirstChildOfClass("UIGradient") :: UIGradient
				return gradient.Color.Keypoints[1].Value
			end
			t.expect(glow(gui, "Loadout2Btn") < 1).toBe(true)
			t.expect(glow(gui, "Loadout1Btn")).toBe(1)
			t.expect(glow(gui, "Edit2Btn") < 1).toBe(true)
			t.expect(glow(gui, "Edit3Btn")).toBe(1)
			local moved = table.clone(data)
			moved.Selected = 3
			binder:Refresh(moved, CATALOG)
			t.expect(binder:Inspect().Tags).toEqual({ false, false, true, false })
			t.expect(glow(gui, "Loadout3Btn")).toBe(glow(template, "Loadout2Btn"))
			t.expect(glow(gui, "Loadout2Btn")).toBe(1)
			t.expect(firstColour(gui, "Loadout3Btn")).toBe(firstColour(template, "Loadout2Btn"))
			t.expect(firstColour(gui, "Loadout2Btn")).toBe(firstColour(template, "Loadout1Btn"))
			t.expect(firstColour(gui, "Edit3Btn")).toBe(firstColour(template, "Edit2Btn"))
			t.expect(binder:Inspect().Render).toBe("InkAK/Default") -- loadout 3 is the default loadout
			-- clicks: a card equips, EDIT edits, BACK goes back; + buttons and emotes are soon; one page: no paging
			UiFx.Activate(Common.find(gui, "Screen.Loadouts.Loadout3Btn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Loadouts.Edit1Btn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.BackBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Currency.Gems.AddBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Currency.Coins.AddBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.EmoteWheel.Emote1Btn") :: Instance)
			t.expect(UiFx.Activate(Common.find(gui, "Screen.Loadouts.PageNav.NextBtn") :: Instance)).toBe(false)
			t.expect(selected).toEqual({ 3 })
			t.expect(edited).toEqual({ 1 })
			t.expect(backs).toBe(1)
			t.expect(soonFor).toEqual({ "Gems", "Buying coins", "Emotes" })
			-- gamepad: rows [card, EDIT], starting on the equipped card
			t.expect(binder:GetDefault()).toBe(Common.find(gui, "Screen.Loadouts.Loadout3Btn"))
			t.expect((Common.find(gui, "Screen.Loadouts.Loadout1Btn") :: any).NextSelectionRight).toBe(Common.find(gui, "Screen.Loadouts.Edit1Btn"))
			binder:Notice("Emotes - coming soon", nil)
			t.expect(binder:Inspect().Notice).toBe("Emotes - coming soon")
			binder:Destroy()
			gui:Destroy()
		end)

		-- The previous loadout screen (Group 326), parked in StarterGui.UI.Drafts: the binder still handles it, so it
		-- can be swapped back.
		local folder = templates()
		local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
		local previous = if drafts ~= nil then drafts:FindFirstChild("LoadoutScreen_Group326") else nil
		if previous ~= nil and previous:IsA("ScreenGui") then
			t.it("(rollback) still binds the Group 326 loadout screen: slots equip, EDIT, close, the EQUIPPED glow", function()
				local gui = ScreenCloner.CloneScreen(previous, nil, 40) :: ScreenGui
				local selected: { number } = {}
				local edited: { number } = {}
				local backs = 0
				local binder = LoadoutScreen.new(gui, {
					Select = function(index: number)
						table.insert(selected, index)
					end,
					Edit = function(index: number)
						table.insert(edited, index)
					end,
					Back = function()
						backs += 1
					end,
				})
				local data = mockData()
				binder:Refresh(data, CATALOG)
				local info = binder:Inspect()
				t.expect(info.Design).toBe("Group326")
				t.expect(binder.HasPreview).toBe(false)
				t.expect(info.Rows).toBe(4)
				t.expect(info.Selected).toBe(2)
				t.expect(info.Tags).toEqual({ false, true, false, false })
				t.expect(info.PrimaryIcons[1]).toBe("InkAK/Gold")
				t.expect(info.PrimaryIcons[2]).toBe("InkSniper/Default")
				t.expect((Common.find(gui, "Screen.EquipBtn") :: GuiObject).Visible).toBe(false)
				UiFx.Activate(Common.find(gui, "Screen.Loadouts.Loadout3.Panel.WideSlot2") :: Instance)
				UiFx.Activate(Common.find(gui, "Screen.Loadouts.Loadout1.EditBtn") :: Instance)
				UiFx.Activate(Common.find(gui, "Screen.CloseBtn") :: Instance)
				t.expect(selected).toEqual({ 3 })
				t.expect(edited).toEqual({ 1 })
				t.expect(backs).toBe(1)
				t.expect(binder:GetDefault()).toBe(Common.find(gui, "Screen.Loadouts.Loadout2.Panel.WideSlot1"))
				binder:Destroy()
				gui:Destroy()
			end)
		end
	end)
"""),
]

LAYOUT = [
("""		t.it("the lobby screen (side buttons, SPAWN, settings, notice) fits every screen, clear of the top bar", function()
			local gui = clone("LobbyScreen") :: ScreenGui
			local close = clone("LoadoutScreen") :: ScreenGui
""", """		t.it("the lobby screen (side buttons, SPAWN, settings, notice) fits every screen, clear of the top bar", function()
			local gui = clone("LobbyScreen") :: ScreenGui
			local close = clone("WeaponShopScreen") :: ScreenGui -- (Group 357) the close art now comes from the shop
"""),
("""		t.it("fitTopbar moves just the top elements down on a PC screen, the whole content on a phone", function()
			local gui = clone("LoadoutScreen") :: ScreenGui
			local root = gui:FindFirstChild("Screen") :: GuiObject
""", """		t.it("(Group 357) the loadout screen's whole content moves below the top bar; its bottom edge stays", function()
			-- its title and coin rows sit under the bar in Figma, the cards right below them: the content moves
			-- (a centre-anchored Screen root: the position moves by the part of the shrink above the anchor)
			local gui = clone("LoadoutScreen") :: ScreenGui
			local root = gui:FindFirstChild("Screen") :: GuiObject
			local authoredPos, authoredSize = root.Position, root.Size
			for _, size in { Vector2.new(1920, 1080), Vector2.new(750, 369) } do
				root.Position, root.Size = authoredPos, authoredSize
				local beforePos, beforeSize = Layout.rect(root, Vector2.zero, size)
				local stop = Common.fitTopbar(fakeGui(Vector2.zero, size, TOPBAR), root, {}, function(): number
					return TOPBAR
				end)
				local pos, extent = Layout.rect(root, Vector2.zero, size)
				t.expect(pos.Y >= TOPBAR + Layout.TopbarMargin - 0.5).toBe(true)
				t.expect(math.abs(pos.Y + extent.Y - (beforePos.Y + beforeSize.Y)) <= 0.5).toBe(true)
				stop()
			end
			gui:Destroy()
		end)

		-- (Group 357) the live loadout screen has no close button: this check uses the Group 326 screen parked in
		-- StarterGui.UI.Drafts (its close button reaches under the bar; its tall loadouts panel does on a phone)
		local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
		local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
		local previous = if drafts ~= nil then drafts:FindFirstChild("LoadoutScreen_Group326") else nil
		if previous ~= nil and previous:IsA("ScreenGui") then t.it("fitTopbar moves just the top elements down on a PC screen, the whole content on a phone", function()
			local gui = ScreenCloner.CloneScreen(previous, nil, 40)
			local root = gui:FindFirstChild("Screen") :: GuiObject
"""),
("""			t.expect(Layout.topbarOffset(80, 58)).toBe(0)
			t.expect(Layout.topbarOffset(40, 58)).toBe(24)
			gui:Destroy()
		end)
""", """			t.expect(Layout.topbarOffset(80, 58)).toBe(0)
			t.expect(Layout.topbarOffset(40, 58)).toBe(24)
			gui:Destroy()
		end) end
"""),
]

if __name__ == "__main__":
    apply("received/LobbyScreens.spec.lua", "LobbyScreens.spec.lua", SCREENS)
    apply("received/LobbyLayout.spec.lua", "LobbyLayout.spec.lua", LAYOUT)
