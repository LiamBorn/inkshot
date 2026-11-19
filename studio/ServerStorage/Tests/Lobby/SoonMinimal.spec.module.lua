--!strict
-- Lobby/SoonMinimal (Lobby Minimal, 2026-10-29; reference/lobby_minimal/build/lead/CHANGES.md): Shop + Pass "coming soon"
-- (PLAN §3, S1-S5 ★) on PassScreen.Minimal: the template (anchors, parts), both topics' words / action / tip, the
-- presses (Back, Open Loadout), the gamepad default, the phone layout (rows drop, short line), the K1 reveal, the
-- legacy quests screen hidden while bound and restored after, and PassController binding it (Design "SoonMinimal").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local PassFolder = Controllers.PassController

local function fresh(module: ModuleScript): any
	return require(module) :: any
end

-- a ScreenGui like PassScreen: a legacy Screen frame + the Minimal frame built by SoonMinimal.build
local function makeGui(Soon: any, parent: Instance?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoonMinimalSpec"
	gui.Archivable = false
	local legacy = Instance.new("Frame")
	legacy.Name = "Screen"
	legacy.Parent = gui
	Soon.build(gui)
	gui.Parent = parent or StarterGui
	return gui
end

return function(t: TestKit.Context)
	local Soon = fresh(PassFolder.SoonMinimal)
	local Style = require(ReplicatedStorage.Shared.Config.MinimalStyle) :: any

	t.describe("template", function()
		t.it("builds gui.Minimal (Version SoonMinimal) with the shell and the block, every anchor at 0.5, 0.5", function()
			local gui = makeGui(Soon)
			local root = gui:FindFirstChild("Minimal") :: Frame
			t.expect(root).never.toBeNil()
			t.expect(root:GetAttribute("Version")).toBe("SoonMinimal")
			local soon = root:FindFirstChild("Canvas"):FindFirstChild("Shell"):FindFirstChild("Content"):FindFirstChild("Soon")
			for _, name in { "Badge", "Label", "Headline", "Line", "Rows", "Action", "Tip" } do
				t.expect((soon :: Instance):FindFirstChild(name)).never.toBeNil()
			end
			local off = 0
			for _, d in root:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					off += 1
				end
			end
			t.expect(off).toBe(0)
			gui:Destroy()
		end)

		t.it("the live draft exists until the swap moves it (Drafts.LobbyMinimal.PassScreen.Minimal or PassScreen.Minimal)", function()
			local ui = StarterGui:FindFirstChild("UI")
			local live = ui and ui:FindFirstChild("PassScreen")
			local drafts = ui and ui:FindFirstChild("Drafts")
			local lm = drafts and drafts:FindFirstChild("LobbyMinimal")
			local draft = lm and lm:FindFirstChild("PassScreen")
			local found = (live ~= nil and live:FindFirstChild("Minimal") ~= nil) or (draft ~= nil and draft:FindFirstChild("Minimal") ~= nil)
			t.expect(found).toBe(true)
		end)
	end)

	t.describe("binder", function()
		local function bindIt(): (ScreenGui, any, { string })
			local gui = makeGui(Soon)
			local calls: { string } = {}
			local b = Soon.bind(gui, {
				Back = function() table.insert(calls, "Back") end,
				Loadout = function() table.insert(calls, "Loadout") end,
				Currency = function() return 133711, 0 end,
			})
			return gui, b, calls
		end

		t.it("Shop: its words, Open Loadout shown, the tip hidden, coins written, gamepad default = Open Loadout", function()
			local gui, b, _ = bindIt()
			b:Shown("Shop")
			for _ = 1, 30 do b:Step(1 / 30) end
			local i = b:Inspect()
			t.expect(i.Design).toBe("SoonMinimal")
			t.expect(i.Topic).toBe("Shop")
			t.expect(i.Title).toBe("Shop")
			t.expect(i.Headline).toBe("The Shop is on its way")
			t.expect(i.Action).toBe(true)
			t.expect(i.Tip).toBeNil()
			t.expect(i.Coins).toBe("133,711")
			t.expect((b:GetDefault() :: Instance).Name).toBe("Action")
			b:Destroy()
			gui:Destroy()
		end)

		t.it("Pass: its words, the quests tip shown, no action, gamepad default = Back", function()
			local gui, b, _ = bindIt()
			b:Shown("Pass")
			for _ = 1, 30 do b:Step(1 / 30) end
			local i = b:Inspect()
			t.expect(i.Title).toBe("Pass")
			t.expect(i.Headline).toBe("The Pass is on its way")
			t.expect(i.Action).toBe(false)
			t.expect(type(i.Tip)).toBe("string")
			t.expect((b:GetDefault() :: Instance).Name).toBe("Back")
			b:Destroy()
			gui:Destroy()
		end)

		t.it("presses: Back calls Back; Open Loadout calls Loadout on Shop and is refused on Pass", function()
			local gui, b, calls = bindIt()
			b:Shown("Shop")
			t.expect(b:Press("Action")).toBe(true)
			t.expect(b:Press("Back")).toBe(true)
			b:Shown("Pass")
			t.expect(b:Press("Action")).toBe(false)
			t.expect(b:Press("Nothing")).toBe(false)
			t.expect(table.concat(calls, ",")).toBe("Loadout,Back")
			b:Destroy()
			gui:Destroy()
		end)

		t.it("K1: the block is fully shown after the reveal, hidden before it", function()
			local gui, b, _ = bindIt()
			local headline = gui.Minimal.Canvas.Shell.Content.Soon.Headline :: TextLabel
			b:Shown("Shop")
			b:Step(0)
			t.expect(headline.TextTransparency > 0.9).toBe(true)
			for _ = 1, 30 do b:Step(1 / 30) end
			t.expect(headline.TextTransparency).toBeCloseTo(0, 0.01)
			t.expect(headline.Visible).toBe(true)
			b:Destroy()
			gui:Destroy()
		end)

		t.it("phone (< 500 pt tall): the rows drop and the line shortens; back on a big screen they return", function()
			local gui, b, _ = bindIt()
			local root = gui:FindFirstChild("Minimal") :: Frame
			b:Shown("Shop")
			root.Size = UDim2.fromOffset(844, 390)
			b:Refit()
			for _ = 1, 30 do b:Step(1 / 30) end
			local i = b:Inspect()
			t.expect(i.Mode).toBe("Phone")
			t.expect(i.Rows).toBe(false)
			t.expect(i.Line).toBe(Soon.Topics.Shop.PhoneLine)
			root.Size = UDim2.fromOffset(1920, 1080)
			b:Refit()
			for _ = 1, 30 do b:Step(1 / 30) end
			i = b:Inspect()
			t.expect(i.Mode).toBe("Desktop")
			t.expect(i.Rows).toBe(true)
			t.expect(i.Line).toBe(Soon.Topics.Shop.Line)
			b:Destroy()
			gui:Destroy()
		end)

		t.it("hides the legacy Screen while bound and restores it on Destroy", function()
			local gui, b, _ = bindIt()
			local legacy = gui:FindFirstChild("Screen") :: Frame
			t.expect(legacy.Visible).toBe(false)
			b:Destroy()
			t.expect(legacy.Visible).toBe(true)
			gui:Destroy()
		end)
	end)

	t.describe("PassController", function()
		t.it("binds the Minimal frame as SoonMinimal while LobbyStyle is Minimal, and its Back goes through the lobby", function()
			t.expect(Style.isMinimal()).toBe(true)
			local Pass = fresh(Controllers.PassController)
			local backs = 0
			Pass:UseEnv({
				Lobby = function(): any
					return { Back = function() backs += 1 return true end, OpenScreen = function() return true end, GetData = function() return { Coins = 5 } end }
				end,
				RegisterDefault = function() return true end,
			})
			local gui = makeGui(Soon)
			gui:SetAttribute("Topic", "Pass")
			Pass:Bind(gui)
			Pass:SetShown(true)
			Pass:Step(1)
			local i = Pass:Inspect()
			t.expect(i.Design).toBe("SoonMinimal")
			t.expect(i.Soon.Topic).toBe("Pass")
			t.expect(Pass:Press("BackBtn")).toBe(true)
			t.expect(backs).toBe(1)
			Pass:Stop()
			gui:Destroy()
		end)
	end)
end
