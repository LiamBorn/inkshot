# Builds tools/pf_weaponsfinal2.py from tools/pf_weaponsfinal.py (round 4, 21:3xZ): the push of pf_weaponsfinal was refused
# by the compile gate ("Out of local registers ... followFocus: exceeded limit 200": its nine new locals sit in the bind
# function, at Luau's 200-register limit). Same changes, but the counters' memo, the tab bases and the stage step live in
# ONE local table (`held`), so the bind function gains one register instead of nine. Hunks 1-3 and 7 are unchanged.
import runpy, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
old = runpy.run_path(os.path.join(ROOT, "tools", "pf_weaponsfinal.py"))
H = [list(h) for h in old["HUNKS"]]
assert len(H) == 9
NEW4 = (
    "\tlocal lastCoinsText = \"\"\n"
    "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the kills and coins counters are formatted again only when their whole\n"
    "\t-- number changed (fmt is a pure function of it; it ran twice every frame); TabBaseT: each tab texture's recorded base\n"
    "\t-- (WFBaseT) once this binder has set it; StageDt / StepStage: Step's stage step, made once (below). One table, not\n"
    "\t-- nine locals: this function is at Luau's limit of 200 local registers\n"
    "\tlocal held: any = { KillsN = nil, KillsText = \"\", CoinsN = nil, CoinsText = \"\", TabBaseT = {}, StageDt = 0 }\n"
    "\tfunction held.Kills(): string\n"
    "\t\tlocal n = math.round(killsV.V)\n"
    "\t\tif n ~= held.KillsN then\n"
    "\t\t\theld.KillsN, held.KillsText = n, fmt(n)\n"
    "\t\tend\n"
    "\t\treturn held.KillsText\n"
    "\tend\n"
    "\tfunction held.Coins(): string\n"
    "\t\tlocal n = math.round(coinsV.V)\n"
    "\t\tif n ~= held.CoinsN then\n"
    "\t\t\theld.CoinsN, held.CoinsText = n, fmt(n)\n"
    "\t\tend\n"
    "\t\treturn held.CoinsText\n"
    "\tend\n"
    "\tlocal function paint(force: boolean)\n"
)
NEW5 = (
    "\t\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) a base this binder set itself (its own restore clears it, and\n"
    "\t\t\t\t\t-- only its Destroy runs that) is kept in held.TabBaseT; one found on the attribute is still read every frame, as before\n"
    "\t\t\t\t\tlocal base: any = held.TabBaseT[i]\n"
    "\t\t\t\t\tif base == nil then\n"
    "\t\t\t\t\t\tbase = tex:GetAttribute(\"WFBaseT\")\n"
    "\t\t\t\t\tend\n"
    "\t\t\t\t\tif base == nil then\n"
)
NEW6 = (
    "\t\t\t\t\t\t\ttex:SetAttribute(\"WFBaseT\", nil)\n\t\t\t\t\t\tend)\n"
    "\t\t\t\t\t\theld.TabBaseT[i] = base\n"
    "\t\t\t\t\tend\n"
)
NEW8 = (
    "\t\tlocal killsText = killsFixed or held.Kills() -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted on a change\n"
    "\t\tif (P.KillsCount :: TextLabel).Text ~= killsText then\n"
    "\t\t\tsetText(P.KillsCount, killsText)\n"
    "\t\tend\n"
    "\t\tif P.Coins ~= nil and P.Coins.Amount ~= nil then\n"
    "\t\t\tlocal text = held.Coins() -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted on a change\n"
)
NEW9 = (
    "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) Step's stage step, made once (a new closure every frame before)\n"
    "\tfunction held.StepStage()\n"
    "\t\tstage:Step(held.StageDt)\n"
    "\tend\n"
    "\n"
    "\tfunction self.Step(_self: any, dt: number)\n"
    "\t\tif destroyed then\n"
    "\t\t\treturn\n"
    "\t\tend\n"
    "\t\tlocal d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)\n"
    "\t\tm:Step(d)\n"
    "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the same pcall and warning as safe(), without its closure and pack\n"
    "\t\theld.StageDt = d\n"
    "\t\tlocal stepped, problem = pcall(held.StepStage)\n"
    "\t\tif not stepped then\n"
    "\t\t\twarn(\"[WeaponsScreenFinal] \" .. tostring(problem))\n"
    "\t\tend\n"
)
H[3][1], H[4][1], H[5][1], H[7][1], H[8][1] = NEW4, NEW5, NEW6, NEW8, NEW9
with open(os.path.join(ROOT, "tools", "pf_weaponsfinal2.py"), "w", encoding="utf-8") as f:
    f.write("# client_ui_lobby#33 (round 4 perf): WeaponsScreenFinal, as tools/pf_weaponsfinal.py but with its new state in ONE local\n")
    f.write("# table (`held`): pf_weaponsfinal's nine new locals took the bind function past Luau's 200 registers (compile gate, 21:25Z).\n")
    f.write("PATH = %r\n" % old["PATH"])
    f.write("HUNKS = [\n")
    for o, n in H:
        f.write("    (%r, %r),\n" % (o, n))
    f.write("]\n")
print("wrote tools/pf_weaponsfinal2.py")
