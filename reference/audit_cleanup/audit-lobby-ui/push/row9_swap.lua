-- Overnight decisions row 9 (2026-11-13): the Party screen's back / leave / remove plates. 106704634675254 fails on the
-- client; the lead re-uploaded the same art (reference/party_ui/build/art/party_back.png, one invisible pixel apart so
-- Roblox doesn't de-duplicate it) as 79115521440368. Swaps exactly these 12 Image properties (only where the old id is
-- still set), then confirms nothing else in the game still points at the old id. Rollback: the same with OLD / NEW
-- swapped.
local OLD, NEW = "rbxassetid://106704634675254", "rbxassetid://79115521440368"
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
-- anything left anywhere (Image / HoverImage / PressedImage) that still points at the old id
local left = 0
for _, service in { game:GetService("StarterGui"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer"), game:GetService("Workspace") } do
	for _, d in service:GetDescendants() do
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			for _, prop in (if d:IsA("ImageButton") then { "Image", "HoverImage", "PressedImage" } else { "Image" }) do
				if string.find((d :: any)[prop], "106704634675254", 1, true) then
					left += 1
					table.insert(out, "STILL OLD " .. d:GetFullName() .. "." .. prop)
				end
			end
		end
	end
end
return string.format("swapped %d of 12; old id left: %d\n%s", swapped, left, table.concat(out, "\n"))
