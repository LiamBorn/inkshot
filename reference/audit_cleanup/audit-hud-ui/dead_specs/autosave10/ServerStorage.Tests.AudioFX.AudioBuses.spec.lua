--!strict
-- AudioFX/AudioBuses (2026-10-15, InkShot Settings; reference/settings_inkshot/build/audio/CHANGES.md): the
-- Weapons and Movement buses. Weapon cues and movement cues play on their own SoundGroups under
-- InkAudio.Master (each with the SFX bus's "Glue"); their volume is taper(SfxVolume) x taper(WeaponsVolume /
-- MovementVolume) x gain, so at the new settings' default 1 every sound is exactly as loud as it was on SFX;
-- AudioController's SplitBuses attribute = false routes them all back to SFX (the rollback).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig) :: any
local AudioMath = require(Controllers.AudioController.AudioMath)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig) :: any

-- stylua: ignore
local WEAPON_CUES = {
	"ShootShooter", "ShootDualies", "ShootSplatling", "ShootBlaster", "BlasterPump", "BlasterBoom",
	"ShootShotgun", "ShootBurst", "ShootRocket", "RocketBoom", "ShootPistol", "ShootCharger",
	"ChargerCharge", "ChargerFull", "RollerFlick", "RollLoop", "DodgeRoll", "SloshThrow", "SloshLand",
	"SplatlingSpin", "SplatlingReady", "SplatlingWind", "EmptyClick", "WeaponSwitch", "ReloadStart", "ReloadEnd",
	-- (2026-11-03, FPS template port) the first-person rigs' animation-marker sounds (CharacterVisualController FpsViewModel)
	"FpsBlasterEquip", "FpsBlasterMagOut", "FpsBlasterMagIn", "FpsBlasterShoot1", "FpsBlasterShoot2", "FpsBlasterShoot3",
	"FpsAutoBlasterEquip", "FpsAutoBlasterMagOut", "FpsAutoBlasterMagIn", "FpsAutoBlasterCharger",
	"FpsAutoBlasterShoot1", "FpsAutoBlasterShoot2", "FpsAutoBlasterShoot3",
}
-- stylua: ignore
local MOVEMENT_CUES = {
	"SquidIn", "SquidOut", "SwimSplash", "SwimLoop", "ClimbLoop", "Jump", "Land", "StepDry", "StepInk",
	"StepEnemy", "EnemyInkSizzle",
}
-- paint, bombs, specials and the hurt grunt stay on the effects bus
-- stylua: ignore
local SFX_CUES = {
	"SplatSmall", "SplatBig", "InkHitWall", "InkHitBody", "InkDrip", "BombThrow", "BombBeep", "BombExplode",
	"SpecialActivate", "SpecialSlam", "StormRain", "StormThunder", "SuperJump", "SuperJumpLand", "Hurt",
}
local BUSES = { "SFX", "UI", "Music", "Weapons", "Movement" }
local GLUE_PROPS = { "Threshold", "Ratio", "Attack", "Release", "GainMakeup" }

local EXPONENT: number = AudioConfig.TaperExponent
local GAINS = AudioConfig.BusGains

local function setOf(list: { string }): { [string]: boolean }
	local set = {}
	for _, name in list do
		set[name] = true
	end
	return set
end

local function default(key: string): number
	return (SettingsConfig.Fields :: any)[key].Default
end

-- the players' settings at their defaults (SettingsConfig), the two new ones included
local function defaults(): { [string]: number }
	return {
		MasterVolume = default("MasterVolume"),
		SfxVolume = default("SfxVolume"),
		MusicVolume = default("MusicVolume"),
		UiVolume = default("UiVolume"),
		WeaponsVolume = default("WeaponsVolume"),
		MovementVolume = default("MovementVolume"),
	}
end

local function with(base: { [string]: number }, changes: { [string]: number }): any
	local copy = table.clone(base)
	for key, value in changes do
		copy[key] = value
	end
	return copy
end

return function(t: TestKit.Context)
	local cues = AudioConfig.Cues :: { [string]: any }

	t.describe("cue -> bus", function()
		t.it("every weapon cue (shots of each class, booms, charge, empty click, switch, reloads) is on Weapons", function()
			for _, name in WEAPON_CUES do
				local cue = cues[name]
				if cue == nil then
					t.fail("unknown weapon cue " .. name)
					continue
				end
				if cue.Bus ~= "Weapons" then
					t.fail(string.format("%s is on %s, not Weapons", name, tostring(cue.Bus)))
				end
			end
		end)

		t.it("every movement cue (steps, jump, land, squid, swim / climb, splash, sizzle) is on Movement", function()
			for _, name in MOVEMENT_CUES do
				local cue = cues[name]
				if cue == nil then
					t.fail("unknown movement cue " .. name)
					continue
				end
				if cue.Bus ~= "Movement" then
					t.fail(string.format("%s is on %s, not Movement", name, tostring(cue.Bus)))
				end
			end
		end)

		t.it("paint, bombs, specials and hurt stay on SFX; feedback and menus on UI; music on Music", function()
			for _, name in SFX_CUES do
				t.expect(cues[name].Bus).toBe("SFX")
			end
			t.expect(cues.HitMarker.Bus).toBe("UI")
			t.expect(cues.UiClick.Bus).toBe("UI")
			t.expect(cues.MusicBattle.Bus).toBe("Music")
		end)

		t.it("the Weapons / Movement buses hold exactly these cues", function()
			local weapons, movement = setOf(WEAPON_CUES), setOf(MOVEMENT_CUES)
			for name, cue in cues do
				if cue.Bus == "Weapons" and not weapons[name] then
					t.fail(name .. " is on Weapons but not in the weapon list")
				elseif cue.Bus == "Movement" and not movement[name] then
					t.fail(name .. " is on Movement but not in the movement list")
				end
				t.expect(table.find(BUSES, cue.Bus) ~= nil).toBe(true)
			end
		end)

		t.it("SplitBuses names SFX as the fallback of both new buses (and nothing else)", function()
			local count = 0
			for bus, fallback in AudioConfig.SplitBuses :: { [string]: string } do
				count += 1
				t.expect(bus == "Weapons" or bus == "Movement").toBe(true)
				t.expect(fallback).toBe("SFX")
			end
			t.expect(count).toBe(2)
		end)
	end)

	t.describe("routing (AudioMath.busFor)", function()
		local fallbacks = AudioConfig.SplitBuses

		t.it("split: every bus is its own", function()
			for _, bus in BUSES do
				t.expect(AudioMath.busFor(bus, true, fallbacks)).toBe(bus)
			end
		end)

		t.it("SplitBuses off: Weapons and Movement fall back to SFX, the others stay", function()
			t.expect(AudioMath.busFor("Weapons", false, fallbacks)).toBe("SFX")
			t.expect(AudioMath.busFor("Movement", false, fallbacks)).toBe("SFX")
			t.expect(AudioMath.busFor("SFX", false, fallbacks)).toBe("SFX")
			t.expect(AudioMath.busFor("UI", false, fallbacks)).toBe("UI")
			t.expect(AudioMath.busFor("Music", false, fallbacks)).toBe("Music")
			t.expect(AudioMath.busFor("Weapons", false, nil)).toBe("Weapons") -- no fallbacks: no change
		end)

		t.it("off = the routing before 2026-10-15: no cue on Weapons / Movement, the moved ones on SFX", function()
			local moved = setOf(WEAPON_CUES)
			for _, name in MOVEMENT_CUES do
				moved[name] = true
			end
			for name, cue in cues do
				local bus = AudioMath.busFor(cue.Bus, false, fallbacks)
				t.expect(bus ~= "Weapons" and bus ~= "Movement").toBe(true)
				if moved[name] then
					t.expect(bus).toBe("SFX")
				else
					t.expect(bus).toBe(cue.Bus)
				end
			end
		end)
	end)

	t.describe("busVolumes", function()
		t.it("the new settings exist with default 1 and the gains equal the SFX gain", function()
			t.expect(default("WeaponsVolume")).toBe(1)
			t.expect(default("MovementVolume")).toBe(1)
			t.expect(GAINS.Weapons).toBe(GAINS.SFX)
			t.expect(GAINS.Movement).toBe(GAINS.SFX)
		end)

		t.it("at the defaults Weapons and Movement equal today's SFX bus exactly (nested and flat)", function()
			for _, nested in { true, false } do
				local v = AudioMath.busVolumes(defaults() :: any, GAINS, 1, EXPONENT, nested)
				t.expect(v.Weapons).toBe(v.SFX)
				t.expect(v.Movement).toBe(v.SFX)
			end
			-- and for any Effects / Master level a player already set (their mix is unchanged)
			for _, sfx in { 0, 0.3, 0.85, 1 } do
				for _, master in { 0.2, 0.8, 1 } do
					local s = with(defaults(), { SfxVolume = sfx, MasterVolume = master })
					for _, nested in { true, false } do
						local v = AudioMath.busVolumes(s, GAINS, 1, EXPONENT, nested)
						t.expect(v.Weapons).toBe(v.SFX)
						t.expect(v.Movement).toBe(v.SFX)
					end
				end
			end
		end)

		t.it("today's buses are unchanged by the new settings", function()
			local before = AudioMath.busVolumes(defaults() :: any, GAINS, 1, EXPONENT, true)
			local after = AudioMath.busVolumes(with(defaults(), { WeaponsVolume = 0.2, MovementVolume = 0 }), GAINS, 1, EXPONENT, true)
			for _, bus in { "Master", "SFX", "UI", "Music" } do
				t.expect((after :: any)[bus]).toBe((before :: any)[bus])
			end
		end)

		t.it("Weapons = taper(SfxVolume) x taper(WeaponsVolume) x gain; Movement likewise", function()
			local s = with(defaults(), { SfxVolume = 0.85, WeaponsVolume = 0.5, MovementVolume = 0.3 })
			local v = AudioMath.busVolumes(s, GAINS, 1, EXPONENT, true)
			t.expect(v.Weapons).toBeCloseTo(0.85 ^ 1.5 * 0.5 ^ 1.5 * GAINS.Weapons, 1e-9)
			t.expect(v.Movement).toBeCloseTo(0.85 ^ 1.5 * 0.3 ^ 1.5 * GAINS.Movement, 1e-9)
			local flat = AudioMath.busVolumes(s, GAINS, 1, EXPONENT, false)
			t.expect(flat.Weapons).toBeCloseTo(v.Weapons * v.Master, 1e-9) -- master folded in
		end)

		t.it("each slider moves only its own bus", function()
			local base = AudioMath.busVolumes(defaults() :: any, GAINS, 1, EXPONENT, true)
			local w = AudioMath.busVolumes(with(defaults(), { WeaponsVolume = 0.4 }), GAINS, 1, EXPONENT, true)
			t.expect(w.Weapons < base.Weapons).toBe(true)
			t.expect(w.Movement).toBe(base.Movement)
			t.expect(w.SFX).toBe(base.SFX)
			local m = AudioMath.busVolumes(with(defaults(), { MovementVolume = 0.4 }), GAINS, 1, EXPONENT, true)
			t.expect(m.Movement < base.Movement).toBe(true)
			t.expect(m.Weapons).toBe(base.Weapons)
			t.expect(m.SFX).toBe(base.SFX)
		end)

		t.it("0 mutes its bus; Effects 0 mutes all effects; Master 0 mutes everything (flat)", function()
			local w = AudioMath.busVolumes(with(defaults(), { WeaponsVolume = 0 }), GAINS, 1, EXPONENT, true)
			t.expect(w.Weapons).toBe(0)
			t.expect(w.Movement > 0 and w.SFX > 0).toBe(true)
			local e = AudioMath.busVolumes(with(defaults(), { SfxVolume = 0 }), GAINS, 1, EXPONENT, true)
			t.expect(e.Weapons).toBe(0)
			t.expect(e.Movement).toBe(0)
			local off = AudioMath.busVolumes(with(defaults(), { MasterVolume = 0 }), GAINS, 1, EXPONENT, false)
			t.expect(off.Weapons).toBe(0)
			t.expect(off.Movement).toBe(0)
		end)

		t.it("the music duck leaves them alone", function()
			local plain = AudioMath.busVolumes(defaults() :: any, GAINS, 1, EXPONENT, true)
			local ducked = AudioMath.busVolumes(defaults() :: any, GAINS, 0.4, EXPONENT, true)
			t.expect(ducked.Weapons).toBe(plain.Weapons)
			t.expect(ducked.Movement).toBe(plain.Movement)
		end)

		t.it("older callers (no new settings, no new gains) get Weapons = Movement = SFX", function()
			local v = AudioMath.busVolumes(
				{ MasterVolume = 0.8, SfxVolume = 0.85, MusicVolume = 0.6 },
				{ Master = 1, SFX = 0.7, UI = 0.9, Music = 0.6 },
				1,
				1.5,
				true
			)
			t.expect(v.SFX).toBeCloseTo(0.85 ^ 1.5 * 0.7, 1e-9)
			t.expect(v.Weapons).toBe(v.SFX)
			t.expect(v.Movement).toBe(v.SFX)
		end)

		t.it("clamps out-of-range and non-finite values like the other sliders", function()
			local one = AudioMath.busVolumes(defaults() :: any, GAINS, 1, EXPONENT, true)
			local high = AudioMath.busVolumes(with(defaults(), { WeaponsVolume = 2 }), GAINS, 1, EXPONENT, true)
			t.expect(high.Weapons).toBe(one.Weapons)
			local low = AudioMath.busVolumes(with(defaults(), { WeaponsVolume = -1, MovementVolume = 0 / 0 }), GAINS, 1, EXPONENT, true)
			t.expect(low.Weapons).toBe(0)
			t.expect(low.Movement).toBe(0)
		end)
	end)

	t.describe("AudioController", function()
		local module = Controllers.AudioController :: ModuleScript

		t.it("reads WeaponsVolume / MovementVolume and routes every voice through the switch", function()
			local source = module.Source
			for _, needle in {
				"WeaponsVolume = true,",
				"MovementVolume = true,",
				"sound.SoundGroup = busOf(spec)",
				"GetAttribute(SPLIT_ATTRIBUTE) ~= false",
				"GetAttributeChangedSignal(SPLIT_ATTRIBUTE):Connect(rerouteVoices)",
			} do
				if string.find(source, needle, 1, true) == nil then
					t.fail("AudioController lost: " .. needle)
				end
			end
			t.expect(string.find(source, "buses[spec.Bus]", 1, true)).toBeNil()
			local split = module:GetAttribute("SplitBuses")
			t.expect(split == nil or type(split) == "boolean").toBe(true)
		end)

		t.it("builds SFX / UI / Music / Weapons / Movement under InkAudio.Master; three Glues alike", function()
			local AudioController = require(module) :: any
			local existing = {}
			for _, child in SoundService:GetChildren() do
				existing[child] = true
			end
			local ok, err = pcall(function()
				AudioController:Init()
				local root: Instance? = nil
				for _, child in SoundService:GetChildren() do
					if child.Name == "InkAudio" and not existing[child] then
						root = child
					end
				end
				assert(root, "Init made no SoundService.InkAudio")
				local master = (root :: Instance):FindFirstChild("Master") :: any
				assert(master and master:IsA("SoundGroup"), "no Master SoundGroup")
				local names = {}
				for _, child in master:GetChildren() do
					if child:IsA("SoundGroup") then
						table.insert(names, child.Name)
					end
				end
				table.sort(names)
				t.expect(table.concat(names, ",")).toBe("Movement,Music,SFX,UI,Weapons")
				local sfxGlue = master.SFX:FindFirstChild("Glue") :: any
				assert(sfxGlue and sfxGlue:IsA("CompressorSoundEffect"), "SFX lost its Glue")
				for _, bus in { "Weapons", "Movement" } do
					local glue = master[bus]:FindFirstChild("Glue") :: any
					if glue == nil or not glue:IsA("CompressorSoundEffect") then
						t.fail(bus .. " has no Glue compressor")
						continue
					end
					for _, prop in GLUE_PROPS do
						t.expect(glue[prop]).toBe(sfxGlue[prop])
					end
				end
				t.expect(master.UI:FindFirstChild("Glue")).toBeNil()
				t.expect(master.Music:FindFirstChild("Glue")).toBeNil()
			end)
			AudioController:Stop() -- destroys InkAudio and InkAudioEmitters (maid)
			if not ok then
				t.fail(tostring(err))
			end
			for _, child in SoundService:GetChildren() do
				if child.Name == "InkAudio" and not existing[child] then
					t.fail("InkAudio was left behind")
					child:Destroy()
				end
			end
		end)
	end)
end
