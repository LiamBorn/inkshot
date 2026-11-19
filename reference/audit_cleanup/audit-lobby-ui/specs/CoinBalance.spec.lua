--!strict
--[[
	Audit/Lobby/CoinBalance (audit 2026-11-14, round 6, client_ui_meta#32 client half; ROUND6.md "audit-lobby-ui" 3):
	audit-server's CrateResult carries Balance (the opener's coins after the open, duplicate refunds included). The
	opening hands it to the crate frame (InventoryController -> CrateController:OpenFrame -> the frame's Begin info),
	and the summary's coin chip counts to it instead of the coins at the open + the refunds; no Balance = as before.
	Stand-ins as in Inventory/CrateHandoff, Crates/CrateFrame and Crates/CrateOpenScreen (Edit mode).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InventoryController = require(Controllers.InventoryController) :: any
local CrateController = require(Controllers.CrateController) :: any
local Screen = require(Controllers.CrateController.CrateOpenScreen) :: any
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any

local ME = 4242
local CRATE = "KoiCrate"

-- InventoryController's stand-ins (Inventory/CrateHandoff)
local function fakeBinder(): any
	local b: any = {}
	b.SetState = function(_self: any, _s: any) end
	b.Throw = function(_self: any, _id: string): number
		return 0.42
	end
	for _, name in { "Feedback", "PlayEntrance", "PunchCount", "Reset" } do
		b[name] = function(_self: any, ...: any) end
	end
	b.Step = function(_self: any, _dt: number) end
	b.GetDefault = function(_self: any): any
		return nil
	end
	b.IsCardOpen = function(_self: any): boolean
		return false
	end
	b.Inspect = function(_self: any): any
		return {}
	end
	return b
end

local function fakeCrates(): any
	local c: any = { Shown = false, Opens = {} :: { any } }
	function c.FrameAvailable(_self: any): boolean
		return true
	end
	function c.IsFrameShown(self: any): boolean
		return self.Shown
	end
	function c.OpenFrame(self: any, request: any): boolean
		table.insert(self.Opens, request)
		self.Shown = true
		return true
	end
	function c.FrameBack(_self: any): boolean
		return true
	end
	function c.FrameDeny(_self: any, _text: string) end
	return c
end

local function inventoryEnv(crates: any): any
	local w = { Now = 1000, Shown = true }
	return {
		UserId = function(): number
			return ME
		end,
		Clock = function(): number
			return w.Now
		end,
		Unix = function(): number
			return 1700000000
		end,
		InLobby = function(): boolean
			return true
		end,
		Fire = function(_name: string, _payload: any): (boolean, string?)
			return true, nil
		end,
		Show = function(_options: any): boolean
			w.Shown = true
			InventoryController:SetShown(true)
			return true
		end,
		Hide = function(_options: any): boolean
			w.Shown = false
			InventoryController:SetShown(false)
			return true
		end,
		IsShown = function(): boolean
			return w.Shown
		end,
		Revealed = function(): boolean
			return true
		end,
		Wipe = function(_onCovered: () -> (), _onReveal: (() -> ())?): boolean
			return true
		end,
		CoverTime = function(): number
			return 1.2
		end,
		LobbyScreen = function(): string?
			return "InventoryScreen"
		end,
		Lobby = function(): any
			return nil
		end,
		Overlaid = function(): boolean
			return false
		end,
		LobbyHud = function(_visible: boolean): boolean
			return false
		end,
		Crates = function(): any
			return crates
		end,
	}
end

local function view(count: number): any
	return {
		Currency = 133711,
		Inventory = { Coins = 133711, Items = {} },
		Crates = { [CRATE] = count },
		Consumables = {},
		Boosts = {},
	}
end

-- CrateController's stand-ins (Crates/CrateFrame)
local function fakeShow(): any
	local show = { Plays = {} :: { any } }
	function show.play(data: any, opts: any): any
		local handle = { Data = data, Opts = opts }
		function handle.Step(_self: any, _now: number) end
		function handle.Stop(_self: any) end
		function handle.IsDone(_self: any): boolean
			return false
		end
		table.insert(show.Plays, handle)
		return handle
	end
	return show
end

local function fakeFrame(): any
	local f: any = { Calls = {} :: { { any } } }
	for _, name in { "Begin", "Wait", "Next", "All", "Deny", "Step", "Reset", "Close", "SetInput", "Destroy" } do
		f[name] = function(self: any, ...: any)
			table.insert(self.Calls, { name, ... })
		end
	end
	function f.Back(_self: any): boolean
		return true
	end
	function f.IsBusy(_self: any): boolean
		return false
	end
	function f.Inspect(_self: any): any
		return { StandIn = true }
	end
	function f.last(self: any, name: string): { any }?
		for i = #self.Calls, 1, -1 do
			if self.Calls[i][1] == name then
				return self.Calls[i]
			end
		end
		return nil
	end
	return f
end

local function crateEnv(holder: Folder): any
	return {
		UserId = function(): number
			return ME
		end,
		DisplayName = function(): string
			return "Me"
		end,
		InLobby = function(): boolean
			return true
		end,
		Clock = function(): number
			return 1000
		end,
		Camera = function(): Vector3?
			return Vector3.new(0, 10, 20)
		end,
		Pedestal = function(): CFrame?
			return CFrame.new(0, 5, 0)
		end,
		Walker = function(_userId: number): BasePart?
			return nil
		end,
		Gui = function(): Instance
			return holder
		end,
		Hud = function(_text: string, _seconds: number) end,
		Reduced = function(): boolean
			return false
		end,
		CameraObject = function(): Camera?
			return nil
		end,
	}
end

local function showPayload(id: string, count: number): any
	local items = {}
	for k = 1, count do
		local skin = CrateConfig.skinsOf("StreetPaint", "Common")[1 + (k % 4)]
		items[k] = { Slot = k, SkinId = skin.SkinId, ItemId = skin.ItemId, Rarity = "Common", Pos = Vector3.new(k * 3, 0, -20), Seed = k, Dupe = false, Refund = 0 }
	end
	return {
		SessionId = id,
		UserId = ME,
		DisplayName = "Opener",
		CrateId = "StreetPaint",
		StartAt = 1001.6,
		Place = "Plate",
		Origin = Vector3.new(0, 0, -20),
		Yaw = 0,
		Best = 1,
		Refund = 0,
		Items = items,
	}
end

-- the frame itself (Crates/CrateOpenScreen)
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

local function oneCommon(): any
	return { SessionId = "S1", CrateId = "StreetPaint", Items = { { SkinId = "InkPistol_PrimerGrey", ItemId = "InkPistol", Rarity = "Common", Refund = 0 } } }
end

local function run(b: any, seconds: number)
	local steps = math.ceil(seconds * 60)
	for _ = 1, steps do
		b:Step(seconds / steps)
	end
end

return function(t: TestKit.Context)
	t.describe("Audit/Lobby: the crate frame's coin chip reads the server's balance (client_ui_meta#32)", function()
		t.it("the opening hands the CrateResult's Balance to the frame (none in the answer = none in the request)", function()
			local crates = fakeCrates()
			InventoryController:UseEnv(inventoryEnv(crates))
			InventoryController:UseBinder(fakeBinder())
			InventoryController:HandleProfile(view(7))
			InventoryController:SetShown(true)
			local ok, problem = pcall(function()
				t.expect((InventoryController:RequestOpen(CRATE, 5))).toBe(true)
				local _, how = InventoryController:HandleCrateResult({ Ok = true, CrateId = CRATE, Count = 5, SessionId = "A", StartAt = 1001.6, End = 1012, Balance = 140000 }, "")
				t.expect(how).toBe("Frame")
				t.expect(crates.Opens[1].Balance).toBe(140000)
				t.expect(crates.Opens[1].Coins).toBe(133711)
				-- Open again from the frame, an answer without Balance (an older server): no Balance in the request
				crates.Shown = true
				t.expect((InventoryController:RequestOpen(CRATE, 2))).toBe(true)
				local _, how2 = InventoryController:HandleCrateResult({ Ok = true, CrateId = CRATE, Count = 2, SessionId = "B", StartAt = 1002, End = 1010 }, "")
				t.expect(how2).toBe("Frame")
				t.expect(crates.Opens[2].Balance).toBeNil()
				-- a Balance that is not a number is ignored
				t.expect((InventoryController:RequestOpen(CRATE, 1))).toBe(true)
				InventoryController:HandleCrateResult({ Ok = true, CrateId = CRATE, Count = 1, SessionId = "C", StartAt = 1003, End = 1009, Balance = "lots" }, "")
				t.expect(crates.Opens[3].Balance).toBeNil()
			end)
			InventoryController.CrateHandoff = "Auto"
			InventoryController:Stop()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("CrateController hands the request's Balance to the frame's Begin", function()
			local holder = Instance.new("Folder")
			holder.Name = "CoinBalanceSpecGui"
			local frame = fakeFrame()
			CrateController:UseEnv(crateEnv(holder))
			CrateController:UseShow(fakeShow())
			CrateController:UseFrame(frame)
			local ok, problem = pcall(function()
				CrateController:HandleShow(showPayload("A", 2))
				t.expect(CrateController:OpenFrame({ SessionId = "A", CrateId = "StreetPaint", Count = 2, Left = 1, Coins = 500, Gems = 0, Balance = 1250, Actions = {} })).toBe(true)
				local begin = frame:last("Begin")
				t.expect(begin).never.toBeNil()
				t.expect((begin :: any)[2].Balance).toBe(1250)
				t.expect((begin :: any)[2].Coins).toBe(500)
			end)
			CrateController.OpenerUi = "Auto"
			CrateController:Stop()
			holder:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("the summary's chip counts to Balance; without it, to the coins at the open + the refunds", function()
			local source = template()
			assert(source ~= nil, "no CrateOpenScreen template (StarterGui.UI or Drafts.LobbyMinimal)")
			local function bound(): (any, ScreenGui)
				local gui = (source :: ScreenGui):Clone()
				gui.Archivable = false
				gui.Parent = ServerStorage
				local b = Screen.bind(gui, {
					Done = function() end,
					Again = function(_n: number): (boolean, string?)
						return true, nil
					end,
				})
				return b, gui
			end
			-- the server's balance (refunds included, plus coins that came in meanwhile)
			local b, gui = bound()
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 133711, Gems = 0, Balance = 140000 })
			t.expect(b:Inspect().CoinsText).toBe("133,711")
			b:All()
			run(b, 1.5)
			t.expect(b:Inspect().Phase).toBe("Summary")
			t.expect(b:Inspect().CoinsText).toBe("140,000")
			b:Destroy()
			gui:Destroy()
			-- no Balance (an older server): the coins at the open + the refunds, as before
			b, gui = bound()
			b:Begin({ Data = koi5(), CrateId = "KoiCrate", Left = 2, Coins = 133711, Gems = 0 })
			b:All()
			run(b, 1.5)
			t.expect(b:Inspect().CoinsText).toBe("136,211")
			b:Destroy()
			gui:Destroy()
			-- a Balance equal to the coins (nothing refunded): the chip stays
			b, gui = bound()
			b:Begin({ Data = oneCommon(), CrateId = "StreetPaint", Left = 0, Coins = 2500, Gems = 0, Balance = 2500 })
			b:All()
			run(b, 1.5)
			t.expect(b:Inspect().CoinsText).toBe("2,500")
			b:Destroy()
			gui:Destroy()
		end)
	end)
end
