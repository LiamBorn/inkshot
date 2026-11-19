--!nocheck
--[[
	TPS_PREVIEW scenes (dev only; see preview.lua). Run inside Studio after preview.lua is stored:
	_G.TpsPrev = { T = tool, L = loader (live), Cast = 6 runners, L0 / Cast0 = the same with Polish off (stage 2) }.
	Each scene poses a cast on its stage and returns one line of text per runner.
]]
local G = _G.TpsPrev
local T = G.T
local RS = game:GetService("ReplicatedStorage")
local SP = game:GetService("StarterPlayer")
local RUN, AIMRUN, SWIM, HOP = 26.4, 19.0, 47.2, 11.6
local S = {}
G.S = S

local function park(r, O)
	r.sim(1)
	r.flush(O + Vector3.new(0, -80, 0))
end

-- N phases of one gait cycle, each runner frozen at its phase and set down at o.Slot(i)
local function strip(cast, O, o)
	local rows = {}
	local n = o.Count or #cast
	for i, r in cast do
		if i > n then
			park(r, O)
			continue
		end
		r.Puppet.IsLocal = false
		r.weapon(o.Weapon or "InkAK")
		r.place(O, o.Yaw or 0, r.ID.KidGround)
		local target = (i - 1) / n
		r.sim(600, function(f, rr)
			local ph = rr.Puppet.Animator.Kid.GaitPhase
			local d = math.abs(((ph - target + 0.5) % 1) - 0.5)
			return {
				V = o.V,
				Aim = if o.Aim then true else nil,
				Fire = if o.FireEvery and f % o.FireEvery == 0 then true else nil,
				Stop = f > (o.Warm or 150) and d < (o.Tol or 0.03),
			}
		end)
		r.flush(O + o.Slot(i))
		local k = r.Puppet.Animator.Kid
		rows[#rows + 1] = string.format("%d f%d ph %.2f lean %.1f fwd %.2f side %.2f", i, r.Frame, k.GaitPhase, math.deg(k.LeanForward), k.MoveForward or 0 / 0, k.MoveSide or 0 / 0)
	end
	return table.concat(rows, " | ")
end

function S.run_side(cast, O)
	return strip(cast, O, { V = Vector3.new(0, 0, -RUN), Slot = function(i) return Vector3.new(0, 0, -(i - 1) * 6.5) end })
end
function S.run_back(cast, O)
	return strip(cast, O, { V = Vector3.new(0, 0, -RUN), Slot = function(i) return Vector3.new((i - 1) * 5, 0, 0) end })
end
function S.aimrun_side(cast, O)
	return strip(cast, O, { Aim = true, V = Vector3.new(0, 0, -AIMRUN), Slot = function(i) return Vector3.new(0, 0, -(i - 1) * 6.5) end })
end
function S.strafe_r(cast, O)
	return strip(cast, O, { Aim = true, V = Vector3.new(AIMRUN, 0, 0), Slot = function(i) return Vector3.new((i - 1) * 6.5, 0, 0) end })
end
function S.strafe_l(cast, O)
	return strip(cast, O, { Aim = true, V = Vector3.new(-AIMRUN, 0, 0), Slot = function(i) return Vector3.new((6 - i) * 6.5, 0, 0) end })
end
function S.back_side(cast, O)
	return strip(cast, O, { Aim = true, V = Vector3.new(0, 0, AIMRUN), Slot = function(i) return Vector3.new(0, 0, -(6 - i) * 6.5) end })
end
function S.diag_back(cast, O)
	local d = AIMRUN * 0.7071
	return strip(cast, O, { Aim = true, V = Vector3.new(d, 0, d), Slot = function(i) return Vector3.new((i - 1) * 6.5, 0, 0) end })
end
-- strafing while the trigger is held (AK, 10 shots a second)
function S.strafe_fire(cast, O)
	return strip(cast, O, { Aim = true, FireEvery = 6, V = Vector3.new(AIMRUN, 0, 0), Slot = function(i) return Vector3.new((i - 1) * 6.5, 0, 0) end })
end

-- (S.stance and S.kick: see the 02:45Z versions at the end of this file)

-- the squid on bare ground: six phases of one hop
function S.squid_hop(cast, O)
	local rows = {}
	for i, r in cast do
		r.Puppet.IsLocal = false
		r.place(O, 0, r.ID.SquidDry)
		local target = (i - 1) / #cast
		r.sim(400, function(f, rr)
			local ph = rr.Puppet.Animator.Squid.HopPhase
			local d = math.abs(((ph - target + 0.5) % 1) - 0.5)
			return { V = Vector3.new(0, 0, -HOP), Stop = f > 120 and d < 0.03 }
		end)
		r.flush(O + Vector3.new(0, 0, -(i - 1) * 4))
		local an = r.Puppet.Animator
		local up = an.SquidBase.UpVector
		rows[#rows + 1] = string.format("%d ph %.2f tilt %.1f scaleY %.2f", i, an.Squid.HopPhase, math.deg(math.atan2(-up.Z, up.Y)), an.SquidScale.Y)
	end
	return table.concat(rows, " | ")
end

-- the swimmer as its own player sees it (the ghost) and as others do (the mound): straight, a left turn, a right turn
function S.squid_swim(cast, O)
	local rows = {}
	local turns = { 0, 2.5, -2.5, 0, 2.5, -2.5 }
	for i, r in cast do
		r.Puppet.IsLocal = i <= 3
		r.place(O, 0, r.ID.SquidSwimming)
		local turn = turns[i]
		r.sim(600, function(f, rr)
			local yaw = rr.Yaw % (2 * math.pi)
			local stop = f > 150 and (turn == 0 or yaw < math.abs(turn) * T.DT * 1.01)
			return { V = Vector3.new(-math.sin(rr.Yaw), 0, -math.cos(rr.Yaw)) * SWIM, Turn = turn, Stop = stop }
		end)
		r.flush(O + Vector3.new((i - 1) * 6, 0, 0))
		local an = r.Puppet.Animator
		rows[#rows + 1] = string.format("%d turn %.1f roll %.1f scaleY %.3f yaw %.2f", i, turn, math.deg(math.asin(math.clamp(an.SquidBase.RightVector.Y, -1, 1))), an.SquidScale.Y, r.Yaw % (2 * math.pi))
	end
	return table.concat(rows, " | ")
end

-- crossing the edge of the ink: out = swim then bare ground, frames after the edge; "in" = the other way
function S.squid_edge(cast, O, way)
	local rows = {}
	local after = if way == "in" then { 0, 2, 4, 7, 11, 18 } else { 0, 4, 6, 9, 13, 22 }
	for i, r in cast do
		r.Puppet.IsLocal = true
		local first = if way == "in" then r.ID.SquidDry else r.ID.SquidSwimming
		local second = if way == "in" then r.ID.SquidSwimming else r.ID.SquidDry
		r.place(O, 0, first)
		r.sim(90 + after[i], function(f)
			local state = if f <= 90 then first else second
			return { State = state, V = Vector3.new(0, 0, -(if state == r.ID.SquidSwimming then SWIM else HOP)) }
		end)
		r.flush(O + Vector3.new(0, 0, -(i - 1) * 5))
		local an = r.Puppet.Animator
		local up = an.SquidBase.UpVector
		rows[#rows + 1] = string.format("+%d: mode %s scaleY %.2f tilt %.1f y %.2f mound %s", after[i], tostring(an.Squid.Mode), an.SquidScale.Y, math.deg(math.atan2(-up.Z, up.Y)), an.SquidBase.Position.Y - r.Pos.Y, tostring(an.MoundVisible))
	end
	return table.concat(rows, " | ")
end

-- The 3RD PERSON match camera's lens for a body at `feet` (yaw 0): the real FollowRig + ThirdFrame, settled.
-- firing = the fire view. Returns the lens CFrame and the boom.
function S.lens(L, feet, firing, extraLower)
	local Controllers = SP.StarterPlayerScripts.Client.Controllers
	local FollowRig = L:Require(Controllers.CameraController.FollowRig)
	local ThirdFrame = L:Require(Controllers.CameraController.ThirdFrame)
	local CameraConfig = L:Require(RS.Shared.Config.CameraConfig)
	local CharacterRig = L:Require(RS.Shared.Movement.CharacterRig)
	local rig, tf = FollowRig.new(), ThirdFrame.new()
	local input = {
		Feet = feet,
		Anchor = feet + Vector3.new(0, CharacterRig.GetFeetOffset(), 0),
		Velocity = Vector3.zero,
		Grounded = true,
		Profile = "Kid",
		Flight = false,
		Yaw = 0,
		Pitch = math.rad(CameraConfig.Pitch.Initial),
		RecoilKick = 0,
		BoomDelta = 0,
	}
	local out
	for frame = 1, 420 do
		local t = frame * T.DT
		local fr = ThirdFrame.step(tf, T.DT, true, firing, t, "Kid")
		input.Shoulder, input.Lower, input.BoomDelta = fr.Shoulder, fr.Lower + (extraLower or 0), fr.Boom
		out = rig:Step(T.DT, input, function() return nil end)
	end
	return out.CFrame, out.Boom, CameraConfig
end


-- ===== added in Studio during the check (2026-11-12 02:40 to 02:55Z), same text =====

-- each gun: aim held (rest) next to the top of one shot's kick (frames = frames after the shot; datas = the shot's own
-- kick, as a local shot carries it: { Recoil = { Strength = 0.9 } } is a fully charged sniper shot)
function S.kick(cast, O, guns, frames, datas)
	local rows = {}
	for g = 1, 3 do
		local a, b = cast[g * 2 - 1], cast[g * 2]
		local gun = guns[g]
		if gun == nil then
			park(a, O)
			park(b, O)
			continue
		end
		local z = -(g - 1) * 12
		for _, r in { a, b } do
			r.Puppet.IsLocal = false
			r.weapon(gun)
			r.place(O, 0, r.ID.KidGround)
		end
		a.sim(120, function() return { Aim = true } end)
		a.flush(O + Vector3.new(0, 0, z))
		local rest = a.gunPitch()
		local n = (frames and frames[g]) or 2
		b.sim(120 + n, function(f) return { Aim = true, Fire = if f == 121 then true else nil, FireData = datas and datas[g] or nil } end)
		b.flush(O + Vector3.new(0, 0, z - 5))
		local k = b.Puppet.Animator.Kid
		rows[#rows + 1] = string.format("%s: gun %.1f -> %.1f deg (+%.1f) at +%d frames; rise %.3f back %.3f side %.3f torso %.3f", gun, rest, b.gunPitch(), b.gunPitch() - rest, n, k.RecoilRise or 0, k.RecoilBack or 0, k.RecoilSide or 0, k.RecoilTorso or 0)
	end
	return table.concat(rows, "\n")
end

-- idle | aim held | AK sustained fire, between shots | AK sustained fire, a kick's top | sniper charge held | a fully
-- charged sniper shot's top
function S.stance(cast, O)
	local rows = {}
	local function put(i, r, label)
		r.flush(O + Vector3.new(0, 0, -(i - 1) * 6.5))
		local k = r.Puppet.Animator.Kid
		rows[#rows + 1] = string.format("%d %s aim %.2f brace %.2f hold %.2f rise %.3f back %.3f gun %.1f", i, label, k.AimBlend or 0, k.Brace or 0, k.FireHold or 0, k.RecoilRise or 0, k.RecoilBack or 0, r.gunPitch())
	end
	for i, r in cast do
		r.Puppet.IsLocal = false
		r.weapon(if i <= 4 then "InkAK" else "InkSniper")
		r.place(O, 0, r.ID.KidGround)
	end
	cast[1].sim(120)
	put(1, cast[1], "idle")
	cast[2].sim(120, function() return { Aim = true } end)
	put(2, cast[2], "aim")
	cast[3].sim(125, function(f) return { Aim = true, Fire = if f >= 30 and f % 6 == 0 then true else nil } end)
	put(3, cast[3], "fire_between(+5)")
	cast[4].sim(122, function(f) return { Aim = true, Fire = if f >= 30 and f % 6 == 0 then true else nil } end)
	put(4, cast[4], "fire_top(+2)")
	cast[5].sim(120, function() return { Aim = true } end)
	put(5, cast[5], "sniper_aim")
	cast[6].sim(123, function(f) return { Aim = true, Fire = if f == 121 then true else nil, FireData = { Recoil = { Strength = 0.9 } } } end)
	put(6, cast[6], "sniper_charged_top(+3)")
	return table.concat(rows, " | ")
end

-- yaw / pitch / roll (degrees) of the avatar's parts and the gun as placed, one line per runner
function G.parts(cast)
	local rows = {}
	for i, r in cast do
		local av = r.Puppet.Avatar
		local row = { tostring(i) }
		for _, name in { "Torso", "Head", "Left Leg", "Right Leg", "Right Arm", "Left Arm" } do
			local p = av.Model:FindFirstChild(name, true)
			if p then
				local x, y, z = p.CFrame:ToEulerAnglesYXZ()
				table.insert(row, string.format("%s y%.0f p%.0f r%.0f", string.sub(name, 1, 1) .. string.sub(name, -3), math.deg(y), math.deg(x), math.deg(z)))
			end
		end
		local gp = r.Puppet._gunParts and r.Puppet._gunParts[1]
		if gp then
			local cf = gp.CFrame * r.Puppet._gunOffsets[1]:Inverse()
			local l = cf.LookVector
			table.insert(row, string.format("GUN yaw %.0f pitch %.0f", math.deg(math.atan2(-l.X, -l.Z)), math.deg(math.asin(l.Y))))
		end
		rows[#rows + 1] = table.concat(row, " ")
	end
	return table.concat(rows, "\n")
end

-- A loader that compiles edited sources in place of the live ones: edits = { [ModuleScript] = source }. Nothing is
-- written to the place. CharacterVisualConfig is frozen, so "Polish off" and number changes go through this too.
function G.loaderEdits(edits)
	local L = T.loader()
	local base = getfenv(1)
	local plain = getmetatable(L).__index.Require
	function L:Require(module)
		local src = edits[module]
		if src == nil or self._cache[module] ~= nil then
			return plain(self, module)
		end
		local chunk = assert(loadstring(src, "=" .. module:GetFullName() .. "(edited)"))
		local loader = self
		setfenv(chunk, setmetatable({ script = module, require = function(target)
			if typeof(target) == "Instance" and target:IsA("ModuleScript") then
				return loader:Require(target)
			end
			return require(target)
		end }, { __index = base }))
		local value = chunk()
		self._cache[module] = { value = value }
		return value
	end
	return L
end

-- every Polish switch off (the "before" cast)
function G.polishOff(src)
	local at = assert(string.find(src, "\tPolish = {", 1, true))
	local head, tail = string.sub(src, 1, at - 1), string.sub(src, at)
	local n
	tail, n = string.gsub(tail, "Enabled = true", "Enabled = false", 4)
	assert(n == 4, "expected 4 switches, found " .. n)
	return head .. tail
end

-- G.applyHunks(hunks) -> edits, report: build/push_v2.lua's hunks applied to the live sources in memory (4 spaces = a
-- tab; each hunk must match exactly once); the report gives bytes / checksum before and after per module.
-- S.inspect(cast, O, L, weaponId), G.lensWall(firing, wall, extraLower), G.shot(lens): see the transcript of the check;
-- they follow Tests/Weapons/InspectThird.spec frameShot and tools/measure.lua's camera run.

return S
