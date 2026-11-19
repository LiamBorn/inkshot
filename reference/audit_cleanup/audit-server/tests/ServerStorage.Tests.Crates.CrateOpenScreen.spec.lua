--!strict
--[[
	Crates/CrateOpenScreen (Lobby Minimal, lm-crates 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md C5-C12,
	build record reference/lobby_minimal/build/crates/CHANGES.md): the opener's crate frame on a clone of its template
	(StarterGui.UI.CrateOpenScreen once swapped, else Drafts.LobbyMinimal.CrateOpenScreen), stepped by hand. The
	build-up, the reveals in order, the Legendary beat, the summary (coins, Open ×N, Done), the 0.4 s guard, Next / Skip /
	Back, a refused and an accepted "Open again", the wait for a late CrateShow, ×1 / ×10 layouts, the phone layout,
	and that nothing is left behind (Reset / Destroy) or written into the template.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Screen = require(Controllers.CrateController.CrateOpenScreen) :: any
local Model = require(Controllers.CrateController.CrateOpenModel) :: any

local RUNTIME = "MinimalRuntime"

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = ui and ui:FindFirstChild("CrateOpenScreen")
	if live ~= nil and Screen.design(live) ~= nil then
		return live :: ScreenGui
	end
	local drafts = ui and ui:FindFirstChild("Drafts")
	local folder = drafts and drafts:FindFirstChild("LobbyMinimal")
	local draft = folder and folder:FindFirstChild("CrateOpenScreen")
	return if draft ~= nil and Screen.design(draft) ~= nil then draft :: ScreenGui else nil
end

local function koi5(): any
	return {
		SessionId = "K5",
		CrateId = "KoiCrate",
		Items = {
			{ SkinId = "InkAK_KoiPond", ItemId = "InkAK", Rarity = "Legendary", Refund = 0 },
			{ SkinId = "InkShotgun_Bamboo", ItemId = "InkShotgun", Rarity = "Common", Refund = 2500, Dupe = true },
			{ SkinId = "InkShotgun_Lotus", ItemId = "InkShotgun", Rarity = "Rare", Refund = 0 },
			{ SkinId = "InkPistol_RiverStone", ItemId = "InkPistol", Rarity = "Common", Refund = 0 },
			{ SkinId = "InkSniper_Tide", ItemId = "InkSniper", Rarity = "Uncommon", Refund = 0 },
		},
	}
end

local function items(n: number, crateId: string?): any
	local list = {}
	for k = 1, n do
		list[k] = { SkinId = "InkPistol_PrimerGrey", ItemId = "InkPistol", Rarity = if k == n then "Epic" else "Common", Refund = 0 }
	end
	return { SessionId = "S" .. n, CrateId = crateId or "StreetPaint", Items = list }
end

local function marked(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true then
			n += 1
		end
	end
	return n
end

local function run(b: any, seconds: number)
	local steps = math.ceil(seconds * 60)
	for _ = 1, steps do
		b:Step(seconds / steps)
	end
end

return function(t: TestKit.Context)
	t.describe("CrateOpenScreen", function()
		local gui: ScreenGui
		local b: any
		local calls: any

		t.beforeEach(function()
			local source = template()
			assert(source ~= nil, "no CrateOpenScreen template (StarterGui.UI or Drafts.LobbyMinimal)")
			gui = (source :: ScreenGui):Clone()
			gui.Archivable = false
			gui.Parent = ServerStorage
			calls = { Done = 0, Again = {} :: { number }, AgainAnswer = { true, nil :: string? } }
			b = Screen.bind(gui, {
				Done = function()
					calls.Done += 1
				end,
				Again = function(n: number): (boolean, string?)
					table.insert(calls.Again, n)
					return calls.AgainAnswer[1], calls.AgainAnswer[2]
				end,
			})
		end)

		t.afterEach(function()
			if b ~= nil then
				b:Destroy()
			end
			gui:Destroy()
		end)

		t.it("binds its template (Version CrateMinimal), idle, every GuiObject anchored 0.5", function()
			t.expect(Screen.design(gui)).toBe("Minimal")
			t.expect(Screen.design(Instance.new("ScreenGui"))).toBeNil()
			local s = b:Inspect()
			t.expect(s.Design).toBe("Minimal")
			t.expect(s.Phase).toBe("Idle")
			t.expect(#s.Cards).toBe(0)
			for _, d in (template() :: ScreenGui):GetDescendants() do
				if d:IsA("GuiObject") then
					t.expect(d.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
				end
			end
		end)

		t.it("plays the build-up, the cards lowest first, the Legendary beat, then the summary", function()
			local summaryIn = b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 133711, Gems = 0 })
			t.expect(summaryIn).toBeCloseTo(3.06, 1e-6)
			local s = b:Inspect()
			t.expect(s.Phase).toBe("Build")
			t.expect(s.Title).toBe("Koi Crate ×5")
			t.expect(s.BuildLine).toBe("Opening 5 Koi Crates")
			t.expect(s.CoinsText).toBe("133,711")
			t.expect(#s.Cards).toBe(5)
			t.expect(s.Cards[1].Shown).toBe(false)
			run(b, 1.05)
			s = b:Inspect()
			t.expect(s.Phase).toBe("Cards")
			t.expect(s.Cards[5].Shown).toBe(true)
			t.expect(s.Cards[1].Flipped).toBe(false)
			run(b, 0.3) -- 1.35
			s = b:Inspect()
			t.expect(s.Phase).toBe("Reveal")
			t.expect(s.Cards[1].Flipped).toBe(true)
			t.expect(s.Cards[1].Name).toBe("Bamboo")
			t.expect(s.Cards[1].Dupe).toBe(true)
			t.expect(s.Cards[2].Flipped).toBe(false)
			run(b, 1.0) -- 2.35: four turned, the Legendary waits for its beat (2.64)
			s = b:Inspect()
			t.expect(s.Cards[4].Flipped).toBe(true)
			t.expect(s.Cards[5].Flipped).toBe(false)
			run(b, 0.35) -- 2.70
			t.expect(b:Inspect().Cards[5].Flipped).toBe(true)
			t.expect(b:Inspect().Phase).toBe("Reveal")
			run(b, 0.45) -- 3.15
			s = b:Inspect()
			t.expect(s.Phase).toBe("Summary")
			t.expect(string.find(s.Summary, "Koi Pond", 1, true)).never.toBeNil()
			t.expect(s.AgainVisible).toBe(true)
			t.expect(s.AgainLabel).toBe("Open ×2")
			t.expect(s.Default).toBe("Done")
			run(b, 0.5)
			t.expect(b:Inspect().CoinsText).toBe("136,211")
		end)

		t.it("ignores the summary's buttons for 0.4 s, then Done closes (K2) and hands over", function()
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 100 })
			b:All()
			run(b, 0.4)
			t.expect(b:Inspect().Phase).toBe("Summary")
			t.expect(b:_press("Done")).toBe(true)
			run(b, 0.3)
			t.expect(calls.Done).toBe(0) -- the guard
			run(b, 0.2)
			t.expect(b:_press("Done")).toBe(true)
			t.expect(b:Inspect().Phase).toBe("Closing")
			t.expect(calls.Done).toBe(0)
			run(b, 0.2)
			t.expect(calls.Done).toBe(1)
		end)

		t.it("Next: build-up -> cards now; reveals -> all at once; never cancels", function()
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 0 })
			run(b, 0.3)
			b:Next()
			t.expect(b:Inspect().Phase).toBe("Cards")
			run(b, 0.35)
			t.expect(b:Inspect().Cards[1].Flipped).toBe(true)
			b:Next()
			for _, card in b:Inspect().Cards do
				t.expect(card.Flipped).toBe(true)
			end
			run(b, 0.3)
			t.expect(b:Inspect().Phase).toBe("Summary")
			t.expect(calls.Done).toBe(0)
		end)

		t.it("Skip / Back show everything; Back on the summary is Done", function()
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 0 })
			run(b, 0.2)
			t.expect(b:_press("Skip")).toBe(true)
			run(b, 0.4)
			t.expect(b:Inspect().Phase).toBe("Summary")
			t.expect(b:Back()).toBe(true)
			run(b, 0.2)
			t.expect(calls.Done).toBe(1)
			t.expect(b:Back()).toBe(false) -- closing: nothing else to do
		end)

		t.it("Open ×N again: asks once, waits, restarts on the new results; the last ones hide it", function()
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 0 })
			b:All()
			run(b, 0.9)
			t.expect(b:_press("Again")).toBe(true)
			t.expect(calls.Again).toEqual({ 2 })
			local s = b:Inspect()
			t.expect(s.Sending).toBe(true)
			t.expect(s.AgainLabel).toBe("Opening…")
			b:_press("Again")
			t.expect(#calls.Again).toBe(1) -- one at a time
			local two = { SessionId = "K2", CrateId = "KoiCrate", Items = {
				{ SkinId = "InkAK_RicePaper", ItemId = "InkAK", Rarity = "Common", Refund = 2500 },
				{ SkinId = "InkSniper_GoldenCarp", ItemId = "InkSniper", Rarity = "Epic", Refund = 0 },
			} }
			b:Begin({ Data = two, CrateId = "KoiCrate", Left = 0, Coins = 2500 })
			s = b:Inspect()
			t.expect(s.Phase).toBe("Build")
			t.expect(s.Title).toBe("Koi Crate ×2")
			t.expect(#s.Cards).toBe(2)
			t.expect(s.Sending).toBe(false)
			b:All()
			run(b, 0.5)
			s = b:Inspect()
			t.expect(s.AgainVisible).toBe(false)
			t.expect(string.find(s.Summary, "No Koi Crates left", 1, true)).never.toBeNil()
		end)

		t.it("a refused Open again shakes the button and says why, then the summary comes back", function()
			calls.AgainAnswer = { false, "Your crates are still opening" }
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 0 })
			b:All()
			run(b, 0.9)
			b:_press("Again")
			local s = b:Inspect()
			t.expect(s.Notice).toBe("Your crates are still opening")
			t.expect(s.Summary).toBe("Your crates are still opening")
			t.expect(s.Sending).toBe(false)
			t.expect(s.AgainKind).toBe("Secondary")
			run(b, 2.6)
			t.expect(b:Inspect().Notice).toBeNil()
			t.expect(string.find(b:Inspect().SummaryPlain, "5 opened", 1, true)).never.toBeNil()
			-- a server refusal arriving later (CrateController:FrameDeny)
			calls.AgainAnswer = { true, nil }
			b:_press("Again")
			b:Deny("You only have 1 Koi Crate")
			t.expect(b:Inspect().Notice).toBe("You only have 1 Koi Crate")
			t.expect(b:Inspect().AgainLabel).toBe("Open ×2")
		end)

		t.it("holds the build-up for a late CrateShow, then says the items are saved", function()
			b:Wait({ CrateId = "StreetPaint", Count = 3, Left = 4, Coins = 10 })
			t.expect(b:Inspect().Phase).toBe("Wait")
			t.expect(b:Inspect().Title).toBe("Street Paint Crate ×3")
			run(b, Model.Timing.Wait + 0.3)
			local s = b:Inspect()
			t.expect(s.Phase).toBe("Summary")
			t.expect(string.find(s.Summary, "saved", 1, true)).never.toBeNil()
			t.expect(b:Back()).toBe(true)
			run(b, 0.2)
			t.expect(calls.Done).toBe(1)
			-- the CrateShow coming during the wait starts the frame properly
			b:Wait({ CrateId = "StreetPaint", Count = 3, Left = 4, Coins = 10 })
			b:Begin({ Data = items(3), Left = 4, Coins = 10 })
			t.expect(b:Inspect().Phase).toBe("Build")
		end)

		t.it("lays out ×1 as one big card and ×10 as two rows", function()
			b:Begin({ Data = items(1), Left = 11, Coins = 0 })
			local one = b._slots[1].Card
			t.expect(one:GetAttribute("DesignW")).toBe(420)
			t.expect(one:GetAttribute("DesignH")).toBe(520)
			b:Begin({ Data = items(10), Left = 2, Coins = 0 })
			local first, sixth = b._slots[1].Card, b._slots[6].Card
			t.expect(first:GetAttribute("DesignW")).toBe(296)
			t.expect(sixth:GetAttribute("DesignY") > first:GetAttribute("DesignY")).toBe(true)
			t.expect(sixth:GetAttribute("DesignX")).toBe(first:GetAttribute("DesignX"))
		end)

		t.it("re-lays the same parts for a phone: cards inside the content, no key hints", function()
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 0 })
			b:_layout("Phone")
			local content = b._p.Content
			t.expect(content:GetAttribute("DesignW")).toBe(983)
			t.expect(content:GetAttribute("DesignH")).toBe(411)
			for _, slot in b._slots do
				local x, y = slot.Card:GetAttribute("DesignX"), slot.Card:GetAttribute("DesignY")
				local w, h = slot.Card:GetAttribute("DesignW"), slot.Card:GetAttribute("DesignH")
				t.expect(x >= 0 and y >= 0 and x + w <= 983 and y + h <= 411).toBe(true)
			end
			t.expect(b._shell.Foot.Visible).toBe(false)
			t.expect(b._p.Done:GetAttribute("DesignH") >= 44).toBe(true)
			b:_layout("Desktop")
			t.expect(content:GetAttribute("DesignW")).toBe(1792)
		end)

		t.it("leaves nothing behind (Reset / Destroy) and never writes into its template", function()
			local source = template() :: ScreenGui
			local before = #source:GetDescendants()
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 0 })
			run(b, 1.2)
			t.expect(marked(gui) > 0).toBe(true)
			b:Reset()
			t.expect(marked(gui)).toBe(0)
			t.expect(b:Inspect().Phase).toBe("Idle")
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 0 })
			b:Destroy()
			b = nil
			t.expect(marked(gui)).toBe(0)
			t.expect(#source:GetDescendants()).toBe(before)
			t.expect(marked(source)).toBe(0)
		end)
	end)
end
