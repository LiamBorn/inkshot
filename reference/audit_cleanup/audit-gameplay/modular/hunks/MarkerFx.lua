-- Modular (map helpers): the view's own copy of the Instance helper `new` -> MapController.MapUi.new
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapView.MarkerFx", 2453345882, {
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
end]==], [==[local new = require(script.Parent.Parent.MapUi).new -- (audit 2026-11-12, Modular) the map views share one copy]==] },
}
