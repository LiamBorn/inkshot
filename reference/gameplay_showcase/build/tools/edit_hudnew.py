"""2026-11-09 GameplayShowcase: GameplayHUDNew binds the Server Status row (child module ServerStatus) when the template has
Screen.ServerStatus, and then hides the old bottom version line. pull/GameplayHUDNew.lua -> code/GameplayHUDNew.lua"""
import sys; sys.path.insert(0, __file__.rsplit("/", 1)[0])
from hunks_lib import apply
HUNKS = [
("""local HudKeycaps: any = optional(script.Parent.Parent:FindFirstChild("HudKeycaps"))
""", """local HudKeycaps: any = optional(script.Parent.Parent:FindFirstChild("HudKeycaps"))
-- (2026-11-09, GameplayShowcase; reference/gameplay_showcase/build/CHANGES.md) the Figma Server Status row's binder (a child
-- module), bound on a template with Screen.ServerStatus: it replaces the bottom version line
local ServerStatus: any = optional(script:FindFirstChild("ServerStatus"))
"""),
("""	_version: GuiObject?,
""", """	_version: GuiObject?,
	_status: any?, -- (2026-11-09) the Server Status row; nil: the bottom version line
"""),
("""		_version = Ui.gui(root, "Version"),
""", """		_version = Ui.gui(root, "Version"),
		_status = nil,
"""),
("""	-- the version line's country (async; the line shows without it until it arrives)
""", """	-- (2026-11-09, GameplayShowcase) the Server Status row takes over from the bottom version line
	local statusRoot = Ui.gui(root, "ServerStatus")
	if statusRoot ~= nil and ServerStatus ~= nil then
		local ok, status = pcall(ServerStatus.new, {
			Root = statusRoot,
			Motion = options.Motion,
			Country = function(): string?
				return self._country
			end,
		})
		if ok then
			self._status = status
			if self._version ~= nil then
				(self._version :: GuiObject).Visible = false
				self._version = nil
			end
		else
			warn("[GameplayHUDNew] ServerStatus: " .. tostring(status))
		end
	end
	-- the version line's country (async; the line shows without it until it arrives)
"""),
("""local function stepVersion(self: GameplayHUDNew, now: number)
	local version = self._version
""", """local function stepVersion(self: GameplayHUDNew, now: number, frame: FrameInfo)
	if self._status ~= nil then -- (2026-11-09) the Server Status row
		self._status:Step(frame)
		return
	end
	local version = self._version
"""),
("""	for _, part in { self._player, self._slotsFrame, self._abilitiesFrame, self._version, self._killFeed } :: { any } do
""", """	for _, part in { self._player, self._slotsFrame, self._abilitiesFrame, self._version, self._killFeed, if self._status ~= nil then self._status:Frame() else nil } :: { any } do
"""),
("""		{ "version", function() stepVersion(self, now) end },
""", """		{ "version", function() stepVersion(self, now, frame) end },
"""),
("""	out.Device = self._device
""", """	out.Device = self._device
	out.ServerStatus = if self._status ~= nil then self._status:Inspect() else nil -- (2026-11-09)
"""),
]
apply("GameplayHUDNew.lua", HUNKS)
