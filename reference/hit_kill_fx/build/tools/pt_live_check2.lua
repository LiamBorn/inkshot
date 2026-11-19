-- 2026-10-29 live check of the hit markers' second pass (PASSED 02:09-02:17Z), as run through MCP execute_luau.
-- One block per MCP call, in order. Not a runnable script. Before: Play from Edit; serve.py on 8894 for the runner.
-- Start right after joining: a TDM round lasts about 4.5 minutes.

-- ===== 1. [Client] helpers + Deploy + the TDM card =====
-- The same as pt_live_check.lua block 1 (now, clean, J, I, stamp, freezeCT without `from`), plus:
local function has(text) return function(ct) for _, n in ct.Numbers do if n == text then return true end end return false end end
-- run the HUD clock until it is `target` s past `from` (HUD time: MatchHud._now stops while frozen), then freeze
local function gap(from, target)
	local need = target - (I().Motion.Now - from)
	UI:Invoke("Freeze", false)
	local t0 = os.clock()
	while os.clock() - t0 < need do Run.RenderStepped:Wait() end
	UI:Invoke("Freeze", true)
	return I().Motion.Now - from
end
-- the drawn number vs enemy `id`'s puppet, in viewport px: AbsolutePosition + GuiService:GetGuiInset()
local function measure(id)
	local cam = workspace.CurrentCamera
	local inset = GuiService:GetGuiInset()
	local out = { Inset = inset }
	local holder = nil
	for _, d in P.PlayerGui:GetDescendants() do
		if d.Name == "DamageNumbers" and d:IsA("GuiObject") then holder = d break end
	end
	for _, f in (holder and holder:GetChildren() or {}) do
		if f:IsA("GuiObject") and f.Visible then
			local label = f:FindFirstChild("Text", true)
			if label and label:IsA("TextLabel") and label.Text ~= "" then
				local a, s, tb = label.AbsolutePosition + inset, label.AbsoluteSize, label.TextBounds
				local x0 = if label.TextXAlignment == Enum.TextXAlignment.Right then a.X + s.X - tb.X
					elseif label.TextXAlignment == Enum.TextXAlignment.Left then a.X else a.X + (s.X - tb.X) / 2
				out.Number = { Text = label.Text, Align = label.TextXAlignment.Name, Digits = { x0, a.Y, x0 + tb.X, a.Y + s.Y },
					Right = a.X + s.X, MidY = a.Y + s.Y / 2 }
				break
			end
		end
	end
	local pup = workspace.CharacterVisuals:FindFirstChild("Puppet_" .. tostring(id))
	if pup == nil then out.Puppet = "gone" return out end
	local function box(part) -- the part's 8 corners on screen
		local cf, s = part.CFrame, part.Size / 2
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, dx in { -1, 1 } do for _, dy in { -1, 1 } do for _, dz in { -1, 1 } do
			local p = cam:WorldToViewportPoint(cf * Vector3.new(dx * s.X, dy * s.Y, dz * s.Z))
			x0, x1, y0, y1 = math.min(x0, p.X), math.max(x1, p.X), math.min(y0, p.Y), math.max(y1, p.Y)
		end end end
		return { x0, y0, x1, y1 }
	end
	local A, B = box(pup:FindFirstChild("LeftUpperArm", true)), box(pup:FindFirstChild("RightUpperArm", true))
	out.ArmScreenLeft = if A[1] < B[1] then A else B
	for _, att in pup:GetDescendants() do
		if att:IsA("Attachment") and att.Name == "Chest" then
			local across = cam.CFrame.RightVector
			across = Vector3.new(across.X, 0, across.Z).Unit
			local l = cam:WorldToViewportPoint(att.WorldPosition + Vector3.new(0, 0.6, 0) - across * 1.2)
			out.ShoulderL = { l.X, l.Y }
			break
		end
	end
	if out.Number then
		out.DigitsToArmPx = out.ArmScreenLeft[1] - out.Number.Digits[3]
		out.MidYMinusShoulderY = out.Number.MidY - out.ShoulderL[2]
	end
	return out
end
-- after a server hit: unfreeze, freeze `extra` s after CombatText shows `text`, measure
local function after(text, label, id, extra)
	local T = I().Motion.Now
	UI:Invoke("Freeze", false)
	local i, how = freezeCT(has(text), extra or 0.3, 2.5)
	local ct = i.CombatText
	stamp(string.format("%s -> %s (side %s, %s) FROZEN %.2f s after the hit", label, tostring(ct.Numbers[1]),
		tostring(ct.NumberSides and ct.NumberSides[1]), tostring(ct.ShardFrom), i.Motion.Now - T))
	return { How = how, HitAt = T, Numbers = ct.Numbers, Sides = ct.NumberSides, M = measure(id) }
end

-- ===== 2. [Client] wait for Playing, then Freeze the HUD (pt_live_check.lua block 2 + UI:Invoke("Freeze", true)) =====

-- ===== 3. [Server] the runner (pt_live_check.lua block 3) + in the same call a PT_Run Script doing: =====
local BotService = require(Services.BotService)
BotService:SetFrozen(true) -- every bot stands still and holds fire (the admin dashboard's switch)
local _, my = R.me()
local myRoot = CharacterService:GetRootPart(my)
local e = R.pick(true) -- the nearest enemy a hit can reach
local eRoot = CharacterService:GetRootPart(e)
local cf = myRoot.CFrame
local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z).Unit
local cam = Vector3.new(myRoot.Position.X, 2.92, myRoot.Position.Z) - look * 17.87 + Vector3.new(0, 17.83, 0) -- the match camera
-- try { 34, 20 }, { 38, 20 }, { 34, 14 }, ... (ahead, right): floor under it, not the enemy's base, a clear ray from
-- the camera to its shins (the base's low wall hides legs closer in); then:
eRoot.Anchored = true
eRoot.CFrame = CFrame.lookAt(pos, Vector3.new(cam.X, pos.Y, cam.Z))
RS:SetAttribute("PT_Victim", e)
-- ... and R.hit(e, my, 20, "Body"), retried while Blocked

-- ===== 4. [Client] PT.after("20:Ink", "hit 1: 20 Body", id) -> capture; PT.gap(hit1, 1.5) =====
-- ===== 5. [Server] R.hit(e, my, 20, "Body") (retry while Blocked) =====
-- ===== 6. [Client] PT.after("40:Ink", ...) -> capture; PT.gap(hit2, 1.5); [Server] the same hit; PT.after("60:Ink", ...) -> capture =====

-- ===== 7. [Server] the splat: a teammate's hit first (its feedback goes to that teammate, not this HUD), then an ordinary one =====
local mate = R.pick(false)
local hp = RS.Combatants[tostring(e)]:GetAttribute("HP") or 200
local first = R.hit(e, mate, math.max(math.ceil(hp) - 25, 1), "Body")
local splat = R.hit(e, my, math.ceil(first.Hp) + 5, "Head") -- retried while Blocked

-- ===== 8. [Client] unfreeze -> freezeCT(ct.ShardLast == "Kill", 0.06) -> measure -> capture =====
-- ===== 9. [Client] unfreeze -> freezeCT(NumberScales[1] <= 0.65, 0.15) -> measure (right edge vs block 8) -> capture =====

-- ===== Real-time watch (HUD running): did the splatted puppet move during its number's life? =====
-- [Client] task.spawn a loop: once CombatText shows the splat's total ("300:Ink" for a 300 Head on a fresh enemy),
-- log measure(id) every RenderStepped for 1.4 s. [Server] place the enemy, then R.hit(e, my, 300, "Head") and log
-- CharacterService:GetRootPart(e).Position every 0.25 s for 1.5 s. Result 2026-10-29: chest <= 2.6 px, root 0 studs.

-- ===== Clean up =====
-- [Client] Freeze false, PT_Timer destroyed, _G.PT = nil.
-- [Server] a PT_Run Script: BotService:SetFrozen(false); then destroy PT_PolishRunner / PT_Run and clear PT_* attributes.
-- Stop Play; remove the playtest lock.
