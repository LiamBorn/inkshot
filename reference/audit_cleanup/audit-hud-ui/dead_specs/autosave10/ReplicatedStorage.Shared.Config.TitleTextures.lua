--!strict
--[[
	TitleTextures — the art the Titles renderer draws with (reference/titles/build/CONTRACT.md §4).
	Owner: titles build, coordinator, 2026-10-12. Original art drawn by reference/titles/preview/src/textures.js
	(PNG sources in reference/titles/build/art/png), uploaded under the group.
	White textures are tinted with ImageColor3; Flame, Card*, Moon, Wing*, CrestFace are already coloured.
	An empty or missing key makes the painter fall back to a soft dot.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)

local TitleTextures: { [string]: string } = {
	Star4 = "rbxassetid://131843816057088",
	SoftDot = "rbxassetid://82534248580361",
	Drop = "rbxassetid://127097403667719",
	Bubble = "rbxassetid://109173995539691",
	Flame = "rbxassetid://103556951704777",
	FlameWhite = "rbxassetid://119378548494743",
	Diamond = "rbxassetid://135699314351786",
	Splat1 = "rbxassetid://136599827229328", -- blob only (2026-10-12: the edge drops were cut off)
	Splat2 = "rbxassetid://73062529071014",
	Splat3 = "rbxassetid://139247658856707",
	SplatHoles = "rbxassetid://89352722261249",
	Smoke1 = "rbxassetid://81736235870690",
	Smoke2 = "rbxassetid://134122519235737",
	Star5 = "rbxassetid://130399408591934",
	CardDiamond = "rbxassetid://100561206216912",
	CardHeart = "rbxassetid://87283197926707",
	CardBack = "rbxassetid://120156300902694",
	Shard = "rbxassetid://101577383255685",
	Moon = "rbxassetid://109395039512723",
	Corona = "rbxassetid://132973565672684",
	SoftLine = "rbxassetid://116219793437400",
	Scanlines = "rbxassetid://138898422657398",
	WingL = "rbxassetid://75112965592673",
	WingR = "rbxassetid://79192970546525",
	CrestFace = "rbxassetid://117398033610633",
	Fang = "rbxassetid://87856384671373",
}

return Immutable.deepFreeze(TitleTextures)
