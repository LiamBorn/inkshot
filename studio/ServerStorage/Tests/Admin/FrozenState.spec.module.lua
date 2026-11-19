--!strict
--[[
	Admin panel 2026-10-08 (frozen-state helper for the integrator, CONTRACT §6): the dedicated admin freeze
	state, CharacterState.AdminLocked. The real freeze / unfreeze command modules run over a real
	AdminService.Actions instance (Actions.new) whose CharacterService is a real, detached CombatantStore
	(fake players and clocks, like Tests/Security/StateOwnership.spec) and whose Motion is the real
	SpecialService.Motion. Checks:
	  * freeze makes the target AdminLocked (players and bots), anchors the root, sets AdminFrozen;
	  * every client request to leave is refused with a correction and no security report;
	  * firing, sub weapons, specials and Super Jumps are refused: the state's CanFire / CanThrowBomb /
	    CanUseSpecial / CanSuperJump are false (WeaponService "CannotFire", BombService and SpecialService
	    "CannotUse" gate on them), a roll, a special or a Super Jump can't be entered from it, and
	    SuperJumpModel:Submit refuses it (R.State, on the SuperJump specs' FakeWorld);
	  * movement validation exempts it (Locked profile, no speed cap) and the client driver goes passive
	    (server-owned + Locked, MovementController / BotBody);
	  * the normal kid ink refill keeps running (SpecialLocked's does not);
	  * the puppet stands as a plain kid (no special arms-up pose, no aim);
	  * unfreeze hands back to KidAir with HandBackGrace; death and respawn clear the hold and the attribute.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local PuppetAnimator = require(ReplicatedStorage.Shared.Characters.PuppetAnimator)
local Services = ServerScriptService.Server.Services
local CombatantStore = require(Services.CharacterService.CombatantStore)
local MovementValidator = require(Services.MovementValidationService.MovementValidator)
local Motion = require(Services.SpecialService.Motion)
local SuperJumpModel = require(Services.SuperJumpService.SuperJumpModel)
local Actions = require(Services.AdminService.Actions)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeWorld = require(script.Parent.Parent.SuperJump.Support.FakeWorld)

local Id = CharacterState.Id
local ATTR = Keys.CombatantAttributes
local FROZEN = Keys.PlayerAttributes.AdminFrozen
local HAND_BACK = SecurityConfig.Validation.Movement.HandBackGrace
local INK = PlayerConfig.Ink
local FEET = CharacterRig.GetFeetOffset()
local SERVER_TIME = 5000

type Report = { Category: string, Severity: string, Detail: string? }

type World = {
	Store: CombatantStore.Store,
	Folder: Folder,
	Reports: { Report },
	Log: { string },
	Grace: { [number]: number },
	SetClock: (now: number) -> (),
	Services: any,
}

local function fakePlayer(name: string, userId: number): any
	local attributes: { [string]: any } = {}
	return {
		Name = name,
		DisplayName = name,
		UserId = userId,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
	}
end

local function newWorld(): World
	local folder = Instance.new("Folder")
	folder.Name = "FrozenStateSpec"
	local reports: { Report } = {}
	local log: { string } = {}
	local grace: { [number]: number } = {}
	local clock = 100
	local store = CombatantStore.new({
		RecordsFolder = folder,
		Clock = function(): number
			return clock
		end,
		ServerClock = function(): number
			return SERVER_TIME
		end,
		Report = function(_player: Player?, category: string, severity: CombatantStore.Severity, detail: string?)
			table.insert(reports, { Category = category, Severity = severity, Detail = detail })
		end,
	})
	local movement: any = {}
	function movement.GrantGrace(_self: any, id: number, seconds: number)
		grace[id] = math.max(grace[id] or 0, seconds)
		table.insert(log, string.format("Grace %d %.2f", id, seconds))
	end
	function movement.SetExempt(_self: any, id: number, on: boolean, reason: string?)
		table.insert(log, string.format("Exempt %d %s %s", id, tostring(on), tostring(reason)))
	end
	function movement.CheckNow(_self: any, id: number): boolean
		table.insert(log, string.format("CheckNow %d", id))
		return true
	end
	local superJump: any = {}
	function superJump.IsJumping(_self: any, _id: number): boolean
		return false
	end
	function superJump.Cancel(_self: any, _id: number, _reason: string) end
	local special: any = {}
	function special.GetActive(_self: any, _id: number): string?
		return nil
	end
	function special.Cancel(_self: any, _id: number, _reason: string?) end
	return {
		Store = store,
		Folder = folder,
		Reports = reports,
		Log = log,
		Grace = grace,
		SetClock = function(now: number)
			clock = now
		end,
		Services = {
			CharacterService = store,
			MovementValidationService = movement,
			SuperJumpService = superJump,
			SpecialService = special,
			RotationService = nil,
			Motion = Motion,
			RequestStream = function(_player: any, _position: Vector3) end,
			CastBody = function(_origin: Vector3, _direction: Vector3): number?
				return nil
			end,
			Ping = function(_player: any): number
				return 0
			end,
			Delay = function(_seconds: number, _callback: () -> ()) end, -- bot settle exemptions: not under test here
		},
	}
end

-- A character model with a root at `feet` (detached: nothing simulates).
local function body(world: World, id: number, feet: Vector3): BasePart
	local model = Instance.new("Model")
	model.Name = "C" .. id
	local root = Instance.new("Part")
	root.Name = CharacterRig.RootName
	root.Anchored = false
	root.CFrame = CFrame.new(feet + Vector3.new(0, FEET, 0))
	root.Parent = model
	model.PrimaryPart = root
	model.Parent = world.Folder
	world.Store:AttachCharacter(id, model, root)
	return root
end

local function command(name: string): any
	return (require :: any)(Services.AdminService.Commands:FindFirstChild(name))
end

local function ctxFor(actions: any): any
	return {
		Actions = actions,
		Ok = function(fmt: string, ...: any): any
			return { Ok = true, Text = string.format(fmt, ...) }
		end,
		Fail = function(fmt: string, ...: any): any
			return { Ok = false, Text = string.format(fmt, ...) }
		end,
		Describe = function(targets: { any }): string
			local names: { string } = {}
			for _, target in targets do
				table.insert(names, tostring(target.Name))
			end
			return table.concat(names, "+")
		end,
	}
end

local function indexOf(log: { string }, prefix: string): number?
	for index, line in log do
		if string.sub(line, 1, #prefix) == prefix then
			return index
		end
	end
	return nil
end

return function(t: TestKit.Context)
	local world: World = nil :: any
	local actions: any = nil
	local ctx: any = nil
	local guest: any = nil
	local guestTarget: any = nil
	local guestId = 0
	local guestRoot: BasePart = nil :: any
	local seq = 0

	local function request(state: number): (boolean, any)
		seq += 1
		return world.Store:HandleStateRequest(guest, { Seq = seq, State = state, ClientTime = SERVER_TIME })
	end

	t.beforeEach(function()
		world = newWorld()
		actions = Actions.new(world.Services)
		ctx = ctxFor(actions)
		guest = fakePlayer("Guest", 1001)
		guestId = world.Store:RegisterPlayer(guest).Id
		guestRoot = body(world, guestId, Vector3.new(0, 10, 0))
		t.expect(world.Store:SetState(guestId, Id.KidGround, "spec")).toBe(true)
		guestTarget = { Kind = "Player", Player = guest, UserId = 1001, Name = "Guest" }
		seq = 0
	end)

	t.afterEach(function()
		actions.Reset()
		world.Folder:Destroy()
	end)

	t.describe("freeze", function()
		t.it("makes the target AdminLocked, anchored and AdminFrozen (after CheckNow)", function()
			local result = command("freeze").Run(ctx, { guestTarget })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Froze Guest")
			t.expect(world.Store:GetState(guestId)).toBe(Id.AdminLocked)
			t.expect(world.Store:GetCombatant(guestId).Record:GetAttribute(ATTR.State)).toBe(Id.AdminLocked)
			t.expect(guestRoot.Anchored).toBe(true)
			t.expect(guest:GetAttribute(FROZEN)).toBe(true)
			t.expect(actions.IsFrozen(guestTarget)).toBe(true)
			t.expect(indexOf(world.Log, "CheckNow " .. guestId)).never.toBeNil()
		end)

		t.it("freezes bots and rolling players into the same state", function()
			local bot = world.Store:RegisterBot("Bot")
			body(world, bot.Id, Vector3.new(20, 10, 0))
			t.expect(world.Store:SetState(guestId, Id.DodgeRoll, "spec")).toBe(true)
			local result = command("freeze").Run(ctx, { guestTarget, { Kind = "Bot", CombatantId = bot.Id, Name = "Bot" } })
			t.expect(result.Text).toBe("Froze Guest+Bot")
			t.expect(world.Store:GetState(guestId)).toBe(Id.AdminLocked)
			t.expect(world.Store:GetState(bot.Id)).toBe(Id.AdminLocked)
		end)
	end)

	t.describe("blocked while frozen", function()
		t.beforeEach(function()
			t.expect((command("freeze").Run(ctx, { guestTarget })).Ok).toBe(true)
		end)

		t.it("refuses every client request to move, jump or turn squid, without a report", function()
			for _, state in { Id.KidAir, Id.KidGround, Id.KidEnemyInk, Id.SquidDry, Id.SquidSwimming, Id.SquidWallSwimming, Id.SquidAir, Id.SquidEnemyInk } do
				local ok, correction = request(state)
				t.expect(ok).toBe(false)
				t.expect(correction and correction.State).toBe(Id.AdminLocked)
				t.expect(correction and correction.Reason).toBe("ServerOwned")
			end
			t.expect(world.Store:GetState(guestId)).toBe(Id.AdminLocked)
			t.expect(#world.Reports).toBe(0)
		end)

		t.it("refuses firing, sub weapons, specials, Super Jumps and rolls", function()
			local info = CharacterState.GetInfo(world.Store:GetState(guestId))
			t.expect(info.CanFire).toBe(false) -- WeaponService: CannotFire
			t.expect(info.CanThrowBomb).toBe(false) -- BombService: CannotUse
			t.expect(info.CanUseSpecial).toBe(false) -- SpecialService: CannotUse
			t.expect(info.CanSuperJump).toBe(false) -- SuperJumpModel: State
			-- Nothing can start from the hold (a special, a Super Jump charge, a dodge roll).
			for _, state in { Id.SpecialLocked, Id.SuperJumpCharge, Id.SuperJumpTravel, Id.DodgeRoll, Id.SquidSwimming } do
				t.expect(world.Store:SetState(guestId, state, "spec")).toBe(false)
			end
			t.expect(world.Store:GetState(guestId)).toBe(Id.AdminLocked)
			-- The Super Jump rules themselves.
			local jumps = FakeWorld.new()
			jumps:Add(1, 1, Id.AdminLocked, Vector3.new(0, 0, 40))
			local ok, reason = jumps.Model:Submit(1, { TargetKind = "Spawn" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe(SuperJumpModel.Reason.State)
			t.expect(jumps.Combatants[1].State).toBe(Id.AdminLocked)
		end)

		t.it("is exempt from movement checks and hands the body to the server", function()
			local info = CharacterState.GetInfo(Id.AdminLocked)
			t.expect(MovementValidator.CapFor(Id.AdminLocked)).toBeNil() -- no Speed / Teleport judging
			t.expect(info.Speed).toBe("Locked") -- server-owned + Locked: the client / bot driver goes passive
			t.expect(info.ClientRequestable).toBe(false)
			t.expect(guestRoot.Anchored).toBe(true)
		end)

		t.it("keeps the normal kid ink refill (SpecialLocked's is off)", function()
			local store = world.Store
			t.expect(store:TryConsumeInk(guestId, 50)).toBe(true)
			local before = store:GetInk(guestId)
			world.SetClock(100 + INK.RefillKidDelay + 0.1)
			store:Tick(1)
			t.expect(store:GetInk(guestId)).toBeCloseTo(before + INK.RefillKid, 1e-3)

			local bot = store:RegisterBot("Special")
			body(world, bot.Id, Vector3.new(-20, 10, 0))
			t.expect(store:SetState(bot.Id, Id.SpecialLocked, "spec")).toBe(true)
			t.expect(store:TryConsumeInk(bot.Id, 50)).toBe(true)
			local special = store:GetInk(bot.Id)
			world.SetClock(200)
			store:Tick(1)
			t.expect(store:GetInk(bot.Id)).toBeCloseTo(special, 1e-6)
		end)
	end)

	t.describe("pose", function()
		local function puppet(state: number): any
			local anim = PuppetAnimator.new()
			anim:Reset(Id.KidGround)
			local function step(stateId: number)
				anim:Step({
					Dt = 1 / 60,
					HasRoot = true,
					RootCFrame = CFrame.new(0, 2.9, 0),
					FeetOffset = 2.9,
					StateId = stateId,
					IsLocal = false,
				})
			end
			for _ = 1, 10 do
				step(Id.KidGround)
			end
			anim:PlayAction("Fire") -- aiming when the freeze lands
			for _ = 1, 60 do
				step(state)
			end
			return anim
		end

		t.it("stands as a plain kid: no special arms-up pose and no aim", function()
			local frozen = puppet(Id.AdminLocked)
			t.expect(frozen.Shown).toBe("Kid")
			t.expect(frozen.Kid.Special).toBeLessThan(0.01)
			t.expect(frozen.Kid.SpecialDive).toBeLessThan(0.01)
			t.expect(frozen.Kid.AimBlend).toBeLessThan(0.05)
			local special = puppet(Id.SpecialLocked)
			t.expect(special.Kid.Special).toBeGreaterThan(0.5) -- what freeze used to show
		end)
	end)

	t.describe("unfreeze and clearing", function()
		t.it("unfreeze hands back to KidAir with HandBackGrace, and requests work again", function()
			t.expect((command("freeze").Run(ctx, { guestTarget })).Ok).toBe(true)
			local result = command("unfreeze").Run(ctx, { guestTarget })
			t.expect(result.Ok).toBe(true)
			t.expect(world.Store:GetState(guestId)).toBe(Id.KidAir)
			t.expect(world.Grace[guestId]).toBeCloseTo(HAND_BACK, 1e-6)
			t.expect(guestRoot.Anchored).toBe(false)
			t.expect(guest:GetAttribute(FROZEN)).toBeNil()
			t.expect(actions.IsFrozen(guestTarget)).toBe(false)
			t.expect((request(Id.KidGround))).toBe(true)
			t.expect(world.Store:GetState(guestId)).toBe(Id.KidGround)
			t.expect(#world.Reports).toBe(0)
		end)

		t.it("death and respawn clear the hold and the attribute", function()
			local store = world.Store
			t.expect((command("freeze").Run(ctx, { guestTarget })).Ok).toBe(true)
			t.expect(store:SetState(guestId, Id.Dead, "Eliminated")).toBe(true)
			t.expect(actions.IsFrozen(guestTarget)).toBe(false)
			t.expect(guest:GetAttribute(FROZEN)).toBeNil()
			t.expect(guestRoot.Anchored).toBe(false)
			body(world, guestId, Vector3.new(0, 30, 0)) -- the respawn: Dead -> Respawning -> KidAir
			t.expect(store:GetState(guestId)).toBe(Id.KidAir)
			t.expect(actions.IsFrozen(guestTarget)).toBe(false)

			-- Frozen again, then a respawn without a death (a replaced character).
			t.expect(store:SetState(guestId, Id.KidGround, "spec")).toBe(true)
			t.expect((command("freeze").Run(ctx, { guestTarget })).Ok).toBe(true)
			body(world, guestId, Vector3.new(0, 30, 0))
			t.expect(actions.IsFrozen(guestTarget)).toBe(false)
			t.expect(guest:GetAttribute(FROZEN)).toBeNil()
			t.expect(store:GetState(guestId)).toBe(Id.KidAir)
		end)
	end)
end
