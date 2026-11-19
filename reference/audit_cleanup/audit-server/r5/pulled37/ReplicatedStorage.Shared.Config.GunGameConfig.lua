--!strict
--[[
	GunGameConfig — the Gun Game weapon ladder and its tunables (Server/Modes/GunGameMode).

	The ladder uses the seven launch weapon ids of Config/ItemCatalog / Config/WeaponConfig in the
	catalog's unlock order (all-rounder first, precision last). A step whose weapon has no archetype
	implementation yet is played with a stand-in (GunGameMode: the nearest implemented weapon below
	it on the ladder, else above it), so the ladder keeps its length while Chat 12's archetypes land.
	Chat 15 decisions (Documentation/handoffs/15-modes.md).
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)

export type GunGameConfig = {
	Ladder: { string },
	KillsPerLevel: number,
	FinalLevelKills: number,
	SelfSplatDemotes: boolean,
	Duration: number,
	MaxPlayers: number,
	RespawnDelay: number,
}

local config: GunGameConfig = {
	Ladder = {
		"InkAK",
		"InkPistol",
		"SwellRoller",
		"InkBurstRifle",
		"InkShotgun",
		"TidebucketSlosher",
		"GyreSplatling",
		"InkSniper",
		"InkRPG",
	},
	-- Main-weapon splats (EliminationEvent.SourceKind "Weapon") needed to climb one step.
	KillsPerLevel = 2,
	-- Splats with the last weapon needed to finish the ladder (and win).
	FinalLevelKills = 1,
	-- A splat nobody is credited for (sea, kill volume, own bomb) costs one step, never below the first.
	SelfSplatDemotes = true,
	Duration = 300, -- seconds (5:00)
	MaxPlayers = 10,
	RespawnDelay = 3, -- seconds
}

return Immutable.deepFreeze(config)
