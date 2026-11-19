-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.ItemCatalog", 3159922223, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("ItemCatalog", { Arsenal = ARSENAL })
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "ItemCatalog", { Arsenal = ARSENAL })]==] },
}
