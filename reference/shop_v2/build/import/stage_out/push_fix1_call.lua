-- shop2-import fix 1 (02:40Z): ShopLayout v2 canvas ceil + Featured gift >= 44 pt; spec canvas checks (hunks, checked)
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function hunk(src, old, new)
	local i, j = string.find(src, old, 1, true)
	assert(i and not string.find(src, old, j + 1, true), "hunk not found once: " .. string.sub(old, 1, 60))
	return string.sub(src, 1, i - 1) .. new .. string.sub(src, j + 1)
end
local report = {}
do
	local target = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopLayout
	local cur = target.Source
	assert(#cur == 85333 and sum(cur) == 64037500, "code/ShopLayout.lua changed: " .. #cur .. " " .. sum(cur))
	local new = cur
	new = hunk(new, [==[	Board modes (M13): the page scrolls vertically. Page.CanvasSize = (1, 0, 0, 2160 x the window's scale) — Offset,
]==], [==[	Board modes (M13): the page scrolls vertically. Page.CanvasSize = (1, 0, 0, ceil(2160 x the window's scale)) — Offset,
]==])
	new = hunk(new, [==[	page.CanvasSize = UDim2.new(1, 0, 0, PH * px)
]==], [==[	page.CanvasSize = UDim2.new(1, 0, 0, math.ceil(PH * px - 1e-6)) -- Offset is a whole number (Roblox truncates): never short
]==])
	new = hunk(new, [==[			local gb = box(F.gift[1], F.gift[2], F.gift[3], F.gift[3])
]==], [==[			local gb = grow(box(F.gift[1], F.gift[2], F.gift[3], F.gift[3]), "Top") -- >= 44 pt, as the price beside it
]==])
	assert(#new == 85466 and sum(new) == 202144911, "code/ShopLayout.lua result " .. #new .. " " .. sum(new))
	assert(loadstring(new), "code/ShopLayout.lua does not compile")
	SES:UpdateSourceAsync(target, function() return new end)
	local got = target.Source
	table.insert(report, target.Name .. " " .. #got .. " " .. sum(got))
end
do
	local target = game.ServerStorage.Tests.Shop["ShopPageLayout.spec"]
	local cur = target.Source
	assert(#cur == 27177 and sum(cur) == 225461896, "code/ShopPageLayout.spec.lua changed: " .. #cur .. " " .. sum(cur))
	local new = cur
	new = hunk(new, [==[near(errs, "page canvas", r.Page.CanvasSize.Y.Offset, 2160 * px, 1e-3)]==], [==[near(errs, "page canvas", r.Page.CanvasSize.Y.Offset, math.ceil(2160 * px - 1e-6), 1e-3)]==])
	new = hunk(new, [==[t.expect(r.Page.CanvasSize.Y.Offset).toBeCloseTo(2160 * 0.92, 1e-3)]==], [==[t.expect(r.Page.CanvasSize.Y.Offset).toBeCloseTo(math.ceil(2160 * 0.92 - 1e-6), 1e-3) -- Offset is whole: 1987.2 -> 1988]==])
	new = hunk(new, [==[near(errs, s[1] .. " canvas", r.Page.CanvasSize.Y.Offset, 2160 * L:Px(), 1e-3)]==], [==[near(errs, s[1] .. " canvas", r.Page.CanvasSize.Y.Offset, math.ceil(2160 * L:Px() - 1e-6), 1e-3)]==])
	assert(#new == 27266 and sum(new) == 2642327464, "code/ShopPageLayout.spec.lua result " .. #new .. " " .. sum(new))
	assert(loadstring(new), "code/ShopPageLayout.spec.lua does not compile")
	SES:UpdateSourceAsync(target, function() return new end)
	local got = target.Source
	table.insert(report, target.Name .. " " .. #got .. " " .. sum(got))
end
return table.concat(report, " | ")
