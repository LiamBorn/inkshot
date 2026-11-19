--!strict
--[[
	UpdateLog: the cards of the lobby's Update List (WHAT'S NEW, the top bar's "Update List" button). Data only:
	Shared.UpdateLogModel checks and sorts it, UpdateListController draws it.
	(2026-11-11, Update List build, ul-data; reference/update_list/PLAN.md section 4b, picks D3 / D12 / D14 / D15 / D23)

	HOW TO ADD AN UPDATE
	1. Make the card's picture: 700 x 672 pixels (twice the card's 350 x 336 picture box). The top ~106 px is the
	   pop-out zone (your object may stick up out of the dark square there); the bottom 58 px hides under the white
	   panel. The Figma frame "Update Picture Template" (Splatoon UI > InkShot, node 2033:41) is the guide.
	2. Upload the picture (Asset Manager or the Creator Hub) and copy its id: "rbxassetid://" followed by its number.
	3. Add one block per news card at the END of the list below (the list is oldest first):
		{
			Update = 6,
			Name = "TIDE POOL SKIN",
			Description = "A new skin for the Ink AK, only in the Koi Crate this week.",
			Image = "rbxassetid://123456789",
			Date = "2026-11-12",
		},
	   - Update: the number on the card's white panel ("UPDATE 6"), a whole number from 1 up. Give every card of
	     one update the same number: they show together, in the order you wrote them. Use a new, higher number for
	     each new update.
	   - Name: the card's title, 1 to 40 characters, shown as written (the samples use capitals).
	   - Description: 1 to 300 characters. A card shows about 105 of them and ends with "..."; clicking the card
	     shows all of it.
	   - Image: the picture's id from step 2.
	   - Date: the update's date written "YYYY-MM-DD" (shown as "12 Nov 2026" on the opened card).
	4. Publish. Every server started after the publish shows it: the newest Update first, 4 cards a page (3 on
	   phones and tablets), the "UPDATE N" tag, a shine on cards a player hasn't seen, and the list opens by
	   itself once for each player whose saved LastSeenUpdate setting is below the newest Update.
	A block with a mistake is skipped and Studio's Output says which block and why; the screen never breaks. With no
	valid block at all, the top bar's Update List button keeps saying "Soon!".
	The ten blocks below are samples made from the game's own renders: placeholder copy for you to replace.
]]

export type Block = {
	Update: number, -- the number on the card's white panel ("UPDATE 5")
	Name: string, -- the card's title, 1-40 characters
	Description: string, -- 1-300 characters
	Image: string, -- "rbxassetid://<the uploaded picture's number>", 700 x 672
	Date: string, -- "YYYY-MM-DD"
}

local UpdateLog: { Block } = {
	-- Update 3 (28 Oct 2026)
	{
		Update = 3,
		Name = "ROCKET LAUNCHER",
		Description = "The rocket launcher joins the arsenal. A big splash, a slow reload and a lot of fun. Find it on the Weapons screen.",
		Image = "rbxassetid://76316938167879",
		Date = "2026-10-28",
	},
	{
		Update = 3,
		Name = "36 NEW SKINS",
		Description = "Open crates to collect weapon skins, then wear a different one on every gun.",
		Image = "rbxassetid://102114117333381",
		Date = "2026-10-28",
	},
	{
		Update = 3,
		Name = "RAIN CLOUD",
		Description = "A new special: call down a cloud that rains your ink across the enemy's turf.",
		Image = "rbxassetid://106138414045781",
		Date = "2026-10-28",
	},
	-- Update 4 (4 Nov 2026)
	{
		Update = 4,
		Name = "FREE FOR ALL",
		Description = "Everyone for themselves on the Testing Map: 24 spawn points and a 3 second shield every time you drop in.",
		Image = "rbxassetid://98291442862906",
		Date = "2026-11-04",
	},
	{
		Update = 4,
		Name = "SPLASH SPECIAL",
		Description = "Fill your special meter, then hit Q to burst a wave of ink all around you.",
		Image = "rbxassetid://84329480351948",
		Date = "2026-11-04",
	},
	{
		Update = 4,
		Name = "INK GRENADES",
		Description = "Press G to throw an ink grenade. It bursts into a big puddle of your team's colour.",
		Image = "rbxassetid://104528174874275",
		Date = "2026-11-04",
	},
	-- Update 5 (10 Nov 2026)
	{
		Update = 5,
		Name = "WEAPON INSPECT",
		Description = "Press V to pull out your gun and spin it around. Check every skin you own up close, then jump straight back into the fight.",
		Image = "rbxassetid://80668492854686",
		Date = "2026-11-10",
	},
	{
		Update = 5,
		Name = "PARTIES ARE HERE!",
		Description = "Team up with up to 3 friends. Invite them from the lobby, pick a mode together and queue as one team. Your party leader starts every match, and you stay together between matches.",
		Image = "rbxassetid://79973072185837",
		Date = "2026-11-10",
	},
	{
		Update = 5,
		Name = "SNIPER REBUILT",
		Description = "A brand new model, a longer laser and a cleaner charge shot. Line up those long shots!",
		Image = "rbxassetid://136812102879088",
		Date = "2026-11-10",
	},
	{
		Update = 5,
		Name = "THIRD PERSON",
		Description = "Pick 1st or 3rd person in Settings, under Controls. Your shots still land right on the crosshair.",
		Image = "rbxassetid://103759012617544",
		Date = "2026-11-10",
	},
}

-- (audit 2026-11-13, shared#39) Read-only: the blocks and the list are frozen, so no script can change them by mistake
-- (Shared.UpdateLogModel only reads them and copies what it shows). Edit the blocks above as before.
for _, block in UpdateLog do
	if type(block) == "table" and not table.isfrozen(block) then
		table.freeze(block)
	end
end
return table.freeze(UpdateLog)
