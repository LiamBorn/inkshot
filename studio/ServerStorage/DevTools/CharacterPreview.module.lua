--!strict
--[[
	CharacterPreview — playtest harness for the character puppets (DevTools only, Chat 18).

	Runs on the SERVER datamodel of a playtest. It creates fake combatant records
	(ReplicatedStorage.Combatants.<Id>, attributes from Keys.CombatantAttributes), fake bot
	characters (Workspace.BotCharacters.<Model> with a gameplay-shaped HumanoidRootPart — a Ball
	collider CharacterRig.GetFeetOffset() above the feet — and the CombatantId attribute) and, like
	AvatarService does for real combatants, an avatar template per preview combatant
	(ReplicatedStorage.Avatars.<Id>: a generated bot avatar, or the avatar of SpawnSpec.UserId, built
	asynchronously by AvatarService's TemplateBuilder). It drives them with scripted movement and
	CharacterState changes. The client's REAL CharacterVisualController binding code turns them into
	puppets, exactly as it does for real CharacterService records and bot characters. Folders it
	had to create (Combatants, BotCharacters, PaintOwners, Avatars) and its stage are removed again
	by Stop().

	Usage (execute_luau, datamodel Server, during a playtest):
		local Preview = require(game:GetService("ServerStorage").DevTools.CharacterPreview)
		Preview.Start()                                        -- stage + driver loop
		Preview.Spawn({ Script = "Run", Team = 1, Position = Vector3.new(0, 0, 40) })  -> id
		Preview.Spawn({ Script = "Circle", UserId = 2353469988 })  -- someone's own avatar
		Preview.Showcase()                                     -- one combatant per script
		Preview.Stress({ Count = 8, Cycles = 6 })              -- pooling check (yields)
		Preview.Despawn(id) / Preview.DespawnAll() / Preview.Stop()
	Client-side actions (fire, throw, emotes, freeze-frame for screenshots) go through the Studio-only
	BindableFunction Workspace.CharacterVisuals.DevCommand on the Client datamodel.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local AvatarPool = require(ServerScriptService.Server.Services.AvatarService.AvatarPool)
local TemplateBuilder = require(ServerScriptService.Server.Services.AvatarService.TemplateBuilder)

local ID = CharacterState.Id
local ATTR = Keys.CombatantAttributes
local BODY = PlayerConfig.Body
local MOVEMENT = PlayerConfig.Movement

local FIRST_ID = 9001
local ROOT_Y = CharacterRig.GetFeetOffset() -- gameplay root centre above the feet
local GRAVITY = MOVEMENT.Gravity
local STAGE_NAME = "Chat18_PreviewStage"
local STAGE_ORIGIN = Vector3.new(0, 0, 330) -- stage centre, clear of Workspace.ActiveMap and the baseplate (feet at y = 0)
local WALL_Z = STAGE_ORIGIN.Z + 45

export type SpawnSpec = {
	Script: string?, -- see Preview.Scripts (default "Idle")
	Team: number?, -- 1 or 2 (PaintOwnerId = team)
	Position: Vector3?, -- feet position (default: next showcase slot)
	Name: string?,
	UserId: number?, -- show this Roblox user's avatar (default: a generated bot avatar)
	Avatar: boolean?, -- false: no template (the client shows the Default avatar)
}

type Bot = {
	Id: number,
	Script: string,
	Record: Folder,
	Model: Model,
	Root: Part,
	Home: Vector3,
	Pos: Vector3,
	Vel: Vector3,
	Yaw: number,
	T: number,
	Phase: string,
	PhaseT: number,
	State: number,
	Data: { [string]: any },
}

local Preview = {}

local bots: { [number]: Bot } = {}
local nextId = FIRST_ID
local nextSlot = 0
local heartbeat: RBXScriptConnection? = nil
local created: { Instance } = {} -- folders/stage we created (removed by Stop)
local templates: { [number]: Model? } = {} -- avatar templates of preview combatants
local randomPool: AvatarPool.Pool? = nil -- random real avatars for preview bots (like AvatarService)

-- Helpers ----------------------------------------------------------------------------------------

local function ensureFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	table.insert(created, folder)
	return folder
end

local function approach(current: number, target: number, maxDelta: number): number
	if current < target then
		return math.min(current + maxDelta, target)
	end
	return math.max(current - maxDelta, target)
end

local function setState(bot: Bot, state: number)
	if bot.State ~= state then
		bot.State = state
		bot.Record:SetAttribute(ATTR.State, state)
		local alive = CharacterState.GetInfo(state).Alive
		bot.Record:SetAttribute(ATTR.Alive, alive)
	end
end

local function phase(bot: Bot, name: string)
	bot.Phase = name
	bot.PhaseT = 0
end

local function faceVelocity(bot: Bot)
	local flat = Vector3.new(bot.Vel.X, 0, bot.Vel.Z)
	if flat.Magnitude > 0.5 then
		bot.Yaw = math.atan2(-flat.X, -flat.Z)
	end
end

-- Ballistic vertical step with INKWAVE gravity multipliers; returns true on touchdown.
local function fall(bot: Bot, dt: number, floorY: number): boolean
	local vy = bot.Vel.Y
	local multiplier = if vy < 0 then MOVEMENT.FallGravityMultiplier elseif math.abs(vy) < MOVEMENT.ApexBand then MOVEMENT.ApexGravityMultiplier else 1
	vy = math.max(vy - GRAVITY * multiplier * dt, -MOVEMENT.TerminalVelocity)
	local y = bot.Pos.Y + vy * dt
	if y <= floorY then
		bot.Pos = Vector3.new(bot.Pos.X, floorY, bot.Pos.Z)
		bot.Vel = Vector3.new(bot.Vel.X, 0, bot.Vel.Z)
		return true
	end
	bot.Pos = Vector3.new(bot.Pos.X, y, bot.Pos.Z)
	bot.Vel = Vector3.new(bot.Vel.X, vy, bot.Vel.Z)
	return false
end

-- Back and forth along X around Home at `speed`, pausing at the ends.
local function patrol(bot: Bot, dt: number, speed: number, range: number)
	local data = bot.Data
	local dir: number = data.Dir or 1
	local pause: number = data.Pause or 0
	local current: number = data.Speed or 0
	if pause > 0 then
		data.Pause = pause - dt
		current = approach(current, 0, 200 * dt)
	else
		current = approach(current, speed, 140 * dt)
	end
	local x = bot.Pos.X + dir * current * dt
	if (dir > 0 and x > bot.Home.X + range) or (dir < 0 and x < bot.Home.X - range) then
		data.Dir = -dir
		data.Pause = 0.45
	end
	data.Speed = current
	bot.Vel = Vector3.new(dir * current, bot.Vel.Y, 0)
	bot.Pos = Vector3.new(x, bot.Pos.Y, bot.Pos.Z)
	faceVelocity(bot)
end

-- Circle around Home.
local function circle(bot: Bot, dt: number, speed: number, radius: number)
	local data = bot.Data
	local angle: number = (data.Angle or 0) + speed / radius * dt
	data.Angle = angle
	local offset = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	local target = Vector3.new(bot.Home.X + offset.X, bot.Pos.Y, bot.Home.Z + offset.Z)
	bot.Vel = Vector3.new(-math.sin(angle) * speed, bot.Vel.Y, math.cos(angle) * speed)
	bot.Pos = target
	faceVelocity(bot)
end

-- Scripts ----------------------------------------------------------------------------------------

local SCRIPTS: { [string]: (Bot, number) -> () } = {}

SCRIPTS.Idle = function(bot)
	bot.Vel = Vector3.zero
	setState(bot, ID.KidGround)
end

SCRIPTS.Run = function(bot, dt)
	setState(bot, ID.KidGround)
	patrol(bot, dt, MOVEMENT.Run.TopSpeed, 14)
end

SCRIPTS.Circle = function(bot, dt)
	setState(bot, ID.KidGround)
	circle(bot, dt, MOVEMENT.Run.TopSpeed, 10)
end

SCRIPTS.Jump = function(bot, dt)
	if bot.Phase == "Air" then
		if fall(bot, dt, bot.Home.Y) then
			setState(bot, ID.KidGround)
			phase(bot, "Ground")
		end
	elseif bot.PhaseT > 0.8 then
		bot.Vel = Vector3.new(0, MOVEMENT.JumpVelocity, 0)
		setState(bot, ID.KidAir)
		phase(bot, "Air")
	else
		setState(bot, ID.KidGround)
	end
end

SCRIPTS.RunJump = function(bot, dt)
	circle(bot, dt, MOVEMENT.Run.TopSpeed, 12)
	if bot.Phase == "Air" then
		if fall(bot, dt, bot.Home.Y) then
			setState(bot, ID.KidGround)
			phase(bot, "Ground")
		end
	elseif bot.PhaseT > 1.1 then
		bot.Vel = Vector3.new(bot.Vel.X, MOVEMENT.JumpVelocity, bot.Vel.Z)
		setState(bot, ID.KidAir)
		phase(bot, "Air")
	else
		setState(bot, ID.KidGround)
	end
end

SCRIPTS.FormSwap = function(bot)
	bot.Vel = Vector3.zero
	local kid = math.floor(bot.T / 0.9) % 2 == 0
	setState(bot, if kid then ID.KidGround else ID.SquidDry)
end

SCRIPTS.SquidHop = function(bot, dt)
	setState(bot, ID.SquidDry)
	patrol(bot, dt, MOVEMENT.DrySquid.TopSpeed, 10)
end

SCRIPTS.Swim = function(bot, dt)
	circle(bot, dt, MOVEMENT.Swim.TopSpeed * 0.8, 12)
	if bot.Phase == "Air" then
		if fall(bot, dt, bot.Home.Y) then
			setState(bot, ID.SquidSwimming)
			phase(bot, "Swim")
		end
	elseif bot.PhaseT > 2.4 then
		bot.Vel = Vector3.new(bot.Vel.X, MOVEMENT.SwimJumpVelocity, bot.Vel.Z)
		setState(bot, ID.SquidAir)
		phase(bot, "Air")
	else
		setState(bot, ID.SquidSwimming)
	end
end

SCRIPTS.WallSwim = function(bot, dt)
	local wallContactZ = WALL_Z - 1 - BODY.Radius
	if bot.Phase == "Idle" or bot.Phase == "Approach" then
		if bot.Phase == "Idle" then
			phase(bot, "Approach")
		end
		setState(bot, ID.SquidSwimming)
		local z = math.min(bot.Pos.Z + 30 * dt, wallContactZ)
		bot.Vel = Vector3.new(0, 0, 30)
		bot.Pos = Vector3.new(bot.Pos.X, bot.Home.Y, z)
		bot.Yaw = math.pi -- facing +Z (into the wall)
		if z >= wallContactZ then
			phase(bot, "Climb")
		end
	elseif bot.Phase == "Climb" then
		setState(bot, ID.SquidWallSwimming)
		bot.Vel = Vector3.new(0, PlayerConfig.WallSwim.ClimbSpeed, 0)
		bot.Pos += bot.Vel * dt
		if bot.Pos.Y - bot.Home.Y > 14 then
			bot.Vel = Vector3.new(0, PlayerConfig.WallSwim.HopOffUpSpeed, -PlayerConfig.WallSwim.HopOffOutSpeed)
			phase(bot, "HopOff")
		end
	elseif bot.Phase == "HopOff" then
		setState(bot, ID.SquidAir)
		bot.Pos += Vector3.new(bot.Vel.X, 0, bot.Vel.Z) * dt
		if fall(bot, dt, bot.Home.Y) then
			phase(bot, "Back")
		end
	else -- Back
		setState(bot, ID.SquidDry)
		bot.Vel = Vector3.new(0, 0, -MOVEMENT.DrySquid.TopSpeed)
		bot.Pos += bot.Vel * dt
		bot.Yaw = 0
		if bot.Pos.Z <= bot.Home.Z then
			bot.Pos = Vector3.new(bot.Pos.X, bot.Home.Y, bot.Home.Z)
			phase(bot, "Approach")
		end
	end
end

SCRIPTS.Roll = function(bot, dt)
	if bot.Phase == "Roll" then
		setState(bot, ID.DodgeRoll)
		local duration, distance = 0.3, 11.2
		local u = math.clamp(bot.PhaseT / duration, 0, 1)
		local speed = 1.5 * distance / duration * (1 - u * u)
		local dir: number = bot.Data.Dir or 1
		bot.Vel = Vector3.new(dir * speed, 0, 0)
		bot.Pos += bot.Vel * dt
		if bot.PhaseT >= duration then
			phase(bot, "Turret")
		end
	elseif bot.Phase == "Turret" then
		setState(bot, ID.KidGround)
		bot.Vel = Vector3.zero
		if bot.PhaseT > 0.6 then
			phase(bot, "Run")
		end
	else
		setState(bot, ID.KidGround)
		patrol(bot, dt, MOVEMENT.Run.TopSpeed * 0.7, 12)
		local pause: number = bot.Data.Pause or 0
		if bot.PhaseT > 1.2 and pause <= 0 then
			phase(bot, "Roll")
		end
	end
end

SCRIPTS.Death = function(bot, dt)
	if bot.Phase == "Idle" or bot.Phase == "Alive" then
		setState(bot, ID.KidGround)
		bot.Vel = Vector3.zero
		if bot.PhaseT > 2.5 then
			setState(bot, ID.Dead)
			bot.Record:SetAttribute(ATTR.HP, 0)
			phase(bot, "Dead")
		end
	elseif bot.Phase == "Dead" then
		if bot.PhaseT > 1.5 then
			setState(bot, ID.Respawning)
			phase(bot, "Respawning")
		end
	elseif bot.Phase == "Respawning" then
		if bot.PhaseT > 1 then
			bot.Pos = bot.Home + Vector3.new(0, PlayerConfig.Respawn.DropHeight, 0)
			bot.Vel = Vector3.new(0, -PlayerConfig.Respawn.InitialFallSpeed, 0)
			bot.Record:SetAttribute(ATTR.HP, PlayerConfig.Health.Max)
			setState(bot, ID.KidAir)
			phase(bot, "Drop")
		end
	elseif fall(bot, dt, bot.Home.Y) then
		setState(bot, ID.KidGround)
		phase(bot, "Alive")
	end
end

SCRIPTS.Special = function(bot, dt)
	if bot.Phase == "Idle" or bot.Phase == "Wait" then
		setState(bot, ID.KidGround)
		bot.Vel = Vector3.zero
		if bot.PhaseT > 1.5 then
			phase(bot, "Rise")
		end
	elseif bot.Phase == "Rise" then
		setState(bot, ID.SpecialLocked)
		bot.Vel = Vector3.new(0, 40, 0)
		bot.Pos += bot.Vel * dt
		if bot.PhaseT > 0.35 then
			phase(bot, "Hang")
		end
	elseif bot.Phase == "Hang" then
		bot.Vel = Vector3.zero
		if bot.PhaseT > 0.3 then
			bot.Vel = Vector3.new(0, -70, 0)
			phase(bot, "Slam")
		end
	else
		bot.Pos += bot.Vel * dt
		if bot.Pos.Y <= bot.Home.Y then
			bot.Pos = Vector3.new(bot.Pos.X, bot.Home.Y, bot.Pos.Z)
			bot.Vel = Vector3.zero
			setState(bot, ID.KidGround)
			phase(bot, "Wait")
		end
	end
end

SCRIPTS.EnemyInk = function(bot, dt)
	setState(bot, ID.KidEnemyInk)
	patrol(bot, dt, PlayerConfig.EnemyInk.SpeedCap, 6)
end

SCRIPTS.SuperJump = function(bot, dt)
	if bot.Phase == "Idle" or bot.Phase == "Wait" then
		setState(bot, ID.KidGround)
		bot.Vel = Vector3.zero
		if bot.PhaseT > 1 then
			phase(bot, "Charge")
		end
	elseif bot.Phase == "Charge" then
		setState(bot, ID.SuperJumpCharge)
		if bot.PhaseT > PlayerConfig.SuperJump.ChargeTime then
			bot.Data.From = bot.Pos
			bot.Data.Dir = -((bot.Data.Dir :: number?) or -1)
			phase(bot, "Travel")
		end
	elseif bot.Phase == "Travel" then
		setState(bot, ID.SuperJumpTravel)
		local duration = 1.2
		local k = math.clamp(bot.PhaseT / duration, 0, 1)
		local from: Vector3 = bot.Data.From
		local to = bot.Home + Vector3.new(0, 0, if bot.Data.Dir > 0 then 20 else 0)
		local horizontal = from:Lerp(to, k)
		local height = 4 * 30 * k * (1 - k)
		local newPos = Vector3.new(horizontal.X, bot.Home.Y + height, horizontal.Z)
		bot.Vel = (newPos - bot.Pos) / math.max(dt, 1e-3)
		bot.Pos = newPos
		faceVelocity(bot)
		if k >= 1 then
			setState(bot, ID.KidGround)
			phase(bot, "Wait")
		end
	end
end

SCRIPTS.Hit = function(bot)
	setState(bot, ID.KidGround)
	bot.Vel = Vector3.zero
	local hp: number = bot.Record:GetAttribute(ATTR.HP) :: number? or PlayerConfig.Health.Max
	if bot.PhaseT > 1.2 then
		phase(bot, "Idle")
		hp = if hp <= 80 then PlayerConfig.Health.Max else hp - 60 -- wave H: 200 HP
		bot.Record:SetAttribute(ATTR.HP, hp)
	end
end

SCRIPTS.InkDrain = function(bot)
	setState(bot, ID.KidGround)
	bot.Vel = Vector3.zero
	local ink = math.floor(50 + 50 * math.cos(bot.T * 0.8))
	bot.Record:SetAttribute(ATTR.Ink, ink)
	bot.Record:SetAttribute(ATTR.SpecialReady, ink > 90)
end

Preview.Scripts = SCRIPTS

-- Stage ------------------------------------------------------------------------------------------

local function buildStage()
	if Workspace:FindFirstChild(STAGE_NAME) then
		return
	end
	local stage = Instance.new("Model")
	stage.Name = STAGE_NAME
	local function block(name: string, size: Vector3, position: Vector3, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Position = position
		part.Anchored = true
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.Parent = stage
	end
	-- Own floor, away from the loaded map and outside the 512-stud template baseplate.
	block("Floor", Vector3.new(220, 1, 110), STAGE_ORIGIN + Vector3.new(0, -0.5, 10), Color3.fromRGB(214, 217, 224))
	block("ClimbWall", Vector3.new(60, 26, 2), Vector3.new(STAGE_ORIGIN.X, 13, WALL_Z), Color3.fromRGB(176, 182, 196))
	-- a few flat ink patches so swimming reads (visual only, no gameplay paint)
	block("InkPatchLime", Vector3.new(34, 0.05, 34), STAGE_ORIGIN + Vector3.new(-40, 0.03, 0), Color3.fromRGB(170, 230, 24))
	block("InkPatchMagenta", Vector3.new(34, 0.05, 34), STAGE_ORIGIN + Vector3.new(40, 0.03, 0), Color3.fromRGB(226, 34, 196))
	stage.Parent = Workspace
	table.insert(created, stage)
end

-- Driver -----------------------------------------------------------------------------------------

local function step(dt: number)
	for _, bot in bots do
		bot.T += dt
		bot.PhaseT += dt
		local script = SCRIPTS[bot.Script] or SCRIPTS.Idle
		script(bot, dt)
		bot.Root.CFrame = CFrame.new(bot.Pos + Vector3.new(0, ROOT_Y, 0)) * CFrame.Angles(0, bot.Yaw, 0)
	end
end

function Preview.Start(): string
	assert(RunService:IsServer() and RunService:IsRunning(), "CharacterPreview runs on the Server datamodel of a playtest")
	buildStage()
	local owners = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	if owners == nil then
		local folder = ensureFolder(ReplicatedStorage, Keys.Instances.PaintOwnersFolder)
		for ownerId, color in { Color3.fromRGB(170, 230, 24), Color3.fromRGB(226, 34, 196) } do
			local value = Instance.new("Color3Value")
			value.Name = tostring(ownerId)
			value.Value = color
			value.Parent = folder
		end
	end
	ensureFolder(ReplicatedStorage, Keys.Instances.CombatantsFolder)
	ensureFolder(Workspace, Keys.Instances.BotCharacters)
	if heartbeat == nil then
		heartbeat = RunService.Heartbeat:Connect(step)
	end
	return "CharacterPreview started"
end

function Preview.Spawn(spec: SpawnSpec?): number
	Preview.Start()
	local options: SpawnSpec = spec or {}
	local id = nextId
	nextId += 1
	local team = options.Team or (if id % 2 == 0 then 2 else 1)
	local scriptName = options.Script or "Idle"
	local position = options.Position
	if position == nil then
		nextSlot += 1
		-- 6 x 3 grid in front of the climb wall (z = WALL_Z)
		position = STAGE_ORIGIN + Vector3.new(-75 + ((nextSlot - 1) % 6) * 30, 0, -40 + math.floor((nextSlot - 1) / 6) * 26)
	end
	local home = position :: Vector3

	local record = Instance.new("Folder")
	record.Name = tostring(id)
	record:SetAttribute(ATTR.Id, id)
	record:SetAttribute(ATTR.Kind, "Bot")
	record:SetAttribute(ATTR.DisplayName, options.Name or ("Preview " .. scriptName))
	record:SetAttribute(ATTR.TeamId, team)
	record:SetAttribute(ATTR.PaintOwnerId, team)
	record:SetAttribute(ATTR.State, ID.KidGround)
	record:SetAttribute(ATTR.HP, PlayerConfig.Health.Max)
	record:SetAttribute(ATTR.MaxHP, PlayerConfig.Health.Max)
	record:SetAttribute(ATTR.Ink, 100)
	record:SetAttribute(ATTR.MaxInk, 100)
	record:SetAttribute(ATTR.SpecialCharge, 0)
	record:SetAttribute(ATTR.SpecialReady, false)
	record:SetAttribute(ATTR.WeaponId, "InkAK")
	record:SetAttribute(ATTR.Alive, true)

	local model = Instance.new("Model")
	model.Name = "PreviewBot" .. id
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Shape = Enum.PartType.Ball
	root.Size = CharacterRig.GetColliderSize()
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Transparency = 1
	root.CFrame = CFrame.new(home + Vector3.new(0, ROOT_Y, 0))
	root.Parent = model
	model.PrimaryPart = root
	model:SetAttribute(Keys.CharacterAttributes.CombatantId, id)

	record.Parent = ensureFolder(ReplicatedStorage, Keys.Instances.CombatantsFolder)
	model.Parent = ensureFolder(Workspace, Keys.Instances.BotCharacters)

	bots[id] = {
		Id = id,
		Script = scriptName,
		Record = record,
		Model = model,
		Root = root,
		Home = home,
		Pos = home,
		Vel = Vector3.zero,
		Yaw = 0,
		T = 0,
		Phase = "Idle",
		PhaseT = 0,
		State = ID.KidGround,
		Data = {},
	}
	if options.Avatar ~= false then
		Preview.BuildAvatar(id, options.UserId)
	end
	return id
end

local function previewPool(): AvatarPool.Pool
	local existing = randomPool
	if existing ~= nil then
		return existing
	end
	local options = AvatarConfig.RandomAvatars
	local created = AvatarPool.new({
		MinUserId = options.MinUserId,
		MaxUserId = options.MaxUserId,
		Target = options.PoolSize,
		Interval = options.Interval,
		OfflineAfter = options.OfflineAfter,
		OfflineInterval = options.OfflineInterval,
	})
	created:Start()
	randomPool = created
	return created
end

--[[
	Builds (asynchronously) the avatar template of a preview combatant, exactly like AvatarService:
	the avatar of `userId` when given, else a random real Roblox avatar (generated if none can be
	fetched); ReplicatedStorage.Avatars.<id>.
]]
function Preview.BuildAvatar(id: number, userId: number?)
	task.spawn(function()
		local info: TemplateBuilder.Info = { CombatantId = id, UserId = userId or 0, Kind = "Bot", Source = "Description" }
		local template: Model? = nil
		if userId ~= nil and userId > 0 then
			local ok, description = pcall(Players.GetHumanoidDescriptionFromUserId, Players, userId)
			if ok and typeof(description) == "Instance" then
				info.Kind = "Player"
				template = TemplateBuilder.build(description :: HumanoidDescription, info)
			end
		else
			local random = previewPool():TakeAsync(AvatarConfig.RandomAvatars.TakeTimeout * 2)
			if random ~= nil then
				info.Source = "Random"
				template = TemplateBuilder.build(random, info)
				random:Destroy()
			end
		end
		if template == nil then
			info.Source = "Generated"
			local generated = TemplateBuilder.generatedDescription(id * 7919 + 17)
			template = TemplateBuilder.build(generated, info)
			generated:Destroy()
		end
		if template == nil then
			info.Source = "Mannequin"
			template = TemplateBuilder.buildMannequin(info, id)
		end
		local built = template :: Model
		if bots[id] == nil then
			built:Destroy() -- despawned meanwhile
			return
		end
		local previous = templates[id]
		if previous then
			previous:Destroy()
		end
		templates[id] = built
		built.Parent = ensureFolder(ReplicatedStorage, RigContract.AvatarsFolderName)
	end)
end

function Preview.Despawn(id: number)
	local bot = bots[id]
	if bot then
		bots[id] = nil
		bot.Model:Destroy()
		bot.Record:Destroy()
	end
	local template = templates[id]
	if template then
		templates[id] = nil
		template:Destroy()
	end
end

function Preview.DespawnAll()
	local ids: { number } = {}
	for id in bots do
		table.insert(ids, id)
	end
	for _, id in ids do
		Preview.Despawn(id)
	end
	nextSlot = 0
end

-- Forces a record attribute (e.g. "State", "Ink", "PaintOwnerId") on a preview combatant.
function Preview.SetAttribute(id: number, name: string, value: any)
	local bot = bots[id]
	assert(bot, "unknown preview combatant " .. tostring(id))
	bot.Record:SetAttribute(name, value)
end

function Preview.SetScript(id: number, scriptName: string)
	local bot = bots[id]
	assert(bot and SCRIPTS[scriptName], "unknown combatant or script")
	bot.Script = scriptName
	bot.Phase = "Idle"
	bot.PhaseT = 0
	bot.Data = {}
	bot.Pos = bot.Home
end

-- One combatant per script (teams alternate) for an overview. Returns id -> script lines.
function Preview.Showcase(): string
	Preview.DespawnAll()
	local lines: { string } = {}
	local names: { string } = {}
	for name in SCRIPTS do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local id = Preview.Spawn({ Script = name })
		table.insert(lines, string.format("%d %s", id, name))
	end
	return table.concat(lines, "\n")
end

--[[
	Pooling check: spawns `Count` combatants, waits, despawns them, and repeats `Cycles` times
	(yields ~Cycles x 2 x Hold seconds). Read the client's pool stats afterwards.
]]
export type StressOptions = { Count: number?, Cycles: number?, Hold: number? }

function Preview.Stress(options: StressOptions?): string
	local opts: StressOptions = options or {}
	local count = opts.Count or 8
	local cycles = opts.Cycles or 5
	local hold = opts.Hold or 0.6
	Preview.DespawnAll()
	for _ = 1, cycles do
		for index = 1, count do
			local scripts = { "Run", "Circle", "Jump", "SquidHop", "Swim", "FormSwap", "Death", "Roll" }
			-- no per-bot templates: the clients clone the Default avatar (pool + avatar cache churn)
			Preview.Spawn({ Script = scripts[(index - 1) % #scripts + 1], Avatar = false })
		end
		task.wait(hold)
		Preview.DespawnAll()
		task.wait(hold)
	end
	return string.format("stress: %d cycles of %d combatants", cycles, count)
end

function Preview.List(): string
	local lines: { string } = {}
	for id, bot in bots do
		table.insert(lines, string.format("%d %s %s (%.1f, %.1f, %.1f)", id, bot.Script, CharacterState.GetName(bot.State), bot.Pos.X, bot.Pos.Y, bot.Pos.Z))
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

function Preview.Stop(): string
	Preview.DespawnAll()
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	for index = #created, 1, -1 do
		created[index]:Destroy()
	end
	table.clear(created)
	local pool = randomPool
	if pool ~= nil then
		pool:Stop()
		randomPool = nil
	end
	nextId = FIRST_ID
	return "CharacterPreview stopped"
end

return Preview
