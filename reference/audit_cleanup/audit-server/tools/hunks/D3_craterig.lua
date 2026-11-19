-- path: ServerScriptService.Server.Services.AdminService.Commands.craterig
-- D3 (server_meta#10, client_ui_meta#3): rigging is a Studio test tool; live servers refuse it.
return {
	{ [==[⇥  own crates only, never saved; the next rig replaces it. Logged (ctx.Log) besides the admin audit line.]==], [==[⇥  own crates only, never saved; the next rig replaces it. Logged (ctx.Log) besides the admin audit line.
⇥(audit 2026-11-12, D3 / server_meta#10) Studio only: crates are paid random items (gems), so a live server never rigs
⇥a roll (CrateService:Rig refuses there too).]==] },
	{ [==[local function run(ctx: any, tier: any, count: any): any
⇥local service = crateService(ctx)]==], [==[local function run(ctx: any, tier: any, count: any): any
⇥if ctx.IsStudio ~= true then -- (audit 2026-11-12, D3 / server_meta#10)
⇥⇥return ctx.Fail("Crate rigging is a Studio test tool: never on a live server")
⇥end
⇥local service = crateService(ctx)]==] },
	{ [==[⇥Description = "Force the rarity of your own next crate rolls (this server only)",]==], [==[⇥Description = "Force the rarity of your own next crate rolls (Studio only)",]==] },
}
