--[[
	build_weapon_skins.lua — skin crates build, helper A, 2026-10-12 (reference/skin_crates/build/CONTRACT.md §0 "Skins",
	§1 A). Re-runnable Edit-mode builder (execute_luau: HttpService:GetAsync this file, loadstring, call it).

	Creates / refreshes ReplicatedStorage.WeaponSkins.<SkinId> for every Shared/Config/CrateConfig skin: the PLACEHOLDER
	look Shared/Weapons/SkinLook draws until each skin gets its own model and VFX (user decision D10).
	  Folder <SkinId>   attributes ItemId (the weapon), Crate (its crate), CratePlaceholder = true (built here)
	    Configuration "Ivory" / "Dark"   Color (Color3), Material (Enum.Material name), TextureID = "" (drops the palette
	                                     atlas so the colour shows), Reflectance 0.15 for Foil / Metal only
	A folder WITHOUT CratePlaceholder = true is an authored look and is never touched (the real looks replace these by
	dropping the attribute). Returns a report: created / refreshed / kept counts and every SkinLook.problems entry.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SHINY: { [string]: boolean } = { Foil = true, Metal = true }
local PARTS = { "Ivory", "Dark" }

return function(): string
	local fresh = (loadstring(ServerStorage.DevTools.FreshRequire.Source) :: any)()
	local requirer = fresh.new()
	local CrateConfig = requirer:Require(ReplicatedStorage.Shared.Config.CrateConfig)
	local SkinLook = requirer:Require(ReplicatedStorage.Shared.Weapons.SkinLook)

	local root = ReplicatedStorage:FindFirstChild("WeaponSkins")
	if root == nil then
		root = Instance.new("Folder")
		root.Name = "WeaponSkins"
		root.Parent = ReplicatedStorage
	end
	local models = ReplicatedStorage:FindFirstChild("WeaponModels")

	local created, refreshed, kept = 0, 0, 0
	local problems: { string } = {}
	for _, skin in CrateConfig.Skins do
		local folder = root:FindFirstChild(skin.SkinId)
		if folder ~= nil and folder:GetAttribute("CratePlaceholder") ~= true then
			kept += 1 -- an authored look: never overwritten
		else
			if folder == nil then
				folder = Instance.new("Folder")
				folder.Name = skin.SkinId
				created += 1
			else
				refreshed += 1
			end
			local look = folder :: Instance
			look:SetAttribute("ItemId", skin.ItemId)
			look:SetAttribute("Crate", skin.CrateId)
			look:SetAttribute("CratePlaceholder", true)
			for _, child in look:GetChildren() do
				if not (child:IsA("Configuration") and table.find(PARTS, child.Name) ~= nil) then
					child:Destroy() -- only the two part looks belong to a placeholder
				end
			end
			for _, partName in PARTS do
				local partLook = (skin.Look :: any)[partName]
				local config = look:FindFirstChild(partName)
				if config == nil then
					local made = Instance.new("Configuration")
					made.Name = partName
					made.Parent = look
					config = made
				end
				local cfg = config :: Instance
				for name in cfg:GetAttributes() do
					cfg:SetAttribute(name, nil)
				end
				cfg:SetAttribute("Color", partLook.Color)
				cfg:SetAttribute("Material", partLook.Material)
				cfg:SetAttribute("TextureID", "")
				if SHINY[partLook.Material] then
					cfg:SetAttribute("Reflectance", 0.15)
				end
			end
			look.Parent = root
		end
		local model = if models ~= nil then models:FindFirstChild(skin.ItemId) else nil
		if model == nil then
			table.insert(problems, skin.SkinId .. ": no WeaponModels." .. skin.ItemId)
		end
		for _, problem in SkinLook.problems(root:FindFirstChild(skin.SkinId) :: Instance, model) do
			table.insert(problems, skin.SkinId .. ": " .. problem)
		end
	end
	return string.format(
		"WeaponSkins: %d crate looks (created %d, refreshed %d, authored kept %d); problems: %s",
		#CrateConfig.Skins,
		created,
		refreshed,
		kept,
		if #problems == 0 then "none" else table.concat(problems, "; ")
	)
end
