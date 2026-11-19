-- ROLLBACK of push/row9_swap.lua (overnight decisions row 9, LIVE 2026-11-13 04:20Z): puts the 12 Party Image
-- properties back on 106704634675254 (the id that fails on the client) from the re-upload 79115521440368, only where
-- the re-upload is still set, then confirms nothing else points at the re-upload. Paste into execute_luau (Edit).
-- Also revert reference/party_ui/build/art/ASSETS.json party_back and build/code/template_party.lua back.
local OLD, NEW = "rbxassetid://79115521440368", "rbxassetid://106704634675254"
local ROOTS = { "UI.PartyScreen", "UI.Drafts.PartyScreen_Import" }
local PARTS = {
	"Board.PartyColumn.BackBtn",
	"Board.PartyColumn.LeaveBtn",
	"Board.PartyColumn.Members.Member1.Options.RemoveBtn",
	"Board.PartyColumn.Members.Member2.Options.RemoveBtn",
	"Board.PartyColumn.Members.Member3.Options.RemoveBtn",
	"Board.PartyColumn.Members.Member4.Options.RemoveBtn",
}
local function at(path: string): Instance?
	local cur: Instance? = game:GetService("StarterGui")
	for part in string.gmatch(path, "[^%.]+") do
		cur = if cur ~= nil then cur:FindFirstChild(part) else nil
	end
	return cur
end
local out, swapped = {}, 0
for _, root in ROOTS do
	for _, part in PARTS do
		local path = root .. "." .. part
		local inst = at(path)
		if inst == nil or not inst:IsA("ImageButton") then
			table.insert(out, "MISSING " .. path)
		elseif (inst :: ImageButton).Image == NEW then
			table.insert(out, "ALREADY " .. path)
		elseif (inst :: ImageButton).Image ~= OLD then
			table.insert(out, "CHANGED " .. path .. " = " .. (inst :: ImageButton).Image)
		else
			(inst :: ImageButton).Image = NEW
			swapped += 1
		end
	end
end
-- anything left anywhere (Image / HoverImage / PressedImage) that still points at the re-upload
local left = 0
for _, service in { game:GetService("StarterGui"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer"), game:GetService("Workspace") } do
	for _, d in service:GetDescendants() do
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			for _, prop in (if d:IsA("ImageButton") then { "Image", "HoverImage", "PressedImage" } else { "Image" }) do
				if string.find((d :: any)[prop], "79115521440368", 1, true) then
					left += 1
					table.insert(out, "STILL OLD " .. d:GetFullName() .. "." .. prop)
				end
			end
		end
	end
end
return string.format("rolled back %d of 12; re-upload id left: %d\n%s", swapped, left, table.concat(out, "\n"))
