local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#13 (Medium): a non-finite camera pose (a NaN root poisons the follow rig's springs; its snap test cannot
-- see NaN) was written to the camera and stayed broken until respawn
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController", 1896546650, {
{ [==[    fov = MathUtil.clamp(fov, FOV.MinVertical, FOV.MaxVertical)

    camera.CFrame = cframe]==], [==[    fov = MathUtil.clamp(fov, FOV.MinVertical, FOV.MaxVertical)

    -- (audit 2026-11-12, client_gameplay#13) a pose that is not finite (a NaN root position poisons the follow rig's
    -- springs) never reaches the camera: last frame's pose stays, the rig and the eye start over (the new rig snaps to
    -- the subject once its position is finite again)
    if not (MathUtil.isFiniteVector3(cframe.Position) and MathUtil.isFiniteVector3(cframe.LookVector) and MathUtil.isFinite(fov)) then
        followRig = FollowRig.new()
        FirstPerson.reset(firstPerson)
        if not (MathUtil.isFinite(yaw) and MathUtil.isFinite(pitch)) then
            yaw, pitch = 0, math.rad(PITCH.Initial)
        end
        return
    end
    camera.CFrame = cframe]==] },
}

end)()
return E(path, before, hunks, { Expect = 321486699 })
