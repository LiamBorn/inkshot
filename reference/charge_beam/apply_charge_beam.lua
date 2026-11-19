--[[
	Charge beam (2026-11-05): no charge orb, the laser sight + shot ribbon from the visible barrel tip.
	Re-apply or revert the exact-string edits. Run in Studio EDIT mode (command bar or execute_luau).

	INSTANT rollback, no code (pick one or both; AudioFX/ChargeBeam.spec pins both, so change or delete it too):
	  ReplicatedStorage.Shared.Config.ShotVfxConfig   Orb.Enabled = false -> true
	      the charge orb (the "ink/gooey bubble") comes back, at the sight's start (now the barrel tip)
	  ReplicatedStorage.Shared.Config.ShotVfxConfig   MuzzleShot.BeamFromBarrel = true -> false
	      the laser sight + the fired ribbon start at the gameplay origin again (before 2026-11-05)

	FULL: REVERT = true puts the three scripts back to their 2026-11-05 "before" sources; REVERT = false re-applies the
	change (after an InkSync / Rojo overwrite). DRY_RUN = true only reports what it would do. Every anchor must match
	exactly once, else that script is left alone. The spec (ServerStorage.Tests.AudioFX["ChargeBeam.spec"]) is not
	touched here: its source is spec/ChargeBeam.spec.lua (delete it on a full revert).
]]

local REVERT = false
local DRY_RUN = true

local SES = game:GetService("ScriptEditorService")

local function cks(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local C = game:GetService("StarterPlayer").StarterPlayerScripts.Client

local TARGETS = {
	{
		Script = game:GetService("ReplicatedStorage").Shared.Config.ShotVfxConfig,
		Before = 2987612854,
		After = 4040209759,
		Hunks = {
			{
				Old = "\tOrb = {\n\t\tSizePerWidth = 4.6, -- studs of orb per stud of laser width (LaserWidth 0.08 -> 0.2)",
				New = "\tOrb = {\n\t\t-- (2026-11-05, user: \"Remove the ink/gooey bubble when someone charges up the sniper and any other weapon that has\n\t\t-- it\") no orb on any laser sight; true = the 2026-10-08 orb again (at the sight's start)\n\t\tEnabled = false,\n\t\tSizePerWidth = 4.6, -- studs of orb per stud of laser width (LaserWidth 0.08 -> 0.2)",
			},
			{
				Old = "\t\tMaxRigs = 24, -- barrels showing at once (more: the least recently fired one's rig is taken)\n\t},",
				New = "\t\tMaxRigs = 24, -- barrels showing at once (more: the least recently fired one's rig is taken)\n\t\t-- (2026-11-05, user: \"When someone charges up the sniper make it so that the beam comes from the barrel of the\n\t\t-- gun\") a charger's laser sight and its shot ribbon start at the shooter's visible barrel tip (when it's within\n\t\t-- MaxGap of the shot's origin); false = from the gameplay muzzle again, as before\n\t\tBeamFromBarrel = true,\n\t},",
			},
		},
	},
	{
		Script = C.Rendering.ProjectileRenderer,
		Before = 3979306831,
		After = 3171391351,
		Hunks = {
			{
				Old = "local MAX_BARREL_HINTS = 64 -- a frame's hints (a renderer that never steps keeps no more)\n",
				New = "local MAX_BARREL_HINTS = 64 -- a frame's hints (a renderer that never steps keeps no more)\n-- (charge beam, 2026-11-05) laser key -> its shooter's visible barrel (FXController: the puppet's \"Muzzle\" attachment)\nlocal laserBarrels: ((key: string) -> Attachment?)? = nil\n-- (charge beam) this frame's charger shots: drawn in the flush, from the hinted shooter's barrel tip\ntype PendingBeam = { From: Vector3, To: Vector3, Color: Color3, Width: number }\nlocal pendingBeams: { PendingBeam } = {}\n",
			},
			{
				Old = "\t-- (shot VFX) a ribbon in the trail's style: head at the target, thinning and fading, dripping ink\n\tcounters.Beams += 1\n\tgetVfx():Beam(from, to, color, math.max(width, 0.05))\n\tqueueMuzzle(from, to - from, color, MUZZLE.Beam)",
				New = "\t-- (shot VFX) a ribbon in the trail's style: head at the target, thinning and fading, dripping ink. (charge beam,\n\t-- 2026-11-05) drawn in this frame's flush so it can leave the shooter's visible barrel tip (FXController's hint)\n\tcounters.Beams += 1\n\tif #pendingBeams < MAX_BARREL_HINTS then\n\t\ttable.insert(pendingBeams, { From = from, To = to, Color = color, Width = math.max(width, 0.05) })\n\telse\n\t\tgetVfx():Beam(from, to, color, math.max(width, 0.05))\n\tend\n\tqueueMuzzle(from, to - from, color, MUZZLE.Beam)",
			},
			{
				Old = "local function stepLasers()\n\tlocal clock = os.clock()\n",
				New = "-- (charge beam, 2026-11-05) The combatant whose laser sight `key` is: the Charger's own (\"LocalCharger\": `localId`) or\n-- a remote shooter's (\"Charger:<id>\"); nil for any other sight (the showroom's).\nfunction ProjectileRenderer.LaserShooter(key: string, localId: number?): number?\n\tif key == \"LocalCharger\" then\n\t\treturn localId\n\tend\n\tlocal id = if type(key) == \"string\" then string.match(key, \"^Charger:(.+)$\") else nil\n\treturn if id ~= nil then tonumber(id) else nil\nend\n\n-- (charge beam, 2026-11-05) Where a charger's sight or shot ribbon starts: the tip of `barrel` (the shooter's visible\n-- gun: ShotVfx.barrelTip, a known gun's measured tip) when it's within MuzzleShot.MaxGap of the gameplay `origin`;\n-- else `origin` (no barrel, a parked puppet, MuzzleShot.BeamFromBarrel off).\nfunction ProjectileRenderer.beamStart(barrel: Attachment?, origin: Vector3): Vector3\n\tif MUZZLE_SHOT.BeamFromBarrel == false or typeof(barrel) ~= \"Instance\" then\n\t\treturn origin\n\tend\n\tlocal attachment = barrel :: Attachment\n\tif not attachment:IsA(\"Attachment\") or attachment.Parent == nil then\n\t\treturn origin\n\tend\n\tlocal base, tipLocal = ShotVfx.barrelTip(attachment)\n\tlocal tip = if base ~= nil then base.CFrame:PointToWorldSpace(tipLocal) else tipLocal\n\tlocal gap = (tip - origin).Magnitude\n\tif not (gap <= MUZZLE_SHOT.MaxGap) then\n\t\treturn origin -- too far to be this shot's gun (a NaN tip too)\n\tend\n\treturn tip\nend\n\n-- (charge beam, 2026-11-05) `resolver(key)` -> the visible barrel laser `key`'s sight leaves from (nil: its origin);\n-- nil removes it. FXController sets it.\nfunction ProjectileRenderer:SetLaserBarrels(resolver: ((key: string) -> Attachment?)?)\n\tif resolver ~= nil and type(resolver) ~= \"function\" then\n\t\terror(\"ProjectileRenderer:SetLaserBarrels: expected a function or nil\", 2)\n\tend\n\tlaserBarrels = resolver\nend\n\nlocal function laserBarrel(key: string): Attachment?\n\tlocal resolver = laserBarrels\n\tif resolver == nil then\n\t\treturn nil\n\tend\n\tlocal ok, barrel = pcall(resolver, key)\n\tif ok and typeof(barrel) == \"Instance\" and barrel:IsA(\"Attachment\") then\n\t\treturn barrel\n\tend\n\treturn nil\nend\n\nlocal function stepLasers()\n\tlocal clock = os.clock()\n",
			},
			{
				Old = "\t\t\tlocal w = if type(width) == \"number\" then math.max(width, 0.03) else 0.1\n\t\t\tlaser.Part.Size = Vector3.new(w, w, math.max(reach, 0.05))\n\t\t\tlaser.Part.Transparency = 0.25\n\t\t\ttable.insert(moveParts, laser.Part)\n\t\t\ttable.insert(moveCFrames, lineCFrame(origin, origin + unit * reach))\n\t\t\t-- (all guns) ink gathering at the muzzle while it charges (the sight widens with the charge)\n\t\t\tgetVfx():Orb(\"laser:\" .. key, origin, w * ORB.SizePerWidth, laser.Part.Color)",
				New = "\t\t\tlocal w = if type(width) == \"number\" then math.max(width, 0.03) else 0.1\n\t\t\t-- (charge beam, 2026-11-05, user: \"make it so that the beam comes from the barrel of the gun\") the sight\n\t\t\t-- leaves the shooter's visible barrel tip (the first-person view gun's too) and still ends where the shot lands\n\t\t\tlocal finish = origin + unit * reach\n\t\t\tlocal from = ProjectileRenderer.beamStart(laserBarrel(key), origin)\n\t\t\tlaser.Part.Size = Vector3.new(w, w, math.max((finish - from).Magnitude, 0.05))\n\t\t\tlaser.Part.Transparency = 0.25\n\t\t\ttable.insert(moveParts, laser.Part)\n\t\t\ttable.insert(moveCFrames, lineCFrame(from, finish))\n\t\t\t-- (all guns) ink gathering at the muzzle while it charges (the sight widens with the charge). Off since\n\t\t\t-- 2026-11-05 (ShotVfxConfig.Orb.Enabled; user: \"Remove the ink/gooey bubble\")\n\t\t\tif ORB.Enabled == true then\n\t\t\t\tgetVfx():Orb(\"laser:\" .. key, from, w * ORB.SizePerWidth, laser.Part.Color)\n\t\t\tend",
			},
			{
				Old = "\t\ttable.clear(muzzleQueue)\n\t\ttable.clear(barrelHints)\n\t\teffects:Step(dt, moveParts, moveCFrames)",
				New = "\t\ttable.clear(muzzleQueue)\n\t\t-- (charge beam, 2026-11-05) the frame's charger shots leave their hinted shooter's visible barrel tip\n\t\tfor _, beam in pendingBeams do\n\t\t\teffects:Beam(ProjectileRenderer.beamStart(barrelFor(beam.From), beam.From), beam.To, beam.Color, beam.Width)\n\t\tend\n\t\ttable.clear(pendingBeams)\n\t\ttable.clear(barrelHints)\n\t\teffects:Step(dt, moveParts, moveCFrames)",
			},
			{
				Old = "\ttable.clear(muzzleQueue)\n\ttable.clear(barrelHints)\n\tfor key, laser in lasers do",
				New = "\ttable.clear(muzzleQueue)\n\ttable.clear(barrelHints)\n\ttable.clear(pendingBeams)\n\tfor key, laser in lasers do",
			},
		},
	},
	{
		Script = C.Controllers.FXController,
		Before = 3094279205,
		After = 4259015231,
		Hunks = {
			{
				Old = "\tconnect((ProjectileRenderer :: any).Exploded, function(position: Vector3, _radius: number)\n\t\tif started and isFiniteVector(position) then\n\t\t\tshake(ROCKET_SHAKE, position)\n\t\tend\n\tend)\n",
				New = "\tconnect((ProjectileRenderer :: any).Exploded, function(position: Vector3, _radius: number)\n\t\tif started and isFiniteVector(position) then\n\t\t\tshake(ROCKET_SHAKE, position)\n\t\tend\n\tend)\n\t-- (charge beam, 2026-11-05, user: the sniper's charge beam \"comes from the barrel of the gun\") a charger's laser\n\t-- sight leaves its shooter's visible barrel: the puppet's \"Muzzle\" (the held gun; the first-person view gun too).\n\t-- Inline: this module's top level is at Luau's 200-local limit.\n\tlocal laserRenderer = ProjectileRenderer :: any\n\tif type(laserRenderer.SetLaserBarrels) == \"function\" and type(laserRenderer.LaserShooter) == \"function\" then\n\t\tlaserRenderer:SetLaserBarrels(function(key: string): Attachment?\n\t\t\tlocal id = laserRenderer.LaserShooter(key, localId())\n\t\t\tif id == nil or type(visuals.GetAttachment) ~= \"function\" then\n\t\t\t\treturn nil\n\t\t\tend\n\t\t\tlocal ok, attachment = pcall(visuals.GetAttachment, visuals, id, \"Muzzle\")\n\t\t\tif ok and typeof(attachment) == \"Instance\" and attachment:IsA(\"Attachment\") then\n\t\t\t\treturn attachment\n\t\t\tend\n\t\t\treturn nil\n\t\tend)\n\t\tmaid:Add(function()\n\t\t\tpcall(laserRenderer.SetLaserBarrels, laserRenderer, nil)\n\t\tend)\n\tend\n",
			},
		},
	},
}

local function count(haystack: string, needle: string): (number, number?)
	local n, first = 0, nil
	local at = 1
	while true do
		local s, e = string.find(haystack, needle, at, true)
		if s == nil then
			break
		end
		n += 1
		first = first or s
		at = (e :: number) + 1
	end
	return n, first
end

local report = { string.format("charge beam: %s%s", if REVERT then "REVERT" else "APPLY", if DRY_RUN then " (dry run)" else "") }
for _, target in TARGETS do
	local script = target.Script
	local source = script.Source
	local now = cks(source)
	local want = if REVERT then target.Before else target.After
	if now == want then
		table.insert(report, script.Name .. ": already " .. (if REVERT then "reverted" else "applied") .. " (" .. now .. ")")
		continue
	end
	local result = source
	local problem: string? = nil
	for index, hunk in target.Hunks do
		local from = if REVERT then hunk.New else hunk.Old
		local to = if REVERT then hunk.Old else hunk.New
		if not REVERT and string.find(result, hunk.New, 1, true) ~= nil then
			continue -- this hunk is already in
		end
		local n, at = count(result, from)
		if n ~= 1 then
			problem = string.format("hunk %d matches %d times", index, n)
			break
		end
		result = string.sub(result, 1, (at :: number) - 1) .. to .. string.sub(result, (at :: number) + #from)
	end
	if problem ~= nil then
		table.insert(report, script.Name .. ": LEFT ALONE, " .. problem)
		continue
	end
	local got = cks(result)
	local note = if got == want then "matches the expected checksum" else ("checksum " .. got .. ", expected " .. want .. ": the file had other edits, the hunks still applied")
	if not DRY_RUN then
		SES:UpdateSourceAsync(script, function()
			return result
		end)
	end
	table.insert(report, string.format("%s: %s %d -> %d (%s)", script.Name, if DRY_RUN then "would go" else "went", now, got, note))
end
return table.concat(report, "\n")
