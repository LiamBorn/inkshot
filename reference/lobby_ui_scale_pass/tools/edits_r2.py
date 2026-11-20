# Lobby UI scale pass, round 2 (2026-11-20): INVENTORY card names (I1). Run: python3 splice.py edits_r2.py --out ../push_r2.lua
R = "/Users/liamsantos/Roblox Splatoon/reference/"
C = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers."

FIT = """-- (2026-11-20, lobby UI scale pass I1) a card's name keeps its one line: a long name that can't fit at the label's floor
-- size (phones, tablets: "NEON ARCADE CRATE" lost its last word below the box) drops its trailing CRATE; the card shows
-- the crate and the info panel keeps the whole name. Checked again after every build and layout (Binder._fitNames).
local function fitName(label: Instance?, name: string)
	if label == nil or not label:IsA("TextLabel") then
		return
	end
	label.Text = name
	if label.AbsoluteSize.X > 1 and not label.TextFits then
		local short = string.gsub(name, "%s+[Cc][Rr][Aa][Tt][Ee]$", "")
		if short ~= name then
			label.Text = short
		end
	end
end

function Binder._fitNames(self: any)
	for _, rec in self.cards or {} do
		if rec.card ~= nil and rec.rest ~= nil and rec.sel ~= nil then
			fitName(rec.rest:FindFirstChild("ItemName"), rec.card.Name)
			fitName(rec.sel:FindFirstChild("ItemName"), rec.card.Name)
		end
	end
end

"""

EDITS = [
    {
        "name": "InventoryScreenTabs",
        "path": C + "InventoryController.InventoryScreenTabs",
        "before": R + "inventory_v3/build/code/InventoryScreenTabs.lua",
        "edits": [
            ("function Binder._makeCard(self: any, i: number, card: any?): any\n",
             FIT + "function Binder._makeCard(self: any, i: number, card: any?): any\n"),
            ("\t\trname.Text = card.Name\n", "\t\tfitName(rname, card.Name)\n"),
            ("\t\tsname.Text = card.Name\n", "\t\tfitName(sname, card.Name)\n"),
            ("\t-- canvas\n\tlocal rows = math.ceil(slots / 3)\n",
             "\tself:_fitNames() -- (2026-11-20, scale pass I1) the cards are placed now\n\t-- canvas\n\tlocal rows = math.ceil(slots / 3)\n"),
            ("\t\tif gl ~= nil then\n\t\t\tgl.Visible = geo.Glyphs\n\t\tend\n\tend\n\tself:_thumb()\nend\n",
             "\t\tif gl ~= nil then\n\t\t\tgl.Visible = geo.Glyphs\n\t\tend\n\tend\n\tself:_fitNames() -- (2026-11-20, scale pass I1) the names on the new card size\n\tself:_thumb()\nend\n"),
        ],
    },
]
