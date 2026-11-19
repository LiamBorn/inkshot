# client_ui_lobby#28 (part), the Test Range: the camera's CameraType and FieldOfView (written every frame by the range)
# are saved when it takes the camera and put back when it gives it back. Applied on after/ (after h_range_2).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
HUNKS = [
    (
        """    local cameraTaken = false
    local cameraModeBefore: string? = nil""",
        """    local cameraTaken = false
    local cameraModeBefore: string? = nil
    local cameraBefore: { Type: Enum.CameraType, Fov: number }? = nil -- (audit client_ui_lobby#28)""",
    ),
    (
        """        if cameraTaken then
            return
        end
        cameraTaken = true
        local lobbyView = deps.View""",
        """        if cameraTaken then
            return
        end
        cameraTaken = true
        -- (2026-11-12, audit client_ui_lobby#28) the range writes CameraType and FieldOfView every frame: kept to give back
        local camera = Workspace.CurrentCamera
        cameraBefore = if camera ~= nil then { Type = camera.CameraType, Fov = camera.FieldOfView } else nil
        local lobbyView = deps.View""",
    ),
    (
        """        if not cameraTaken then
            return
        end
        cameraTaken = false
        local controller = deps.CameraController""",
        """        if not cameraTaken then
            return
        end
        cameraTaken = false
        -- (2026-11-12, audit client_ui_lobby#28) the camera as it was, before its controller takes it again
        local camera = Workspace.CurrentCamera
        local was = cameraBefore
        cameraBefore = nil
        if camera ~= nil and was ~= nil then
            pcall(function()
                camera.CameraType = was.Type
                camera.FieldOfView = was.Fov
            end)
        end
        local controller = deps.CameraController""",
    ),
]
