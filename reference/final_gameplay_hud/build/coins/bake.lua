-- reference/final_gameplay_hud/build/coins/bake.lua (2026-10-21, coins piece). The lead asked: "bake yours into its Screen
-- as authored parts (Archivable, no HudNewRuntime), built by your module's own code with the assets.json pictures, so the
-- user can edit them".
-- Builds CoinFeed, Currency and FlyingCoins on StarterGui.UI.Drafts.GameplayHUDScreen_Final.Screen with
-- GameplayHUDNew.Final.Coins' own builder (Coins.Art = build/import/assets.json) and lays a sample out:
--   "8 Splatted Eva_cookie24!" with "3 Headshot!" under it, the assist before it in the history, the pill at 100,468.
-- Then it keeps the parts as authored:
--   * unmarked and Archivable;
--   * labels TextScaled while edited (Final.Coins draws them at exact sizes in game);
--   * each 9-slice at its 1080p SliceScale (Final.Coins keeps it in step with the screen in game);
--   * at rest the CoinFeed frame is visible with its parts hidden (GameplayHUDNew shows / hides the frame with the map);
--   * the pill is hidden.
-- Touches only those three parts. Undo: the ChangeHistory step when Studio grants one, else rollback_bake.lua.
-- Paste into execute_luau (Edit). Returns a summary line.
local StarterGui = game:GetService("StarterGui")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local draft = StarterGui.UI.Drafts:FindFirstChild("GameplayHUDScreen_Final")
assert(draft ~= nil, "no Drafts.GameplayHUDScreen_Final")
local screen = draft:FindFirstChild("Screen")
assert(screen ~= nil, "the draft has no Screen")
for _, name in { "CoinFeed", "Currency", "FlyingCoins" } do
	assert(screen:FindFirstChild(name) == nil, "the draft already has " .. name)
end
local fresh = loadstring(ServerStorage.DevTools.FreshRequire.Source)().new()
local final = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final
local Coins = fresh:Require(final.Coins)

local recording = ChangeHistoryService:TryBeginRecording("Bake the Final coin feed + currency pill")
local pink, lime = Color3.fromHex("#fd3ae4"), Color3.fromHex("#a2f00c")
local store = {
	Match = { MatchId = "bake" },
	Player = { CombatantId = 1 },
	Profile = { Currency = 100460 },
	Reward = nil,
	Name = function(_self: any, id: number): string
		return if id == 2 then "Eva_cookie24" else "LiamBorn"
	end,
	TeamOf = function(_self: any, id: number): number
		return if id == 2 then 2 else 1
	end,
	LocalTeam = function(_self: any): number
		return 1
	end,
	TeamColor = function(_self: any, team: number): Color3
		return if team == 2 then pink else lime
	end,
}
local coins = Coins.new({ Screen = screen, Store = store, Gui = draft, Now = 0 }) :: any
local t = 0
local function stepTo(target: number)
	while t < target - 1e-9 do
		t = math.min(t + 1 / 60, target)
		coins:Step({ Now = t, Dt = 1 / 60, Device = "KeyboardMouse" }, { Visible = true, MapOpen = false })
	end
end
coins:OnReward({ { Kind = "Assist", Amount = 3 } }, 0)
stepTo(1)
coins:OnReward({ { Kind = "Splat", Amount = 5 }, { Kind = "Headshot", Amount = 3 } }, 1, { VictimId = 2, KillerId = 1 })
stepTo(3) -- everything settled: the plate home, the counts done, the pill white

-- the flying coins are runtime sprites, not template parts
for _, sprite in coins._sprites do
	sprite:Destroy()
end
table.clear(coins._sprites)
-- authored: what was built stays, unmarked
local baked = 0
for _, instance in coins._made do
	if instance.Parent ~= nil then
		instance:SetAttribute("HudNewRuntime", nil)
		instance.Archivable = true
		baked += 1
	end
end
table.clear(coins._made)
coins:Destroy() -- the parts back at their homes (nothing is removed now)

local feed, cur, holder = screen.CoinFeed, screen.Currency, screen.FlyingCoins
-- each 9-slice at its 1080p SliceScale (its design height / its png's)
local function designHeight(item: GuiObject): number
	local h = 1080
	local node: Instance? = item
	local chain = {}
	while node ~= nil and node ~= screen do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	for _, part in chain do
		if part:IsA("GuiObject") then
			h *= part.Size.Y.Scale
		end
	end
	return h
end
for _, root in { feed, cur } do
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") then
			d.TextScaled = true
		elseif d:IsA("ImageLabel") and type(d:GetAttribute("SlicePngHeight")) == "number" then
			d.SliceScale = designHeight(d) / d:GetAttribute("SlicePngHeight")
		end
	end
end
-- at rest
for _, child in feed:GetChildren() do
	if child:IsA("GuiObject") then
		child.Visible = false
	end
end
feed.Visible = true
cur.Visible = false
holder.Visible = true
feed:SetAttribute("Note", "2026-10-21 Final coin feed (PLAN §8): built by Final.Coins' builder (build/coins/bake.lua), assets.json pictures; Final.Coins drives it. Unit = the plate + newest line; Bonus1-4 / Hist1-2 the rows")
cur:SetAttribute("Note", "2026-10-21 Final currency pill (PLAN §9): built by Final.Coins' builder (build/coins/bake.lua); hidden at rest, Final.Coins slides it in")
holder:SetAttribute("Note", "2026-10-21 holder of the coins flying from the coin feed to the pill (Final.Coins)")
if recording ~= nil then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return string.format("baked %d parts (CoinFeed %d, Currency %d descendants); undo step: %s", baked, #feed:GetDescendants(), #cur:GetDescendants(), tostring(recording ~= nil))
