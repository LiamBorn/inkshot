_G.R6S = _G.R6S or {}
_G.R6S.spec_CrateLiveLod = [=====[--!strict
--[[
	Audit/Lobby/CrateLiveLod (audit 2026-11-14, round 6, client_ui_meta#31; reference/audit_cleanup/ROUND6.md
	"audit-lobby-ui" 2): the crate show skips its heavy effects at the low-detail tier, behind a switch, default off.
	  * CrateController.LiveLod is false by default and a show played without opts.LiveLod has no SetLod (before the
	    audit: a running show keeps the LOD it started with);
	  * with LiveLod, SetLod("Lite") on a Full show stops its heavy effects for the rest of the show (no gun, no
	    particles, no glow, light or splats, no heavy one-shots) while the crate and its card play on; one way (a Lite
	    show stays Lite); the Koi style hides its spirits, chest light and gun too;
	  * the controller hands opts.LiveLod to the show only while its switch is on and keeps the LOD the show took;
	  * the reveal card writes Enabled / its height / its stroke only when they change (the second half of #31).
	Shows play in a non-Archivable Workspace folder far above the place, stepped with a manual clock (Edit mode).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local CrateShow = require(Client.Crates.CrateShow) :: any
local CrateReveal = require(Client.Crates.CrateReveal) :: any
local Koi = require(Client.Crates.Styles.Koi) :: any
local CrateController = require(Client.Controllers.CrateController) :: any
local CrateLod = require(Client.Controllers.CrateController.CrateLod) :: any

local ORIGIN = Vector3.new(0, 980, 0) -- far above the place
local HIDDEN_BELOW = -5000 -- CrateFx.HIDDEN parks parts at y = -10000

local function skinOf(crateId: string, tier: string): (string, string)
	local list = CrateConfig.skinsOf(crateId, tier)
	if #list == 0 then
		list = CrateConfig.skinsOf(crateId, "Legendary")
	end
	return list[1].SkinId, list[1].ItemId
end

local function fakeData(crateId: string, rarities: { string }): any
	local count = #rarities
	local order = CrateMath.dropOrder(count, crateId)
	local layout = CrateMath.layout(count, crateId)
	local items = {}
	for k = 1, count do
		local slot = order[k]
		local skinId, itemId = skinOf(crateId, rarities[k])
		local offset = layout[slot]
		items[k] = {
			Slot = slot,
			SkinId = skinId,
			ItemId = itemId,
			Rarity = rarities[k],
			Pos = ORIGIN + Vector3.new(offset.X, 0, -offset.Z),
			Seed = 900 + k * 7,
			Dupe = false,
			Refund = 0,
		}
	end
	return {
		SessionId = "SpecLiveLod_" .. crateId .. "_" .. count,
		UserId = 1,
		DisplayName = "Spec",
		CrateId = crateId,
		StartAt = 100,
		Place = "Plate",
		Origin = ORIGIN,
		Yaw = 0,
		Items = items,
	}
end

local function holder(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "CrateLiveLodSpec"
	folder.Archivable = false
	folder.Parent = Workspace
	return folder
end

local function emittingNow(root: Instance): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item:IsA("ParticleEmitter") and item.Rate > 0 then
			n += 1
		end
	end
	return n
end

local function lightsOn(root: Instance): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item:IsA("PointLight") and item.Enabled then
			n += 1
		end
	end
	return n
end

local function shownNamed(root: Instance, name: string): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item.Name == name and item:IsA("BasePart") and item.Position.Y > HIDDEN_BELOW then
			n += 1
		end
	end
	return n
end

local function enabledNamed(root: Instance, name: string): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item.Name == name and (item:IsA("BillboardGui") or item:IsA("SurfaceGui") or item:IsA("Trail") or item:IsA("Beam")) and (item :: any).Enabled then
			n += 1
		end
	end
	return n
end

-- a stand-in show for the controller: records every play's opts; SetLod answers `answer`
local function fakeShow(answer: boolean?): any
	local show = { Plays = {} :: { any } }
	function show.play(data: any, opts: any): any
		local handle = { Data = data, Opts = opts, Lods = {} :: { string } }
		function handle.Step(_self: any, _now: number) end
		function handle.Stop(_self: any) end
		function handle.IsDone(_self: any): boolean
			return false
		end
		function handle.GetState(_self: any): any
			return {}
		end
		function handle.SetLod(self: any, lod: string): boolean?
			table.insert(self.Lods, lod)
			return answer
		end
		table.insert(show.Plays, handle)
		return handle
	end
	return show
end

local function controllerWorld(): (any, any, Folder)
	local state = { Now = 1000, Camera = Vector3.new(0, 0, 0) :: Vector3? }
	local gui = Instance.new("Folder")
	gui.Name = "CrateLiveLodSpecGui"
	local env = {
		UserId = function(): number
			return 4242
		end,
		DisplayName = function(): string
			return "Me"
		end,
		InLobby = function(): boolean
			return true
		end,
		Clock = function(): number
			return state.Now
		end,
		Camera = function(): Vector3?
			return state.Camera
		end,
		Pedestal = function(): CFrame?
			return CFrame.new(0, 5, 0)
		end,
		Walker = function(_userId: number): BasePart?
			return nil
		end,
		Gui = function(): Instance
			return gui
		end,
		Hud = function(_text: string, _seconds: number) end,
		Reduced = function(): boolean
			return false
		end,
		CameraObject = function(): Camera?
			return nil
		end,
	}
	return state, env, gui
end

local function guestPayload(id: string, origin: Vector3): any
	local pool = CrateConfig.skinsOf("StreetPaint", "Common")
	return {
		SessionId = id,
		UserId = 777,
		DisplayName = "Guest",
		CrateId = "StreetPaint",
		StartAt = 1000,
		Place = "Plate",
		Origin = origin,
		Yaw = 0,
		Best = 1,
		Refund = 0,
		Items = { { Slot = 1, SkinId = pool[1].SkinId, ItemId = pool[1].ItemId, Rarity = "Common", Pos = origin, Seed = 1, Dupe = false, Refund = 0 } },
	}
end

return function(t: TestKit.Context)
	local folders: { Instance } = {}
	local function newHolder(): Folder
		local folder = holder()
		table.insert(folders, folder)
		return folder
	end
	t.afterEach(function()
		for _, folder in folders do
			folder:Destroy()
		end
		table.clear(folders)
	end)

	t.describe("Audit/Lobby: crate shows at the low-detail tier (client_ui_meta#31)", function()
		t.it("is off by default: CrateController.LiveLod false, and a show without opts.LiveLod has no SetLod", function()
			t.expect(CrateController.LiveLod).toBe(false)
			local parent = newHolder()
			local data = fakeData("StreetPaint", { "Rare" })
			local clock = data.StartAt
			local handle = CrateShow.play(data, { Folder = parent, Lod = "Full", Clock = function(): number
				return clock
			end })
			t.expect(handle.SetLod).toBe(nil)
			handle:Stop()
		end)

		t.it("SetLod Lite on a Full show: no gun, particles, glow, light, splats or heavy one-shots; crate and card stay", function()
			local parent = newHolder()
			local data = fakeData("StreetPaint", { "Epic", "Legendary", "Rare" })
			local clock = data.StartAt
			local handle = CrateShow.play(data, {
				Folder = parent,
				Lod = "Full",
				LiveLod = true,
				Clock = function(): number
					return clock
				end,
				Camera = function(): Vector3?
					return ORIGIN + Vector3.new(0, 8, 20)
				end,
				OpenerPosition = function(): Vector3?
					return ORIGIN + Vector3.new(0, 3.4, 0)
				end,
			})
			local times = handle.Times
			t.expect(type(handle.SetLod)).toBe("function")
			t.expect(handle:SetLod("Full")).toBe(true) -- still Full
			-- the charge: the seam glow and the landing splats are up
			clock = data.StartAt + times.Charge + 0.2
			handle:Step(clock)
			t.expect(shownNamed(handle.Folder, "Splat") > 0).toBe(true)
			t.expect(handle:SetLod("Lite")).toBe(true)
			t.expect(handle:GetState().Lod).toBe("Lite")
			t.expect(shownNamed(handle.Folder, "Splat")).toBe(0)
			t.expect(shownNamed(handle.Folder, "Rings")).toBe(0)
			t.expect(enabledNamed(handle.Folder, "Glow")).toBe(0)
			t.expect(lightsOn(handle.Folder)).toBe(0)
			t.expect(emittingNow(handle.Folder)).toBe(0)
			-- through the open and the reveal: no heavy one-shot, no gun, no glow; the crate opens and the cards show
			local sawCard = false
			while clock < data.StartAt + times.Collect - 0.2 do
				clock += 1 / 30
				handle:Step(clock)
				local state = handle:GetState()
				for _, c in state.Crates do
					t.expect(c.Gun).toBe(false)
					sawCard = sawCard or c.Card
				end
				t.expect(enabledNamed(handle.Folder, "Glow")).toBe(0)
				t.expect(emittingNow(handle.Folder)).toBe(0)
				t.expect(shownNamed(handle.Folder, "Splat")).toBe(0)
			end
			local state = handle:GetState()
			t.expect(sawCard).toBe(true)
			t.expect(state.Fired.Open).toBe(1) -- not heavy
			t.expect(state.Fired.OpenGlobs).toBe(nil)
			t.expect(state.Fired.Sparkles).toBe(nil)
			t.expect(state.Fired.Confetti).toBe(nil)
			for _, c in state.Crates do
				t.expect(c.LidOff).toBe(true)
			end
			-- one way: a show set Lite stays Lite
			t.expect(handle:SetLod("Full")).toBe(false)
			t.expect(handle:GetState().Lod).toBe("Lite")
			handle:Stop()
		end)

		t.it("a Lite build answers Lite true and Full false; Full stays Full until set Lite", function()
			local parent = newHolder()
			local data = fakeData("StreetPaint", { "Rare", "Common" })
			local clock = data.StartAt
			local lite = CrateShow.play(data, { Folder = parent, Lod = "Lite", LiveLod = true, Clock = function(): number
				return clock
			end })
			t.expect(lite:SetLod("Lite")).toBe(true)
			t.expect(lite:SetLod("Full")).toBe(false)
			t.expect(lite:GetState().Lod).toBe("Lite")
			lite:Stop()
		end)

		t.it("a Koi show set Lite hides its spirits, its chest light and its gun; the chest still opens", function()
			local parent = newHolder()
			local data = fakeData("KoiCrate", { "Epic", "Legendary" })
			local clock = data.StartAt
			local handle = CrateShow.play(data, {
				Folder = parent,
				Lod = "Full",
				LiveLod = true,
				Clock = function(): number
					return clock
				end,
				Camera = function(): Vector3?
					return ORIGIN + Vector3.new(0, 8, 24)
				end,
				OpenerPosition = function(): Vector3?
					return ORIGIN + Vector3.new(0, 3.4, 0)
				end,
			})
			local times = handle.Times
			-- just after the open: the spirits leap, the chest light floods, the gun rises
			while clock < data.StartAt + times.Open + 0.5 do
				clock += 1 / 30
				handle:Step(clock)
			end
			t.expect(shownNamed(handle.Folder, "KoiHead") > 0).toBe(true)
			t.expect(handle:SetLod("Lite")).toBe(true)
			clock += 1 / 30
			handle:Step(clock) -- Koi hides its own parts on its next Step
			t.expect(shownNamed(handle.Folder, "KoiHead")).toBe(0)
			t.expect(lightsOn(handle.Folder)).toBe(0)
			t.expect(emittingNow(handle.Folder)).toBe(0)
			clock = data.StartAt + times.Reveal + 1
			handle:Step(clock)
			local state = handle:GetState()
			t.expect(state.Lod).toBe("Lite")
			for _, c in state.Crates do
				t.expect(c.Gun).toBe(false)
				t.expect(c.Card).toBe(true)
				t.expect(c.LidAngle).toBeCloseTo(Koi.OpenAngle, 0.05)
			end
			t.expect(shownNamed(handle.Folder, "KoiHead")).toBe(0)
			t.expect(enabledNamed(handle.Folder, "Trail")).toBe(0)
			handle:Stop()
		end)

		t.it("the controller hands opts.LiveLod to a show only while its switch is on, and keeps the LOD it took", function()
			local state, env, gui = controllerWorld()
			local saved = CrateController.LiveLod
			local ok, problem = pcall(function()
				-- off (default): opts.LiveLod false; a stand-in with its own SetLod is still called (as before)
				local show = fakeShow(nil)
				CrateController:UseEnv(env)
				CrateController:UseShow(show)
				CrateController:HandleShow(guestPayload("Off", Vector3.new(50, 0, 0)))
				t.expect(#show.Plays).toBe(1)
				t.expect(show.Plays[1].Opts.LiveLod).toBe(false)
				CrateController:Stop()
				-- on: opts.LiveLod true; a SetLod that says false leaves the entry on the LOD it had
				CrateController.LiveLod = true
				local refusing = fakeShow(false)
				CrateController:UseEnv(env)
				CrateController:UseShow(refusing)
				state.Now = 1000
				state.Camera = Vector3.new(0, 0, 0)
				CrateController:HandleShow(guestPayload("On", Vector3.new(50, 0, 0)))
				t.expect(refusing.Plays[1].Opts.LiveLod).toBe(true)
				t.expect(CrateController:Inspect().Shows[1].Lod).toBe("Full")
				state.Camera = Vector3.new(-130, 0, 0) -- 180 studs: Lite
				CrateController:Step(1000 + CrateLod.Interval)
				t.expect(refusing.Plays[1].Lods[1]).toBe("Lite")
				t.expect(CrateController:Inspect().Shows[1].Lod).toBe("Full") -- the show said false
				CrateController:Stop()
				-- on, with a show that takes it: the entry follows
				local taking = fakeShow(true)
				CrateController:UseEnv(env)
				CrateController:UseShow(taking)
				state.Camera = Vector3.new(0, 0, 0)
				CrateController:HandleShow(guestPayload("Take", Vector3.new(50, 0, 0)))
				state.Camera = Vector3.new(-130, 0, 0)
				CrateController:Step(1000 + CrateLod.Interval)
				t.expect(CrateController:Inspect().Shows[1].Lod).toBe("Lite")
			end)
			CrateController.LiveLod = saved
			CrateController:Stop()
			gui:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)

		t.it("the reveal card writes Enabled, its height and its stroke only when they change", function()
			local parent = newHolder()
			local anchor = Instance.new("Part")
			anchor.Anchored = true
			anchor.Transparency = 1
			anchor.Position = ORIGIN
			anchor.Parent = parent
			local card = CrateReveal.card(anchor, { Tier = "Rare", Order = 3, Color = Color3.new(0, 0.5, 1), Weapon = "Gun", Skin = "Skin" }, 5.4)
			local gui = card.Gui :: BillboardGui
			t.expect(gui.Enabled).toBe(false)
			card.Set(true, 1, 1, 5, 0)
			t.expect(gui.Enabled).toBe(true)
			t.expect(gui.StudsOffsetWorldSpace).toBe(Vector3.new(0, 5, 0))
			-- the same values again: nothing is written (a marker put on by hand stays)
			gui.StudsOffsetWorldSpace = Vector3.new(0, 99, 0)
			card.Set(true, 1, 1, 5, 0.1)
			t.expect(gui.StudsOffsetWorldSpace).toBe(Vector3.new(0, 99, 0))
			-- a new height is written
			card.Set(true, 1, 1, 6, 0.2)
			t.expect(gui.StudsOffsetWorldSpace).toBe(Vector3.new(0, 6, 0))
			-- hidden once, then not written again
			card.Set(false, 0, 0, 0, 0.3)
			t.expect(gui.Enabled).toBe(false)
			gui.Enabled = true
			card.Set(false, 0, 0, 0, 0.4)
			t.expect(gui.Enabled).toBe(true)
			gui.Enabled = false
			card.Set(true, 1, 1, 6, 0.5)
			t.expect(gui.Enabled).toBe(true)
		end)
	end)
end
]=====]
_G.R6S.spec_CoinBalance = [=====[--!strict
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
]=====]
_G.R6S.spec_BootOrder = [=====[--!strict
--[[
	Audit/Lobby/BootOrder (audit 2026-11-14, round 6, client_ui_lobby#26; ROUND6.md "audit-lobby-ui" 4): the lobby's
	early start is a switch that ships OFF. LobbyController starts once LobbyScreen is bound only while its ModuleScript
	carries the attribute StartEarly = true (the slow-boot playtest: reference/audit_cleanup/audit-lobby-ui/r6); unset =
	the five screen waits in a row, as before. The early path binds the rest through catchUp (the late-screen path).
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers

return function(t: TestKit.Context)
	t.describe("Audit/Lobby: the lobby's early start (client_ui_lobby#26)", function()
		t.it("ships off: the LobbyController ModuleScript has no StartEarly = true", function()
			local module = Controllers:FindFirstChild("LobbyController")
			t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
			t.expect((module :: Instance):GetAttribute("StartEarly") == true).toBe(false)
		end)

		t.it("the early path waits for LobbyScreen only, then binds the rest behind the start through catchUp", function()
			local module = Controllers:FindFirstChild("LobbyController") :: ModuleScript
			local source = module.Source
			local at = string.find(source, "script:GetAttribute(\"StartEarly\") == true", 1, true)
			t.expect(at ~= nil).toBe(true)
			local branch = string.sub(source, at :: number, (at :: number) + 900)
			t.expect(string.find(branch, "i == 2", 1, true) == nil).toBe(true) -- the condition comes before the read
			t.expect(string.find(branch, "task.spawn(function()", 1, true) ~= nil).toBe(true)
			t.expect(string.find(branch, "catchUp(rest, restGui)", 1, true) ~= nil).toBe(true)
			t.expect(string.find(branch, "bindShowroomScreens(tracker, lobbyGui, binders)", 1, true) ~= nil).toBe(true)
			t.expect(string.find(branch, "tracker:Watch()", 1, true) ~= nil).toBe(true)
			local head = string.sub(source, math.max(1, (at :: number) - 120), at :: number)
			t.expect(string.find(head, "if i == 2 and guis[order[1]] ~= nil and ", 1, true) ~= nil).toBe(true)
		end)
	end)
end
]=====]
return "CrateLiveLod " .. #_G.R6S.spec_CrateLiveLod .. " " .. _G.ALU.sum(_G.R6S.spec_CrateLiveLod) .. " want 14698 1689223779" .. "\n" .. "CoinBalance " .. #_G.R6S.spec_CoinBalance .. " " .. _G.ALU.sum(_G.R6S.spec_CoinBalance) .. " want 11899 2657441277" .. "\n" .. "BootOrder " .. #_G.R6S.spec_BootOrder .. " " .. _G.ALU.sum(_G.R6S.spec_BootOrder) .. " want 2223 3020887575"
