--!strict
--[[
	MinimalStyle — the "InkShot Minimal (temp)" lobby look as data (Lobby Minimal plan, 2026-10-29,
	reference/lobby_minimal/PLAN.md + CONTRACT.md; build record reference/lobby_minimal/build/lead/CHANGES.md).

	One switch for every lobby frame: the string attribute "LobbyStyle" on THIS module.
	  "Minimal" (default)  the minimal frames bind (each screen's dispatcher asks MinimalStyle.isMinimal())
	  "Current"            every screen binds the design it had before 2026-10-29 (rollback, no code change)

	API
	  MinimalStyle.isMinimal() -> boolean
	  MinimalStyle.Color.<Token> -> Color3     Scrim S1 S2 S3 Line T1 T2 T3 Accent OnAccent Coin Gem Danger White
	  MinimalStyle.LineTransparency (0.92 = the 8 % white line), MinimalStyle.ScrimTransparency (0.22 = 78 % dark)
	  MinimalStyle.rarity(tier) -> Color3      the game's ItemRarity flat colours (decision D10), Common grey fallback
	  MinimalStyle.font(weight) -> Font        Builder Sans; weight "Regular" | "Medium" | "Bold" | "ExtraBold"
	  MinimalStyle.Type.<Role> -> { Size, Weight }  Title 40 / H2 28 / H3 22 / Body 18 / Small 15 / Label 13 (px @1080p)
	  MinimalStyle.Radius  Panel 16, Card 12, Button 10, Chip 999 (px)
	  MinimalStyle.Space   8, 12, 16, 24, 32, 48, 64 (px)
	  MinimalStyle.Motion  K1-K10 times in seconds (the contract's motion vocabulary)
	  MinimalStyle.Design  Desktop = 1920 x 1080, Phone = 1097 x 507 (px); PhoneHeight = 500 (pt, below = phone)
	  MinimalStyle.Shell   the shared frame boxes (desktop / phone) in design px
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MinimalStyle = {}

MinimalStyle.Color = table.freeze({
	Scrim = Color3.fromRGB(11, 12, 16),
	S1 = Color3.fromRGB(21, 22, 28),
	S2 = Color3.fromRGB(29, 31, 39),
	S3 = Color3.fromRGB(39, 42, 53),
	Line = Color3.fromRGB(255, 255, 255),
	T1 = Color3.fromRGB(242, 243, 245),
	T2 = Color3.fromRGB(163, 168, 181),
	T3 = Color3.fromRGB(107, 112, 128),
	Accent = Color3.fromRGB(197, 242, 58),
	OnAccent = Color3.fromRGB(20, 22, 12),
	Coin = Color3.fromRGB(255, 200, 61),
	Gem = Color3.fromRGB(89, 200, 255),
	Danger = Color3.fromRGB(255, 90, 95),
	White = Color3.fromRGB(255, 255, 255),
})
MinimalStyle.LineTransparency = 0.92
MinimalStyle.Line2Transparency = 0.86
MinimalStyle.ScrimTransparency = 0.22

-- D10: lobby frames use the weapon cards' rarity table (Shared.Config.ItemRarity.Color), except Common, which stays
-- the kit's grey (ItemRarity's near-white would read as "selected" on a card edge).
local FALLBACK_RARITY = {
	Common = Color3.fromRGB(154, 160, 174),
	Uncommon = Color3.fromRGB(91, 215, 126),
	Rare = Color3.fromRGB(78, 168, 255),
	Epic = Color3.fromRGB(199, 125, 255),
	Legendary = Color3.fromRGB(255, 185, 56),
	Mythic = Color3.fromRGB(255, 92, 138),
}
local rarityCache: { [string]: Color3 }? = nil
local function rarityTable(): { [string]: Color3 }
	if rarityCache then
		return rarityCache
	end
	local out = table.clone(FALLBACK_RARITY)
	local ok, flat = pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = shared and shared:FindFirstChild("Config")
		local mod = config and config:FindFirstChild("ItemRarity")
		if mod and mod:IsA("ModuleScript") then
			return (require(mod) :: any).Color
		end
		return nil
	end)
	if ok and type(flat) == "table" then
		for tier, colour in flat do
			if typeof(colour) == "Color3" and tier ~= "Common" then
				out[tier] = colour
			end
		end
	end
	rarityCache = out
	return out
end
function MinimalStyle.rarity(tier: string?): Color3
	local t = rarityTable()
	return (tier and t[tier]) or t.Common
end
MinimalStyle.RarityOrder = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" })

local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local WEIGHTS = {
	Regular = Enum.FontWeight.Regular,
	Medium = Enum.FontWeight.Medium,
	Bold = Enum.FontWeight.Bold,
	ExtraBold = Enum.FontWeight.ExtraBold,
}
function MinimalStyle.font(weight: string?): Font
	return Font.new(FAMILY, WEIGHTS[weight or "Medium"] or Enum.FontWeight.Medium)
end

MinimalStyle.Type = table.freeze({
	Title = table.freeze({ Size = 40, Weight = "Bold" }),
	H2 = table.freeze({ Size = 28, Weight = "Bold" }),
	H3 = table.freeze({ Size = 22, Weight = "Bold" }),
	Body = table.freeze({ Size = 18, Weight = "Medium" }),
	Small = table.freeze({ Size = 15, Weight = "Medium" }),
	Label = table.freeze({ Size = 13, Weight = "Bold" }), -- CAPS, +0.08em (written in caps by the caller)
	Number = table.freeze({ Size = 18, Weight = "Bold" }),
})
MinimalStyle.Radius = table.freeze({ Panel = 16, Card = 12, Button = 10, Chip = 999, Key = 6 })
MinimalStyle.Space = table.freeze({ 8, 12, 16, 24, 32, 48, 64 })

-- the contract's motion vocabulary (seconds)
MinimalStyle.Motion = table.freeze({
	K1 = table.freeze({ Scrim = 0.18, Content = 0.22, Rise = 16, Stagger = 0.03, MaxStagger = 6, Blur = 12 }),
	K2 = table.freeze({ Content = 0.14, Drop = 8, Scrim = 0.16 }),
	K3 = table.freeze({ Bar = 0.2, Content = 0.15, Shift = 12 }),
	K4 = table.freeze({ Hover = 0.12, Lift = 2 }),
	K5 = table.freeze({ Down = 0.08, Up = 0.12, Scale = 0.97 }),
	K6 = table.freeze({ Select = 0.12 }),
	K7 = table.freeze({ In = 0.2, Hold = 2.4, Out = 0.2, Rise = 24 }),
	K8 = table.freeze({ Count = 0.4 }),
	K9 = table.freeze({ Shake = 0.24, Amp = 6, Swings = 3, RedFor = 1.2 }),
	K10 = table.freeze({ Pop = 0.16, From = 0.98, Dim = 0.45 }),
})

MinimalStyle.Design = table.freeze({ Desktop = Vector2.new(1920, 1080), Phone = Vector2.new(1097, 507) })
MinimalStyle.PhoneHeight = 500

-- the shared frame (canvas px): top bar, divider, content, footer hints
MinimalStyle.Shell = table.freeze({
	Desktop = table.freeze({ Side = 64, TopH = 112, ContentY = 136, ContentH = 832, FootY = 1000, FootH = 48 }),
	Phone = table.freeze({ Side = 57, TopH = 72, ContentY = 84, ContentH = 411, FootY = 0, FootH = 0 }),
})

function MinimalStyle.isMinimal(): boolean
	return script:GetAttribute("LobbyStyle") ~= "Current"
end

return table.freeze(MinimalStyle)
