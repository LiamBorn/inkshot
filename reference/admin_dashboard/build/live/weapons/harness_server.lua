-- WeaponsHarness: a temporary, non-Archivable server Script for the admin dashboard WEAPON power live checks
-- (2026-10-14, weapons live session). Created only inside a playtest (never saved), destroyed by "Cleanup".
-- Bridge: script.Bridge:Invoke(cmd, args) -> JSON string. Fires real shots through WeaponService:SubmitFire
-- (the pipeline the client's RequestWeaponFire and the bots' brains use), logs Damaged / Painted / ShotRejected /
-- ShotResolved / SecurityService reports / WeaponService.AdminBlast calls.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Services = game:GetService("ServerScriptService").Server.Services

local WeaponService = require(Services.WeaponService)
local CharacterService = require(Services.CharacterService)
local DamageService = require(Services.DamageService)
local PaintService = require(Services.PaintService)
local TurfGridService = require(Services.TurfGridService)
local SecurityService = require(Services.SecurityService)
local AdminService = require(Services.AdminService)
local Powers = require(Services.AdminService.Powers)
local BaseFields = require(RS.Shared.Maps.BaseFields)
local WeaponData = require(RS.Shared.Weapons.WeaponData)

local function now() return Workspace:GetServerTimeNow() end
local T0 = now()
local function rel() return math.floor((now() - T0) * 1000 + 0.5) / 1000 end
local function r2(x) return if type(x) == "number" then math.floor(x * 100 + 0.5) / 100 else x end
local function v3(v) return if typeof(v) == "Vector3" then { r2(v.X), r2(v.Y), r2(v.Z) } else nil end
local function vec(t) return Vector3.new(t[1], t[2], t[3]) end

local L = { Damage = {}, Paint = {}, Reports = {}, Rejected = {}, Resolved = {}, Blasts = {} }
local function push(list, item) if #list < 3000 then table.insert(list, item) end end
local conns = {}
local restore = {}

table.insert(conns, DamageService.Damaged:Connect(function(req, res)
	push(L.Damage, {
		t = rel(), v = req.VictimId, a = req.AttackerId, amt = r2(req.Amount), k = req.SourceKind, w = req.WeaponId,
		tags = if type(req.Tags) == "table" then table.concat(req.Tags, ",") else nil,
		ap = r2(res.Applied), bl = res.Blocked, ki = res.Killed, hp = r2(res.VictimHealth),
	})
end))
local paintWatch = { [4] = true } -- Painted is logged for these combatants only (a bot special paints every frame)
table.insert(conns, PaintService.Painted:Connect(function(source, result)
	if source.CombatantId == nil or not paintWatch[source.CombatantId] then return end
	local rec = result.Record
	push(L.Paint, {
		t = rel(), c = source.CombatantId, o = source.OwnerId, k = source.Kind,
		r = if rec then r2(rec.Radius) else nil, sh = if rec then rec.Shape else nil, len = if rec then r2(rec.Length) else nil,
		p = if rec then v3(rec.Position) else nil, cells = result.CellsChanged,
	})
end))
table.insert(conns, WeaponService.ShotRejected:Connect(function(id, reason)
	push(L.Rejected, { t = rel(), id = id, why = reason })
end))
table.insert(conns, WeaponService.ShotResolved:Connect(function(id, fire)
	push(L.Resolved, { t = rel(), id = id, w = fire.WeaponId, seq = fire.Seq })
end))

-- SecurityService reports (WeaponService's report() looks ReportViolation up on the table at call time)
do
	local original = SecurityService.ReportViolation
	local ok = pcall(function()
		SecurityService.ReportViolation = function(self, player, category, severity, detail)
			push(L.Reports, { t = rel(), p = if player then player.Name else nil, c = category, s = severity, d = detail })
			return original(self, player, category, severity, detail)
		end
	end)
	if ok then
		table.insert(restore, function() SecurityService.ReportViolation = original end)
	end
end
-- WeaponService.AdminBlast calls (safeBlast looks it up on the table at call time)
do
	local original = WeaponService.AdminBlast
	local ok = pcall(function()
		WeaponService.AdminBlast = function(self, ownerId, centre, options)
			local applied = original(self, ownerId, centre, options)
			local victims = {}
			for id, dmg in applied do table.insert(victims, tostring(id) .. ":" .. tostring(r2(dmg))) end
			push(L.Blasts, { t = rel(), o = ownerId, c = v3(centre), w = if options then options.WeaponId else nil, victims = table.concat(victims, " ") })
			return applied
		end
	end)
	if ok then
		table.insert(restore, function() WeaponService.AdminBlast = original end)
	end
end

local function admin()
	return Players:GetPlayers()[1]
end

local POWER_NAMES = {}
for name in Powers.Kinds do table.insert(POWER_NAMES, name) end
table.sort(POWER_NAMES)

local function powersOf(id)
	local out = {}
	for _, name in POWER_NAMES do
		local v = Powers.Get(id, name)
		if v ~= nil then out[name] = v end
	end
	return out
end

local function info(c)
	local id = c.Id
	local root = CharacterService:GetRootPart(id)
	local pos = if root then root.Position else nil
	local ammo, mag = WeaponService:GetAmmo(id)
	local arsenal = WeaponService:GetArsenal(id)
	local weapon = nil
	if arsenal and type(arsenal.Slots) == "table" then
		local slot = arsenal.Slots[arsenal.ActiveSlot]
		weapon = if type(slot) == "table" then (slot.ItemId or slot.WeaponId) else slot
		if weapon == nil then
			local parts = {}
			for k, v in arsenal.Slots do table.insert(parts, tostring(k) .. "=" .. tostring(if type(v) == "table" then (v.ItemId or v.WeaponId) else v)) end
			weapon = table.concat(parts, ",")
		end
	end
	return {
		id = id, name = if c.Player then c.Player.Name else c.DisplayName, bot = c.Player == nil, team = c.TeamId,
		paint = c.PaintOwnerId, alive = DamageService:IsAlive(id), hp = r2(DamageService:GetHealth(id)), pos = v3(pos),
		zone = if pos then BaseFields.ZoneTeamAt(pos) else nil, ammo = ammo, mag = mag, reloading = WeaponService:IsReloading(id),
		ink = r2(CharacterService:GetInk(id)), sp = CharacterService:HasModifier(id, "SpawnProtected"),
		inv = CharacterService:HasModifier(id, "Invulnerable"), state = CharacterService:GetState(id), weapon = weapon,
		blast = if c.Record then c.Record:GetAttribute("AdminBlast") else nil, powers = powersOf(id),
	}
end

local ShotMath = require(RS.Shared.Weapons.ShotMath)
local function rootHeight(id)
	local root = CharacterService:GetRootPart(id)
	if root then
		local ok, feet = pcall(ShotMath.GetFeet, root.Position)
		if ok and typeof(feet) == "Vector3" then return root.Position.Y - feet.Y end
	end
	return 3
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local function ground(pos)
	local map = Workspace:FindFirstChild("ActiveMap")
	if map == nil then return nil end
	rayParams.FilterDescendantsInstances = { map }
	local hit = Workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -160, 0), rayParams)
	return if hit then hit.Position else nil, if hit then hit.Normal else nil
end

local function waitUntil(at)
	while now() < at do task.wait() end
end

local function seqOf(id, stream)
	if stream == "Fire" then return WeaponService:GetFireSequence(id) end
	return WeaponService:GetSequence(id, stream)
end

local function aimPoint(args, k)
	if args.Target then
		local root = CharacterService:GetRootPart(args.Target)
		if root then return root.Position + Vector3.new(0, args.TargetLift or 0, 0) end
	end
	if args.Aim then return vec(args.Aim) end
	return nil
end

local function oneShot(id, weaponId, target, charge)
	local root = CharacterService:GetRootPart(id)
	if root == nil then return false, "NoRoot" end
	local dir0 = (target - root.Position)
	if dir0.Magnitude < 1e-3 then dir0 = root.CFrame.LookVector end
	local origin = WeaponService:GetMuzzlePosition(id, dir0.Unit) or root.Position
	local dir = (target - origin).Unit
	return WeaponService:SubmitFire(id, {
		Seq = seqOf(id, "Fire") + 1, WeaponId = weaponId, Origin = origin, Direction = dir, ClientTime = now(), Charge = charge,
	})
end

local function action(id, weaponId, name)
	return WeaponService:SubmitAction(id, { Seq = seqOf(id, "Action") + 1, WeaponId = weaponId, Action = name, ClientTime = now() })
end

local function dispatch(name, args)
	local ok, res = pcall(function() return AdminService:Dispatch(admin(), name, args) end)
	if not ok then return { Ok = false, Error = tostring(res) } end
	if type(res) == "table" then
		return { Ok = res.Ok, Text = res.Text or res.Message, Lines = res.Lines }
	end
	return { Ok = res }
end

local function count(list, since) return #list - (since or 0) end
local function slice(list, from)
	local out = {}
	for i = (from or 0) + 1, #list do table.insert(out, list[i]) end
	return out
end

local handlers = {}

function handlers.Status(args)
	local out = { t = rel(), phase = RS:GetAttribute("MatchPhase"), map = nil, combatants = {}, zones = {} }
	local map = Workspace:FindFirstChild("ActiveMap")
	out.map = if map then (map:GetAttribute("MapId") or map.Name) else nil
	for _, c in CharacterService:GetCombatants() do
		if args == nil or args.Ids == nil or table.find(args.Ids, c.Id) then
			table.insert(out.combatants, info(c))
		end
	end
	for _, z in BaseFields.Active().Zones do
		table.insert(out.zones, { team = z.TeamId, c = v3(z.CFrame.Position), half = v3(z.Half) })
	end
	local p = admin()
	if p then
		local attrs = {}
		for k, v in p:GetAttributes() do if string.sub(k, 1, 5) == "Admin" or k == "CombatantId" or k == "Deployed" then attrs[k] = v end end
		out.attrs = attrs
	end
	out.frozen = RS:GetAttribute("BotsFrozen")
	out.paused = RS:GetAttribute("MatchClockPaused")
	return out
end

function handlers.Admin(args)
	return dispatch(args[1], args[2] or {})
end

-- Place a bot: { Id, Pos = {x,y,z} (ground is found under it), Face = {x,y,z}? }
function handlers.Place(args)
	local id = args.Id
	local model = CharacterService:GetCharacter(id)
	local root = CharacterService:GetRootPart(id)
	if model == nil or root == nil then return { ok = false, why = "no body" } end
	local g = ground(vec(args.Pos))
	if g == nil then return { ok = false, why = "no ground" } end
	local h = rootHeight(id)
	local at = g + Vector3.new(0, h, 0)
	local face = if args.Face then vec(args.Face) else root.CFrame.LookVector
	face = Vector3.new(face.X, 0, face.Z)
	if face.Magnitude < 1e-3 then face = Vector3.zAxis end
	pcall(function() require(Services.MovementValidationService):GrantGrace(id, 3) end)
	root.AssemblyLinearVelocity = Vector3.zero
	model:PivotTo(CFrame.lookAt(at, at + face.Unit))
	return { ok = true, at = v3(at), zone = BaseFields.ZoneTeamAt(at) }
end

function handlers.Ground(args)
	local p, n = ground(vec(args.Pos))
	return { p = v3(p), n = v3(n), zone = if p then BaseFields.ZoneTeamAt(p) else nil }
end

-- Fire: { Id, Weapon, Target? (combatant id), Aim? {x,y,z}, TargetLift?, Count, Spacing, Charge?, ChargeWait?,
--         Hooks? { { At = k, Admin = { name, args } } }, Wait? (seconds after the last shot) }
function handlers.Fire(args)
	local id = args.Id
	local weaponId = args.Weapon
	local marks = { Damage = #L.Damage, Paint = #L.Paint, Rejected = #L.Rejected, Reports = #L.Reports, Blasts = #L.Blasts, Resolved = #L.Resolved }
	local rows = {}
	local start = now() + 0.05
	local hooks = args.Hooks or {}
	local sent = {}
	-- Segments = { { Count, Spacing }, ... }: a per-shot schedule (e.g. 3x cadence, then 1x) in one burst
	local times = {}
	if args.Segments then
		local at = 0
		for _, seg in args.Segments do
			for _ = 1, seg[1] do table.insert(times, at); at += seg[2] end
		end
	else
		for k = 1, args.Count or 1 do table.insert(times, (k - 1) * (args.Spacing or 0.1)) end
	end
	for k = 1, #times do
		for _, hook in hooks do
			if hook.At == k then
				hook.Result = dispatch(hook.Admin[1], hook.Admin[2] or {})
				hook.T = rel()
			end
		end
		local target = aimPoint(args, k)
		if target == nil then
			table.insert(rows, { k = k, why = "no target" })
			break
		end
		if args.Charge then
			local okA, whyA = action(id, weaponId, "BeginPrimary")
			task.wait(args.ChargeWait or 0.65)
			local ammoB, _ = WeaponService:GetAmmo(id)
			local okF, whyF = oneShot(id, weaponId, aimPoint(args, k) or target, args.Charge)
			action(id, weaponId, "EndPrimary")
			table.insert(rows, { k = k, t = rel(), begin = okA, beginWhy = whyA, ok = okF, why = whyF, ammo0 = ammoB, ammo = (WeaponService:GetAmmo(id)), rel = WeaponService:IsReloading(id), ink = r2(CharacterService:GetInk(id)) })
			task.wait(args.Spacing or 0.5)
		else
			-- never closer than planned to the previous shot (frame jitter must not shrink a gap)
			local gap = if k > 1 then times[k] - times[k - 1] else 0
			waitUntil(math.max(start + times[k], (sent[#sent] or 0) + gap))
			local ammo0 = WeaponService:GetAmmo(id)
			local ink0 = CharacterService:GetInk(id)
			local at = now()
			local ok, why = oneShot(id, weaponId, target, nil)
			table.insert(sent, at)
			table.insert(rows, {
				k = k, t = rel(), ok = ok, why = why, ammo0 = ammo0, ammo = (WeaponService:GetAmmo(id)),
				rel = WeaponService:IsReloading(id), ink0 = r2(ink0), ink = r2(CharacterService:GetInk(id)),
			})
		end
	end
	task.wait(args.Wait or 0.6)
	local gaps = {}
	for i = 2, #sent do table.insert(gaps, sent[i] - sent[i - 1]) end
	local mean = 0
	for _, g in gaps do mean += g end
	mean = if #gaps > 0 then mean / #gaps else 0
	local accepted, refused = 0, 0
	for _, row in rows do if row.ok then accepted += 1 elseif row.ok == false then refused += 1 end end
	return {
		rows = rows, accepted = accepted, refused = refused, meanGap = r2(mean * 1000) / 1000, hooks = hooks,
		after = info(CharacterService:GetCombatant(id)),
		damage = slice(L.Damage, marks.Damage), paint = slice(L.Paint, marks.Paint), rejected = slice(L.Rejected, marks.Rejected),
		reports = slice(L.Reports, marks.Reports), blasts = slice(L.Blasts, marks.Blasts), resolved = count(L.Resolved, marks.Resolved),
	}
end

-- Paint: { Pos, Radius, OwnerId, CombatantId?, Kind?, Shape?, Direction?, Length?, Normal? }
function handlers.Paint(args)
	local spec = { Position = vec(args.Pos), Radius = args.Radius, Normal = if args.Normal then vec(args.Normal) else Vector3.yAxis }
	if args.Shape then spec.Shape = args.Shape end
	if args.Direction then spec.Direction = vec(args.Direction) end
	if args.Length then spec.Length = args.Length end
	local result = PaintService:Paint({ OwnerId = args.OwnerId, CombatantId = args.CombatantId, Kind = args.Kind or "Weapon" }, spec)
	local rec = result.Record
	return { cells = result.CellsChanged, claimed = result.CellsClaimed, r = if rec then r2(rec.Radius) else nil, sh = if rec then rec.Shape else nil, p = if rec then v3(rec.Position) else nil }
end

function handlers.OwnerAt(args)
	local out = {}
	for _, p in args.Points do
		local s = TurfGridService:GetOwnerAt(vec(p), Vector3.yAxis, 4)
		table.insert(out, s.OwnerId)
	end
	return out
end

-- Damage: a direct DamageService:ApplyDamage request (protection / teammate checks)
function handlers.Damage(args)
	local root = CharacterService:GetRootPart(args.Victim)
	local res = DamageService:ApplyDamage({
		VictimId = args.Victim, AttackerId = args.Attacker, Amount = args.Amount, SourceKind = args.Kind or "Weapon",
		WeaponId = args.Weapon or "InkAK", SourcePosition = if root then root.Position else Vector3.zero,
	})
	return { ap = r2(res.Applied), bl = res.Blocked, ki = res.Killed, hp = r2(res.VictimHealth) }
end

function handlers.Modifier(args)
	CharacterService:AddModifier(args.Id, args.Name, args.Duration or 5, args.Value)
	return { has = CharacterService:HasModifier(args.Id, args.Name) }
end

function handlers.Heal(args)
	for _, id in args.Ids do pcall(function() DamageService:ResetHealth(id) end) end
	return true
end

function handlers.Powers(args)
	-- direct Powers writes (bots / controls): { { Id, Name, Value } }
	local out = {}
	for _, w in args do table.insert(out, Powers.SetForCombatant(w[1], w[2], w[3])) end
	return out
end

-- Stage: { Me, Enemies = { id, ... }, Front = 16, Side = 5 } puts each living enemy (spawn protection removed, full
-- health) Front studs in front of Me (Side studs apart), facing Me
function handlers.Stage(args)
	local root = CharacterService:GetRootPart(args.Me)
	if root == nil then return { error = "no root for me" } end
	local look = root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z).Unit
	local right = look:Cross(Vector3.yAxis)
	local out = {}
	for i, id in args.Enemies do
		if DamageService:IsAlive(id) then
			pcall(function() CharacterService:RemoveModifier(id, "SpawnProtected") end)
			pcall(function() DamageService:ResetHealth(id) end)
			local spot = root.Position + look * (args.Front or 16) + right * ((i - 1) * (args.Side or 5))
			local placed = handlers.Place({ Id = id, Pos = v3(spot), Face = v3(-look) })
			table.insert(out, { id = id, placed = placed, sp = CharacterService:HasModifier(id, "SpawnProtected") })
		else
			table.insert(out, { id = id, dead = true })
		end
	end
	return { me = v3(root.Position), look = v3(look), meZone = BaseFields.ZoneTeamAt(root.Position), enemies = out }
end

function handlers.Watch(args)
	table.clear(paintWatch)
	for _, id in args do paintWatch[id] = true end
	return true
end

function handlers.Unprotect(args)
	for _, id in args do pcall(function() CharacterService:RemoveModifier(id, "SpawnProtected") end) end
	return true
end

-- Edge: { Team, Toward = {x,y,z} } marches from that team's zone centre toward a point until it leaves the zone
function handlers.Edge(args)
	local to = vec(args.Toward)
	local best, bestD = nil, math.huge
	for _, z in BaseFields.Active().Zones do
		if z.TeamId == args.Team then
			local d = (z.CFrame.Position - to).Magnitude
			if d < bestD then best, bestD = z, d end
		end
	end
	if best == nil then return { error = "no zone" } end
	local c = best.CFrame.Position
	local dir = Vector3.new(to.X - c.X, 0, to.Z - c.Z).Unit
	local d = 0
	while d < 400 and BaseFields.ZoneTeamAt(c + dir * d) == args.Team do d += 0.25 end
	return { edge = v3(c + dir * d), dir = v3(dir), d = d, centre = v3(c), half = v3(best.Half) }
end

function handlers.Log(args)
	local from = args or {}
	return {
		Damage = slice(L.Damage, from.Damage), Paint = slice(L.Paint, from.Paint), Reports = slice(L.Reports, from.Reports),
		Rejected = slice(L.Rejected, from.Rejected), Blasts = slice(L.Blasts, from.Blasts), Resolved = #L.Resolved,
		Counts = { Damage = #L.Damage, Paint = #L.Paint, Reports = #L.Reports, Rejected = #L.Rejected, Blasts = #L.Blasts },
	}
end

function handlers.Cleanup()
	for _, c in conns do pcall(function() c:Disconnect() end) end
	for _, fn in restore do pcall(fn) end
	task.defer(function() script:Destroy() end)
	return true
end

local bridge = Instance.new("BindableFunction")
bridge.Name = "Bridge"
bridge.OnInvoke = function(cmd, args)
	local handler = handlers[cmd]
	if handler == nil then return HttpService:JSONEncode({ error = "unknown " .. tostring(cmd) }) end
	local ok, result = pcall(handler, args)
	if not ok then return HttpService:JSONEncode({ error = tostring(result) }) end
	local encoded, text = pcall(HttpService.JSONEncode, HttpService, result)
	return if encoded then text else HttpService:JSONEncode({ error = "encode: " .. tostring(text) })
end
bridge.Parent = script
script:SetAttribute("Ready", true)
