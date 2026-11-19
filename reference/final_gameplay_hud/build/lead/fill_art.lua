--!nocheck
-- fill_art.lua (2026-10-21, FinalGameplayHUD build, lead): sets every ArtKey picture in Drafts.GameplayHUDScreen_Final
-- (or the live UI.GameplayHUDScreen when it is the Final one) from build/import/art/uploads.json (art_uploads.json)
local Http = game:GetService("HttpService")
local ART = Http:JSONDecode(Http:GetAsync("http://127.0.0.1:8873/art_uploads.json", true))
local UI = game:GetService("StarterGui").UI
local targets = {}
local draft = UI.Drafts:FindFirstChild("GameplayHUDScreen_Final")
if draft ~= nil then
	table.insert(targets, draft)
end
local live = UI:FindFirstChild("GameplayHUDScreen")
if live ~= nil and live:GetAttribute("Version") == "FinalV1" then
	table.insert(targets, live)
end
local set, pending = 0, {}
for _, gui in targets do
	for _, d in gui:GetDescendants() do
		local key = d:GetAttribute("ArtKey")
		if key ~= nil and (d:IsA("ImageLabel") or d:IsA("ImageButton")) then
			local id = ART[key]
			if type(id) == "string" and id ~= "" then
				if d.Image ~= id then
					d.Image = id
					set += 1
				end
			else
				pending[key] = true
			end
		end
	end
end
local missing = {}
for key in pending do
	table.insert(missing, key)
end
table.sort(missing)
return string.format("fill_art: %d set in %d template(s); pending: %s", set, #targets, if #missing > 0 then table.concat(missing, ", ") else "none")
