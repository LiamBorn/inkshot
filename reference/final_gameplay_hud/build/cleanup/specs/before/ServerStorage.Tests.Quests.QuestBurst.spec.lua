--!strict
-- Quests/QuestBurst (weekly quests build, client helper, 2026-10-10; reference/quests/PLAN.md §5, CONTRACT.md §6):
-- FXController.QuestBurst on DETACHED instances with fake effects, a flat test floor, a fake clock and a fixed step:
-- the pieces (250 -> 25, 500 -> 50, 1,000 -> 60), its own CoinDrop copies past a splat drop's caps (the splat coins'
-- CoinDrop untouched), the rain and pour back, the owner's throttled ticks, the queue rules (splatted, round-end
-- show, lobby puppet, smallest first, Gap, MaxConcurrent, someone else's view distance and wait), the Notify's hold on
-- the lobby counter (QuestController.QuestEvents, LobbyController.ProfileAdapter) and the HUD's QUEST COMPLETE!
-- call-out (MatchHud HudCallouts on a script-free copy of the GameplayHUDScreen). The place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local CoinDrop = require(Controllers.FXController.CoinDrop)
local QuestBurst = require(Controllers.FXController.QuestBurst)
local QuestEvents = require(Controllers.QuestController.QuestEvents)
local ProfileAdapter = require(Controllers.LobbyController.ProfileAdapter)
local HudCallouts = require(Controllers.UIController.MatchHud.Screens.HudCallouts)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local BURST = QuestConfig.Burst
local COIN = FXConfig.CoinDrop
local TIMING = QuestBurst.Timing
local DT = 1 / 60
local ME = 1 -- my CombatantId
local MY_USER = 1001
local CHEST = Vector3.new(0, 3.2, 0)

-- The plane y = 0 as the map.
local function flatGround(from: Vector3, to: Vector3): (Vector3?, Vector3?)
	if from.Y >= 0 and to.Y < 0 then
		local t = from.Y / (from.Y - to.Y)
		return from:Lerp(to, t), Vector3.yAxis
	end
	return nil, nil
end

type World = {
	Now: number,
	Deployed: boolean,
	Show: boolean,
	Alive: { [number]: boolean },
	Anchors: { [number]: Vector3 },
	Lobby: Vector3?,
	Camera: Vector3?,
	Pops: { { Position: Vector3, Owner: boolean } },
	Ticks: { { At: number, Chain: number } },
	Lands: { number },
	FloorCalls: number,
}

local function newWorld(): World
	return {
		Now = 100,
		Deployed = true,
		Show = false,
		Alive = { [ME] = true },
		Anchors = { [ME] = CHEST },
		Lobby = nil,
		Camera = Vector3.new(0, 10, 30),
		Pops = {},
		Ticks = {},
		Lands = {},
		FloorCalls = 0,
	}
end

local function newBurst(world: World): (QuestBurst.QuestBurst, Folder)
	local holder = Instance.new("Folder")
	holder.Archivable = false
	local burst = QuestBurst.new({
		Parent = holder,
		Random = Random.new(5),
		Effects = {
			Now = function(): number
				return world.Now
			end,
			LocalUserId = function(): number?
				return MY_USER
			end,
			LocalId = function(): number?
				return ME
			end,
			Deployed = function(): boolean
				return world.Deployed
			end,
			ShowRunning = function(): boolean
				return world.Show
			end,
			Alive = function(id: number): boolean
				return world.Alive[id] == true
			end,
			Anchor = function(id: number): Vector3?
				return world.Anchors[id]
			end,
			LobbyAnchor = function(): Vector3?
				return world.Lobby
			end,
			Camera = function(): Vector3?
				return world.Camera
			end,
			Floor = function(_position: Vector3): number?
				world.FloorCalls += 1
				return 0
			end,
			Ground = flatGround,
			Pop = function(position: Vector3, owner: boolean)
				table.insert(world.Pops, { Position = position, Owner = owner })
			end,
			Pickup = function(_position: Vector3, chain: number)
				table.insert(world.Ticks, { At = world.Now, Chain = chain })
			end,
			Land = function(_position: Vector3, _normal: Vector3)
				table.insert(world.Lands, world.Now)
			end,
		},
	})
	return burst, holder
end

local function run(burst: QuestBurst.QuestBurst, world: World, seconds: number, each: (() -> ())?)
	for _ = 1, math.floor(seconds / DT + 0.5) do
		world.Now += DT
		burst:Step(DT)
		if each ~= nil then
			each()
		end
	end
end

local function coinParts(holder: Instance): { BasePart }
	local list = {}
	for _, item in holder:GetDescendants() do
		if item.Name == "Coin" and item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	return list
end

local function mine(amount: number, extra: { [string]: any }?): { [string]: any }
	local data: { [string]: any } = { Amount = amount, Text = "Quest " .. amount, UserId = MY_USER }
	for key, value in extra or {} do
		data[key] = value
	end
	return data
end

local function hudCopy(host: Instance): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
	if source == nil or not source:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(source, host)
end

local function hudState(remaining: number?): HudCallouts.State
	return {
		Visible = true,
		Remaining = remaining or 100,
		Live = true,
		Overtime = false,
		SpecialReady = false,
		SpecialKey = "F",
	}
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		QuestEvents.reset()
	end)

	t.describe("QuestBurst helpers", function()
		t.it("draws Amount / 10 pieces within MinPieces..MaxPieces: 250 -> 25, 500 -> 50, 1,000 -> 60", function()
			t.expect(BURST.PiecesPerCoin).toBe(0.1)
			t.expect(QuestBurst.pieces(250)).toBe(25)
			t.expect(QuestBurst.pieces(500)).toBe(50)
			t.expect(QuestBurst.pieces(1000)).toBe(60)
			t.expect(QuestBurst.pieces(100)).toBe(BURST.MinPieces)
			t.expect(QuestBurst.pieces(1e9)).toBe(BURST.MaxPieces)
			t.expect(QuestBurst.pieces(0)).toBe(0)
			t.expect(QuestBurst.pieces(-5)).toBe(0)
			t.expect(QuestBurst.pieces(0 / 0)).toBe(0)
		end)

		t.it("splits the pieces into quick waves, none bigger than one splat drop may spawn", function()
			t.expect(QuestBurst.waves(25)).toEqual({ 9, 8, 8 })
			t.expect(QuestBurst.waves(50)).toEqual({ 17, 17, 16 })
			t.expect(QuestBurst.waves(60)).toEqual({ 20, 20, 20 })
			t.expect(QuestBurst.waves(0)).toEqual({})
			for _, pieces in { 24, 25, 37, 50, 60, 100, 200 } do
				local total = 0
				for _, wave in QuestBurst.waves(pieces) do
					t.expect(wave).toBeLessThanOrEqual(COIN.MaxPieces)
					total += wave
				end
				t.expect(total).toBe(pieces)
			end
		end)
	end)

	t.describe("the eruption", function()
		t.it("launches every piece from its own CoinDrop copies, rains them around the player and pours them back", function()
			local world = newWorld()
			local splatHolder = Instance.new("Folder")
			local splatCoins = CoinDrop.new({ Parent = splatHolder, Ground = flatGround }) -- the splat coins' drop
			local burst, holder = newBurst(world)
			t.expect(burst:Queue(mine(1000))).toBe(true)
			run(burst, world, 0.05)
			t.expect(burst:GetState().Active).toBe(0) -- settles a moment (quests one splat finished arrive together)
			local maxLive, maxOut, collectedEarly = 0, 0, 0
			local started = world.Now
			run(burst, world, 6, function()
				local state = burst:GetState()
				local age = if state.Bursts[1] ~= nil then state.Bursts[1].Age else 99
				maxLive = math.max(maxLive, #coinParts(holder))
				if age < TIMING.PourAt - 0.05 then
					collectedEarly = state.Collected
					for _, part in coinParts(holder) do
						local flat = Vector3.new(part.Position.X, 0, part.Position.Z)
						maxOut = math.max(maxOut, flat.Magnitude)
					end
				end
			end)
			local state = burst:GetState()
			t.expect(state.Played).toBe(1)
			t.expect(state.Active).toBe(0)
			t.expect(state.Spawned).toBe(60)
			t.expect(state.Collected).toBe(60) -- every coin poured back in
			t.expect(maxLive).toBe(60) -- one burst, past a splat drop's 24 pieces
			t.expect(collectedEarly).toBe(0) -- nothing pulled in before the pour
			t.expect(maxOut).toBeGreaterThan(2)
			t.expect(maxOut).toBeLessThan(12) -- the rain falls around the player (about 8 studs)
			t.expect(#world.Lands).toBeGreaterThan(0)
			t.expect(#holder:GetDescendants()).toBe(0) -- all gone, folder too
			t.expect(#world.Pops).toBe(1)
			t.expect(world.Pops[1].Owner).toBe(true)
			t.expect((world.Pops[1].Position - CHEST).Magnitude).toBeLessThan(1e-3)
			t.expect(world.Now - started).toBeGreaterThan(TIMING.PourAt)
			-- the splat coins' own drop never saw any of it
			local splat = splatCoins:GetState()
			t.expect(splat.Spawned).toBe(0)
			t.expect(splat.Live).toBe(0)
			t.expect(#splatHolder:GetChildren()).toBe(0)
			burst:Destroy()
			splatCoins:Destroy()
		end)

		t.it("ticks the owner's pickups at most TickRate a second, the pitch chain rising; nobody else's ticks", function()
			local world = newWorld()
			local burst = newBurst(world)
			burst:Queue(mine(1000))
			run(burst, world, 6)
			t.expect(#world.Ticks).toBeGreaterThan(8)
			t.expect(burst:GetState().Ticks).toBe(#world.Ticks)
			for index = 2, #world.Ticks do
				local gap = world.Ticks[index].At - world.Ticks[index - 1].At
				t.expect(gap).toBeGreaterThanOrEqual(1 / TIMING.TickRate - 1e-6)
			end
			t.expect(world.Ticks[1].Chain).toBe(1)
			t.expect(world.Ticks[2].Chain).toBe(2) -- a quick run climbs
			-- someone else's: the pop (theirs), never a tick
			local before = #world.Ticks
			world.Alive[7] = true
			world.Anchors[7] = Vector3.new(20, 3.2, 0)
			burst:Queue({ Amount = 500, UserId = 2002, CombatantId = 7, Text = "theirs" })
			run(burst, world, 6)
			t.expect(burst:GetState().Played).toBe(2)
			t.expect(#world.Ticks).toBe(before)
			t.expect(world.Pops[2].Owner).toBe(false)
			t.expect((world.Pops[2].Position - world.Anchors[7]).Magnitude).toBeLessThan(1e-3)
			burst:Destroy()
		end)

		t.it("draws coins only as billboard sprites of the coin art: no particle emitters, no other texture", function()
			local world = newWorld()
			local burst, holder = newBurst(world)
			burst:Queue(mine(500))
			local images: { [string]: boolean } = {}
			local emitters = 0
			run(burst, world, 1.2, function()
				for _, item in holder:GetDescendants() do
					if item:IsA("ParticleEmitter") then
						emitters += 1
					elseif item:IsA("ImageLabel") then
						images[item.Image] = true
					elseif item:IsA("Decal") then
						images[item.Texture] = true
					end
				end
			end)
			t.expect(emitters).toBe(0)
			local allowed = { [COIN.Image] = true, [COIN.GlowImage] = true, [COIN.Flare.Image] = true, [COIN.Splat.Image] = true }
			for image in images do
				t.expect(allowed[image]).toBe(true)
			end
			-- the recipes FXController plays for it exist (its particles go through the per-frame slots)
			for _, name in { "CoinBurst", "CoinPickup", "CoinSplat" } do
				t.expect((FXConfig.Recipes :: any)[name]).never.toBeNil()
			end
			burst:Destroy()
		end)
	end)

	t.describe("the queue", function()
		t.it("waits for my respawn when I'm splatted, and for the round-end show to end", function()
			local world = newWorld()
			local burst = newBurst(world)
			world.Alive[ME] = false
			burst:Queue(mine(250))
			run(burst, world, 3)
			t.expect(burst:GetState().Active).toBe(0)
			t.expect(burst:GetState().Queued).toBe(1)
			world.Alive[ME] = true
			run(burst, world, DT)
			t.expect(burst:GetState().Active).toBe(1)
			run(burst, world, 6)
			world.Show = true
			burst:Queue(mine(500))
			run(burst, world, 4)
			t.expect(burst:GetState().Active).toBe(0)
			t.expect(burst:GetState().Queued).toBe(1)
			world.Show = false
			run(burst, world, DT)
			t.expect(burst:GetState().Active).toBe(1)
			burst:Destroy()
		end)

		t.it("in the lobby: waits for the main lobby screen, then erupts from the puppet with hovering coins", function()
			local world = newWorld()
			world.Deployed = false
			local burst, holder = newBurst(world)
			burst:Queue(mine(500))
			run(burst, world, 2)
			t.expect(burst:GetState().Active).toBe(0)
			local puppet = Vector3.new(400, 230, -50)
			world.Lobby = puppet
			run(burst, world, DT)
			local state = burst:GetState()
			t.expect(state.Active).toBe(1)
			t.expect(state.Bursts[1].Lobby).toBe(true)
			local floorCalls = world.FloorCalls
			local lowest = math.huge
			run(burst, world, 1.5, function()
				for _, part in coinParts(holder) do
					lowest = math.min(lowest, part.Position.Y)
				end
			end)
			t.expect(world.FloorCalls).toBe(floorCalls) -- no ground looked for
			t.expect(lowest).toBeGreaterThan(puppet.Y - COIN.HoverDrop - 0.5) -- they hover around the puppet
			run(burst, world, 5)
			t.expect(burst:GetState().Collected).toBe(50) -- poured into the puppet
			burst:Destroy()
		end)

		t.it("plays a player's several one after another, smallest first, Gap apart; MaxConcurrent at once, mine first", function()
			local world = newWorld()
			local burst = newBurst(world)
			local order: { number } = {}
			local starts: { number } = {}
			local seen: { [string]: boolean } = {}
			burst:Queue(mine(1000, { Key = "c" }))
			burst:Queue(mine(250, { Key = "a" }))
			burst:Queue(mine(500, { Key = "b" }))
			world.Alive[7] = true
			world.Anchors[7] = Vector3.new(30, 3.2, 0)
			burst:Queue({ Amount = 250, UserId = 2002, CombatantId = 7, Key = "theirs" })
			local maxActive, maxLive = 0, 0
			run(burst, world, 9, function()
				local state = burst:GetState()
				maxActive = math.max(maxActive, state.Active)
				maxLive = math.max(maxLive, state.Live)
				for _, info in state.Bursts do
					if not seen[info.Key] then
						seen[info.Key] = true
						table.insert(order, info.Amount)
						table.insert(starts, world.Now)
					end
				end
			end)
			t.expect(order[1]).toBe(250) -- mine, the smallest
			t.expect(order[2]).toBe(250) -- theirs fills the second slot meanwhile
			t.expect(order[3]).toBe(500)
			t.expect(order[4]).toBe(1000)
			t.expect(maxActive).toBe(BURST.MaxConcurrent)
			t.expect(starts[3] - starts[1]).toBeGreaterThanOrEqual(BURST.Gap - 1e-6)
			t.expect(starts[4] - starts[3]).toBeGreaterThanOrEqual(BURST.Gap - 1e-6)
			t.expect(burst:GetState().Played).toBe(4)
			-- two bursts at once hold more coins than a splat drop's live cap (96 for 2 x 60 = 120 would be
			-- forced in early there); here each burst's waves are their own drops
			local world2 = newWorld()
			local burst2 = newBurst(world2)
			burst2:Queue(mine(1000, { Key = "x" }))
			burst2:Queue(mine(1000, { Key = "y", UserId = MY_USER }))
			world2.Alive[8] = true
			world2.Anchors[8] = Vector3.new(-25, 3.2, 0)
			burst2:Queue({ Amount = 1000, UserId = 3003, CombatantId = 8, Key = "z" })
			local peak = 0
			run(burst2, world2, 1.5, function()
				peak = math.max(peak, burst2:GetState().Live)
			end)
			t.expect(peak).toBe(120)
			t.expect(burst2:GetState().Collected).toBe(0)
			burst:Destroy()
			burst2:Destroy()
		end)

		t.it("someone else's: skipped far away, while I'm in the lobby, or when their character doesn't show in time", function()
			local world = newWorld()
			local burst = newBurst(world)
			world.Alive[7] = true
			world.Anchors[7] = Vector3.new(0, 3.2, 30 - BURST.ViewDistance - 20) -- beyond ViewDistance from the camera
			burst:Queue({ Amount = 500, UserId = 2002, CombatantId = 7 })
			run(burst, world, 0.3)
			t.expect(burst:GetState().Skipped).toBe(1)
			t.expect(burst:GetState().Queued).toBe(0)
			world.Deployed = false
			world.Anchors[7] = Vector3.new(0, 3.2, 0)
			burst:Queue({ Amount = 500, UserId = 2002, CombatantId = 7 })
			run(burst, world, 0.3)
			t.expect(burst:GetState().Skipped).toBe(2)
			world.Deployed = true
			world.Alive[7] = false
			burst:Queue({ Amount = 500, UserId = 2002, CombatantId = 7 })
			run(burst, world, TIMING.OtherWait - 0.5)
			t.expect(burst:GetState().Queued).toBe(1) -- waiting for them
			run(burst, world, 1)
			t.expect(burst:GetState().Skipped).toBe(3)
			t.expect(burst:GetState().Played).toBe(0)
			-- no character known at all (a lobby player): skipped at once
			burst:Queue({ Amount = 500, UserId = 2002 })
			run(burst, world, 0.3)
			t.expect(burst:GetState().Skipped).toBe(4)
			burst:Destroy()
		end)
	end)

	t.describe("the Notify, the lobby counter and the HUD", function()
		t.it("Notify: mine holds its coins off the counter until they land; a repeat plays once; theirs never holds", function()
			local world = newWorld()
			local burst = newBurst(world)
			QuestEvents.noteCoins(1000) -- the view before the payment
			local changed = 0
			local connection = QuestEvents.HoldChanged:Connect(function()
				changed += 1
			end)
			local started: { any } = {}
			local counted: { number } = {}
			local finished = 0
			local c1 = QuestEvents.Started:Connect(function(info: any)
				table.insert(started, info)
			end)
			local c2 = QuestEvents.Counted:Connect(function(_key: string, value: number)
				table.insert(counted, value)
			end)
			local c3 = QuestEvents.Finished:Connect(function()
				finished += 1
			end)
			local payload = {
				Kind = "QuestComplete",
				Text = "Splat 25 enemies with the Ink Pistol",
				Data = { UserId = MY_USER, CombatantId = ME, Slot = 2, Tier = "Medium", Week = 2961, Reward = { Kind = "Coins", Amount = 500 } },
			}
			t.expect(burst:Notify(payload)).toBe(true)
			t.expect(burst:Notify(payload)).toBe(false) -- the same quest again
			t.expect(burst:Notify({ Kind = "Callout", Data = {} })).toBe(false)
			t.expect(changed).toBe(1)
			t.expect(QuestEvents.held()).toBe(500)
			t.expect(QuestEvents.shownCoins(1500)).toBe(1000) -- the paid view arrives: the counter holds
			run(burst, world, 1)
			t.expect(#started).toBe(1)
			t.expect(started[1].Text).toBe("Splat 25 enemies with the Ink Pistol")
			t.expect(started[1].Amount).toBe(500)
			t.expect(started[1].Lobby).toBe(false)
			t.expect(QuestEvents.shownCoins(1500)).toBe(1000)
			run(burst, world, 5)
			t.expect(finished).toBe(1)
			t.expect(counted[#counted]).toBe(500)
			for index = 2, #counted do
				t.expect(counted[index]).toBeGreaterThan(counted[index - 1])
			end
			t.expect(QuestEvents.held()).toBe(0) -- landed: released
			t.expect(QuestEvents.shownCoins(1500)).toBe(1500)
			t.expect(changed).toBe(3) -- held at the Notify, extended when it started (lead, playtest fix), released
			-- someone else's quest: nothing held, no call-out events
			world.Alive[7] = true
			world.Anchors[7] = Vector3.new(10, 3.2, 0)
			burst:Notify({ Kind = "QuestComplete", Text = "theirs", Data = { UserId = 2002, CombatantId = 7, Slot = 1, Week = 2961, Reward = { Kind = "Coins", Amount = 250 } } })
			t.expect(QuestEvents.held()).toBe(0)
			run(burst, world, 6)
			t.expect(#started).toBe(1)
			t.expect(burst:GetState().Played).toBe(2)
			connection:Disconnect()
			c1:Disconnect()
			c2:Disconnect()
			c3:Disconnect()
			burst:Destroy()
		end)

		t.it("the lobby's counter (ProfileAdapter) shows the coins minus those held, never dipping, at most HoldSeconds", function()
			t.expect(ProfileAdapter.HoldChanged).toBe(QuestEvents.HoldChanged)
			-- the Notify first, then the paid profile view
			local data = ProfileAdapter.fromView({ Currency = 1000 })
			t.expect(data.Coins).toBe(1000)
			QuestEvents.hold("q", 500, TIMING.HoldSeconds)
			t.expect(ProfileAdapter.applyHold(data).Coins).toBe(1000) -- no dip before the view arrives
			data = ProfileAdapter.fromView({ Currency = 1500 })
			t.expect(data.Coins).toBe(1000)
			t.expect(data.RawCoins).toBe(1500)
			t.expect(data.HeldCoins).toBe(500)
			QuestEvents.release("q")
			ProfileAdapter.applyHold(data)
			t.expect(data.Coins).toBe(1500)
			t.expect(data.HeldCoins).toBeNil()
			-- the paid view first, then the Notify: nothing to hold back (the counter already moved)
			QuestEvents.hold("q2", 500, TIMING.HoldSeconds)
			t.expect(ProfileAdapter.applyHold(data).Coins).toBe(1500)
			QuestEvents.release("q2")
			-- two quests: each lands on its own
			QuestEvents.reset()
			data = ProfileAdapter.fromView({ Currency = 1000 })
			QuestEvents.hold("a", 250, TIMING.HoldSeconds)
			QuestEvents.hold("b", 500, TIMING.HoldSeconds)
			data = ProfileAdapter.fromView({ Currency = 1750 })
			t.expect(data.Coins).toBe(1000)
			QuestEvents.release("a")
			t.expect(ProfileAdapter.applyHold(data).Coins).toBe(1250)
			QuestEvents.release("b")
			t.expect(ProfileAdapter.applyHold(data).Coins).toBe(1750)
			-- the hold runs out by itself
			QuestEvents.reset()
			QuestEvents.noteCoins(1000)
			QuestEvents.hold("c", 500, 6, 50)
			t.expect(QuestEvents.shownCoins(1500, 53)).toBe(1000)
			t.expect(QuestEvents.held(53)).toBe(500)
			t.expect(QuestEvents.shownCoins(1500, 56.5)).toBe(1500)
			t.expect(QuestEvents.held(56.5)).toBe(0)
			-- a pure view without holds is untouched
			QuestEvents.reset()
			t.expect(ProfileAdapter.fromView({ Currency = 4200 }).Coins).toBe(4200)
		end)

		t.it("the HUD call-out: QUEST COMPLETE!, the quest's text, '+500 Coins' counting up with the coins", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			local callout = root:FindFirstChild("Callout") :: GuiObject
			t.expect(callout:FindFirstChild("QuestText")).never.toBeNil()
			t.expect((callout:FindFirstChild("QuestReward") :: GuiObject).Visible).toBe(false)
			-- an eruption from the lobby puppet: no HUD then
			QuestEvents.Started:Fire({ Key = "lobby", Text = "lobby", Amount = 250, Kind = "Coins", Lobby = true })
			callouts:Step({ Now = 0.5, Dt = DT }, hudState())
			t.expect(callouts:Inspect().Quest).toBeNil()
			-- a kill banner showing gives way to it
			callouts:Banner("Double Splat", "Chain", 0.6)
			callouts:Step({ Now = 0.7, Dt = DT }, hudState())
			t.expect(callouts:Inspect().Banner).toBe("Double Splat")
			QuestEvents.Started:Fire({ Key = "k", Text = "Splat 25 enemies with the Ink Pistol", Amount = 500, Kind = "Coins", Lobby = false })
			callouts:Step({ Now = 1, Dt = DT }, hudState())
			local seen = callouts:Inspect()
			t.expect(seen.Callout).toBe(HudCallouts.QuestTitle)
			t.expect(seen.Quest).never.toBeNil()
			local quest = seen.Quest :: any
			t.expect(quest.Title).toBe("QUEST COMPLETE!")
			t.expect(quest.Text).toBe("Splat 25 enemies with the Ink Pistol")
			t.expect(quest.Reward).toBe("+0 Coins")
			callouts:Step({ Now = 1.3, Dt = DT }, hudState())
			t.expect(callouts:Inspect().Banner).toBeNil()
			QuestEvents.Counted:Fire("k", 250, 500)
			callouts:Step({ Now = 2, Dt = DT }, hudState())
			t.expect((callouts:Inspect().Quest :: any).Reward).toBe("+250 Coins")
			-- still counting at the minimum hold's end: it stays
			callouts:Step({ Now = 4.2, Dt = DT }, hudState())
			t.expect(callouts:Inspect().Quest).never.toBeNil()
			QuestEvents.Counted:Fire("k", 500, 500)
			QuestEvents.Finished:Fire("k")
			callouts:Step({ Now = 4.3, Dt = DT }, hudState())
			t.expect((callouts:Inspect().Quest :: any).Reward).toBe("+500 Coins")
			local leaveAt = 5.4
			if gui:GetAttribute("Redesign") == true then
				-- (2026-10-11, HUD redesign) the call-out lands, holds and dries on the InkSplat kit, so it leaves a
				-- little later than the classic slide: step until it has gone (within 4 s of the last count)
				leaveAt = 4.3
				repeat
					leaveAt += 0.1
					callouts:Step({ Now = leaveAt, Dt = DT }, hudState())
				until callouts:Inspect().Quest == nil or leaveAt > 8.3
				t.expect(leaveAt <= 8.3).toBe(true)
			else
				callouts:Step({ Now = 5.4, Dt = DT }, hudState())
			end
			t.expect(callouts:Inspect().Quest).toBeNil()
			t.expect(callouts:Inspect().Callout).toBeNil()
			t.expect((callout:FindFirstChild("QuestText") :: GuiObject).Visible).toBe(false)
			-- the banner had waited behind it
			callouts:Banner("Revenge", "Revenge", leaveAt + 0.1)
			callouts:Step({ Now = leaveAt + 0.2, Dt = DT }, hudState())
			t.expect(callouts:Inspect().Banner).toBe("Revenge")
			callouts:Destroy()
			host:Destroy()
		end)

		t.it("a time call-out cuts in and the quest call-out comes back after it; several queue", function()
			local host = Instance.new("Folder")
			local gui = hudCopy(host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			callouts:QuestComplete({ Key = "one", Text = "First quest", Amount = 250, Kind = "Coins" }, 1)
			callouts:QuestComplete({ Key = "two", Text = "Second quest", Amount = 500, Kind = "Coins" }, 1)
			callouts:Step({ Now = 1, Dt = DT }, hudState(61))
			t.expect((callouts:Inspect().Quest :: any).Text).toBe("First quest")
			t.expect(callouts:Inspect().QuestQueue).toEqual({ "Second quest" })
			callouts:Step({ Now = 1.5, Dt = DT }, hudState(59.9)) -- the minute mark
			t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
			t.expect(callouts:Inspect().Quest).toBeNil()
			t.expect(callouts:Inspect().QuestQueue).toEqual({ "First quest", "Second quest" })
			callouts:QuestDone("one", 2)
			-- (2026-10-11, HUD redesign) the kit's land / hold / dry timing: step until each state comes (bounded)
			local redesign = gui:GetAttribute("Redesign") == true
			local now = 5
			local function stepUntil(limit: number, done: () -> boolean)
				repeat
					now += 0.1
					callouts:Step({ Now = now, Dt = DT }, hudState(61 - now))
				until done() or now > limit
				t.expect(now <= limit).toBe(true)
			end
			if redesign then
				now = 3
				stepUntil(9, function()
					return callouts:Inspect().Quest ~= nil
				end)
			else
				callouts:Step({ Now = 5, Dt = DT }, hudState(56))
			end
			t.expect((callouts:Inspect().Quest :: any).Text).toBe("First quest")
			t.expect((callouts:Inspect().Quest :: any).Reward).toBe("+250 Coins")
			callouts:QuestDone("two", now)
			if redesign then
				stepUntil(now + 8, function()
					local quest = callouts:Inspect().Quest :: any
					return quest ~= nil and quest.Text == "Second quest"
				end)
			else
				now = 9
				callouts:Step({ Now = 9, Dt = DT }, hudState(52))
			end
			t.expect((callouts:Inspect().Quest :: any).Text).toBe("Second quest")
			if redesign then
				stepUntil(now + 8, function()
					return callouts:Inspect().Quest == nil
				end)
			else
				now = 13
				callouts:Step({ Now = 13, Dt = DT }, hudState(48))
			end
			t.expect(callouts:Inspect().Quest).toBeNil()
			-- a new match: nothing left over
			callouts:QuestComplete({ Key = "three", Text = "Third", Amount = 1000, Kind = "Coins" }, now + 1)
			callouts:Reset()
			callouts:Step({ Now = now + 2, Dt = DT }, hudState(100))
			t.expect(callouts:Inspect().Quest).toBeNil()
			t.expect(callouts:Inspect().QuestQueue).toEqual({})
			t.expect(HudCallouts.questRewardText(1000, "Coins")).toBe("+1,000 Coins")
			callouts:Destroy()
			host:Destroy()
		end)
	end)
end
