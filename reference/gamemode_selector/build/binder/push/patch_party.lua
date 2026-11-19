local M = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController:FindFirstChild("GamemodesSelector")
if M == nil then return "NO MODULE" end
local function sum(s) local h = 0 for i = 1, #s, 4096 do local t = { string.byte(s, i, math.min(i + 4095, #s)) } for _, b in ipairs(t) do h = (h * 31 + b) % 4294967296 end end return h end
local src = M.Source
if #src ~= 78496 or sum(src) ~= 1667361710 then return "LIVE CHANGED " .. #src .. " / " .. sum(src) end
local n = 0
local function rep(a, b) n += 1 local i, j = string.find(src, a, 1, true) if i == nil then error("miss " .. n) end if string.find(src, a, j + 1, true) then error("dup " .. n) end src = string.sub(src, 1, i - 1) .. b .. string.sub(src, j + 1) end
rep([=====[	local row: any = nil
	-- PartyRow places heads by Scale X (pitch = InviteBtn.X.Scale - Me.X.Scale): an Offset-placed row becomes Scale first
	if party ~= nil and me ~= nil and plus ~= nil then
		local pw = party.Size.X.Offset
		if pw > 0 then
			for _, sq in { me, plus } do
				local p = sq.Position
				if p.X.Scale == 0 and p.X.Offset ~= 0 then
					sq.Position = UDim2.new(p.X.Offset / pw, 0, p.Y.Scale, p.Y.Offset)
				end
			end
		end
]=====], [=====[	local row: any = nil
	-- the Edit row keeps the pitch and Me's rest from the bind, as PartyRow does (b.Pitch / b.MeRest): the "+" moves
	-- with every SetParty, so a pitch read later from it grows (x3 then x9 on two parties of 3)
	local rowPitch: number = 0
	local meRest: UDim2 = UDim2.new()
	-- PartyRow places heads by Scale X (pitch = InviteBtn.X.Scale - Me.X.Scale): an Offset-placed row becomes Scale first
	if party ~= nil and me ~= nil and plus ~= nil then
		local pw = party.Size.X.Offset
		if pw > 0 then
			for _, sq in { me, plus } do
				local p = sq.Position
				if p.X.Scale == 0 and p.X.Offset ~= 0 then
					sq.Position = UDim2.new(p.X.Offset / pw, 0, p.Y.Scale, p.Y.Offset)
				end
			end
		end
		rowPitch = plus.Position.X.Scale - me.Position.X.Scale
		meRest = me.Position
]=====])
rep([=====[		local pitch = plus.Position.X.Scale - me.Position.X.Scale
		local rest = me.Position
]=====], [=====[		local pitch = rowPitch
		local rest = meRest
]=====])
rep([=====[			local inst = me:Clone()
			inst.Name = "PartyMember" .. tostring(i + 1)
			Kit.mark(inst)
]=====], [=====[			local inst = me:Clone()
			inst.Name = "PartyMember" .. tostring(i + 1)
			-- as PartyRow's clones: no UIScale (Me's grow would stick), no PartyHit, no crown
			for _, d in inst:GetDescendants() do
				if d:IsA("UIScale") or d.Name == "PartyHit" or d.Name == "PartyCrown" then
					d:Destroy()
				end
			end
			Kit.mark(inst)
]=====])
if #src ~= 79045 or sum(src) ~= 1049392008 then return "RESULT " .. #src .. " / " .. sum(src) end
local f, err = loadstring(src) if not f then return "COMPILE " .. tostring(err) end
M.Source = src
return "OK " .. n .. " hunks; " .. #M.Source .. " / " .. sum(M.Source)
