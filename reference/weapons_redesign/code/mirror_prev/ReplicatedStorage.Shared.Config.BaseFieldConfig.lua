--!strict
--[[
	BaseFieldConfig — team base forcefields (2026-10-11, user request: "make forcefields for each base to actually
	do protect the players and also to stop bullets always like if you shot to it it wont go through and so u cannot
	base camp and also not to get spawn killed and other team members cannot go inside your base through it").

	Map data (Shared/Maps/BaseFields, MAP_AUTHORING "TeamForcefields"): <map>.TeamForcefields.<TeamId>/ holds
	  * the field PANELS: block BaseParts tagged BaseForcefield (any untagged BasePart in the team folder counts as a
	    panel too, so a copied panel works at once). They are the visible walls. Every round, hitscan, bomb, rocket,
	    special and splash / blast line of sight stops at a panel, from BOTH sides (Shared/Weapons/WorldQuery).
	    Enemies of the panel's team collide with it (the client turns CanCollide on locally: BaseFieldController).
	  * the ZONES: block BaseParts tagged BaseZone (or named "BaseZone"): the protected inside of the base. The server
	    keeps enemies out (MovementValidator fence, Super Jump landings, bot nav), a combatant inside its own team's zone
	    takes no damage from the other team, a shot fired from inside it hurts nobody outside (DamageService), and
	    enemy ink never paints in it (PaintService clips the splat).
	The team is the part's TeamId attribute, else the team folder's TeamId attribute, else the folder's name ("1").
	Fields only bind combatants with a team (TeamId > 0): free-for-all combatants (TeamId 0) pass, but the panels
	still stop shots.
	Owner: base forcefields helper (2026-10-11; notes in reference/base_forcefields/CHANGES.md).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local Keys = require(script.Parent.Parent.Types.Keys)

export type BaseFieldConfig = {
	Enabled: boolean,
	FolderName: string,
	Tags: { Panel: string, Zone: string },
	ZoneName: string,
	Attributes: { TeamId: string, BlocksMovement: string },
	RescanInterval: number,
	Shots: { Enabled: boolean },
	Damage: { ShelterVictims: boolean, ShelterShooters: boolean, VictimLift: number },
	Movement: {
		Enabled: boolean,
		ZonePad: number,
		ReportSeverity: string,
		ReportInterval: number,
	},
	SuperJump: { Enabled: boolean },
	Paint: { Enabled: boolean, MinRadius: number },
	Bots: { NavZones: boolean, SightBlocked: boolean, NodeLift: number },
	Client: { LocalCollision: boolean },
	Build: {
		Thickness: number,
		Transparency: number,
		Color: Color3,
		Material: Enum.Material,
		StripeTexture: string,
		StripeTransparency: number,
		StripeSpeed: number,
	},
}

local config: BaseFieldConfig = {
	-- Master switch: false = the maps' panels and zones do nothing (shots, damage, movement, paint, bots).
	Enabled = true,

	-- Map convention (see the header).
	FolderName = Keys.MapFolders.TeamForcefields,
	Tags = { Panel = Keys.Tags.BaseForcefield, Zone = Keys.Tags.BaseZone },
	ZoneName = "BaseZone", -- an untagged part with this name in a team folder is a zone too
	Attributes = {
		TeamId = "TeamId", -- number on a panel / zone or on its team folder
		BlocksMovement = "BlocksMovement", -- boolean on a panel: false = shots only (enemies are not stopped by it)
	},
	-- Seconds between re-reads of Workspace.ActiveMap's fields (late-replicated parts on clients).
	RescanInterval = 2,

	-- Every shot query (WorldQuery: rounds, hitscans, blasts' line of sight, muzzle checks, client visuals) stops at
	-- a panel.
	Shots = { Enabled = true },

	Damage = {
		-- A hit from another team on a combatant standing in its own team's zone is blocked (spawn protection).
		ShelterVictims = true,
		-- A hit whose source (round origin / blast centre) is inside the attacker's own team zone, on a victim outside
		-- it, is blocked (no base camping from behind the field).
		ShelterShooters = true,
		-- The victim point tested: its feet raised by this (root centre height).
		VictimLift = 2.92,
	},

	Movement = {
		-- The server pulls an enemy whose root enters a zone back to its last position outside it.
		Enabled = true,
		-- Studs the zone is shrunk by for this test (> 0 forgives replicated positions that trail the client).
		ZonePad = 0,
		ReportSeverity = "Low", -- SecurityService report for an entry (never kicks)
		ReportInterval = 2, -- seconds between reports for one combatant
	},

	-- A Super Jump never lands inside another team's zone (a teammate's landing spot falls back to its feet, else the
	-- jump is cancelled).
	SuperJump = { Enabled = true },

	Paint = {
		-- Ink of another team never reaches into a zone: the splat's radius is clipped to its distance from the zone.
		Enabled = true,
		MinRadius = 0.1, -- a clipped splat smaller than this is dropped (the clip uses TurfGrid's reach: PaintConfig)
	},

	Bots = {
		NavZones = true, -- NavGrid: nodes inside a zone belong to its team (enemy bots never path in)
		SightBlocked = true, -- bots do not see (or shoot at) targets behind a panel
		NodeLift = 1, -- studs above a nav node the zone test uses
	},

	-- The local player collides with the panels of other teams (CanCollide on, client side only).
	Client = { LocalCollision = true },

	-- What the map builder (ServerStorage.DevTools.MapBuilders.BaseForcefields) gives new panels: TestingMap's
	-- authored look (ForceField material + the striped beams).
	Build = {
		Thickness = 0.7,
		Transparency = 0,
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.ForceField,
		StripeTexture = "rbxassetid://120664693107851",
		StripeTransparency = 0.8,
		StripeSpeed = -0.1,
	},
}

return Immutable.deepFreeze(config)
