-- Gun zoom (2026-10-07): pushes the edited scripts and fills the new ones (sources from 127.0.0.1:8823,
-- checksums.json). Every existing script must still be at its "before" checksum (or already at "after"):
-- otherwise nothing is written. Every source must compile. New specs were created with multi_edit as
-- placeholders (execute_luau cannot add scripts under ServerStorage.Tests) and are renamed here.
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local RS = game.ReplicatedStorage.Shared
local SSS = game.ServerScriptService.Server.Services
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local T = game.ServerStorage.Tests
local BASE = "http://127.0.0.1:8823/"
local SUMS = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "checksums.json", true))
local TARGETS: { [string]: Instance } = {
	WeaponConfig = RS.Config.WeaponConfig,
	InputConfig = RS.Config.InputConfig,
	TouchConfig = RS.Config.TouchConfig,
	CameraConfig = RS.Config.CameraConfig,
	Glyphs = RS.Input.Glyphs,
	Combat = RS.Types.Combat,
	WeaponData = RS.Weapons.WeaponData,
	WeaponClient = RS.Weapons.WeaponClient,
	Shooter = RS.Weapons.Archetypes.Shooter,
	Blaster = RS.Weapons.Archetypes.Blaster,
	ShooterRules = RS.Weapons.Archetypes.Common.ShooterRules,
	WeaponService = SSS.WeaponService,
	WeaponTypes = SSS.WeaponService.WeaponTypes,
	ShooterServer = SSS.WeaponService.Archetypes.Shooter,
	BlasterServer = SSS.WeaponService.Archetypes.Blaster,
	InputController = C.InputController,
	InputBindings = C.InputController.InputBindings,
	InputProcessor = C.InputController.InputProcessor,
	CameraController = C.CameraController,
	WeaponController = C.WeaponController,
	MobileController = C.MobileController,
	TouchView = C.MobileController.TouchView,
	Catalog = C.UIController.Catalog,
	SubSpecialController = C.SubSpecialController,
	["Glyphs.spec"] = T.CrossPlatform["Glyphs.spec"],
	["TouchParity.spec"] = T.CrossPlatform["TouchParity.spec"],
	["InputProcessor.spec"] = T.InputCamera["InputProcessor.spec"],
	["Coverage.spec"] = T.CrossPlatform["Coverage.spec"],
}
-- new scripts: { parent, final name, placeholder name (multi_edit) or nil = created here }
local NEW: { [string]: { Parent: Instance, Name: string, Placeholder: string? } } = {
	Zoom = { Parent = RS.Weapons, Name = "Zoom" },
	["Zoom.spec"] = { Parent = T.Weapons, Name = "Zoom.spec", Placeholder = "ZoomSpecNew" },
	["ZoomInput.spec"] = { Parent = T.InputCamera, Name = "ZoomInput.spec", Placeholder = "ZoomInputSpecNew" },
	["ZoomLive.spec"] = { Parent = T.Weapons.Integration, Name = "ZoomLive.spec", Placeholder = "ZoomLiveSpecNew" },
}

local function checksum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local sources = {}
local resolved: { [string]: Instance } = {}
for name, entry in SUMS do
	local target = TARGETS[name]
	if target ~= nil then
		local current = checksum((target :: any).Source)
		if current ~= entry.before and current ~= entry.after then
			error(string.format("%s changed in Studio (%d, expected %d): nothing pushed", target:GetFullName(), current, entry.before))
		end
	else
		local spec = NEW[name]
		assert(spec ~= nil, "unknown " .. name)
		local existing = spec.Parent:FindFirstChild(spec.Name)
		local placeholder = if spec.Placeholder ~= nil then spec.Parent:FindFirstChild(spec.Placeholder) else nil
		if existing ~= nil then
			assert(checksum((existing :: any).Source) == entry.after, existing:GetFullName() .. " exists with other content")
			target = existing
		elseif placeholder ~= nil then
			target = placeholder
		else
			assert(spec.Placeholder == nil, "create the placeholder " .. tostring(spec.Placeholder) .. " with multi_edit first")
		end
	end
	local source = HttpService:GetAsync(BASE .. name .. ".lua", true)
	assert(checksum(source) == entry.after, name .. ": the served file is not the expected one")
	local ok, err = loadstring(source)
	assert(ok, name .. " does not compile: " .. tostring(err))
	sources[name] = source
	if target ~= nil then
		resolved[name] = target
	end
end

local out = {}
for name, source in sources do
	local target = resolved[name]
	if target == nil then
		local module = Instance.new("ModuleScript")
		module.Name = NEW[name].Name
		module.Parent = NEW[name].Parent
		target = module
	end
	if checksum((target :: any).Source) ~= SUMS[name].after then
		SES:UpdateSourceAsync(target :: any, function()
			return source
		end)
	end
	local spec = NEW[name]
	if spec ~= nil and target.Name ~= spec.Name then
		target.Name = spec.Name
	end
	table.insert(out, string.format("%s %d", target:GetFullName(), checksum((target :: any).Source)))
end
table.sort(out)
return table.concat(out, "\n")
