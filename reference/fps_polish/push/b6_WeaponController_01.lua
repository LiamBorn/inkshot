local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local stage = _G.FPP and _G.FPP["WeaponController"]
if stage == nil or stage.Step ~= 0 then return "WeaponController: group 1 out of order (step " .. tostring(stage and stage.Step) .. ")" end
local src = stage.Source
local H = {
{ [==[		LocalShot: Signal<(ShotSpec)>
		WeaponChanged: Signal<(WeaponId?)>]==], [==[		LocalShot: Signal<(ShotSpec)>
		LocalRecoil: Signal<(Recoil.Kick)>   (2026-11-11, additive; first-person polish) a local round's kick, right
		                                     after LocalShot (Shared/Weapons/Recoil; not fired for a gun without a profile)
		WeaponChanged: Signal<(WeaponId?)>]==] },
{ [==[	LocalShot = Signal.new() :: Signal.Signal<ShotSpec>,
	WeaponChanged = Signal.new() :: Signal.Signal<string?>,]==], [==[	LocalShot = Signal.new() :: Signal.Signal<ShotSpec>,
	LocalRecoil = Signal.new() :: Signal.Signal<any>, -- (2026-11-11, first-person polish) the round's Recoil.Kick
	WeaponChanged = Signal.new() :: Signal.Signal<string?>,]==] },
{ [==[	WeaponController.LocalShot:Fire(shot)
	local id = CharacterController:GetCombatantId()
	if id ~= nil then
		CharacterVisualController:PlayAction(id, "Fire")
		if shot.Variant == "Flick" or shot.Variant == "FlickVertical" then]==], [==[	WeaponController.LocalShot:Fire(shot)
	-- (2026-11-11, first-person polish: "Adding recoil to all the weapons"; reference/fps_polish/CHANGES.md) the round's
	-- kick, worked out once (Shared/Weapons/Recoil per gun) for the first-person gun and the puppet ("Fire" { Recoil }),
	-- the camera and LocalRecoil. nil = recoil profiles off, or a gun without one: WeaponConfig's Recoil as before.
	-- Required here: this chunk is at Luau's register limit.
	local ShotRecoil = require(script.ShotRecoil)
	local kick = ShotRecoil.kick(shot.WeaponId, shot.Charge, current:IsZoomed(), shot.Seed)
	local id = CharacterController:GetCombatantId()
	if id ~= nil then
		CharacterVisualController:PlayAction(id, "Fire", if kick ~= nil then { Recoil = kick } else nil)
		if shot.Variant == "Flick" or shot.Variant == "FlickVertical" then]==] },
{ [==[	local recoil = current.Definition.Recoil
	if recoil > 0 then
		CameraController:AddRecoil(recoil)]==], [==[	local recoil = current.Definition.Recoil
	if kick ~= nil then
		ShotRecoil.camera(CameraController, kick)
		WeaponController.LocalRecoil:Fire(kick)
	elseif recoil > 0 then
		CameraController:AddRecoil(recoil)]==] },
}
for i, pair in H do
	local a, z = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], z + 1, true) then return "WeaponController: group 1 hunk " .. i .. " not found once" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, z + 1)
end
if #src ~= 107306 or sum(src) ~= 1469378710 then return "WeaponController: group 1 MISMATCH " .. #src .. " " .. sum(src) end
stage.Source, stage.Step = src, 1
return "WeaponController: group 1 of 1 ok " .. #src
