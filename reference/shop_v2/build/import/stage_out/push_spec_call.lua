-- create ServerStorage.Tests.Shop["ShopPageLayout.spec"] (shop2-import) from the staged source, checked and compiled
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = game.ServerStorage.ShopV2ImportStage.ShopPageLayoutSpec.Value
assert(#src == 27177 and sum(src) == 225461896, "staged spec " .. #src .. " " .. sum(src))
assert(loadstring(src), "spec does not compile")
local tests = game.ServerStorage.Tests
local shop = tests:FindFirstChild("Shop")
if not shop then shop = Instance.new("Folder"); shop.Name = "Shop"; shop.Parent = tests end
local m = shop:FindFirstChild("ShopPageLayout.spec")
if not m then m = Instance.new("ModuleScript"); m.Name = "ShopPageLayout.spec"; m.Parent = shop end
SES:UpdateSourceAsync(m, function() return src end)
local got = m.Source
return "ShopPageLayout.spec " .. #got .. " " .. sum(got) .. " | Shop: " .. #shop:GetChildren() .. " children"
