--!strict
--[[
	CrateController — skin crate openings on the client (skin crates build, helper C2, 2026-10-12;
	reference/skin_crates/build/CONTRACT.md §3, §4 "CrateController"; PLAN.md).

	  * Listens to Notify (Net.Client.On in Init, like QuestController's PlayerDataSync; FXController / LobbyController
	    keep their own Notify listeners): Kind "CrateShow" (§3 Data) and Kind "CrateFeed".
	  * CrateShow: while the local player is in the lobby (Player attribute Deployed ~= true, Keys.PlayerAttributes)
	    every opening plays through helper C1's Client.Crates.CrateShow.play(data, opts); "Pedestal" openings only for
	    their opener, from Workspace.InkLobbyStage.PedestalTop (its flat facing toward the camera = the opener's
	    forward). A show already over is skipped; a late one starts mid-show (CrateShow is deterministic in
	    now - StartAt). Deploying stops every show and clears the overlay.
	  * One PreRender connection steps every handle (handle:Step(server now)), the overlay and the waiting feed lines.
	  * LOD (child CrateLod, ~4x/s): the opener's own show Full; others Full within 110 studs of the camera (3 Full at
	    most, the own one counted), Lite to 220, none beyond (stopped; started again mid-show if it comes back in range).
	    A Full <-> Lite change reaches a running show only through handle:SetLod when CrateShow has it.
	    (audit 2026-11-14, round 6, client_ui_meta#31) CrateShow has it only while LiveLod is on: Full -> Lite in place
	    (its heavy effects stop for the rest of the show); a Lite show stays Lite (SetLod false: the entry keeps Lite).
	  * The opener's 2-D layer: child CrateOverlay (slam text Epic+, edge burst Legendary+, results strip for 2+).
	  * CrateFeed (child CrateFeed): never before that opening's crates open (OpenAt + 0.35 s, from the CrateShow seen
	    just before); in the lobby the overlay's feed pill (LobbyController has no public notice call: see
	    reference/skin_crates/build/C2/CHANGES.md for the hook), deployed the match HUD's notification pill
	    (UIController:ShowCallout("Toast", { Text, Duration })); the opener's own line is skipped in the lobby.
	  * opts.OpenerPosition (collect flight target): a function returning the opener's chest: their walker
	    (Workspace.LobbyPlate.Walkers.<UserId>.HumanoidRootPart) + 0.6, else the pedestal / the payload's Origin.
	  * The opener's camera shake (handle:Shake, when CrateShow has it; CameraShake = false turns it off; none under
	    reduced motion): added each PreRender on top of the lobby camera's own write, taken back out the next frame
	    when nobody moved the camera since (never piles up).
	Public: :HandleShow(data, preview?) -> (played: boolean, reason)   :HandleFeed(payload) -> (ok, target)
	        :Step(now?)  :StopAll()  :Inspect()  :UseEnv(partial?) / :UseShow(module?) (specs, previews)  :Stop() (specs)
	Studio only (a running client): CrateController.DevBridge (BindableFunction): "State", "Stop",
	"Preview" { CrateId, Count, Rarities?, AsGuest?, Dupes? } (a local fake CrateShow, in front of the local walker
	or on the pedestal, through the same path; no server, nothing granted).
	Nothing yields in require, Init or Start.
	Owner: skin crates build, helper C2, 2026-10-12.

	(Lobby Minimal, lm-crates 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md C1-C16, build record
	reference/lobby_minimal/build/crates/CHANGES.md) THE OPENER'S CRATE FRAME. OpenerUi "Auto" (default) = the frame
	while MinimalStyle.isMinimal() and UiScreens has "CrateOpenScreen" (the lead registers it at the swap), else the
	overlay as before; "Frame" / "Overlay" force one. InventoryController (CrateHandoff) calls :OpenFrame on its
	CrateResult Ok; the frame (child CrateOpenScreen, model CrateOpenModel) shows the results from that session's own
	CrateShow Data. While it is up the opener's own 3D show is not drawn (C2: entry Suspended, the overlay's opening
	cleared); when it closes the show starts again from now - StartAt (the late-start path). Everyone else still sees
	the plate show (C1). Leaving the lobby closes the frame. The lobby feed line uses the kit toast (child
	CrateFeedToast) while MinimalStyle.isMinimal() (C13).
	  :FrameAvailable() -> boolean   :OpenFrame(request) -> boolean   request = { SessionId?, CrateId, Count, Left,
	      Coins, Gems?, Balance?, Actions = { Done: () -> (), Again: (n) -> (boolean, string?) } }
	      (audit 2026-11-14, round 6, client_ui_meta#32) Balance: the server's coins after the open, handed to the frame
	  :CloseFrame(instant?)   :FrameBack() -> boolean (true = the frame took Backspace / B)   :FrameDeny(text)
	  :IsFrameShown() -> boolean   :StepFrame(dt)   :UseFrame(binder?, shown?) (specs)
	  DevBridge "Frame" { CrateId, Count, Rarities?, Dupes?, Left?, Coins? } (a local results frame: no server, nothing
	  spent; needs the registered screen) and "FrameState".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)

local UIController = require(script.Parent.UIController)

local CrateFeed = require(script.CrateFeed)
local CrateLod = require(script.CrateLod)
local CrateOverlay = require(script.CrateOverlay)
local UiScreens = require(script.Parent.UiScreens)

-- (Lobby Minimal) looked up lazily: the kit, the style switch and the frame may arrive after this module
local function minimal(): boolean
	local ok, on = pcall(function(): boolean
		local Style = require(ReplicatedStorage.Shared.Config.MinimalStyle) :: any
		return Style.isMinimal() == true
	end)
	return ok and on == true
end

-- (crate VFX v2, 2026-10-12, reference/skin_crates/vfx_v2) the shows draw with the game's ink VFX (ProjectileRenderer's
-- ink API through Client.Crates.CrateInk) while the game runs. Rollback: INK_FX = false (the hand-made effects).
local INK_FX = true
local inkLookedUp = false
local inkEffects: any = nil
local function crateInk(): any
	if not INK_FX or not RunService:IsRunning() then
		return nil
	end
	if not inkLookedUp then
		inkLookedUp = true
		local ok, effects = pcall(function(): any
			local client = script.Parent.Parent
			local CrateInk = require(client.Crates.CrateInk) :: any
			local renderer = require(client.Rendering.ProjectileRenderer) :: any
			return CrateInk.fromRenderer(renderer)
		end)
		inkEffects = if ok then effects else nil
	end
	return inkEffects
end

local CrateController = {
	Name = "CrateController",
	Dependencies = { "UIController" } :: { string },
}

export type Env = {
	UserId: () -> number?,
	DisplayName: () -> string,
	InLobby: () -> boolean,
	Clock: () -> number,
	Camera: () -> Vector3?,
	Pedestal: () -> CFrame?, -- Workspace.InkLobbyStage.PedestalTop's frame
	Walker: (userId: number) -> BasePart?, -- a lobby walker's root
	Gui: () -> Instance?, -- the overlay's parent (PlayerGui)
	Hud: (text: string, seconds: number) -> (), -- the match HUD's notification pill
	Reduced: () -> boolean, -- reduced motion: no edge burst
	Folder: () -> Instance?, -- the shows' parts (nil = CrateShow's default Workspace.InkFx.Crates)
	CameraObject: () -> Camera?, -- the camera the opener's shake nudges
}

type Entry = {
	Id: string,
	Data: any,
	UserId: number?,
	IsOpener: boolean,
	Place: string,
	Position: Vector3?, -- for the LOD
	OriginCFrame: CFrame?, -- Pedestal
	StartAt: number,
	OpenAt: number,
	EndAt: number,
	Lod: CrateLod.Lod?,
	Handle: any,
	Failed: boolean,
	Suspended: boolean?, -- (Lobby Minimal C2) the opener's own show while their crate frame is up: not drawn
}

type PendingFeed = { Feed: CrateFeed.Feed, At: number }

CrateController.ChestHeight = 0.6 -- studs above a walker's root (root centre = feet + 3)
CrateController.PedestalChest = 3.2 -- studs above the pedestal top
CrateController.EndGrace = 0.5 -- seconds past a show's End before the controller drops it anyway
CrateController.PedestalCameraReach = 60 -- studs: a camera farther than this from the pedestal is not its shot
CrateController.CameraShake = true -- the opener's camera shake (handle:Shake, session.js shake); false = off
-- (audit 2026-11-14, round 6, client_ui_meta#31) LiveLod: the LOD reaches a running show. On: shows are played
-- with opts.LiveLod, so one that drifts past the Full radius or loses its Full slot stops drawing its heavy effects
-- (particles, globs, splats, glow, lights, ink, gun, koi spirits) for the rest of the show and the "3 Full at most"
-- budget holds. Off (default = before the audit): a show keeps the LOD it started with.
CrateController.LiveLod = false
-- (Lobby Minimal, 2026-10-29) the opener's 2-D layer: "Auto" = the crate frame (CrateOpenScreen) while the lobby style
-- is Minimal and the screen is registered, else the overlay; "Frame" / "Overlay" force one (rollback: "Overlay")
CrateController.OpenerUi = "Auto"
CrateController.FrameScreen = "CrateOpenScreen" -- its UiScreens name (StarterGui.UI.CrateOpenScreen)
CrateController.FrameWait = 10 -- s an open frame waits for its CrateShow before it says the items are saved

local log = Log.new("CrateController")

local entries: { [string]: Entry } = {}
local order: { string } = {} -- session ids, arrival order
local opens: { [number]: { OpenAt: number, EndAt: number } } = {} -- user id -> their latest opening (feed timing)
local pendingFeeds: { PendingFeed } = {}
local lastFeed: { Target: string, Text: string }? = nil
local overlay: CrateOverlay.Overlay? = nil
local connections: { RBXScriptConnection } = {}
local bridge: BindableFunction? = nil
local listening = false
local started = false
local nextLod = 0
local previews = 0
local warned: { [string]: boolean } = {}
local envOverride: { [string]: any } = {}
local showOverride: any = nil
local showModule: any = nil
local showLookedUp = false
local shakeLeft: CFrame? = nil -- the camera frame the last shake wrote
local shakeOffset = Vector3.zero
-- (Lobby Minimal) the crate frame
type FrameState = { Request: any, SessionId: string?, Begun: boolean, OpenedAt: number }
local frameBinder: any = nil
local frameOverride: any = nil -- specs: a stand-in binder
local frameOverrideShown = false
local frameGui: ScreenGui? = nil
local frame: FrameState? = nil
local feedToast: any = nil

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[Crates] " .. message)
	end
end

------------------------------------------------------------------------------------------------
-- Environment (the real one; specs and previews swap parts with :UseEnv)
------------------------------------------------------------------------------------------------

local function walkerRoot(userId: number): BasePart?
	local plate = Workspace:FindFirstChild(LobbyPlateConfig.FolderName)
	local walkers = if plate ~= nil then plate:FindFirstChild(LobbyPlateConfig.WalkersName) else nil
	local walker = if walkers ~= nil then walkers:FindFirstChild(tostring(userId)) else nil
	if walker == nil then
		return nil
	end
	if walker:IsA("BasePart") then
		return walker
	end
	local root = walker:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	if walker:IsA("Model") and walker.PrimaryPart ~= nil then
		return walker.PrimaryPart
	end
	return nil
end

local DEFAULT_ENV: Env = {
	UserId = function(): number?
		local player = Players.LocalPlayer
		return if player ~= nil then player.UserId else nil
	end,
	DisplayName = function(): string
		local player = Players.LocalPlayer
		return if player ~= nil then player.DisplayName else "Player"
	end,
	InLobby = function(): boolean
		local player = Players.LocalPlayer
		return player ~= nil and player:GetAttribute(Keys.PlayerAttributes.Deployed) ~= true
	end,
	Clock = function(): number
		return Workspace:GetServerTimeNow()
	end,
	Camera = function(): Vector3?
		local camera = Workspace.CurrentCamera
		return if camera ~= nil then camera.CFrame.Position else nil
	end,
	Pedestal = function(): CFrame?
		local stage = Workspace:FindFirstChild("InkLobbyStage")
		local top = if stage ~= nil then stage:FindFirstChild("PedestalTop") else nil
		return if top ~= nil and top:IsA("BasePart") then top.CFrame else nil
	end,
	Walker = walkerRoot,
	Gui = function(): Instance?
		local player = Players.LocalPlayer
		return if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	end,
	Hud = function(text: string, seconds: number)
		UIController:ShowCallout("Toast", { Text = text, Duration = seconds })
	end,
	Reduced = function(): boolean
		local ok, reduced = pcall(function(): boolean
			local UiFx = require(script.Parent.Parent.UI.UiFx) :: any
			return UiFx.IsReducedMotion() == true
		end)
		return ok and reduced == true
	end,
	Folder = function(): Instance?
		return nil
	end,
	CameraObject = function(): Camera?
		return Workspace.CurrentCamera
	end,
}

local env: Env = DEFAULT_ENV

local function rebuildEnv()
	local merged = table.clone(DEFAULT_ENV) :: any
	for key, value in envOverride do
		merged[key] = value
	end
	env = merged :: Env
end

local function showPresent(): boolean
	local folder = script.Parent.Parent:FindFirstChild("Crates")
	return folder ~= nil and folder:FindFirstChild("CrateShow") ~= nil
end

local function resolveShow(): any
	if showOverride ~= nil then
		return showOverride
	end
	if showLookedUp then
		return showModule
	end
	showLookedUp = true
	local client = script.Parent.Parent
	local folder = client:FindFirstChild("Crates")
	local module = if folder ~= nil then folder:FindFirstChild("CrateShow") else nil
	if module == nil or not module:IsA("ModuleScript") then
		warnOnce("NoShow", "Client.Crates.CrateShow is missing: crate openings are not drawn")
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" or type((result :: any).play) ~= "function" then
		warnOnce("BadShow", "Client.Crates.CrateShow did not load: " .. tostring(result))
		return nil
	end
	showModule = result
	return result
end

------------------------------------------------------------------------------------------------
-- Shows
------------------------------------------------------------------------------------------------

-- The pedestal opening's frame: at PedestalTop, facing (flat) toward the camera, else along the part's look.
function CrateController.pedestalFrame(top: CFrame, camera: Vector3?): CFrame
	local position = top.Position
	local forward = Vector3.new(top.LookVector.X, 0, top.LookVector.Z)
	if camera ~= nil then
		local toward = (camera :: Vector3) - position
		local flat = Vector3.new(toward.X, 0, toward.Z)
		if flat.Magnitude > 1 and toward.Magnitude <= CrateController.PedestalCameraReach then
			forward = flat
		end
	end
	if forward.Magnitude < 1e-3 then
		forward = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(position, position + forward.Unit)
end

local function bestOf(data: any): number
	local best = if type(data.Best) == "number" then data.Best else 1
	for _, item in data.Items do
		if type(item) == "table" then
			best = math.max(best, CrateConfig.tierOrder(item.Rarity))
		end
	end
	return math.clamp(math.floor(best), 1, #CrateConfig.Tiers)
end

local function validShow(data: any): (boolean, string)
	if type(data) ~= "table" then
		return false, "Invalid"
	end
	if type(data.SessionId) ~= "string" or data.SessionId == "" then
		return false, "Invalid"
	end
	if type(data.StartAt) ~= "number" or data.StartAt ~= data.StartAt then
		return false, "Invalid"
	end
	if type(data.Items) ~= "table" or #data.Items < 1 or #data.Items > CrateConfig.MaxOpen then
		return false, "Invalid"
	end
	if data.Place ~= "Plate" and data.Place ~= "Pedestal" then
		return false, "Invalid"
	end
	if data.Place == "Plate" and typeof(data.Origin) ~= "Vector3" then
		return false, "Invalid"
	end
	return true, "Ok"
end

local function getOverlay(): CrateOverlay.Overlay?
	local current = overlay
	if current ~= nil and current.Gui.Parent ~= nil then
		return current
	end
	local parent = env.Gui()
	if parent == nil then
		return nil
	end
	local ok, result = pcall(CrateOverlay.new, parent, {
		Reduced = function(): boolean
			return env.Reduced()
		end,
	})
	if not ok then
		warnOnce("Overlay", "could not build the crate overlay: " .. tostring(result))
		return nil
	end
	overlay = result
	return result
end

local function openerPosition(entry: Entry): Vector3?
	local userId = entry.UserId
	if userId ~= nil then
		local root = env.Walker(userId)
		if root ~= nil then
			return root.Position + Vector3.new(0, CrateController.ChestHeight, 0)
		end
	end
	if entry.OriginCFrame ~= nil then
		return (entry.OriginCFrame :: CFrame).Position + Vector3.new(0, CrateController.PedestalChest, 0)
	end
	if typeof(entry.Data.Origin) == "Vector3" then
		return entry.Data.Origin + Vector3.new(0, 3.6, 0)
	end
	return nil
end

local function stopHandle(entry: Entry)
	local handle = entry.Handle
	entry.Handle = nil
	if handle ~= nil and type(handle.Stop) == "function" then
		local ok, err = pcall(handle.Stop, handle)
		if not ok then
			warnOnce("Stop", "a crate show failed to stop: " .. tostring(err))
		end
	end
end

local function startHandle(entry: Entry)
	if entry.Failed or entry.Handle ~= nil or entry.Lod == nil then
		return
	end
	local Show = resolveShow()
	if Show == nil then
		entry.Failed = true
		return
	end
	local ok, handle = pcall(Show.play, entry.Data, {
		Folder = env.Folder(),
		IsOpener = entry.IsOpener,
		Lod = entry.Lod,
		OriginCFrame = entry.OriginCFrame,
		Clock = env.Clock,
		Effects = crateInk(), -- (crate VFX v2)
		LiveLod = CrateController.LiveLod == true, -- (audit 2026-11-14, round 6, client_ui_meta#31) CrateShow's SetLod
		OpenerPosition = function(): Vector3?
			return openerPosition(entry)
		end,
	})
	if not ok or handle == nil then
		entry.Failed = true
		warnOnce("Play", "a crate show failed to start: " .. tostring(handle))
		return
	end
	entry.Handle = handle
end

local function removeEntry(id: string)
	local entry = entries[id]
	if entry == nil then
		return
	end
	stopHandle(entry)
	entries[id] = nil
	local index = table.find(order, id)
	if index ~= nil then
		table.remove(order, index)
	end
end

local function evaluateLod()
	if #order == 0 then
		return
	end
	local list: { CrateLod.Entry } = {}
	for _, id in order do
		local entry = entries[id]
		if not entry.Suspended then
			table.insert(list, { Id = id, Position = entry.Position, IsOpener = entry.IsOpener, Current = entry.Lod })
		end
	end
	local chosen = CrateLod.choose(list, env.Camera())
	for _, id in order do
		local entry = entries[id]
		local lod = if entry.Suspended then nil else chosen[id]
		if lod == nil then
			if entry.Handle ~= nil then
				stopHandle(entry)
			end
			entry.Lod = nil
		elseif entry.Handle == nil then
			entry.Lod = lod
			startHandle(entry)
		elseif entry.Lod ~= lod then
			local handle = entry.Handle
			if type(handle.SetLod) == "function" then
				local ok, took = pcall(handle.SetLod, handle, lod)
				if ok and took ~= false then -- (audit 2026-11-14, round 6, client_ui_meta#31) false: it can't (Lite stays Lite)
					entry.Lod = lod
				end
			end
		end
	end
end

function CrateController:HandleShow(data: any, preview: { AsGuest: boolean? }?): (boolean, string)
	local valid, why = validShow(data)
	if not valid then
		return false, why
	end
	local items = data.Items
	local best = bestOf(data)
	local times = CrateMath.times(#items, best, data.CrateId) -- (lead, Koi Crate 2026-10-12) per-crate timings
	local startAt = data.StartAt :: number
	local userId: number? = if type(data.UserId) == "number" then data.UserId else nil
	if userId ~= nil then
		opens[userId :: number] = { OpenAt = startAt + times.Open, EndAt = startAt + times.End }
	end
	if not env.InLobby() then
		return false, "Deployed"
	end
	local localId = env.UserId()
	local isOpener = userId ~= nil and userId == localId and not (preview ~= nil and preview.AsGuest == true)
	if data.Place == "Pedestal" and not isOpener then
		return false, "NotOpener"
	end
	if entries[data.SessionId] ~= nil then
		return false, "Duplicate"
	end
	local now = env.Clock()
	if now >= startAt + times.End then
		return false, "Over"
	end
	local origin: CFrame? = nil
	local position: Vector3? = if typeof(data.Origin) == "Vector3" then data.Origin else nil
	if data.Place == "Pedestal" then
		local top = env.Pedestal()
		if top == nil then
			return false, "NoPedestal"
		end
		origin = CrateController.pedestalFrame(top :: CFrame, env.Camera())
		position = (origin :: CFrame).Position
	end
	local entry: Entry = {
		Id = data.SessionId,
		Data = data,
		UserId = userId,
		IsOpener = isOpener,
		Place = data.Place,
		Position = position,
		OriginCFrame = origin,
		StartAt = startAt,
		OpenAt = startAt + times.Open,
		EndAt = startAt + times.End,
		Lod = nil,
		Handle = nil,
		Failed = false,
	}
	entries[entry.Id] = entry
	table.insert(order, entry.Id)
	if isOpener then
		local layer = getOverlay()
		if layer ~= nil then
			layer:Begin(data, times)
		end
		CrateController:_FrameTakes(entry) -- (Lobby Minimal) a crate frame waiting for this session shows it
	end
	evaluateLod()
	return true, if entry.Handle ~= nil then "Playing" elseif entry.Failed then "NoShow" else "Waiting"
end

-- The opener's camera shake: added on top of whatever the lobby camera wrote this frame (LobbyWalk / LobbyView
-- write their shot every frame from their own state); the previous offset comes back out first when nobody moved the
-- camera since, so it never piles up.
local function applyShake(offset: Vector3)
	local camera = env.CameraObject()
	if camera == nil then
		shakeLeft = nil
		shakeOffset = Vector3.zero
		return
	end
	local frame = camera.CFrame
	if shakeLeft ~= nil and frame == shakeLeft then
		frame -= shakeOffset
	end
	shakeLeft = nil
	shakeOffset = Vector3.zero
	if offset.Magnitude > 1e-4 and offset.Magnitude < 3 then
		local moved = frame + offset
		camera.CFrame = moved
		shakeLeft = moved
		shakeOffset = offset
	elseif frame ~= camera.CFrame then
		camera.CFrame = frame
	end
end

function CrateController:StopAll()
	for _, id in table.clone(order) do
		removeEntry(id)
	end
	table.clear(order)
	if shakeLeft ~= nil then
		applyShake(Vector3.zero)
	end
	if overlay ~= nil then
		(overlay :: CrateOverlay.Overlay):Clear()
	end
end

------------------------------------------------------------------------------------------------
-- Feed
------------------------------------------------------------------------------------------------

function CrateController:HandleFeed(payload: any): (boolean, string)
	local feed = CrateFeed.parse(payload)
	if feed == nil then
		return false, "Invalid"
	end
	local now = env.Clock()
	local known = if feed.UserId ~= nil then opens[feed.UserId :: number] else nil
	local openAt = if known ~= nil and known.EndAt > now - 1 then known.OpenAt else nil
	local plan = CrateFeed.plan(feed, { InLobby = env.InLobby(), LocalUserId = env.UserId(), OpenAt = openAt, Now = now })
	if #pendingFeeds >= CrateFeed.MaxQueue * 2 then
		table.remove(pendingFeeds, 1)
	end
	table.insert(pendingFeeds, { Feed = feed, At = plan.At })
	table.sort(pendingFeeds, function(a: PendingFeed, b: PendingFeed): boolean
		return a.At < b.At
	end)
	return true, plan.Target
end

local function deliverFeeds(now: number, inLobby: boolean)
	while pendingFeeds[1] ~= nil and pendingFeeds[1].At <= now do
		local item = table.remove(pendingFeeds, 1) :: PendingFeed
		local target = CrateFeed.target(item.Feed, inLobby, env.UserId())
		lastFeed = { Target = target, Text = item.Feed.Text }
		if target == "Lobby" then
			-- (the kit toast switches with the frame: Minimal style + the registered CrateOpenScreen, i.e. after the swap)
			local toast = if minimal() and CrateController:_FrameScreenUp() then CrateController:_FeedToast() else nil
			if toast ~= nil then
				toast:Show(item.Feed.Text, item.Feed.Rarity) -- (Lobby Minimal C13) the kit toast
			else
				local layer = getOverlay()
				if layer ~= nil then
					layer:Feed(item.Feed, now)
				end
			end
		elseif target == "Hud" then
			local ok, err = pcall(env.Hud, item.Feed.Text, CrateFeed.HudHold)
			if not ok then
				warnOnce("Hud", "the HUD pill failed: " .. tostring(err))
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- The frame step
------------------------------------------------------------------------------------------------

function CrateController:Step(now: number?)
	local t = if now ~= nil then now else env.Clock()
	local inLobby = env.InLobby()
	if not inLobby and (#order > 0 or (overlay ~= nil and (overlay :: CrateOverlay.Overlay):IsBusy(t))) then
		self:StopAll()
	end
	if not inLobby and frame ~= nil then
		self:CloseFrame(true) -- (Lobby Minimal) deployed / on a match trip: the frame goes with the lobby
	end
	for i = #order, 1, -1 do
		local id = order[i]
		local entry = entries[id]
		local handle = entry.Handle
		local done = t >= entry.EndAt + CrateController.EndGrace
		if handle ~= nil and not done then
			local ok, err = pcall(handle.Step, handle, t)
			if not ok then
				warnOnce("Step", "a crate show step failed: " .. tostring(err))
				entry.Failed = true
				stopHandle(entry)
			elseif type(handle.IsDone) == "function" and t >= entry.EndAt then
				local finished, value = pcall(handle.IsDone, handle)
				done = finished and value == true
			end
		end
		if done then
			removeEntry(id)
		end
	end
	if CrateController.CameraShake then
		local offset = Vector3.zero
		if inLobby and not env.Reduced() then
			for _, id in order do
				local entry = entries[id]
				local handle = entry.Handle
				if entry.IsOpener and handle ~= nil and type(handle.Shake) == "function" then
					local ok, value = pcall(handle.Shake, handle, t)
					if ok and typeof(value) == "Vector3" and value == value then
						offset += value
					end
				end
			end
		end
		if offset ~= Vector3.zero or shakeLeft ~= nil then
			applyShake(offset)
		end
	end
	if t >= nextLod then
		nextLod = t + CrateLod.Interval
		evaluateLod()
		for userId, info in opens do
			if t > info.EndAt + 30 then
				opens[userId] = nil
			end
		end
	end
	deliverFeeds(t, inLobby)
	if overlay ~= nil then
		local ok, err = pcall((overlay :: CrateOverlay.Overlay).Step, overlay :: CrateOverlay.Overlay, t)
		if not ok then
			warnOnce("OverlayStep", "the crate overlay step failed: " .. tostring(err))
		end
	end
end

------------------------------------------------------------------------------------------------
-- Studio previews
------------------------------------------------------------------------------------------------

local function rollTier(crateId: string, rng: Random): string
	local roll = rng:NextNumber() * 100
	local odds = CrateConfig.oddsOf(crateId)
	for _, row in odds do
		roll -= row.Percent
		if roll <= 0 then
			return row.Tier
		end
	end
	return if odds[1] ~= nil then odds[1].Tier else "Common"
end

-- A local fake CrateShow payload (CONTRACT §3 shape) in front of the local walker, else on the pedestal.
function CrateController.previewPayload(args: any): (any, string?)
	local options = if type(args) == "table" then args else {}
	local crateId = if type(options.CrateId) == "string" then options.CrateId else "StreetPaint"
	if not CrateConfig.IsCrate(crateId) then
		return nil, "unknown crate " .. tostring(crateId)
	end
	local count = math.clamp(math.floor(tonumber(options.Count) or 1), 1, CrateConfig.MaxOpen)
	local rng = Random.new()
	previews += 1
	local localId = env.UserId() or 0
	local asGuest = options.AsGuest == true
	local userId = if asGuest then -1000 - previews else localId
	local root = env.Walker(localId)
	local place = if root ~= nil then "Plate" else "Pedestal"
	local origin: Vector3? = nil
	local yaw = 0
	if root ~= nil then
		local walker = LobbyPlateConfig.Walker
		origin = root.Position - Vector3.new(0, walker.RootSize.Y / 2 + walker.HipHeight, 0)
		local look = root.CFrame.LookVector
		yaw = math.atan2(-look.X, -look.Z)
	end
	local basis = CFrame.fromOrientation(0, yaw, 0)
	local layout = CrateMath.layout(count, crateId)
	local drops = CrateMath.dropOrder(count, crateId)
	local rarities = if type(options.Rarities) == "table" then options.Rarities else {}
	local items = {}
	local best, refund = 1, 0
	for k = 1, count do
		local slot = drops[k]
		local tier = if type(rarities[k]) == "string" then rarities[k] else rollTier(crateId, rng)
		local pool = CrateConfig.skinsOf(crateId, tier)
		if #pool == 0 then
			pool = CrateConfig.skinsOf(crateId, "Legendary") -- e.g. "Mythic": no such skin yet, test the tier anyway
		end
		if #pool == 0 then
			pool = CrateConfig.ById[crateId].Skins :: any
		end
		local skin = pool[rng:NextInteger(1, #pool)]
		local dupe = options.Dupes == true and k % 3 == 0
		local amount = if dupe then CrateConfig.refundOf(crateId) else 0
		local offset = layout[slot]
		items[k] = {
			Slot = slot,
			SkinId = skin.SkinId,
			ItemId = skin.ItemId,
			Rarity = tier,
			Pos = if origin ~= nil then (origin :: Vector3) + basis.RightVector * offset.X + basis.LookVector * offset.Z else nil,
			Seed = rng:NextInteger(1, 2 ^ 30),
			Dupe = dupe,
			Refund = amount,
		}
		best = math.max(best, CrateConfig.tierOrder(tier))
		refund += amount
	end
	return {
		SessionId = "Preview" .. previews,
		UserId = userId,
		DisplayName = if asGuest then "Guest" .. previews else env.DisplayName(),
		CrateId = crateId,
		StartAt = env.Clock() + CrateConfig.Timing.StartDelay,
		Place = place,
		Origin = origin,
		Yaw = yaw,
		Best = best,
		Refund = refund,
		Items = items,
	},
		nil
end

local function preview(args: any): { [string]: any }
	local data, problem = CrateController.previewPayload(args)
	if data == nil then
		return { Ok = false, Reason = problem }
	end
	local asGuest = type(args) == "table" and args.AsGuest == true
	local played, reason = CrateController:HandleShow(data, { AsGuest = asGuest })
	local feedTarget: string? = nil
	if played and data.Best >= CrateConfig.FeedTier then
		local top = data.Items[1]
		for _, item in data.Items do
			if CrateConfig.tierOrder(item.Rarity) > CrateConfig.tierOrder(top.Rarity) then
				top = item
			end
		end
		local skin = CrateConfig.SkinById[top.SkinId]
		local _, target = CrateController:HandleFeed({
			Kind = "CrateFeed",
			Text = data.DisplayName .. " unboxed " .. CrateFeed.gunName(top.ItemId) .. " | " .. (if skin ~= nil then skin.Name else top.SkinId),
			Data = { UserId = data.UserId, SkinId = top.SkinId, Rarity = top.Rarity, CrateId = data.CrateId },
		})
		feedTarget = target
	end
	return { Ok = played, Reason = reason, SessionId = data.SessionId, Place = data.Place, Best = data.Best, Feed = feedTarget }
end

local function installDevBridge()
	if not RunService:IsStudio() or not RunService:IsRunning() then
		return
	end
	local existing = script:FindFirstChild("DevBridge")
	if existing ~= nil then
		existing:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevBridge"
	bindable.OnInvoke = function(command: any, argument: any): any
		if command == "Preview" then
			local result = preview(argument)
			result.State = CrateController:Inspect()
			return result
		elseif command == "Stop" then
			CrateController:StopAll()
		elseif command == "Frame" then
			return CrateController:_PreviewFrame(argument)
		elseif command == "FrameState" then
			return CrateController:InspectFrame()
		elseif command ~= "State" then
			error("CrateController DevBridge: unknown command " .. tostring(command), 0)
		end
		return CrateController:Inspect()
	end
	bindable.Parent = script
	bridge = bindable
end

------------------------------------------------------------------------------------------------
-- Lifecycle and public API
------------------------------------------------------------------------------------------------

local function onNotify(payload: any)
	if type(payload) ~= "table" then
		return
	end
	if payload.Kind == "CrateShow" then
		CrateController:HandleShow(payload.Data)
	elseif payload.Kind == "CrateFeed" then
		CrateController:HandleFeed(payload)
	end
end

function CrateController:Init()
	if listening then
		return
	end
	listening = true
	local ok, connection = pcall(Net.Client.On, "Notify", onNotify)
	if ok then
		table.insert(connections, connection)
	else
		log:Warn("cannot listen to Notify: %s", tostring(connection))
	end
end

function CrateController:Start()
	if started then
		return
	end
	started = true
	if Players.LocalPlayer ~= nil and RunService:IsRunning() then
		table.insert(connections, RunService.PreRender:Connect(function(dt: number)
			CrateController:Step()
			CrateController:StepFrame(dt) -- (Lobby Minimal) the crate frame and the feed toast
		end))
		-- (Lobby Minimal) the frame's screen went (the Inventory took the Menu layer back, a deploy): its pieces go too
		table.insert(connections, UiScreens.Hidden:Connect(function(name: string)
			if name == CrateController.FrameScreen and frame == nil and frameBinder ~= nil then
				pcall(frameBinder.Reset, frameBinder)
			end
		end))
	end
	installDevBridge()
end

-- Specs: everything back to the start.
function CrateController:Stop()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	self:StopAll()
	if overlay ~= nil then
		(overlay :: CrateOverlay.Overlay):Destroy()
		overlay = nil
	end
	if bridge ~= nil then
		(bridge :: BindableFunction):Destroy()
		bridge = nil
	end
	table.clear(entries)
	table.clear(order)
	table.clear(opens)
	table.clear(pendingFeeds)
	table.clear(warned)
	lastFeed = nil
	nextLod = 0
	listening = false
	started = false
	shakeLeft = nil
	shakeOffset = Vector3.zero
	CrateController:_ResetFrame()
	envOverride = {}
	showOverride = nil
	showModule = nil
	showLookedUp = false
	rebuildEnv()
end

-- Specs / previews: replace parts of the environment (nil = the real one again).
function CrateController:UseEnv(partial: { [string]: any }?)
	envOverride = if partial ~= nil then table.clone(partial) else {}
	rebuildEnv()
end

-- Specs: a stand-in for Client.Crates.CrateShow (nil = the real module).
function CrateController:UseShow(module: any)
	showOverride = module
end

function CrateController:GetOverlay(): CrateOverlay.Overlay?
	return overlay
end

function CrateController:Inspect(): { [string]: any }
	local shows = {}
	for _, id in order do
		local entry = entries[id]
		local state: any = nil
		local handle = entry.Handle
		if handle ~= nil and type(handle.GetState) == "function" then
			local ok, value = pcall(handle.GetState, handle)
			state = if ok then value else nil
		end
		table.insert(shows, {
			SessionId = id,
			UserId = entry.UserId,
			Place = entry.Place,
			IsOpener = entry.IsOpener,
			Lod = entry.Lod,
			Playing = handle ~= nil,
			Failed = entry.Failed,
			State = state,
		})
	end
	return {
		Started = started,
		InLobby = env.InLobby(),
		Shows = shows,
		PendingFeeds = #pendingFeeds,
		LastFeed = lastFeed,
		ShowModule = showOverride ~= nil or showModule ~= nil or showPresent(),
		Overlay = if overlay ~= nil then (overlay :: CrateOverlay.Overlay):Inspect() else nil,
		Frame = CrateController:InspectFrame(),
	}
end

------------------------------------------------------------------------------------------------
-- (Lobby Minimal, lm-crates 2026-10-29) the opener's crate frame (C1, C2, C9, C10, C16) and the feed toast (C13)
------------------------------------------------------------------------------------------------

local function frameModule(): any
	local module = script:FindFirstChild("CrateOpenScreen")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warnOnce("FrameModule", "CrateController.CrateOpenScreen did not load: " .. tostring(result))
		return nil
	end
	return result
end

local function frameRegistered(): ScreenGui?
	local ok, gui = pcall(UiScreens.Get, UiScreens, CrateController.FrameScreen)
	return if ok and typeof(gui) == "Instance" and gui:IsA("ScreenGui") then gui else nil
end

-- the frame's binder (bound once per gui; specs: the stand-in)
local function frameBinderNow(): any
	if frameOverride ~= nil then
		return frameOverride
	end
	local gui = frameRegistered()
	if gui == nil then
		return nil
	end
	if frameBinder ~= nil and frameGui == gui then
		return frameBinder
	end
	local Screen = frameModule()
	if Screen == nil or type(Screen.bind) ~= "function" or Screen.design(gui) == nil then
		return nil
	end
	if frameBinder ~= nil then
		pcall(frameBinder.Destroy, frameBinder)
	end
	local ok, result = pcall(Screen.bind, gui, {
		Done = function()
			local current = frame
			local request = if current ~= nil then current.Request else nil
			CrateController:CloseFrame(false)
			local actions = if request ~= nil then request.Actions else nil
			if type(actions) == "table" and type(actions.Done) == "function" then
				local ok, err = pcall(actions.Done)
				if not ok then
					warnOnce("FrameDone", "the crate frame's Done failed: " .. tostring(err))
				end
			end
			-- nobody took the screen over (the Inventory didn't come back): it goes, reset (no blur left behind)
			local okShown, up = pcall(UiScreens.IsShown, UiScreens, CrateController.FrameScreen)
			if okShown and up == true and frame == nil then
				pcall(UiScreens.Hide, UiScreens, CrateController.FrameScreen, { Transition = "None", Sound = false })
			end
		end,
		Again = function(n: number): (boolean, string?)
			local current = frame
			local actions = if current ~= nil then current.Request.Actions else nil
			if type(actions) ~= "table" or type(actions.Again) ~= "function" then
				return false, "Opening crates isn't ready yet"
			end
			return actions.Again(n)
		end,
	})
	if not ok or result == nil then
		warnOnce("FrameBind", "could not bind the crate frame: " .. tostring(result))
		return nil
	end
	frameBinder = result
	frameGui = gui
	return result
end

local function frameCall(method: string, ...: any): any
	local binder = frameBinderNow()
	if binder == nil or type(binder[method]) ~= "function" then
		return nil
	end
	local ok, result = pcall(binder[method], binder, ...)
	if not ok then
		warnOnce("Frame" .. method, "crate frame :" .. method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end

function CrateController:FrameAvailable(): boolean
	local mode = CrateController.OpenerUi
	if mode == "Overlay" then
		return false
	end
	if frameOverride ~= nil then
		return true
	end
	if mode ~= "Frame" and not minimal() then
		return false
	end
	return frameRegistered() ~= nil and frameBinderNow() ~= nil
end

function CrateController:_FrameScreenUp(): boolean
	return CrateController.OpenerUi ~= "Overlay" and frameRegistered() ~= nil
end

function CrateController:IsFrameShown(): boolean
	return frame ~= nil
end

-- the opener's own show while the frame is up: not drawn (C2); the overlay's opening is cleared
local function suspend(entry: Entry)
	if entry.Suspended then
		return
	end
	entry.Suspended = true
	stopHandle(entry)
	entry.Lod = nil
	if overlay ~= nil then
		pcall((overlay :: any).ClearOpening, overlay)
	end
end

local function resumeAll()
	local any = false
	for _, id in order do
		local entry = entries[id]
		if entry.Suspended then
			entry.Suspended = false
			any = true
		end
	end
	if any then
		evaluateLod() -- started again from now - StartAt (the late-start path)
	end
end

local function infoFor(request: any, data: any): any
	return {
		Data = data,
		CrateId = request.CrateId,
		Left = request.Left,
		Coins = request.Coins,
		Gems = request.Gems,
		Balance = request.Balance, -- (audit 2026-11-14, round 6, client_ui_meta#32) nil = not in the server's answer
	}
end

-- InventoryController's CrateResult Ok (or "Open again" from the frame). Returns false when there is no frame (the
-- caller keeps the old hand-off).
function CrateController:OpenFrame(request: any): boolean
	if type(request) ~= "table" or not self:FrameAvailable() then
		return false
	end
	local binder = frameBinderNow()
	if binder == nil then
		return false
	end
	local wasShown = frame ~= nil
	frame = {
		Request = request,
		SessionId = if type(request.SessionId) == "string" then request.SessionId else nil,
		Begun = false,
		OpenedAt = env.Clock(),
	}
	if not wasShown then
		if frameOverride ~= nil then
			frameOverrideShown = true
		else
			local ok, shown = pcall(UiScreens.Show, UiScreens, CrateController.FrameScreen, { Wipe = false, Sound = false })
			if not ok or shown == false then
				warnOnce("FrameShow", "the crate frame did not show: " .. tostring(shown))
				frame = nil
				return false
			end
		end
	end
	-- its CrateShow is usually here already (the server broadcasts before it answers)
	local entry: Entry? = nil
	if frame.SessionId ~= nil then
		entry = entries[frame.SessionId :: string]
	end
	if entry == nil then
		local localId = env.UserId()
		for i = #order, 1, -1 do
			local e = entries[order[i]]
			if e.IsOpener and e.UserId == localId and e.Data.CrateId == request.CrateId and #e.Data.Items == request.Count and not e.Suspended then
				entry = e
				break
			end
		end
	end
	if entry ~= nil then
		self:_FrameTakes(entry :: Entry)
	elseif type(request.Data) == "table" then
		frame.Begun = true
		frameCall("Begin", infoFor(request, request.Data))
	else
		frameCall("Wait", { CrateId = request.CrateId, Count = request.Count, Left = request.Left, Coins = request.Coins, Gems = request.Gems })
	end
	return true
end

-- a CrateShow of the local player's that the open frame is waiting for: suspended, and the frame begins on it
function CrateController:_FrameTakes(entry: Entry)
	local current = frame
	if current == nil or current.Begun or not entry.IsOpener then
		return
	end
	local request = current.Request
	local matches = if current.SessionId ~= nil
		then entry.Id == current.SessionId
		else entry.Data.CrateId == request.CrateId and #entry.Data.Items == request.Count
	if not matches then
		return
	end
	current.SessionId = entry.Id
	current.Begun = true
	suspend(entry)
	frameCall("Begin", infoFor(request, entry.Data))
end

-- the frame goes (Done, a deploy). instant = no K2 (it's going with the lobby)
function CrateController:CloseFrame(instant: boolean?)
	if frame == nil then
		return
	end
	frame = nil
	resumeAll()
	if instant then
		frameCall("Reset")
		if frameOverride ~= nil then
			frameOverrideShown = false
		else
			pcall(UiScreens.Hide, UiScreens, CrateController.FrameScreen, { Transition = "None", Sound = false })
		end
	end
end

-- Backspace / B / Esc-style Back while the frame is up (InventoryController:CloseCard asks first)
function CrateController:FrameBack(): boolean
	if frame == nil then
		return false
	end
	frameCall("Back") -- skip / Done; while it closes (K2) the press is swallowed too (never the lobby's Back)
	return true
end

function CrateController:FrameDeny(text: string?)
	if frame ~= nil then
		frameCall("Deny", text)
	end
end

function CrateController:StepFrame(dt: number)
	local d = if type(dt) == "number" and dt == dt then dt else 0
	if frame ~= nil or (frameBinder ~= nil and frameCall("IsBusy") == true) then
		frameCall("Step", d)
	end
	local current = frame
	if current ~= nil and not current.Begun and env.Clock() > current.OpenedAt + CrateController.FrameWait then
		current.Begun = true -- the binder's own Wait shows the "saved" note
	end
	if feedToast ~= nil then
		pcall(feedToast.Step, feedToast, d)
	end
end

function CrateController:_FeedToast(): any
	if feedToast ~= nil and feedToast.Gui.Parent ~= nil then
		return feedToast
	end
	local parent = env.Gui()
	local module = script:FindFirstChild("CrateFeedToast")
	if parent == nil or module == nil then
		return nil
	end
	local ok, result = pcall(function(): any
		return (require(module) :: any).new(parent)
	end)
	if not ok then
		warnOnce("FeedToast", "the minimal feed toast failed: " .. tostring(result))
		return nil
	end
	feedToast = result
	return result
end

function CrateController:_ResetFrame()
	frame = nil
	if frameBinder ~= nil then
		pcall(frameBinder.Destroy, frameBinder)
	end
	frameBinder = nil
	frameGui = nil
	frameOverride = nil
	frameOverrideShown = false
	if feedToast ~= nil then
		pcall(feedToast.Destroy, feedToast)
		feedToast = nil
	end
end

-- a local results frame (Studio DevBridge "Frame"): CrateController.previewPayload's items, nothing spent
function CrateController:_PreviewFrame(args: any): { [string]: any }
	local options = if type(args) == "table" then args else {}
	local data, problem = CrateController.previewPayload(options)
	if data == nil then
		return { Ok = false, Reason = problem }
	end
	local ok = self:OpenFrame({
		CrateId = data.CrateId,
		Count = #data.Items,
		Left = tonumber(options.Left) or 0,
		Coins = tonumber(options.Coins) or 0,
		Data = data,
		Actions = {
			Done = function()
				pcall(UiScreens.Hide, UiScreens, CrateController.FrameScreen, { Transition = "None", Sound = false })
			end,
			Again = function(_: number): (boolean, string?)
				return false, "Preview: nothing to open"
			end,
		},
	})
	return { Ok = ok, Frame = self:InspectFrame() }
end

-- Specs: a stand-in frame binder (nil = the real one again); shown = as if UiScreens showed it.
function CrateController:UseFrame(binder: any)
	frameOverride = binder
	frameOverrideShown = false
end

function CrateController:InspectFrame(): { [string]: any }
	local current = frame
	return {
		OpenerUi = CrateController.OpenerUi,
		Minimal = minimal(),
		Registered = frameRegistered() ~= nil,
		Shown = current ~= nil,
		StandIn = frameOverride ~= nil,
		StandInShown = frameOverrideShown,
		SessionId = if current ~= nil then current.SessionId else nil,
		Begun = if current ~= nil then current.Begun else nil,
		Suspended = (function(): number
			local n = 0
			for _, id in order do
				if entries[id].Suspended then
					n += 1
				end
			end
			return n
		end)(),
		Binder = if frameBinder ~= nil or frameOverride ~= nil then frameCall("Inspect") else nil,
		Feed = if feedToast ~= nil then feedToast:Inspect() else nil,
	}
end

return CrateController
