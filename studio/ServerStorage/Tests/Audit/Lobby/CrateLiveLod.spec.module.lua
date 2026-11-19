--!strict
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
