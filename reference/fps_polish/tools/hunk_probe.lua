-- read-only: this build's hunks (new text, by length + checksum at each anchor) and its new modules, in the live place
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local SES = game:GetService("ScriptEditorService")
local out = {}
local function probe(name, inst, left, hunks)
	if inst == nil then table.insert(out, name .. " MISSING") return end
	local src = SES:GetEditorSource(inst)
	local bad = {}
	for i, h in hunks do
		local n, at = 0, 1
		while true do
			local a = string.find(src, h[1], at, true)
			if not a then break end
			if sum(string.sub(src, a, a + h[2] - 1)) == h[3] then n += 1 end
			at = a + 1
		end
		if n ~= 1 then table.insert(bad, i .. ":" .. n) end
	end
	local c = sum(src)
	table.insert(out, string.format("%s %d / %d%s | %d hunks: %s", name, #src, c, c == left and " (as this build left it)" or " (edited on top)", #hunks, #bad == 0 and "each once" or ("NOT once -> " .. table.concat(bad, " "))))
end
probe("CameraEffects", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.CameraEffects, 967700885, {
	{ "\tOwner: Chat 02 (private helper of Camer", 608, 1578396896 },
	{ "local CameraConfig = require(ReplicatedS", 239, 2251126083 },
	{ "\tVelocity: number, -- radians/s\n\t-- (202", 302, 2714006271 },
	{ "local SHAKE = CameraConfig.Shake\nlocal K", 134, 2646074895 },
	{ "function CameraEffects.newRecoil(): Reco", 134, 2039483038 },
	{ "function CameraEffects.addRecoil(state: ", 1224, 41433649 },
	{ "function CameraEffects.stepRecoil(state:", 861, 844744743 }
})
probe("FirstPerson", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FirstPerson, 3102776287, {
	{ "\tOwner: settings live build (2026-10-10;", 1228, 1341244663 },
	{ "local FIRST = CameraConfig.FirstPerson\n-", 807, 1381948162 },
	{ "\tBob: number, -- 0..1 head bob strength\n", 389, 1751212750 },
	{ "\t\tBob = 0,\n\t\tHeight = nil,\n\t\tHeightV = 0", 115, 3506249755 },
	{ "\tstate.Bob = 0\n\tstate.Height, state.Heig", 180, 3914026490 },
	{ "\t-- every step (a jolt three times a sec", 3084, 3592798662 }
})
probe("CameraController", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController, 655968798, {
	{ "\t\t:AddRecoil(amount)                 INK", 552, 1491998868 },
	{ "\tCenter = 0, -- (2026-11-11) SetCloseUp\n", 250, 589451307 },
	{ "\tfollowInput.RecoilKick = recoilKick\n\tra", 195, 103143525 },
	{ "\tlocal widen, narrow = externalKicks()\n\t", 427, 2601048065 },
	{ "\t-- (2026-11-03, squid first person) the", 732, 1405853469 },
	{ "\t\t+ (fovKick - zoom) * FOV.KickToVertica", 189, 4181337295 },
	{ "\n-- (2026-11-11, additive; first-person ", 962, 2446713670 },
	{ "\t\tEye = if firstPerson.Blend > 0 then fi", 362, 347408891 }
})
probe("FpsViewModel", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.FpsViewModel, 3644962339, {
	{ "\tCameraConfig.FirstPerson.ViewModel.\n\t(2", 1259, 2905873633 },
	{ "local InspectShow = require(ReplicatedSt", 181, 3255198629 },
	{ "\tNow: number, -- Workspace:GetServerTime", 480, 4268299533 },
	{ "\tRandom: Random?,\n\tIsTriggerDown: (() ->", 142, 3505870115 },
	{ "\t\t_random: Random,\n\t\t_stats: { Draws: nu", 261, 2733857019 },
	{ "\t\t_showSolve: boolean, -- this frame's S", 406, 472265263 },
	{ "\t\t_random = (options and options.Random)", 172, 3875327103 },
	{ "\t\t_showSolve = false,\n\t\t_feel = ViewFeel", 443, 1110634858 },
	{ "-- The template's enable(): in the world", 433, 4167066016 },
	{ "\tlocal equip = rig.Tracks.Equip\n\tif equi", 666, 2236472914 },
	{ "\tself._showGlide = nil\n\tif self._shown t", 164, 454274744 },
	{ "-- A local round (CharacterVisualControl", 428, 3698523667 },
	{ "\tself._stats.Shots += 1\n\tlocal sound = t", 450, 570677449 },
	{ "end\n\n-- (2026-11-11, first-person polish", 2780, 1406473787 },
	{ "\tif not self._shown or input.WeaponId ~=", 504, 3594056795 },
	{ "\tself._stride, self._bobbing, bobOffset ", 527, 2972246187 },
	{ "\tlocal root = input.Camera * CFrame.new(", 1581, 2690973392 },
	{ "\tself:_placeArms(rig, input.Camera, show", 294, 902721664 },
	{ "\t\tArmLook = FpsViewModel.armLook(),\n\t\tFe", 149, 3622477478 }
})
probe("CharacterVisualController", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController, 3244831532, {
	{ "\tWarm = true, -- both rigs built a few s", 462, 4259543391 },
	{ "\t\tfpsView:SetShield(false) -- (2026-11-0", 645, 986433760 },
	{ "\tlocal camera = Workspace.CurrentCamera\n", 182, 2239642518 },
	{ "\t\tNow = Workspace:GetServerTimeNow(),\n\t\t", 428, 334693756 },
	{ "\tCosmetic action on a combatant's puppet", 326, 1092073168 },
	{ "\t-- (2026-11-03, FPS template port) each", 352, 1102694974 }
})
probe("WeaponController", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController, 1469378710, {
	{ "\t\tLocalShot: Signal<(ShotSpec)>\n\t\tLocalR", 297, 3822063217 },
	{ "\tLocalShot = Signal.new() :: Signal.Sign", 222, 3450000045 },
	{ "\tWeaponController.LocalShot:Fire(shot)\n\t", 821, 930616757 },
	{ "\tlocal recoil = current.Definition.Recoi", 209, 3757041634 }
})
probe("FpsViewModel.spec", game.ServerStorage.Tests.InputCamera:FindFirstChild("FpsViewModel.spec"), 2919592231, {
	{ "\t\tNow = 100,\n\t\t-- (2026-11-11, first-per", 301, 2016275905 },
	{ "\t\t\tt.expect(string.find(source, \"\\t\\tfps", 391, 2003071073 },
	{ "\t\t\tlocal camera = readSource(Controllers", 416, 4266704945 }
})
probe("FirstPerson.spec", game.ServerStorage.Tests.InputCamera:FindFirstChild("FirstPerson.spec"), 1967538002, {
	{ "\t\t\tend\n\t\t\t-- (2026-11-11, first-person p", 484, 158126327 }
})
for _, e in {
	{ "RecoilConfig", game.ReplicatedStorage.Shared.Config.RecoilConfig },
	{ "Recoil", game.ReplicatedStorage.Shared.Weapons.Recoil },
	{ "ViewFeelConfig", game.ReplicatedStorage.Shared.Config.ViewFeelConfig },
	{ "ViewFeel", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewFeel },
	{ "ViewMotion", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewMotion },
	{ "ShotRecoil", game.StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController.ShotRecoil },
	{ "Recoil.spec", game.ServerStorage.Tests.Weapons:FindFirstChild("Recoil.spec") },
	{ "ViewFeel.spec", game.ServerStorage.Tests.InputCamera:FindFirstChild("ViewFeel.spec") },
	{ "SquidEye.spec", game.ServerStorage.Tests.InputCamera:FindFirstChild("SquidEye.spec") },
} do local s = e[2] and SES:GetEditorSource(e[2]) table.insert(out, s and string.format("%s %d / %d", e[1], #s, sum(s)) or (e[1] .. " MISSING")) end
local rb = game.ServerStorage:FindFirstChild("FpsPolish_Rollback")
table.insert(out, "before copies: " .. (rb and #rb:GetChildren() or -1))
return table.concat(out, "\n")
