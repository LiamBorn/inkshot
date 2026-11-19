--!strict
--[[
	RigContract — the visual puppet rig contract (Chat 18; avatars: Chat 18B).

	The puppet is what players see (Documentation/ARCHITECTURE.md §9): a client-side model per
	combatant that follows the gameplay HumanoidRootPart. Its kid form is the combatant's own Roblox
	avatar (an R15 template built and sanitised by the server's AvatarService, cloned by the client
	and posed by the kid animation layers); its squid form is the code-built squid rig. Nothing in it
	collides, is queryable or touchable, so it can never influence gameplay.

	Coordinate convention for every rig ("form space"):
	  origin = ground contact point under the character (the feet), +Y up, -Z forward (Roblox
	  LookVector), +X right. The puppet's world placement is `feet CFrame * form-space CFrame`.
	  The feet are CharacterRig.GetFeetOffset() below the centre of the gameplay root (a Ball
	  collider); for any other root shape they are its bottom face.

	Other systems attach to named Attachments (see `Attachments`), e.g. weapon models at
	WeaponGrip, muzzle FX at Muzzle, name tags at HeadTop. Get them through
	CharacterVisualController:GetAttachment(combatantId, name). The Attachment instances belong to
	the puppet and survive avatar swaps (they are re-parented, never recreated).
]]

local Keys = require(script.Parent.Parent.Types.Keys)

export type Form = "Kid" | "Squid"

--[[
	Shapes are all rendered with a SpecialMesh so squash/stretch can scale them cheaply:
	  Ellipsoid (Sphere mesh), Box (Brick), Wedge (Wedge mesh: slope from top-back to bottom-front),
	  CylinderY (vertical; Size = (diameter, height, diameter)),
	  CylinderZ (along forward; Size = (diameter, diameter, length)).
]]
export type Shape = "Ellipsoid" | "Box" | "Wedge" | "CylinderY" | "CylinderZ"

export type ColorRole =
	"Skin"
	| "Ink"
	| "InkDark"
	| "InkLight"
	| "Shirt"
	| "Shorts"
	| "Shoe"
	| "Dark"
	| "EyeWhite"
	| "Pupil"
	| "Glass"
	| "Metal"
	| "MetalDark"

export type BoneSpec = {
	Name: string,
	Parent: string?, -- nil = child of the form origin
	Offset: CFrame, -- rest transform relative to the parent bone
}

export type PartSpec = {
	Name: string,
	Bone: string,
	Shape: Shape,
	Size: Vector3,
	Offset: CFrame, -- relative to the bone
	Color: ColorRole,
	Material: Enum.Material?, -- default SmoothPlastic
	Transparency: number?,
	Reflectance: number?,
	Detail: boolean?, -- hidden at the far level of detail
	Shadow: boolean?, -- casts shadows (default true)
	Eyes: boolean?, -- eyes/mask ("dark parts"): hidden for remote viewers while submerged
}

export type AttachmentSpec = {
	Name: string,
	Bone: string, -- the offset is relative to this bone
	Part: string, -- the Attachment is parented to this part
	Offset: CFrame,
}

export type RigSpec = {
	Form: Form,
	Bones: { BoneSpec }, -- parents listed before children
	Parts: { PartSpec },
	Attachments: { AttachmentSpec },
}

local RigContract = {
	-- Names of the Instances a puppet is made of.
	ModelNames = table.freeze({
		Puppet = "Puppet", -- Model: one per combatant (pooled)
		Kid = "Kid", -- Model: kid form parts
		Squid = "Squid", -- Model: squid form parts
		Mound = "SwimMound", -- Part: the ink mound over a submerged squid
	}),

	-- Attachments other systems may use (CharacterVisualController:GetAttachment).
	Attachments = table.freeze({
		WeaponGrip = "WeaponGrip", -- kid right hand grip; weapon forward = -Z of the attachment
		Muzzle = "Muzzle", -- placeholder weapon muzzle (visual only; gameplay muzzles are computed by weapons)
		HeadTop = "HeadTop", -- above the kid's hair (name tags, markers)
		Chest = "Chest", -- kid chest centre (hit FX, burst origin)
		Back = "Back", -- ink tank centre
		SquidBody = "SquidBody", -- squid mantle centre
		SquidTop = "SquidTop", -- squid fin tip
	}),

	-- Client-local folder under Workspace that holds every active puppet.
	VisualsFolderName = "CharacterVisuals",
	-- Studio-only BindableFunction in that folder for dev tools and QA (see CharacterVisualController).
	DevCommandName = "DevCommand",
	-- Diagnostic attributes the controller publishes on the visuals folder (read by dev tools).
	StatsAttributes = table.freeze({
		Active = "PuppetsActive",
		Pooled = "PuppetsPooled",
		Built = "PuppetsBuilt",
		Parts = "PuppetParts",
		UpdateMs = "PuppetUpdateMs",
	}),

	-- Roblox's standard name of the character root part (the gameplay collider, and the root of an
	-- avatar template).
	RootPartName = "HumanoidRootPart",

	-- Avatar templates (server AvatarService -> every client): ReplicatedStorage.<AvatarsFolderName>
	-- holds one R15 Model per combatant, named by its CombatantId, plus DefaultTemplateName (shown
	-- while a combatant's own avatar loads). A template is complete when its Ready attribute is true
	-- and it holds PartCount BaseParts (replication of large models can arrive over several frames).
	AvatarsFolderName = Keys.Instances.AvatarsFolder,
	DefaultTemplateName = "Default",
	TemplateAttributes = table.freeze({
		CombatantId = "CombatantId", -- number (0 for Default)
		UserId = "UserId", -- number (0 for bots and Default)
		Kind = "Kind", -- "Player" | "Bot" | "Default"
		Source = "Source", -- "Description" (the player's own avatar) | "Random" (a bot's random real avatar) | "Generated" (fallbacks) | "Mannequin"
		Ready = "Ready", -- boolean, set last
		PartCount = "PartCount", -- number of BaseParts in the template
		BodyHeight = "BodyHeight", -- studs from the feet to the top of the head (accessories excluded)
		TopHeight = "TopHeight", -- studs from the feet to the highest point (accessories included)
		FeetOffset = "FeetOffset", -- studs from the feet up to the HumanoidRootPart centre
		Scale = "Scale", -- Model:ScaleTo factor applied by the normalisation
		AccessoryIds = "AccessoryIds", -- comma-separated accessory asset ids of the description used
		AccessoryCount = "AccessoryCount", -- Accessory instances kept
		DroppedAccessories = "DroppedAccessories", -- accessories removed (oversized, back items)
		RigType = "RigType", -- (2026-11-08, reference/avatar_r6) "R6" | "R15": the body this template was built with
	}),
}

return table.freeze(RigContract)
