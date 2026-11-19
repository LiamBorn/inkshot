--!strict
-- Settings binding (Menus/Model/SettingsLayout + SettingsBinding): every SettingsConfig field has
-- exactly one row, slider maths and formats, and edits go through the settings source (clamped,
-- snapped) while the source's Changed keeps the rows live. The real SettingsController validation
-- is used as the fake source's rules (Client/Controllers/SettingsController/SettingsSchema).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)
local SettingsLayout = require(Controllers.UIController.Menus.Model.SettingsLayout)
local SettingsBinding = require(Controllers.UIController.Menus.Model.SettingsBinding)

type FakeSource = {
	Values: { [string]: any },
	Sets: { { Key: string, Value: any } },
	Changed: any,
	GetValue: (self: FakeSource, key: string) -> any,
	Set: (self: FakeSource, key: string, value: any) -> (),
}

-- Behaves like SettingsController: same schema, errors on bad input, Changed on real changes.
local function fakeSource(): FakeSource
	local source: FakeSource
	source = {
		Values = SettingsSchema.defaults() :: any,
		Sets = {},
		Changed = Signal.new(),
		GetValue = function(self: FakeSource, key: string): any
			if not SettingsSchema.isKey(key) then
				error("unknown setting " .. key)
			end
			return self.Values[key]
		end,
		Set = function(self: FakeSource, key: string, value: any)
			local ok, clean, reason = SettingsSchema.sanitizeValue(key, value)
			if not ok then
				error(tostring(reason))
			end
			table.insert(self.Sets, { Key = key, Value = clean })
			if self.Values[key] ~= clean then
				self.Values[key] = clean
				self.Changed:Fire(key, clean)
			end
		end,
	}
	return source
end

local function countRows(key: string): number
	local count = 0
	for _, group in SettingsLayout.Groups do
		for _, row in group.Rows do
			if row.Key == key then
				count += 1
			end
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("SettingsLayout", function()
		t.it("lists every SettingsConfig field exactly once (hidden state fields never)", function()
			for key, field in SettingsConfig.Fields do
				t.expect(countRows(key)).toBe(if field.Hidden == true then 0 else 1)
			end
			-- (Chat 27B) OnboardingDone is persisted state, not an option; UiVolume is an AUDIO row.
			t.expect(SettingsLayout.isHidden("OnboardingDone")).toBe(true)
			t.expect(SettingsLayout.findRow("OnboardingDone")).toBeNil()
			t.expect(SettingsLayout.isHidden("UiVolume")).toBe(false)
			local audio: { string } = {}
			for _, group in SettingsLayout.Groups do
				if group.Id == "Audio" then
					for _, row in group.Rows do
						table.insert(audio, row.Key)
					end
				end
			end
			-- (2026-10-15) + Weapons / Movement buses; (2026-11-02, FinalSettings) + Hit sounds / Mute in background
			t.expect(audio).toEqual({ "MasterVolume", "MusicVolume", "SfxVolume", "UiVolume", "WeaponsVolume", "MovementVolume", "HitSounds", "MuteInBackground" })
			-- A hidden field is skipped even when a row spec names it.
			local fields: { [string]: any } = table.clone(SettingsConfig.Fields) :: any
			fields.ColorblindInks = { Kind = "boolean", Default = false, Hidden = true }
			t.expect(SettingsLayout.findRow("ColorblindInks", SettingsLayout.buildFor(fields))).toBeNil()
		end)

		t.it("only shows rows whose field exists (optional rows wait for their field)", function()
			local known = SettingsLayout.knownKeys()
			for _, group in SettingsLayout.Groups do
				for _, row in group.Rows do
					t.expect(SettingsConfig.Fields[row.Key]).never.toBeNil()
				end
			end
			for key, kind in known do
				if kind == "Required" then
					t.expect(SettingsConfig.Fields[key]).never.toBeNil()
				end
			end
			-- Colour-blind inks appear as soon as the requested field is added.
			t.expect(known.ColorblindInks).toBe("Optional")
			local fields: { [string]: any } = table.clone(SettingsConfig.Fields) :: any
			fields.ColorblindInks = { Kind = "boolean", Default = false }
			t.expect(SettingsLayout.findRow("ColorblindInks", SettingsLayout.buildFor(fields))).never.toBeNil()
			if SettingsConfig.Fields.ColorblindInks == nil then
				t.expect(SettingsLayout.findRow("ColorblindInks")).toBeNil()
			end
		end)

		t.it("groups controls, camera, audio, graphics and accessibility", function()
			local ids = {}
			for _, group in SettingsLayout.Groups do
				table.insert(ids, group.Id)
				t.expect(#group.Rows).toBeGreaterThan(0)
			end
			t.expect(ids).toEqual({ "Controls", "Camera", "Audio", "Graphics", "Accessibility" })
			local accessibility = SettingsLayout.Groups[5]
			local keys = {}
			for _, row in accessibility.Rows do
				table.insert(keys, row.Key)
			end
			t.expect(table.find(keys, "ToggleSquid")).never.toBeNil()
			t.expect(table.find(keys, "CameraShake")).never.toBeNil()
			t.expect(table.find(keys, "PartyInvites")).never.toBeNil() -- (2026-11-08, PartyUI round 2, D18)
		end)

		t.it("takes kinds, ranges and defaults from SettingsConfig", function()
			for key, field in SettingsConfig.Fields do
				if field.Hidden == true then
					continue
				end
				local row = SettingsLayout.findRow(key) :: SettingsLayout.Row
				t.expect(row.Default).toBe(field.Default)
				if field.Kind == "number" then
					t.expect(row.Kind).toBe("Slider")
					t.expect(row.Min).toBe(field.Min)
					t.expect(row.Max).toBe(field.Max)
					t.expect((row.Step or 0) > 0).toBe(true)
				elseif field.Kind == "boolean" then
					t.expect(row.Kind).toBe("Toggle")
				else
					t.expect(row.Kind).toBe("Choice")
					t.expect(row.Values).toEqual(field.Values)
				end
			end
		end)

		t.it("does slider maths: fraction, snap, value at, nudge", function()
			local fov = SettingsLayout.findRow("FieldOfView") :: SettingsLayout.Row
			t.expect(SettingsLayout.fraction(fov, 65)).toBe(0)
			t.expect(SettingsLayout.fraction(fov, 100)).toBe(1)
			t.expect(SettingsLayout.fraction(fov, 200)).toBe(1)
			t.expect(SettingsLayout.valueAt(fov, 0.5)).toBe(83) -- 82.5 snaps to whole degrees
			t.expect(SettingsLayout.nudge(fov, 100, 1)).toBe(100)
			t.expect(SettingsLayout.nudge(fov, 82, -1)).toBe(81)
			local mouse = SettingsLayout.findRow("MouseSensitivity") :: SettingsLayout.Row
			t.expect(SettingsLayout.snap(mouse, 0.8734)).toBeCloseTo(0.85, 1e-9)
			t.expect(SettingsLayout.snap(mouse, 0.01)).toBe(0.2)
			t.expect(SettingsLayout.nudge(mouse, 1, 1)).toBeCloseTo(1.05, 1e-9)
			t.expect(SettingsLayout.valueAt(mouse, 0 / 0)).toBe(0.2)
			local volume = SettingsLayout.findRow("MasterVolume") :: SettingsLayout.Row
			t.expect(SettingsLayout.snap(volume, 0.3)).toBe(0.3)
		end)

		t.it("formats values for display", function()
			local function fmt(key: string, value: any): string
				return SettingsLayout.format(SettingsLayout.findRow(key) :: SettingsLayout.Row, value)
			end
			t.expect(fmt("FieldOfView", 82)).toBe("82°")
			t.expect(fmt("MasterVolume", 0.8)).toBe("80%")
			t.expect(fmt("CameraShake", 0)).toBe("0%")
			t.expect(fmt("MouseSensitivity", 1)).toBe("1.00x")
			t.expect(fmt("InvertY", true)).toBe("ON")
			t.expect(fmt("ShowFps", false)).toBe("OFF")
			t.expect(fmt("GraphicsQuality", "Medium")).toBe("MEDIUM")
			t.expect(fmt("PartyInvites", "Friends")).toBe("FRIENDS") -- (2026-11-08, PartyUI round 2, D18)
		end)

		t.it("cycles choices both ways with wrap-around", function()
			local quality = SettingsLayout.findRow("GraphicsQuality") :: SettingsLayout.Row
			t.expect(SettingsLayout.cycle(quality, "Auto", 1)).toBe("Low")
			t.expect(SettingsLayout.cycle(quality, "High", 1)).toBe("Auto")
			t.expect(SettingsLayout.cycle(quality, "Auto", -1)).toBe("High")
			-- (2026-11-08, PartyUI round 2, D18) default Everyone, wraps Everyone / Friends / Nobody
			local party = SettingsLayout.findRow("PartyInvites") :: SettingsLayout.Row
			t.expect(party.Default).toBe("Everyone")
			t.expect(SettingsLayout.cycle(party, "Everyone", 1)).toBe("Friends")
			t.expect(SettingsLayout.cycle(party, "Nobody", 1)).toBe("Everyone")
			t.expect(SettingsLayout.cycle(party, "Everyone", -1)).toBe("Nobody")
		end)

		t.it("marks rows meant for another device", function()
			local mouse = SettingsLayout.findRow("MouseSensitivity") :: SettingsLayout.Row
			t.expect(SettingsLayout.isForOtherDevice(mouse, "Gamepad")).toBe(true)
			t.expect(SettingsLayout.isForOtherDevice(mouse, "KeyboardMouse")).toBe(false)
			local fov = SettingsLayout.findRow("FieldOfView") :: SettingsLayout.Row
			t.expect(SettingsLayout.isForOtherDevice(fov, "Touch")).toBe(false)
		end)
	end)

	t.describe("SettingsBinding", function()
		t.it("starts from the source's values", function()
			local source = fakeSource()
			source.Values.FieldOfView = 90
			local binding = SettingsBinding.new(source)
			t.expect(binding:Value("FieldOfView")).toBe(90)
			t.expect(binding:Text("FieldOfView")).toBe("90°")
			binding:Destroy()
		end)

		t.it("sends snapped, clamped values through source:Set", function()
			local source = fakeSource()
			local binding = SettingsBinding.new(source)
			t.expect(binding:SetValue("MouseSensitivity", 1.4321)).toBe(true)
			t.expect(source.Sets[1].Key).toBe("MouseSensitivity")
			t.expect(source.Sets[1].Value).toBeCloseTo(1.45, 1e-9)
			t.expect(binding:SetFraction("FieldOfView", 1)).toBe(true)
			t.expect(source.Values.FieldOfView).toBe(100)
			t.expect(binding:SetValue("MasterVolume", 7)).toBe(true)
			t.expect(source.Values.MasterVolume).toBe(1)
			binding:Destroy()
		end)

		t.it("refuses wrong types and unknown keys without calling the source", function()
			local source = fakeSource()
			local binding = SettingsBinding.new(source)
			t.expect(binding:SetValue("InvertY", "yes")).toBe(false)
			t.expect(binding:SetValue("FieldOfView", 0 / 0)).toBe(false)
			t.expect(binding:SetValue("GraphicsQuality", "Ultra")).toBe(false)
			t.expect(binding:SetValue("NotASetting", 1)).toBe(false)
			t.expect(#source.Sets).toBe(0)
			binding:Destroy()
		end)

		t.it("toggles, cycles and nudges", function()
			local source = fakeSource()
			local binding = SettingsBinding.new(source)
			binding:Toggle("ToggleSquid")
			t.expect(source.Values.ToggleSquid).toBe(true)
			binding:Cycle("GraphicsQuality", 1)
			t.expect(source.Values.GraphicsQuality).toBe("Low")
			binding:Nudge("FieldOfView", -1)
			t.expect(source.Values.FieldOfView).toBe(81)
			binding:Nudge("InvertY", 1)
			t.expect(source.Values.InvertY).toBe(true)
			t.expect(binding:Toggle("FieldOfView")).toBe(false) -- not a toggle
			binding:Destroy()
		end)

		t.it("follows source changes made elsewhere (e.g. PlayerDataSync)", function()
			local source = fakeSource()
			local binding = SettingsBinding.new(source)
			local seen: { string } = {}
			binding.RowChanged:Connect(function(key: string, value: any)
				table.insert(seen, key .. "=" .. tostring(value))
			end)
			source.Values.CameraShake = 0.25
			source.Changed:Fire("CameraShake", 0.25)
			t.expect(binding:Value("CameraShake")).toBe(0.25)
			t.expect(binding:Text("CameraShake")).toBe("25%")
			t.expect(seen).toEqual({ "CameraShake=0.25" })
			binding:Destroy()
		end)

		t.it("resets a group to the SettingsConfig defaults", function()
			local source = fakeSource()
			local binding = SettingsBinding.new(source)
			binding:SetValue("MasterVolume", 0.1)
			binding:SetValue("SfxVolume", 0.2)
			binding:SetValue("FieldOfView", 70)
			t.expect(binding:ResetGroup("Audio")).toBe(2)
			t.expect(source.Values.MasterVolume).toBe(SettingsConfig.Fields.MasterVolume.Default)
			t.expect(source.Values.SfxVolume).toBe(SettingsConfig.Fields.SfxVolume.Default)
			t.expect(source.Values.FieldOfView).toBe(70) -- other groups untouched
			t.expect(binding:IsDefault("MasterVolume")).toBe(true)
			t.expect(binding:IsDefault("FieldOfView")).toBe(false)
			binding:Destroy()
		end)

		t.it("stops following the source after Destroy", function()
			local source = fakeSource()
			local binding = SettingsBinding.new(source)
			binding:Destroy()
			source.Values.InvertY = true
			source.Changed:Fire("InvertY", true)
			t.expect(binding:Value("InvertY")).toBe(false)
		end)
	end)
end
