--!strict
--[[
	CrateFeed — the server-wide "X unboxed Ink AK | Wildstyle" line (skin crates build, helper C2, 2026-10-12;
	build/CONTRACT.md §3 CrateFeed, §4 "CrateFeed"). Pure: no instances, no yields.

	  CrateFeed.parse(payload) -> Feed?       a Notify { Kind = "CrateFeed", Text, Data = { UserId, SkinId, Rarity,
	                                          CrateId } } read defensively (Name / Item split from Text, else built)
	  CrateFeed.target(feed, inLobby, localUserId) -> "Lobby" | "Hud" | "Skip"
	  CrateFeed.plan(feed, ctx) -> Plan       where and when it shows:
	      * in the lobby: the overlay's feed pill (CrateOverlay; the lobby has no public notice API, see CHANGES.md);
	      * deployed: the match HUD's notification pill (UIController:ShowCallout("Toast", { Text, Duration }));
	      * the opener in the lobby: nothing (the slam text and the results strip already say it);
	      * never before the opener's crates open: when the matching CrateShow is known (ctx.OpenAt, server time),
	        it waits until OpenAt + RevealDelay (the server posts the line when the opening starts).
	  CrateFeed.gunName(itemId) -> "Ink Burst Rifle"   CrateFeed.shortGun(itemId) -> "Burst Rifle"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)

export type Feed = {
	UserId: number?,
	SkinId: string?,
	Rarity: string,
	CrateId: string?,
	Text: string, -- the whole line
	Name: string, -- the opener's name part ("" when the line has no " unboxed ")
	Item: string, -- "Ink AK | Wildstyle" (the rarity-coloured part)
}
export type Target = "Lobby" | "Hud" | "Skip"
export type Plan = { Target: Target, At: number }
export type Context = { InLobby: boolean, LocalUserId: number?, OpenAt: number?, Now: number }

local CrateFeed = {}

CrateFeed.RevealDelay = 0.35 -- seconds after the open (ui.js feedPill starts at s.O + 0.35)
CrateFeed.MaxDelay = 15 -- never wait longer than this for a reveal
CrateFeed.Hold = 4.0 -- the lobby pill's whole life (ui.js feedPill k over 4 s)
CrateFeed.HudHold = 4.0 -- the HUD pill's hold
CrateFeed.MaxQueue = 4 -- lines waiting their turn at most

local SEPARATOR = " unboxed "

function CrateFeed.gunName(itemId: string?): string
	if type(itemId) ~= "string" or itemId == "" then
		return "Gun"
	end
	local spaced = string.gsub(itemId, "(%l)(%u)", "%1 %2")
	return spaced
end

function CrateFeed.shortGun(itemId: string?): string
	local name = CrateFeed.gunName(itemId)
	local short = string.gsub(name, "^Ink ", "")
	return short
end

function CrateFeed.parse(payload: any): Feed?
	if type(payload) ~= "table" then
		return nil
	end
	local data = if type(payload.Data) == "table" then payload.Data else {}
	local skinId = if type(data.SkinId) == "string" then data.SkinId else nil
	local skin = if skinId ~= nil then CrateConfig.SkinById[skinId] else nil
	local rarity = if type(data.Rarity) == "string" then data.Rarity elseif skin ~= nil then skin.Rarity else "Legendary"
	local text = if type(payload.Text) == "string" then payload.Text else ""
	local name, item = "", ""
	local at = string.find(text, SEPARATOR, 1, true)
	if at ~= nil then
		name = string.sub(text, 1, at - 1)
		item = string.sub(text, at + #SEPARATOR)
	elseif text ~= "" then
		item = text
	end
	if item == "" and skin ~= nil then
		item = CrateFeed.gunName(skin.ItemId) .. " | " .. skin.Name
	end
	if item == "" then
		return nil
	end
	if text == "" then
		text = (if name ~= "" then name .. SEPARATOR else "") .. item
	end
	return {
		UserId = if type(data.UserId) == "number" then data.UserId else nil,
		SkinId = skinId,
		Rarity = rarity,
		CrateId = if type(data.CrateId) == "string" then data.CrateId else nil,
		Text = text,
		Name = name,
		Item = item,
	}
end

-- Where a line shows right now (the controller asks again when a waiting line is due: the player may have deployed).
function CrateFeed.target(feed: Feed, inLobby: boolean, localUserId: number?): Target
	local own = feed.UserId ~= nil and feed.UserId == localUserId
	return if inLobby then (if own then "Skip" else "Lobby") else "Hud"
end

function CrateFeed.plan(feed: Feed, ctx: Context): Plan
	local target = CrateFeed.target(feed, ctx.InLobby, ctx.LocalUserId)
	local at = ctx.Now
	if ctx.OpenAt ~= nil then
		at = math.clamp((ctx.OpenAt :: number) + CrateFeed.RevealDelay, ctx.Now, ctx.Now + CrateFeed.MaxDelay)
	end
	return { Target = target, At = at }
end

return table.freeze(CrateFeed)
