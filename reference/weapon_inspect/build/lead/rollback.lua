--[[
	Weapon inspect build (2026-11-10) — the LEAD piece's rollback (the inspect itself: motion, first-person arm
	solver and gloves, third-person chest hold, rules, hold, server). Paste into Studio's command bar in EDIT mode.

	MODE = "Switches"  QUICK: keeps the code, turns the new behaviour off.
	                   InspectConfig attribute Style = "Classic"   -> the 10-10 inspect: 3.0 s, rigid arms, no hold
	                   FpsViewModel attribute ArmLook = "Grey"     -> the template's grey arm blocks
	MODE = "On"        undoes "Switches" (both attributes cleared: the build's defaults, Showcase + Glove).
	MODE = "Scripts"   FULL: every script and spec of this piece back to its source from before the build
	                   (ServerStorage.WeaponInspect_Rollback), the two new modules and the new spec removed.

	Safety: a script is restored ONLY while its live checksum still equals this build's "after" value below. A script
	somebody changed since is listed and left alone. CameraConfig is also edited by the camera-view build, so it is
	never restored: it keeps three fields nothing reads after the rollback (ViewModel.ArmSolver / ArmLook / Glove).
	FinalLayout (also theirs) only gets this build's one line put back.

	The other two pieces have their own switches and scripts:
	  V Inspect pill      KeyBar attribute LastPill = "Lobby"            hud/rollback.lua
	  Settings LOBBY      SettingsScreen attribute LobbyButton = false   settings/rollback.lua
	Rolling back only this piece is safe: the pill listens to WeaponController.InspectRefused only if it exists.

	DRY_RUN = true only reports what would happen.

	2026-11-12: the bug-fix batch (reference/audit_cleanup/) is on top of WeaponService and the InspectServer spec, so
	MODE "Scripts" lists them as CHANGED SINCE and writes nothing. Do NOT put those two back by hand: the stored copies
	read Shared config the batch moved to the server (Shared.Config.SecurityConfig is gone; after its "shared #3" also
	WeaponConfig.Framework.Validation and NetworkConfig.MaxMuzzleOffset), and WeaponService_before would stop the
	server from starting. Run reference/audit_cleanup/audit-server/rollback.lua first, then this file.
	The later rounds of this build come out before this file too: ../wall/rollback.lua, ../third/rollback_r2.lua,
	../third/rollback.lua (see ../third/CHANGES.md "Switch and rollback" for the whole order).
]]

local MODE = "Switches" -- "Switches" | "On" | "Scripts"
local DRY_RUN = false

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local inspectConfig = ReplicatedStorage.Shared.Config.InspectConfig
local fpsViewModel = Controllers.CharacterVisualController:FindFirstChild("FpsViewModel")

local report: { string } = {}
local function say(text: string)
	table.insert(report, text)
end

local function sum(source: string): number
	local h = 0
	for index = 1, #source do
		h = (h * 31 + string.byte(source, index)) % 4294967296
	end
	return h
end

local function setSource(instance: any, source: string)
	if DRY_RUN then
		return
	end
	local ok = pcall(function()
		ScriptEditorService:UpdateSourceAsync(instance, function()
			return source
		end)
	end)
	if not ok then
		instance.Source = source
	end
end

-- "ServerStorage.Tests.Weapons.InspectGate.spec": names may hold dots, so each step takes the longest matching child.
local function resolve(path: string): Instance?
	local first, rest = string.match(path, "^([^.]+)%.(.*)$")
	if first == nil then
		return nil
	end
	local current: Instance? = game:GetService(first)
	while rest ~= "" and current ~= nil do
		local found: Instance? = nil
		for _, child in current:GetChildren() do
			local name = child.Name
			if rest == name or string.sub(rest, 1, #name + 1) == name .. "." then
				if found == nil or #name > #found.Name then
					found = child
				end
			end
		end
		if found == nil then
			return nil
		end
		rest = if rest == found.Name then "" else string.sub(rest, #found.Name + 2)
		current = found
	end
	return current
end

if MODE == "Switches" or MODE == "On" then
	local off = MODE == "Switches"
	if not DRY_RUN then
		inspectConfig:SetAttribute("Style", if off then "Classic" else nil)
		if fpsViewModel ~= nil then
			fpsViewModel:SetAttribute("ArmLook", if off then "Grey" else nil)
			fpsViewModel:SetAttribute("ArmSolver", nil)
		end
	end
	say(if off
		then "Switches: InspectConfig Style = Classic, FpsViewModel ArmLook = Grey (the 10-10 inspect and the grey arms)."
		else "On: both attributes cleared (Showcase inspect, gloves).")
	say("Pill: KeyBar attribute LastPill = \"Lobby\". Settings button: SettingsScreen attribute LobbyButton = false.")
elseif MODE == "Scripts" then
	local folder = ServerStorage:FindFirstChild("WeaponInspect_Rollback")
	if folder == nil then
		error("ServerStorage.WeaponInspect_Rollback is missing: nothing to restore from", 0)
	end
	-- the checksum each script has when only this build changed it (reference/weapon_inspect/build/lead/CHANGES.md)
	local AFTER: { [string]: number } = {
		InspectConfig_before = 3241449204,
		KidPoser_before = 561164081,
		PuppetAnimator_before = 2932164592,
		Keys_before = 2175026744,
		Combat_before = 3908177119,
		WeaponClient_before = 14078491,
		KeyBinds_before = 1388307240,
		CharacterVisualController_before = 498639834,
		FpsViewModel_before = 4291344517,
		Puppet_before = 1454141443,
		WeaponController_before = 1573479953,
		InspectGate_before = 378494817,
		WeaponService_before = 833221792,
		InspectRules_before = 3503929027,
		["Tests.Characters.PuppetAnimator.spec_before"] = 2217572014,
		["Tests.Characters.TwoHandedHold.spec_before"] = 3204125177,
		["Tests.Avatars.AvatarRigR6.spec_before"] = 2853512960,
		["Tests.InputCamera.FpsViewModel.spec_before"] = 4294754323,
		["Tests.Weapons.InspectGate.spec_before"] = 2714862960,
		["Tests.Weapons.InspectServer.spec_before"] = 3639605736,
		["Tests.Integration.InspectLive.spec_before"] = 2396130039,
	}
	-- new in this build: removed when untouched since
	local NEW: { { Path: string, Sum: number } } = {
		{ Path = "ReplicatedStorage.Shared.Characters.InspectShow", Sum = 1232428817 },
		{ Path = "StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController.InspectVignette", Sum = 2096434553 },
		{ Path = "ServerStorage.Tests.Characters.InspectShow.spec", Sum = 564391087 },
	}
	-- pass 1: is every script as this build left it?
	local plan: { { Copy: any, Live: any } } = {}
	local blocked = 0
	for name, after in AFTER do
		local copy = folder:FindFirstChild(name)
		local live = if copy ~= nil then resolve(copy:GetAttribute("Path")) else nil
		if copy == nil then
			say("MISSING before copy: " .. name)
			blocked += 1
		elseif live == nil then
			say("MISSING live script: " .. tostring(copy:GetAttribute("Path")))
			blocked += 1
		elseif sum((live :: any).Source) == copy:GetAttribute("Sum") then
			say("already as before: " .. live:GetFullName())
		elseif sum((live :: any).Source) ~= after then
			say("CHANGED SINCE (left alone): " .. live:GetFullName() .. " is " .. sum((live :: any).Source) .. ", this build left " .. after)
			blocked += 1
		else
			table.insert(plan, { Copy = copy, Live = live })
		end
	end
	if blocked > 0 then
		say(blocked .. " script(s) are not as this build left them. NOTHING was changed: the scripts depend on each other,")
		say("so restore all or none. Use MODE = \"Switches\" meanwhile, or sort those scripts out by hand and run again.")
	else
		for _, item in plan do
			setSource(item.Live, item.Copy.Source)
			say("restored " .. item.Live:GetFullName())
		end
		for _, entry in NEW do
			local live = resolve(entry.Path)
			if live == nil then
				say("already gone: " .. entry.Path)
			elseif sum((live :: any).Source) ~= entry.Sum then
				say("CHANGED SINCE (left in place): " .. entry.Path)
			else
				if not DRY_RUN then
					live:Destroy()
				end
				say("removed " .. entry.Path)
			end
		end
		-- FinalLayout: only this build's one line (the camera-view build edits the file too)
		local layout = resolve("StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.FinalLayout")
		local mine = '\tLobby = "Leave once splatted or after the round", -- (2026-11-10, weapon inspect build D2) alive: LOBBY in Settings'
		local theirs = '\tLobby = "Leave the round for the lobby",'
		if layout ~= nil then
			local source: string = (layout :: any).Source
			local from, to = string.find(source, mine, 1, true)
			if from ~= nil then
				setSource(layout, string.sub(source, 1, from - 1) .. theirs .. string.sub(source, (to :: number) + 1))
				say("FinalLayout: the Lobby key's line put back")
			else
				say("FinalLayout: this build's line is not there (nothing to do)")
			end
		end
		if not DRY_RUN then
			inspectConfig:SetAttribute("Style", nil)
			local fps = Controllers.CharacterVisualController:FindFirstChild("FpsViewModel")
			if fps ~= nil then
				fps:SetAttribute("ArmLook", nil)
				fps:SetAttribute("ArmSolver", nil)
			end
		end
		say("CameraConfig keeps ViewModel.ArmSolver / ArmLook / Glove: nothing reads them now.")
		say("Then: hud/rollback.lua and settings/rollback.lua for the pill and the Settings LOBBY button.")
	end
else
	error('MODE must be "Switches", "On" or "Scripts"', 0)
end

print("[weapon inspect rollback] " .. MODE .. (if DRY_RUN then " (dry run)" else "") .. "\n  " .. table.concat(report, "\n  "))
return table.concat(report, "\n")
