"""Top bar wiggle (2026-10-08, user request: "On the top bar for the Score & top players score: 1. Add more tween
wiggle animation 2. Also when a player gets a point add like a little popping effect like how when a team point
gets added"): exact-text edits to MatchHud/Screens/GameplayScreen and Tests/Hud/HudScreens.spec.

Usage: python3 patch_wiggle.py   (reads received/<Name>.lua, writes <Name>.before.lua and <Name>.lua here)
"""
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
EDITS = {}

EDITS["GameplayScreen"] = [
# header
("""	                   inks on this client), score pops (the whole box, 2026-10-05), the leader's glow; Timer m:ss (yellow in the last""",
"""	                   inks on this client), score pops (the whole box, 2026-10-05), the leader's glow, a slow jelly
	                   wiggle (2026-10-08) and a wiggle kick with each point; Timer m:ss (yellow in the last"""),
("""	  Top.Roster       the TOP-10 KILL BAR (KillBarModel): the ten slot frames are cards that move to their""",
"""	  Top.Roster       the TOP-10 KILL BAR (KillBarModel; 2026-10-08: the cards wiggle slowly, and a card pops and
	                   kicks its wiggle when its player scores, like a team's score box): the ten slot frames are cards that move to their"""),
# card / side fields
("""	Scale: UIScale,
	Id: number?,
	Key: string, -- what the card shows (redraw when it changes)
}""", """	Scale: UIScale,
	Id: number?,
	Key: string, -- what the card shows (redraw when it changes)
	BaseRotation: number, -- (2026-10-08) the authored tilt the wiggle swings around
	ShownId: number?, -- the participant and kills the card last showed (a kill more = a pop)
	ShownKills: number?,
	KickAt: number, -- when its last point kicked the wiggle
}"""),
("""	TeamId: number,
	Color: Color3?,
	Value: number?,
}""", """	TeamId: number,
	Color: Color3?,
	Value: number?,
	BaseRotation: number, -- (2026-10-08) the authored tilt the wiggle swings around
	KickAt: number, -- when the team's last point kicked the wiggle
}"""),
# tunables + the pure wiggle
("""GameplayScreen.ScoreBump = 1.1
GameplayScreen.ScoreBumpTime = 0.19
""", """GameplayScreen.ScoreBump = 1.1
GameplayScreen.ScoreBumpTime = 0.19
-- (2026-10-08, user request) a player's kill-bar card pops the same way when they score (a little more: it's small)
GameplayScreen.CardBump = 1.2
GameplayScreen.CardBumpTime = 0.22
-- (2026-10-08, user request: "more tween wiggle") the score boxes and the cards sway slowly (degrees, Hz, each one
-- out of step with its neighbours); a point kicks a springy wiggle that dies away
GameplayScreen.WiggleIdle = 2 -- score boxes
GameplayScreen.WiggleCardIdle = 2.5
GameplayScreen.WiggleIdleHz = 0.55
GameplayScreen.WiggleKick = 10
GameplayScreen.WiggleKickHz = 4.5
GameplayScreen.WiggleKickDecay = 0.18 -- s
GameplayScreen.WiggleKickTime = 0.9 -- s (by then it's under a tenth of a degree)
"""),
("""local function sideOf(box: Instance?): Side""", """-- (2026-10-08) The wiggle in degrees at `now`: a slow sway of `idle` degrees (default WiggleIdle) shifted by
-- `phase`, plus the springy kick of a point `kickAge` seconds ago (none once WiggleKickTime has passed).
function GameplayScreen.wiggleAngle(now: number, phase: number, kickAge: number, idle: number?): number
	local angle = (idle or GameplayScreen.WiggleIdle) * math.sin(now * GameplayScreen.WiggleIdleHz * 2 * math.pi + phase)
	if kickAge >= 0 and kickAge < GameplayScreen.WiggleKickTime then
		angle += GameplayScreen.WiggleKick
			* math.exp(-kickAge / GameplayScreen.WiggleKickDecay)
			* math.sin(kickAge * GameplayScreen.WiggleKickHz * 2 * math.pi)
	end
	return angle
end

local function sideOf(box: Instance?): Side"""),
("""		Score = Ui.gui(box, "Score"),
		TeamId = 0,
		Color = nil,
		Value = nil,
	}""", """		Score = Ui.gui(box, "Score"),
		TeamId = 0,
		Color = nil,
		Value = nil,
		BaseRotation = if box ~= nil and box:IsA("GuiObject") then box.Rotation else 0,
		KickAt = -math.huge,
	}"""),
("""		Scale = Ui.scaleOf(frame, "HudCard"),
		Id = nil,
		Key = "",
	}""", """		Scale = Ui.scaleOf(frame, "HudCard"),
		Id = nil,
		Key = "",
		BaseRotation = frame.Rotation,
		ShownId = nil,
		ShownKills = nil,
		KickAt = -math.huge,
	}"""),
# a point kicks the box
("""local function stepSide(side: Side, teamId: number, store: Store, leading: boolean, tint: boolean)""",
"""local function stepSide(side: Side, teamId: number, store: Store, leading: boolean, tint: boolean, now: number)"""),
("""			Ui.bump(side.Box :: GuiObject, GameplayScreen.ScoreBump, GameplayScreen.ScoreBumpTime)
		end""", """			Ui.bump(side.Box :: GuiObject, GameplayScreen.ScoreBump, GameplayScreen.ScoreBumpTime)
			side.KickAt = now -- (2026-10-08) and wiggles
		end"""),
("""function GameplayScreen._stepScores(self: GameplayScreen)""", """function GameplayScreen._stepScores(self: GameplayScreen, now: number)"""),
("""	stepSide(self._left, leftId, store, leftScore > rightScore, self._teamColors)
	stepSide(self._right, rightId, store, rightScore > leftScore, self._teamColors)""",
"""	stepSide(self._left, leftId, store, leftScore > rightScore, self._teamColors, now)
	stepSide(self._right, rightId, store, rightScore > leftScore, self._teamColors, now)"""),
# a kill pops the player's card
("""local function drawCard(card: Card, slot: KillBarModel.Slot, store: Store, tint: boolean)
	local entry = store:Get(slot.Entry.Id)
	if entry == nil then
		return
	end""", """local function drawCard(card: Card, slot: KillBarModel.Slot, store: Store, tint: boolean, now: number)
	local entry = store:Get(slot.Entry.Id)
	if entry == nil then
		return
	end
	-- (2026-10-08, user request) the player scored: their card pops like a team's score box, and wiggles
	local shownKills = card.ShownKills
	if card.ShownId == entry.Id and shownKills ~= nil and entry.Kills > shownKills then
		Ui.bump(card.Frame, GameplayScreen.CardBump, GameplayScreen.CardBumpTime, "HudCard")
		card.KickAt = now
	end
	card.ShownId = entry.Id
	card.ShownKills = entry.Kills"""),
("""			if card ~= nil then
				drawCard(card, slot, store, self._teamColors)
			end
		end
		return
	end""", """			if card ~= nil then
				drawCard(card, slot, store, self._teamColors, frame.Now)
			end
		end
		return
	end"""),
("""		if card ~= nil then
			drawCard(card, slot, store, self._teamColors)
		end
	end
	for _, card in free do""", """		if card ~= nil then
			drawCard(card, slot, store, self._teamColors, frame.Now)
		end
	end
	for _, card in free do"""),
# the per-frame wiggle
("""------------------------------------------------------------------------------------------------
-- Kill feed
------------------------------------------------------------------------------------------------""",
"""-- (2026-10-08, user request: "more tween wiggle") the score boxes and the shown cards sway around their authored
-- tilt, each out of step with its neighbours; a point's kick swings wide and dies away. Still with reduced motion.
function GameplayScreen._stepWiggle(self: GameplayScreen, frame: FrameInfo)
	local reduced = UiFx.IsReducedMotion()
	local now = frame.Now
	for index, side in { self._left, self._right } do
		local box = side.Box
		if box ~= nil then
			local angle = if reduced then 0 else GameplayScreen.wiggleAngle(now, (index - 1) * 2.1, now - side.KickAt)
			box.Rotation = side.BaseRotation + angle
		end
	end
	for index, card in self._cards do
		if card.Frame.Visible then
			local angle = if reduced
				then 0
				else GameplayScreen.wiggleAngle(now, index * 0.9, now - card.KickAt, GameplayScreen.WiggleCardIdle)
			card.Frame.Rotation = card.BaseRotation + angle
		end
	end
end

------------------------------------------------------------------------------------------------
-- Kill feed
------------------------------------------------------------------------------------------------"""),
("""	self:_stepScores()
	self:_stepTimer(frame)
	self:_stepBar(frame)""", """	self:_stepScores(frame.Now)
	self:_stepTimer(frame)
	self:_stepBar(frame)
	self:_stepWiggle(frame)"""),
]

EDITS["HudScreens.spec"] = [
("""		t.it("(2026-10-08) draws the weapon bar's guns as white sketches: the selected one white, the others faded", function()""",
"""		t.it("(2026-10-08) wiggles the score boxes and kill-bar cards; a point kicks its box, a kill its player's card", function()
			-- the slow sway stays small; a kick swings wide, then dies away
			for i = 0, 40 do
				t.expect(math.abs(GameplayScreen.wiggleAngle(i * 0.1, 0.4, math.huge)) <= GameplayScreen.WiggleIdle + 1e-9).toBe(true)
			end
			local peak = 0
			for i = 0, 30 do
				peak = math.max(peak, math.abs(GameplayScreen.wiggleAngle(0, 0, i * 0.01, 0)))
			end
			t.expect(peak > GameplayScreen.WiggleKick * 0.5).toBe(true)
			t.expect(GameplayScreen.wiggleAngle(0, 0, GameplayScreen.WiggleKickTime + 0.01, 0)).toBe(0)
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = gui:FindFirstChild("Screen") :: any
			local boxes = { root.Top.TopBar.LimeScore, root.Top.TopBar.MagentaScore }
			local base: { [GuiObject]: number } = {}
			for _, box in boxes do
				base[box] = box.Rotation
			end
			local cards: { GuiObject } = {}
			for _, item in root.Top.Roster:GetDescendants() do
				if item:IsA("GuiObject") then
					base[item] = item.Rotation
				end
			end
			local store = world(3)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			screen:Step(frame(1))
			for _, item in root.Top.Roster:GetDescendants() do
				if item:IsA("UIScale") and item.Name == "HudCard" then
					table.insert(cards, item.Parent :: GuiObject)
				end
			end
			t.expect(#cards).toBe(10)
			-- idle: everything sways within its idle amplitude
			screen:Step(frame(1.2))
			for _, box in boxes do
				t.expect(math.abs(box.Rotation - base[box]) <= GameplayScreen.WiggleIdle + 1e-6).toBe(true)
			end
			for _, card in cards do
				t.expect(math.abs(card.Rotation - (base[card] or 0)) <= GameplayScreen.WiggleCardIdle + 1e-6).toBe(true)
			end
			-- the viewer (id 1, slot 10) splats someone: their card kicks, the others keep swaying
			store:ApplyAttribute(1, ATTR.Kills, 4)
			screen:Step(frame(1.5))
			screen:Step(frame(1.55))
			local kicked = 0
			for _, card in cards do
				if math.abs(card.Rotation - (base[card] or 0)) > GameplayScreen.WiggleCardIdle + 1 then
					kicked += 1
				end
			end
			t.expect(kicked).toBe(1)
			-- the viewer's team scores: its box (left) kicks
			store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 346 }, { Id = 2, Score = 290 } }, Combatants = {} })
			screen:Step(frame(1.6))
			screen:Step(frame(1.65))
			t.expect(math.abs(boxes[1].Rotation - base[boxes[1]]) > GameplayScreen.WiggleIdle + 1).toBe(true)
			t.expect(math.abs(boxes[2].Rotation - base[boxes[2]]) <= GameplayScreen.WiggleIdle + 1e-6).toBe(true)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("(2026-10-08) draws the weapon bar's guns as white sketches: the selected one white, the others faded", function()"""),
]


def apply(name, text):
    for old, new in EDITS[name]:
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: anchor found {count} times: {old[:90]!r}")
        text = text.replace(old, new)
    return text


def checksum(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


if __name__ == "__main__":
    for name in EDITS:
        src = os.path.join(HERE, "received", name + ".lua")
        shutil.copy(src, os.path.join(HERE, name + ".before.lua"))
        text = open(src).read()
        out = apply(name, text)
        open(os.path.join(HERE, name + ".lua"), "w").write(out)
        print(f"{name}: {checksum(text.encode())} -> {checksum(out.encode())} ({len(out.encode())} bytes)")
