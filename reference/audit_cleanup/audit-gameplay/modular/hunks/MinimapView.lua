-- Modular (map helpers): the view's own copy of the Instance helper `new` -> MapController.MapUi.new
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MinimapView", 1804740130, {
{ [==[local function new(className: string, props: { [string]: any }): any
    local instance = Instance.new(className)
    local parent = props.Parent
    for key, value in props do
        if key ~= "Parent" then
            (instance :: any)[key] = value
        end
    end
    if parent ~= nil then
        instance.Parent = parent
    end
    return instance
end]==], [==[local MapUi = require(script.Parent.MapUi)
local new = MapUi.new -- (audit 2026-11-12, Modular) the map views share one copy
local MapUiOnScreen = MapUi.onScreen]==] },
{ [==[    local function onScreen(): boolean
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
    end]==], [==[    local function onScreen(): boolean
        return MapUiOnScreen(root) -- (audit 2026-11-12, Modular) MapController.MapUi.onScreen
    end]==] },
}
