local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["CharacterVisualController"]
if stage == nil or stage.Step ~= 0 then return "CharacterVisualController: group 1 out of order (step " .. tostring(stage and stage.Step) .. ")" end
local src = stage.Source
local H = {
{ [==[	Warm = true, -- both rigs built a few seconds after boot: their animations are loaded before the first draw
})]==], [==[	Warm = true, -- both rigs built a few seconds after boot: their animations are loaded before the first draw
	-- (2026-11-11, first-person polish) the fire button, so the run carry comes up on the very frame it goes down
	-- (InputController required late, like the others above)
	IsTriggerDown = function(): boolean
		local input = require(script.Parent.InputController) :: any
		return input:IsDown("Fire") == true and input:GetContext() == "Gameplay"
	end,
})]==] },
{ [==[		fpsView:SetShield(false) -- (2026-11-07)
		fpsView:Hide() -- (2026-11-03, FPS template port) the template rig leaves with first person]==], [==[		fpsView:SetShield(false) -- (2026-11-07)
		-- (2026-11-11, first-person polish) a living squid in first person: the gun it holds comes back up with the quick
		-- draw (FpsViewModel.MarkQuickDraw) instead of the template's 0.5 s Equip on every dive
		if puppet ~= nil and puppet.FirstPersonHidden and not liveHidden and not frozen and not puppet.Animator.KidVisible then
			local info = CharacterState.GetInfo(puppet.StateId)
			if info ~= nil and info.Alive and info.Form == "Squid" then
				fpsView:MarkQuickDraw(puppet.WeaponModelId)
			end
		end
		fpsView:Hide() -- (2026-11-03, FPS template port) the template rig leaves with first person]==] },
{ [==[	local camera = Workspace.CurrentCamera
	local grip = fpsView:Step({]==], [==[	local camera = Workspace.CurrentCamera
	local stridePhase, strideStrength = CameraController:GetFirstPersonStride() -- (2026-11-11, first-person polish)
	local grip = fpsView:Step({]==] },
{ [==[		Now = Workspace:GetServerTimeNow(),
	})]==], [==[		Now = Workspace:GetServerTimeNow(),
		-- (2026-11-11, first-person polish) ViewFeel: the animator's ground state and aim, the eye's stride clock, the
		-- run's top speed and the VIEW MOTION setting's factor
		Grounded = kid.Grounded > 0.5,
		Aiming = kid.AimBlend,
		Stride = stridePhase,
		StrideK = strideStrength,
		TopSpeed = PlayerConfig.Movement.Run.TopSpeed,
		Motion = (require(script.ViewMotion) :: any).scale(),
	})]==] },
{ [==[	Cosmetic action on a combatant's puppet (never affects gameplay):
	  "Fire" (aim pose + recoil), "AimStart"/"AimEnd" (hold the aim pose while charging),
	  "ThrowWindup"/"Throw"/"ThrowCancel" (sub weapon), "Flinch" { Amount: number?, From: Vector3? },]==], [==[	Cosmetic action on a combatant's puppet (never affects gameplay):
	  "Fire" (aim pose + recoil; (2026-11-11) { Recoil: Recoil.Kick? } = the round's kick, local shots),
	  "AimStart"/"AimEnd" (hold the aim pose while charging),
	  "ThrowWindup"/"Throw"/"ThrowCancel" (sub weapon), "Flinch" { Amount: number?, From: Vector3? },]==] },
{ [==[	-- (2026-11-03, FPS template port) each local round plays the first-person rig's Shoot (when it shows)
	if action == "Fire" and combatantId == localCombatantId then
		fpsView:OnShot()
	end]==], [==[	-- (2026-11-03, FPS template port) each local round plays the first-person rig's Shoot (when it shows)
	-- (2026-11-11, first-person polish) with the round's recoil (data.Recoil: Shared/Weapons/Recoil.shot) for the gun's kick
	if action == "Fire" and combatantId == localCombatantId then
		fpsView:OnShot(if data ~= nil then data.Recoil else nil)
	end]==] },
}
for i, pair in H do
	local a, z = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], z + 1, true) then return "CharacterVisualController: group 1 hunk " .. i .. " not found once" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)
end
if #src ~= 89865 or sum(src) ~= 3244831532 then return "CharacterVisualController: group 1 MISMATCH " .. #src .. " " .. sum(src) end
stage.Source, stage.Step = src, 1
return "CharacterVisualController: group 1 of 1 ok " .. #src
