# client_gameplay#63 (Low): the muzzle line-of-sight exclusions are kept current from signals instead of a 1 s refresh
# loop. WorldQuery.Refresh builds the list from Players:GetPlayers() (each Character) and Workspace.BotCharacters (the
# folder as a whole); WorldQuery.Watch refreshes when a player's Character is set or cleared, a player joins, or the
# bot folder comes or goes: the same list, never up to 1 s stale. A leaving player's destroyed model may stay in the
# filter until the next change (a destroyed model cannot be hit; the old loop dropped it within 1 s).
# The other three polls of #63 stay (CHANGES "Round 6": BaseFieldController's 0.5 s apply, the paint layout retry,
# the per-frame rig wait).
S = 'ReplicatedStorage.Shared.'
C = 'StarterPlayer.StarterPlayerScripts.Client.Controllers.'
EDITS = [
    (S + 'Weapons.WorldQuery', [
        ('''<T><T>query:Refresh()                          -- rebuild the exclusion list (characters come and go)
''', '''<T><T>query:Refresh()                          -- rebuild the exclusion list (characters come and go)
<T><T>query:Watch(): () -> ()                  -- (audit 2026-11-14) keep it current from signals; returns a stop
'''),
        ('''function WorldQuery.SetExtraExcluded(self: Query, extra: { Instance })
<T>self._extra = extra
<T>self:Refresh()
end
''', '''function WorldQuery.SetExtraExcluded(self: Query, extra: { Instance })
<T>self._extra = extra
<T>self:Refresh()
end

--[[
<T>(audit 2026-11-14, Round 6, client_gameplay#63) Keeps the exclusion list current from signals instead of a timer:
<T>a player's Character set or cleared, a player joining, Workspace.BotCharacters coming or going. The list is the one
<T>Refresh builds. Returns a function that disconnects it.
]]
function WorldQuery.Watch(self: Query): () -> ()
<T>local connections: { RBXScriptConnection } = {}
<T>local function refresh()
<T><T>self:Refresh()
<T>end
<T>local function watchPlayer(player: Player)
<T><T>table.insert(connections, player:GetPropertyChangedSignal("Character"):Connect(refresh))
<T>end
<T>for _, player in Players:GetPlayers() do
<T><T>watchPlayer(player)
<T>end
<T>table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
<T><T>watchPlayer(player)
<T><T>refresh()
<T>end))
<T>local function onWorkspaceChild(child: Instance)
<T><T>if child.Name == Keys.Instances.BotCharacters then
<T><T><T>refresh()
<T><T>end
<T>end
<T>table.insert(connections, Workspace.ChildAdded:Connect(onWorkspaceChild))
<T>table.insert(connections, Workspace.ChildRemoved:Connect(onWorkspaceChild))
<T>refresh()
<T>return function()
<T><T>for _, connection in connections do
<T><T><T>connection:Disconnect()
<T><T>end
<T><T>table.clear(connections)
<T>end
end
'''),
    ]),
    (C + 'WeaponController', [
        ('''<T>maid:Add(task.spawn(function()
<T><T>-- The characters list changes: refresh the muzzle line-of-sight exclusions now and then.
<T><T>while true do
<T><T><T>task.wait(1)
<T><T><T>getQuery():Refresh()
<T><T>end
<T>end))
''', '''<T>-- (audit 2026-11-14, Round 6, client_gameplay#63) the muzzle line-of-sight exclusions follow the characters list
<T>-- from its signals (WorldQuery.Watch) instead of a refresh every second: the same list, never up to 1 s stale
<T>maid:Add(getQuery():Watch())
'''),
    ]),
]
