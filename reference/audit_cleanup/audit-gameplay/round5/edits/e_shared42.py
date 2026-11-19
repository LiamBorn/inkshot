# shared#42 (Low): deep-freeze the config tables nothing writes (MapPictures, BalanceConfig, AdminDashboardConfig,
# QuestCatalog's templates, RecoilConfig, ViewFeelConfig), like the other configs (Immutable.deepFreeze). Writers checked
# on both sides on 11-13 (every script and spec in the 07:08Z dump: requires, local / loop aliases, table.insert /
# remove / sort / clear / setmetatable): none; BalanceConfig.Apply only reads leaf values (never shares a table); none
# of the six requires another module, so nothing outside them is frozen. Note: deepFreeze skips an already-frozen
# table, so QuestCatalog.Templates is deep-frozen where it is built. The Balance Editor's export writes a plain
# `return {`: pasting a new export drops the freeze again (harmless).
S = 'ReplicatedStorage.Shared.Config.'
REQ = 'local Immutable = require(script.Parent.Parent.Core.Immutable) -- (audit 2026-11-13, Round 5, shared#42) deep-frozen\n'
EDITS = [
    (S + 'MapPictures', [
        (''']]

export type Entry = { Default: string?, [string]: string? }
''', ''']]

''' + REQ + '''
export type Entry = { Default: string?, [string]: string? }
'''),
        ('''<T>return entry.Default
end

return MapPictures
''', '''<T>return entry.Default
end

return Immutable.deepFreeze(MapPictures)
'''),
    ]),
    (S + 'BalanceConfig', [
        (''']]

return {
<T>Version = 1,
''', ''']]

''' + REQ + '''
return Immutable.deepFreeze({
<T>Version = 1,
'''),
        ('''<T><T>InkRPG = 3500, -- RPG price (coins)
<T>},
}
''', '''<T><T>InkRPG = 3500, -- RPG price (coins)
<T>},
})
'''),
    ]),
    (S + 'AdminDashboardConfig', [
        (''']]

local Config = {}
''', ''']]

''' + REQ + '''
local Config = {}
'''),
        ('''<T>ByStyle = { Rifle = "Assault Rifles", SMG = "SMGs", Shotgun = "Shotguns", Sniper = "Snipers", Pistol = "Pistols", Explosive = "Explosives" },
}

return Config
''', '''<T>ByStyle = { Rifle = "Assault Rifles", SMG = "SMGs", Shotgun = "Shotguns", Sniper = "Snipers", Pistol = "Pistols", Explosive = "Explosives" },
}

return Immutable.deepFreeze(Config)
'''),
    ]),
    (S + 'QuestCatalog', [
        (''']]

export type Template = {
''', ''']]

''' + REQ + '''
export type Template = {
'''),
        ('''QuestCatalog.Templates = table.freeze({
''', '''QuestCatalog.Templates = Immutable.deepFreeze({ -- (audit 2026-11-13, shared#42) each template too
'''),
        ('''return table.freeze(QuestCatalog)
''', '''return Immutable.deepFreeze(QuestCatalog)
'''),
    ]),
    (S + 'RecoilConfig', [
        (''']]

local RecoilConfig = {
''', ''']]

''' + REQ + '''
local RecoilConfig = {
'''),
        ('''return table.freeze(RecoilConfig)
''', '''return Immutable.deepFreeze(RecoilConfig)
'''),
    ]),
    (S + 'ViewFeelConfig', [
        (''']]

local ViewFeelConfig = {
''', ''']]

''' + REQ + '''
local ViewFeelConfig = {
'''),
        ('''return table.freeze(ViewFeelConfig)
''', '''return Immutable.deepFreeze(ViewFeelConfig)
'''),
    ]),
]
