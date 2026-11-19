-- Modular (audit-lobby-ui's client_ui_meta#34): every consumable shows as the "Rare" card; that rule was copied in three UI
-- places. The config carries it as data now (additive: a new Rarity field on each item)
return "ReplicatedStorage.Shared.Config.ConsumableConfig", 1600074305, {
{ [==[    Icon: string, -- the Inventory tile's picture (rbxassetid)
    Desc: string,
}]==], [==[    Icon: string, -- the Inventory tile's picture (rbxassetid)
    Desc: string,
    Rarity: string, -- (audit 2026-11-12, Modular) the card's rarity (ItemCatalog rarity names): all "Rare" today
}]==] },
{ [==[Kind = "Boost", Boost = "Xp",    Minutes = 30, Order = 1, ]==], [==[Kind = "Boost", Boost = "Xp",    Minutes = 30, Order = 1, Rarity = "Rare", ]==] },
{ [==[Kind = "Boost", Boost = "Coins", Minutes = 30, Order = 2, ]==], [==[Kind = "Boost", Boost = "Coins", Minutes = 30, Order = 2, Rarity = "Rare", ]==] },
{ [==[Kind = "QuestReroll",                         Order = 3, ]==], [==[Kind = "QuestReroll",                         Order = 3, Rarity = "Rare", ]==] },
{ [==[        Icon = def.Icon,
        Desc = def.Desc,
    })]==], [==[        Icon = def.Icon,
        Desc = def.Desc,
        Rarity = def.Rarity,
    })]==] },
}
