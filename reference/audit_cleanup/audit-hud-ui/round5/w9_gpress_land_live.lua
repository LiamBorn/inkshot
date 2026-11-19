-- audit-hud-ui round 5, client_ui_hud#62, step B: GameplayHUDNew.SameGPress (default false = today) + PressG, and the
-- G hint's way to it in Trythis. Every check before any write; the rollback copies (both exist: the first before
-- stays) get the new AfterSum. DRY = true: checks only. Result in DevTools attribute HudR5B.
local DRY = false
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local S = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local PLAN = {}
table.insert(PLAN, { Inst = S.GameplayHUDNew, Base = 957657885, After = 2847309414, Swaps = {
	{ [==[GameplayHUDNew.TouchAbilities = UDim2.fromScale(0.5, 0.79)
]==], [==[GameplayHUDNew.TouchAbilities = UDim2.fromScale(0.5, 0.79)
-- (2026-11-13, audit client_ui_hud#62; DECISIONS_OVERNIGHT R5-1) one answer to one G press, whichever way it comes (the G
-- key, a tap on the G slot, a click on the G hint). false (default) = today: a tap on the G slot is refused while the Ink
-- RPG cools although the G key picks the RPG then, and a refused click on the G hint shakes only the hint, silently.
-- true: the Ink RPG's G press is never refused (it picks the RPG's slot, as the key does: the cooldown stops only its
-- shots), and a refused click on the G hint is the G slot's refusal (the slot shakes red with the error sound, the hint
-- shakes with it)
GameplayHUDNew.SameGPress = false
]==] },
	{ [==[	  :Refused(key, now)      a press the cooldown refuses ("X" / "G" / "Z"): shake + red flash
]==], [==[	  :Refused(key, now)      a press the cooldown refuses ("X" / "G" / "Z"): shake + red flash
	  :PressG(now)            (2026-11-13, #62) a G press on the HUD (the G slot's tap; with SameGPress the G hint's click)
]==] },
	{ [==[			elseif key == "G" then
				if ability.Locked then
					self:Refused("G", self._now)
				else
					act(self, "Grenade")
				end
			else]==], [==[			elseif key == "G" then
				self:PressG(self._now) -- (2026-11-13, audit client_ui_hud#62) the same rule; the G hint's click shares it (SameGPress)
			else]==] },
	{ [==[			Refuse = function()
				pcall(UiFx.PlaySound, UiFx.Sounds.Error)
			end,
			MapAndKeys = designFinal, -- (2026-10-21, FinalGameplayHUD)]==], [==[			Refuse = function()
				pcall(UiFx.PlaySound, UiFx.Sounds.Error)
			end,
			-- (2026-11-13, audit client_ui_hud#62) with SameGPress the G hint's click is the G slot's press (true = handled)
			PressG = function(now: number): boolean
				if GameplayHUDNew.SameGPress ~= true or self._abilities.G == nil then
					return false
				end
				self:PressG(now)
				return true
			end,
			MapAndKeys = designFinal, -- (2026-10-21, FinalGameplayHUD)]==] },
	{ [==[function GameplayHUDNew.Refused(self: GameplayHUDNew, key: string, now: number?)
]==], [==[-- (2026-11-13, audit client_ui_hud#62) a G press on the HUD: the G slot's tap and, with SameGPress, the G hint's click.
-- Refused while the slot is locked (with SameGPress not the Ink RPG's: its G press picks its slot, as the G key does),
-- else the Grenade action (MatchHud: a tap of G = a quick throw, or the RPG's slot)
function GameplayHUDNew.PressG(self: GameplayHUDNew, now: number?)
	local ability = self._abilities.G
	local rpgFree = GameplayHUDNew.SameGPress == true and ability ~= nil and ability.Item == "InkRPG"
	if ability ~= nil and ability.Locked and not rpgFree then
		self:Refused("G", now or self._now)
	else
		act(self, "Grenade")
	end
end

function GameplayHUDNew.Refused(self: GameplayHUDNew, key: string, now: number?)
]==] },
} })
table.insert(PLAN, { Inst = S.GameplayHUDNew.Trythis, Base = 413383518, After = 188653275, Swaps = {
	{ [==[	Refuse: (() -> ())?, -- the error sound
]==], [==[	Refuse: (() -> ())?, -- the error sound
	PressG: ((now: number) -> boolean)?, -- (2026-11-13, audit client_ui_hud#62) the G slot's press for the G hint (SameGPress)
]==] },
	{ [==[	elseif hint.Name == "GrenadeBtn" then
		if self._cooling then
			self:Refused("G", now)
		else
			self._ctx.Act("Grenade")
		end]==], [==[	elseif hint.Name == "GrenadeBtn" then
		-- (2026-11-13, audit client_ui_hud#62) GameplayHUDNew.SameGPress: the click is the G slot's own press (a refusal = the
		-- slot's: a red shake with the error sound, this hint shaking with it); without it (today) the hint's own rule below
		local pressG = self._ctx.PressG
		if pressG ~= nil and pressG(now) then
			return
		end
		if self._cooling then
			self:Refused("G", now)
		else
			self._ctx.Act("Grenade")
		end]==] },
} })
local ready = {}
for _, p in PLAN do
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local a, b = string.find(text, swap[1], 1, true)
		if a == nil or string.find(text, swap[1], b + 1, true) ~= nil then
			return string.format("REFUSED (nothing landed): %s swap %d not unique", p.Inst:GetFullName(), i)
		end
		text = string.sub(text, 1, a - 1) .. swap[2] .. string.sub(text, b + 1)
	end
	if sum(text) ~= p.After then
		return string.format("REFUSED (nothing landed): %s draft %d, predicted %d", p.Inst:GetFullName(), sum(text), p.After)
	end
	if loadstring(text, "=" .. p.Inst.Name) == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile"
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
local rollback = game.ServerStorage.AuditRollback.Hud
local copies = {}
for _, r in ready do
	local full = r.Inst:GetFullName()
	for _, c in rollback:GetChildren() do
		if c:GetAttribute("Path") == full then
			copies[r] = c
		end
	end
	if copies[r] == nil then
		return "REFUSED (nothing landed): no rollback copy for " .. full
	end
	if copies[r]:GetAttribute("AfterSum") ~= r.P.Base then
		return string.format("REFUSED (nothing landed): %s copy AfterSum %s, expected %d", full, tostring(copies[r]:GetAttribute("AfterSum")), r.P.Base)
	end
end
if DRY then
	local names = {}
	for _, r in ready do
		table.insert(names, string.format("%s %d -> %d (%d B)", r.Inst.Name, r.P.Base, r.P.After, #r.Text))
	end
	return "DRY ok, would land:\n" .. table.concat(names, "\n")
end
local out = {}
for _, r in ready do
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
	local now = sum(r.Inst.Source)
	copies[r]:SetAttribute("AfterSum", now)
	table.insert(out, string.format("LIVE %s %d -> %d%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR5B", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/GPress > ", "Hud/GameplayHUDNew > ", "Hud/FinalHud > ", "Hud/InspectPill > ", "Hud/GameplayShowcase > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 6 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 260))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR5B", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. "\nruns in 0.2 s"
