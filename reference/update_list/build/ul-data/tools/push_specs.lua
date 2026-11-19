local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function apply(inst, beforeLen, beforeSum, hunks, afterLen, afterSum)
	local src = inst.Source
	if #src ~= beforeLen or sum(src) ~= beforeSum then
		return string.format("%s: BEFORE MISMATCH %d %d (nothing written)", inst:GetFullName(), #src, sum(src))
	end
	local out = src
	for _, h in ipairs(hunks) do
		local a, b = string.find(out, h[1], 1, true)
		if not a then
			return inst:GetFullName() .. ": anchor not found (nothing written)"
		end
		if string.find(out, h[1], b + 1, true) then
			return inst:GetFullName() .. ": anchor not unique (nothing written)"
		end
		out = string.sub(out, 1, a - 1) .. h[2] .. string.sub(out, b + 1)
	end
	if #out ~= afterLen or sum(out) ~= afterSum then
		return string.format("%s: AFTER MISMATCH %d %d (nothing written)", inst:GetFullName(), #out, sum(out))
	end
	local fn, err = loadstring(out)
	if not fn then
		return inst:GetFullName() .. ": compile error " .. tostring(err)
	end
	SES:UpdateSourceAsync(inst, function()
		return out
	end)
	local now = inst.Source
	return string.format("%s: written %d %d", inst:GetFullName(), #now, sum(now))
end
local T = game.ServerStorage.Tests
local results = {}
table.insert(results, apply(T.InputCamera["Settings.spec"], 6828, 931109799, {
	{
		"\t\"InvertY\",\n\t\"MasterVolume\",\n",
		"\t\"InvertY\",\n\t\"LastSeenUpdate\", -- 2026-11-11 (additive, Hidden): the Update List's seen mark\n\t\"MasterVolume\",\n",
	},
	{
		"\t\t\tend).toThrow(\"must be a table\")\n\t\tend)\n\tend)\nend\n",
		"\t\t\tend).toThrow(\"must be a table\")\n\t\tend)\n\tend)\n\n\t-- (2026-11-11, Update List build, ul-data; reference/update_list/build/CONTRACT.md section 3) LastSeenUpdate: the\n\t-- newest UpdateLog Update this player has seen. A Hidden number like OnboardingDone, read with\n\t-- SettingsController:GetValue(\"LastSeenUpdate\") and written with SettingsController:Set(\"LastSeenUpdate\", n).\n\tt.describe(\"LastSeenUpdate (the Update List's seen mark)\", function()\n\t\tt.it(\"is a hidden number from 0 to 1000000 that starts at 0\", function()\n\t\t\tlocal field = (SettingsConfig.Fields :: any).LastSeenUpdate\n\t\t\tt.expect(field).never.toBeNil()\n\t\t\tt.expect(field.Kind).toBe(\"number\")\n\t\t\tt.expect(field.Default).toBe(0)\n\t\t\tt.expect(field.Min).toBe(0)\n\t\t\tt.expect(field.Max).toBe(1000000)\n\t\t\tt.expect(field.Hidden).toBe(true)\n\t\t\tt.expect((SettingsSchema.defaults() :: any).LastSeenUpdate).toBe(0)\n\t\t\tt.expect(SettingsSchema.isKey(\"LastSeenUpdate\")).toBe(true)\n\t\tend)\n\n\t\tt.it(\"GetValue reads 0 at first; Set stores the number, clamps it and fires Changed once per change\", function()\n\t\t\tt.expect(SettingsController:GetValue(\"LastSeenUpdate\")).toBe(0)\n\t\t\tlocal changes: { string } = {}\n\t\t\tlocal connection = SettingsController.Changed:Connect(function(key: string, value: any)\n\t\t\t\ttable.insert(changes, key .. \"=\" .. tostring(value))\n\t\t\tend)\n\t\t\tSettingsController:Set(\"LastSeenUpdate\", 5)\n\t\t\tSettingsController:Set(\"LastSeenUpdate\", 5) -- the same value: no event\n\t\t\tSettingsController:Set(\"LastSeenUpdate\", -3)\n\t\t\tSettingsController:Set(\"LastSeenUpdate\", 5000000)\n\t\t\tconnection:Disconnect()\n\t\t\tt.expect(changes).toEqual({ \"LastSeenUpdate=5\", \"LastSeenUpdate=0\", \"LastSeenUpdate=1000000\" })\n\t\t\tt.expect(SettingsController:GetValue(\"LastSeenUpdate\")).toBe(1000000)\n\t\t\tt.expect((SettingsController:Get() :: any).LastSeenUpdate).toBe(1000000)\n\t\tend)\n\n\t\tt.it(\"Set refuses text and non-finite numbers\", function()\n\t\t\tt.expect(function()\n\t\t\t\tSettingsController:Set(\"LastSeenUpdate\", \"5\")\n\t\t\tend).toThrow(\"finite number\")\n\t\t\tt.expect(function()\n\t\t\t\tSettingsController:Set(\"LastSeenUpdate\", 0 / 0)\n\t\t\tend).toThrow(\"finite number\")\n\t\t\tt.expect(function()\n\t\t\t\tSettingsController:Set(\"LastSeenUpdate\", math.huge)\n\t\t\tend).toThrow(\"finite number\")\n\t\t\tt.expect(SettingsController:GetValue(\"LastSeenUpdate\")).toBe(0)\n\t\tend)\n\n\t\tt.it(\"takes the saved mark from the profile and keeps it when a bad one arrives\", function()\n\t\t\tSettingsController:ApplyProfileSettings({ LastSeenUpdate = 4 } :: any)\n\t\t\tt.expect(SettingsController:GetValue(\"LastSeenUpdate\")).toBe(4)\n\t\t\tSettingsController:ApplyProfileSettings({ LastSeenUpdate = \"7\" } :: any)\n\t\t\tt.expect(SettingsController:GetValue(\"LastSeenUpdate\")).toBe(4)\n\t\tend)\n\tend)\nend\n",
	},
}, 9532, 2460578314))
table.insert(results, apply(T.Data["Settings.spec"], 4274, 2122836022, {
	{
		"\t\t\tt.expect(repaired).toEqual({ \"GraphicsQuality\", \"InvertY\", \"MouseSensitivity\" })\n\t\t\tt.expect((SettingsSchema.isValid(settings))).toBe(true)\n\t\tend)\n\tend)\nend\n",
		"\t\t\tt.expect(repaired).toEqual({ \"GraphicsQuality\", \"InvertY\", \"MouseSensitivity\" })\n\t\t\tt.expect((SettingsSchema.isValid(settings))).toBe(true)\n\t\tend)\n\tend)\n\n\t-- (2026-11-11, Update List build, ul-data; reference/update_list/build/CONTRACT.md section 3) LastSeenUpdate, the\n\t-- Update List's hidden seen mark, is saved by the existing RequestSaveSettings path like every SettingsConfig\n\t-- field: no profile schema bump, no new remote. A profile saved before it existed loads with 0.\n\tt.describe(\"LastSeenUpdate (the Update List's seen mark)\", function()\n\t\tt.it(\"is 0 in new settings, which stay valid\", function()\n\t\t\tt.expect((current :: any).LastSeenUpdate).toBe(0)\n\t\t\tt.expect((SettingsSchema.isValid(current))).toBe(true)\n\t\tend)\n\n\t\tt.it(\"RequestSaveSettings takes it alone or in a full save, clamped into 0..1000000\", function()\n\t\t\tt.expect((SettingsSchema.validateRequest({ LastSeenUpdate = 5 }))).toBe(true)\n\t\t\tlocal full = table.clone(current) :: any\n\t\t\tfull.LastSeenUpdate = 5\n\t\t\tt.expect((SettingsSchema.validateRequest(full))).toBe(true)\n\t\t\tlocal saved = SettingsSchema.sanitize({ LastSeenUpdate = 5 }, current) :: any\n\t\t\tt.expect(saved.LastSeenUpdate).toBe(5)\n\t\t\tt.expect(saved.FieldOfView).toBe(current.FieldOfView) -- a partial save keeps the rest\n\t\t\tt.expect((SettingsSchema.isValid(saved))).toBe(true)\n\t\t\tt.expect((SettingsSchema.sanitize({ LastSeenUpdate = -2 }, current) :: any).LastSeenUpdate).toBe(0)\n\t\t\tt.expect((SettingsSchema.sanitize({ LastSeenUpdate = 5000000 }, current) :: any).LastSeenUpdate).toBe(1000000)\n\t\tend)\n\n\t\tt.it(\"refuses text, booleans and non-finite numbers\", function()\n\t\t\tt.expect((SettingsSchema.validateRequest({ LastSeenUpdate = \"5\" }))).toBe(false)\n\t\t\tt.expect((SettingsSchema.validateRequest({ LastSeenUpdate = true }))).toBe(false)\n\t\t\tt.expect((SettingsSchema.validateRequest({ LastSeenUpdate = 0 / 0 }))).toBe(false)\n\t\t\tt.expect((SettingsSchema.sanitize({ LastSeenUpdate = \"5\" }, current))).toBeNil()\n\t\t\tt.expect((SettingsSchema.sanitize({ LastSeenUpdate = math.huge }, current))).toBeNil()\n\t\tend)\n\n\t\tt.it(\"a profile saved without it loads with 0, and a saved mark survives a reload\", function()\n\t\t\tlocal old = table.clone(current) :: any\n\t\t\told.LastSeenUpdate = nil\n\t\t\tlocal settings, repaired = SettingsSchema.reconcile(old)\n\t\t\tt.expect((settings :: any).LastSeenUpdate).toBe(0)\n\t\t\tt.expect(table.find(repaired, \"LastSeenUpdate\")).toBeNil() -- a missing field is filled, not reported\n\t\t\tt.expect((SettingsSchema.isValid(settings))).toBe(true)\n\t\t\tlocal saved = table.clone(current) :: any\n\t\t\tsaved.LastSeenUpdate = 5\n\t\t\tlocal reloaded = SettingsSchema.reconcile(saved)\n\t\t\tt.expect((reloaded :: any).LastSeenUpdate).toBe(5)\n\t\tend)\n\tend)\nend\n",
	},
}, 6801, 2096430174))
return table.concat(results, "\n")
