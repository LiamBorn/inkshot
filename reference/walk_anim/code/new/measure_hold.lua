--!nocheck
-- DEV ONLY (walk anim polish): measures the two-handed hold on a draft-loaded runner. Returns a report.
local Http = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CVC = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.CharacterVisualController
return function(Tool, cases, extraDrafts)
	local drafts = {
		{ RS.Shared.Config.CharacterVisualConfig, "ReplicatedStorage.Shared.Config.CharacterVisualConfig.lua" },
		{ RS.Shared.Characters.AvatarRig, "ReplicatedStorage.Shared.Characters.AvatarRig.lua" },
		{ RS.Shared.Characters.KidPoser, "ReplicatedStorage.Shared.Characters.KidPoser.lua" },
		{ RS.Shared.Characters.PuppetAnimator, "ReplicatedStorage.Shared.Characters.PuppetAnimator.lua" },
		{ CVC.AvatarKid, "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.AvatarKid.lua" },
		{ CVC.Puppet, "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet.lua" },
	}
	for _, d in extraDrafts or {} do
		table.insert(drafts, d)
	end
	local loader = Tool.loader(drafts)
	local lines = {}
	for _, case in cases do
		local feet = CFrame.new(0, 700, 3000)
		local r = Tool.runner(loader, feet, case.Weapon or "InkAK", { Id = 7201, Fire = case.Fire, Template = case.Template })
		r.run(1.0, case.Speed or 24)
		local puppet = r.Puppet
		local avatar = puppet.Avatar
		local worstR, worstL, minP, maxP = 0, 0, math.huge, -math.huge
		for i = 1, 20 do
			r.step(1 / 60, case.Speed or 24)
			local world = avatar.World
			local torso = world[avatar.UpperTorso]
			local grip = world[avatar.RightHand] * avatar.GripOffset
			local want = torso * avatar.CarryAnchor
			worstR = math.max(worstR, (grip.Position - want.Position).Magnitude)
			if puppet._gunSupport then
				local target = grip:PointToWorldSpace(puppet._gunSupport)
				worstL = math.max(worstL, (world[avatar.LeftArm.Hand].Position - target).Magnitude)
			end
			local pitch = math.deg(math.asin(grip.LookVector.Y))
			minP, maxP = math.min(minP, pitch), math.max(maxP, pitch)
		end
		local kid = puppet.Animator.Kid
		local KidPoser = loader:Require(RS.Shared.Characters.KidPoser)
		table.insert(lines, string.format("%s speed %s%s: carry %.2f support %.2f | right gap %.2f left gap %.2f | muzzle %.1f..%.1f",
			case.Weapon or "InkAK", tostring(case.Speed or 24), case.Fire and " firing" or "", KidPoser.carryWeight(kid), KidPoser.supportWeight(kid), worstR, worstL, minP, maxP))
		if not case.Keep then
			r.destroy()
		end
	end
	return table.concat(lines, "\n")
end
