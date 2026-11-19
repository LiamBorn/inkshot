-- path: ServerScriptService.Server.Services.CrateService
-- D5 (server_meta#6): the PolicyService rule on opening: a crate type sold for gems (ShopCatalog crate offers) opens only
-- for a player PolicyService says may have paid random items; unknown (not fetched yet, or the call failed) = restricted.
return {
	{ [==[local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")]==], [==[local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService") -- (audit 2026-11-12, D5)]==] },
	{ [==[local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)]==], [==[local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (audit 2026-11-12, D5) the crates sold for gems]==] },
	{ [==[local function watch(player: Player)
⇥local current = core]==], [==[-- (audit 2026-11-12, D5 / server_meta#6) the crate types sold for gems (paid random items) and, per player, whether
-- PolicyService restricts paid random items (fetched once per session; absent = not known = restricted, fail closed)
local PAID_CRATES: { [string]: boolean } = {}
for _, offerId in ShopCatalog.OfferOrder do
⇥local offer = ShopCatalog.offer(offerId)
⇥if offer ~= nil and offer.Random == true and type(offer.CrateId) == "string" then
⇥⇥PAID_CRATES[offer.CrateId] = true
⇥end
end
local paidRandomRestricted: { [Player]: boolean } = {}

local function fetchPolicy(player: Player)
⇥task.spawn(function()
⇥⇥local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
⇥⇥if ok and type(info) == "table" and player.Parent ~= nil then
⇥⇥⇥paidRandomRestricted[player] = info.ArePaidRandomItemsRestricted ~= false
⇥⇥elseif not ok then
⇥⇥⇥log:Warn("PolicyService failed for %s: paid crates stay closed this session (%s)", player.Name, tostring(info))
⇥⇥end
⇥end)
end

local function watch(player: Player)
⇥if paidRandomRestricted[player] == nil then
⇥⇥fetchPolicy(player) -- (audit 2026-11-12, D5)
⇥end
⇥local current = core]==] },
	{ [==[local function unwatch(player: Player)
⇥local connection = playerConnections[player]]==], [==[local function unwatch(player: Player)
⇥paidRandomRestricted[player] = nil -- (audit 2026-11-12, D5)
⇥local connection = playerConnections[player]]==] },
	{ [==[⇥⇥Report = function(player: any, category: string, severity: any, detail: string?)
⇥⇥⇥SecurityService:ReportViolation(player, category, severity, detail)
⇥⇥end,
⇥})]==], [==[⇥⇥Report = function(player: any, category: string, severity: any, detail: string?)
⇥⇥⇥SecurityService:ReportViolation(player, category, severity, detail)
⇥⇥end,
⇥⇥-- (audit 2026-11-12, D5 / server_meta#6) a crate type sold for gems opens only where paid random items are allowed
⇥⇥PaidRandomRestricted = function(player: any, crateId: string): boolean
⇥⇥⇥if not PAID_CRATES[crateId] then
⇥⇥⇥⇥return false
⇥⇥⇥end
⇥⇥⇥return paidRandomRestricted[player] ~= false
⇥⇥end,
⇥})]==] },
}
