-- Modular (map helpers): MapController's own copy of the minimap's on-screen walk -> MapController.MapUi.onScreen
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController", 4090128864, {
{ [==[local function minimapOnScreen(root: GuiObject): boolean
    local node: Instance? = root
    while node ~= nil do
        if node:IsA("LayerCollector") then
            return node.Enabled
        end
        if node:IsA("GuiObject") and not node.Visible then
            return false
        end
        node = node.Parent
    end
    return false
end]==], [==[local minimapOnScreen = require(script.MapUi).onScreen -- (audit 2026-11-12, Modular) one copy, shared with MinimapView]==] },
}
