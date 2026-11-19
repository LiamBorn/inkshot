local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- shared#14 (Medium): on a client the forcefield parts stream in after ActiveMap appears; the first read missed them
return "ReplicatedStorage.Shared.Maps.BaseFields", 1594314183, {
{ [==[      ZoneTeamAt(point) -> number, SetOverride(fields?) (specs: replaces the live fields; nil restores them).
]==], [==[      ZoneTeamAt(point) -> number, SetOverride(fields?) (specs: replaces the live fields; nil restores them).
      (audit 2026-11-12, shared#14) A part added under the map's forcefield folder later (a client's streaming join)
      re-reads them at once too.
]==] },
{ [==[    local function onChild(child: Instance)
        if child.Name == ACTIVE_MAP then
            cache.ReadAt = -math.huge
        end
    end
    Workspace.ChildAdded:Connect(onChild)
    Workspace.ChildRemoved:Connect(onChild)
end]==], [==[    -- (audit 2026-11-12, shared#14) a forcefield part that arrives after the map (streaming) re-reads the fields
    local function watchParts(map: Instance)
        map.DescendantAdded:Connect(function(descendant: Instance)
            if descendant:IsA("BasePart") then
                local folder = map:FindFirstChild(CONFIG.FolderName)
                if folder ~= nil and descendant:IsDescendantOf(folder) then
                    cache.ReadAt = -math.huge
                end
            end
        end)
    end
    local function onChild(child: Instance)
        if child.Name == ACTIVE_MAP then
            cache.ReadAt = -math.huge
            if child.Parent == Workspace then
                watchParts(child)
            end
        end
    end
    Workspace.ChildAdded:Connect(onChild)
    Workspace.ChildRemoved:Connect(onChild)
    local current = Workspace:FindFirstChild(ACTIVE_MAP)
    if current ~= nil then
        watchParts(current)
    end
end]==] },
}

end)()
return E(path, before, hunks, { Expect = 272630489 })
