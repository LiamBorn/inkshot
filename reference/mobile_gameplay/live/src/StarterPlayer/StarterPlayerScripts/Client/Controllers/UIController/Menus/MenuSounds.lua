--!strict
--[[
	MenuSounds — the menus' UI ticks (select, back, toggle, adjust, error, start), played 2D from a
	small pool under the menu's status ScreenGui through one SoundGroup whose volume is
	MasterVolume x SfxVolume, updated live from SettingsController. Uses Roblox's built-in
	rbxasset://sounds/volume_slider.ogg at different pitches (no uploaded assets). Game audio is
	AudioController's (Chat 19); this only covers menu feedback.
]]

local Create = require(script.Parent.Parent.UI.Create)

local SOUND_ID = "rbxasset://sounds/volume_slider.ogg"
local POOL_SIZE = 4

type Cue = { Speed: number, Volume: number }

local CUES: { [string]: Cue } = {
	Select = { Speed = 1.0, Volume = 0.9 },
	Back = { Speed = 0.82, Volume = 0.85 },
	Toggle = { Speed = 1.15, Volume = 0.8 },
	Tick = { Speed = 1.3, Volume = 0.5 },
	Error = { Speed = 0.62, Volume = 0.9 },
	Start = { Speed = 1.35, Volume = 1 },
}

export type MenuSounds = {
	Group: SoundGroup,
	Play: (self: MenuSounds, cue: string) -> (),
	SetVolume: (self: MenuSounds, master: number, sfx: number) -> (),
	GetVolume: (self: MenuSounds) -> number,
	Destroy: (self: MenuSounds) -> (),
	_pool: { Sound },
	_next: number,
}

local MenuSounds = {}

function MenuSounds.new(parent: Instance): MenuSounds
	local group: SoundGroup = Create.new("SoundGroup", { Name = "InkMenuSfx", Volume = 0.68, Parent = parent })
	local pool: { Sound } = {}
	for index = 1, POOL_SIZE do
		table.insert(pool, Create.new("Sound", {
			Name = "MenuCue" .. index,
			SoundId = SOUND_ID,
			SoundGroup = group,
			Volume = 1,
			Parent = group,
		}) :: Sound)
	end
	local self: MenuSounds = {
		Group = group,
		Play = function(self: MenuSounds, cue: string)
			local spec = CUES[cue]
			if spec == nil or self.Group.Volume <= 0 then
				return
			end
			local sound = self._pool[self._next]
			self._next = (self._next % #self._pool) + 1
			sound.PlaybackSpeed = spec.Speed
			sound.Volume = spec.Volume
			sound.TimePosition = 0
			sound:Play()
		end,
		SetVolume = function(self: MenuSounds, master: number, sfx: number)
			local m = if type(master) == "number" and master == master then math.clamp(master, 0, 1) else 1
			local s = if type(sfx) == "number" and sfx == sfx then math.clamp(sfx, 0, 1) else 1
			self.Group.Volume = m * s
		end,
		GetVolume = function(self: MenuSounds): number
			return self.Group.Volume
		end,
		Destroy = function(self: MenuSounds)
			self.Group:Destroy()
		end,
		_pool = pool,
		_next = 1,
	}
	return self
end

return MenuSounds
