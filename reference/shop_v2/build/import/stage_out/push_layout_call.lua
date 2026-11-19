-- push ShopLayout v2 (shop2-import): the staged source, checked, compiled, then UpdateSourceAsync over the v1 copy
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local target = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopLayout
local new = game.ServerStorage.ShopV2ImportStage.ShopLayoutV2.Value
assert(#new == 85333 and sum(new) == 64037500, "staged source " .. #new .. " " .. sum(new))
local cur = target.Source
assert(#cur == 63875 and sum(cur) == 1800575136, "ShopPage.ShopLayout changed since the v1 copy: " .. #cur .. " " .. sum(cur))
local fn, err = loadstring(new)
assert(fn, "compile: " .. tostring(err))
SES:UpdateSourceAsync(target, function() return new end)
local got = target.Source
return "ShopPage.ShopLayout " .. #got .. " " .. sum(got)
