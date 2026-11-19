local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#28 (part 2): the renderer's own Textures under map parts counted as map changes
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintController", 3054332064, {
{ [==[local function bindMap(map: Instance?, refresh: boolean)
    for _, connection in mapConnections do
        connection:Disconnect()
    end
    table.clear(mapConnections)
    boundMap = map
    if map ~= nil then
        table.insert(mapConnections, map.DescendantAdded:Connect(queueLayoutRefresh))
        table.insert(mapConnections, map.DescendantRemoving:Connect(queueLayoutRefresh))
    end]==], [==[-- (audit 2026-11-12, client_gameplay#28) only parts change the paint layout: the renderer's own Textures / SurfaceGuis
-- under the map's parts are not map changes (they re-laid the grid and asked for a snapshot at round start)
local function onMapDescendant(descendant: Instance)
    if descendant:IsA("BasePart") then
        queueLayoutRefresh()
    end
end

local function bindMap(map: Instance?, refresh: boolean)
    for _, connection in mapConnections do
        connection:Disconnect()
    end
    table.clear(mapConnections)
    boundMap = map
    if map ~= nil then
        table.insert(mapConnections, map.DescendantAdded:Connect(onMapDescendant))
        table.insert(mapConnections, map.DescendantRemoving:Connect(onMapDescendant))
    end]==] },
}

end)()
return E(path, before, hunks, { Expect = 4224271824 })
