# Applies the FPS template port hunks to CharacterVisualController (exact-match, each hunk must match once).
import sys
src_path, out_path = sys.argv[1], sys.argv[2]
s = open(src_path, encoding="utf-8").read()

def rep(old, new):
    global s
    n = s.count(old)
    if n != 1:
        raise SystemExit("hunk matched %d times:\n%s" % (n, old[:200]))
    s = s.replace(old, new)

# 1. require
rep("local ViewGun = require(script.ViewGun) -- (2026-10-10) the held gun in first person\n",
    "local ViewGun = require(script.ViewGun) -- (2026-10-10) the held gun in first person\n"
    "local FpsViewModel = require(script.FpsViewModel) -- (2026-11-03, FPS template port) the template's first-person arms\n")

# 2. the view model instance, beside the view gun
rep("local viewGun = ViewGun.new()\n",
    "local viewGun = ViewGun.new()\n"
    "-- (2026-11-03, FPS template port; reference/fps_template/CHANGES.md) the FPS System template's arms + animations carry\n"
    "-- the held gun in first person (FpsViewModel); guns without a rig keep ViewGun. Sounds go through AudioController,\n"
    "-- the opt-in template recoil through the camera (both required late: no load-order change).\n"
    "local fpsView = FpsViewModel.new({\n"
    "\tPlayCue = function(cue: string)\n"
    "\t\t(require(script.Parent.AudioController) :: any):Play(cue)\n"
    "\tend,\n"
    "\tAddLook = function(yawDelta: number, pitchDelta: number)\n"
    "\t\tCameraController:AddLook(yawDelta, pitchDelta)\n"
    "\tend,\n"
    "\tSetFovKick = function(degrees: number?)\n"
    "\t\tCameraController:SetFovKick(\"FpsRecoil\", degrees)\n"
    "\tend,\n"
    "\t-- the predicted reload (WeaponController requires this module at load, so it is reached at run time)\n"
    "\tGetReloadEndsAt = function(): number?\n"
    "\t\treturn (require(script.Parent.WeaponController) :: any):GetReloadEndsAt()\n"
    "\tend,\n"
    "})\n")

# 3. hide the rig with first person
rep("\t\tViewGun.reset(viewGun)\n\t\treturn\n\tend\n\tlocal binding = entry.Binding\n",
    "\t\tViewGun.reset(viewGun)\n"
    "\t\tfpsView:Hide() -- (2026-11-03, FPS template port) the template rig leaves with first person\n"
    "\t\treturn\n\tend\n\tlocal binding = entry.Binding\n")

# 4. the rig places the gun; ViewGun when there is none
old_block_start = "\tlocal kid = puppet.Animator.Kid\n\tlocal stride = CameraController:GetFirstPersonStride()\n\tlocal grip = ViewGun.step(viewGun, dt, {\n"
i = s.find(old_block_start)
if i < 0 or s.count(old_block_start) != 1:
    raise SystemExit("view gun block not found once")
j = s.find("\t})\n", i)
old_block = s[i:j + len("\t})\n")]
inner = old_block[len("\tlocal kid = puppet.Animator.Kid\n"):]
# re-indent the old ViewGun call one level, turning `local grip =` into `grip =`
inner = inner.replace("\tlocal grip = ViewGun.step(viewGun, dt, {\n", "\tgrip = ViewGun.step(viewGun, dt, {\n")
inner_indented = "".join(("\t" + line) if line.strip() else line for line in inner.splitlines(True))
new_block = (
    "\tlocal kid = puppet.Animator.Kid\n"
    "\t-- (2026-11-03, FPS template port) the template's arms carry the held gun when it has a rig (FpsViewModel: the rig's\n"
    "\t-- animated gun Body -> the Grip); nil = no rig (the grenade, specials) or the port is off: ViewGun as before\n"
    "\tlocal muzzle = puppet:GetAttachment(RigContract.Attachments.Muzzle)\n"
    "\tlocal camera = Workspace.CurrentCamera\n"
    "\tlocal grip = fpsView:Step({\n"
    "\t\tCamera = cameraCFrame,\n"
    "\t\tDt = dt,\n"
    "\t\tWeaponId = puppet.WeaponModelId,\n"
    "\t\tVelocity = velocity,\n"
    "\t\tZoomed = CameraController:GetLookScale(\"Zoom\") ~= nil,\n"
    "\t\tClearance = if hit ~= nil then hit.Distance else nil,\n"
    "\t\tLength = length,\n"
    "\t\tMuzzleOffset = if muzzle ~= nil then muzzle.Position else nil,\n"
    "\t\tInspect = if kid.InspectView ~= CFrame.identity then kid.InspectView else nil,\n"
    "\t\tCenter = puppet:GetGunCenter(),\n"
    "\t\tFieldOfView = if camera ~= nil then camera.FieldOfView else 70,\n"
    "\t\tReloadEndsAt = reloadEnds,\n"
    "\t\tNow = Workspace:GetServerTimeNow(),\n"
    "\t})\n"
    "\tif grip ~= nil then\n"
    "\t\tViewGun.reset(viewGun)\n"
    "\telse\n"
    + inner_indented +
    "\tend\n"
)
s = s[:i] + new_block + s[j + len("\t})\n"):]

# 5. after the bulk move: the held gun's look (GunLook "Template" hides it)
rep("\tif count > 0 then\n\t\tWorkspace:BulkMoveTo(viewParts, viewCFrames, Enum.BulkMoveMode.FireCFrameChanged)\n\tend\nend\n\nlocal function onRenderStep(dt: number)\n",
    "\tif count > 0 then\n\t\tWorkspace:BulkMoveTo(viewParts, viewCFrames, Enum.BulkMoveMode.FireCFrameChanged)\n\tend\n"
    "\tfpsView:ApplyHeldLook(viewParts, count) -- (2026-11-03) GunLook \"Template\": the held gun only carries the muzzle\n"
    "end\n\nlocal function onRenderStep(dt: number)\n")

# 6. the local player's rounds play the template's Shoot
rep("\tlocal entry = active[combatantId]\n\tif entry then\n\t\tentry.Puppet.Animator:PlayAction(action, data)\n\tend\nend\n",
    "\tlocal entry = active[combatantId]\n\tif entry then\n\t\tentry.Puppet.Animator:PlayAction(action, data)\n\tend\n"
    "\t-- (2026-11-03, FPS template port) each local round plays the first-person rig's Shoot (when it shows)\n"
    "\tif action == \"Fire\" and combatantId == localCombatantId then\n"
    "\t\tfpsView:OnShot()\n"
    "\tend\nend\n")

# 7. cleanup with the controller
rep("\tmaid:Add(CameraController.Rendered:Connect(onCameraRendered)) -- (2026-10-10) the first-person gun\n",
    "\tmaid:Add(CameraController.Rendered:Connect(onCameraRendered)) -- (2026-10-10) the first-person gun\n"
    "\tmaid:Add(function() -- (2026-11-03, FPS template port) the first-person rigs\n"
    "\t\tfpsView:Destroy()\n"
    "\tend)\n")

open(out_path, "w", encoding="utf-8").write(s)
c = 0
for x in s.encode("utf-8"):
    c = (c * 31 + x) % 4294967296
print("ok", len(s.encode("utf-8")), c)
