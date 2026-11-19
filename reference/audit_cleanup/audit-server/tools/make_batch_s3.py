#!/usr/bin/env python3
"""shared #3 (D4): the server-only tolerance blocks move from the Shared configs to the new server module
ServerScriptService.Server.Services.SecurityService.ValidationConfig (plan agreed with audit-gameplay 2026-11-12 ~22:0xZ).

Bases: pulled_w2/ (live copies pulled read-only in window 2, 22:27Z). The moved blocks' lines (fields AND their comments)
go to the new module verbatim, one tab less; the Shared configs keep only what client / Shared code reads:
PlayerConfig.Movement.Validation.SpeedWindow, WeaponConfig.Framework.Validation.IntervalTolerance (shells kept, so the
Shared readers' paths still index), SlideConfig.Server and NetworkConfig's Schema / RequestGate bounds (untouched).
Writes staged_s3/<path>.lua, shared3/HUNKS.md (for audit-gameplay's review) and <scratchpad>/batch_S3.lua (dry-run every
job, create the module, then apply every job).
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
BASE = os.path.join(ROOT, "pulled_w2")
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
TAB = "⇥"
R = "ReplicatedStorage.Shared."
S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."
REQ = 'require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig)'
NOTE = "-- (audit 2026-11-12, D4 / shared#3) server only"


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def base(path: str) -> str:
    return open(os.path.join(BASE, path + ".lua"), "rb").read().decode("utf-8")


def between(text: str, start: str, end: str):
    a = text.index(start)
    assert text.find(start, a + 1) < 0, ("start twice", start[:50])
    b = text.index(end, a)
    return a, b + len(end)


def outdent(lines: str) -> str:
    out = []
    for line in lines.splitlines(keepends=True):
        assert line.startswith("\t") or line.strip() == "", line
        out.append(line[1:] if line.startswith("\t") else line)
    return "".join(out)


# ---------------------------------------------------------------- the blocks
pc = base(R + "Config.PlayerConfig")
MOVE_HEAD = "\t\t-- Server sanity checks on client-owned movement (MovementValidationService). Reports only.\n\t\tValidation = {\n"
MOVE_TAIL = "\t\t\tSpawnGraceTail = 0.3,\n\t\t},\n"
a, b = between(pc, MOVE_HEAD, MOVE_TAIL)
move_block = pc[a:b]
move_inner = move_block[len(MOVE_HEAD):-len("\t\t},\n")]
SPEED_LINE = "\t\t\tSpeedWindow = 0.5, -- average speed is measured over this window\n"
assert move_inner.count(SPEED_LINE) == 1
move_moved = move_inner.replace(SPEED_LINE, "")
move_shell = (
    "\t\t-- (audit 2026-11-12, D4 / shared#3) the server's movement checks (MovementValidationService) moved to the\n"
    "\t\t-- server-only SecurityService.ValidationConfig (Movement). SpeedWindow stays: Shared/Movement/Slide reads it.\n"
    "\t\tValidation = {\n" + SPEED_LINE + "\t\t},\n"
)

SQ_HEAD = "\t\t-- Server validation of squid states (MovementValidationService). Latency tolerant, never trusting.\n\t\tValidation = {\n"
SQ_TAIL = "\t\t\tStateTimeout = 0.75, -- a squid/ink state the server cannot support for this long is demoted\n\t\t},\n"
a2, b2 = between(pc, SQ_HEAD, SQ_TAIL)
squid_block = pc[a2:b2]
squid_inner = squid_block[len(SQ_HEAD):-len("\t\t},\n")]
squid_shell = (
    "\t\t-- (audit 2026-11-12, D4 / shared#3) the server's squid-state checks (MovementValidationService) moved to the\n"
    "\t\t-- server-only SecurityService.ValidationConfig (Squid).\n"
)

wc = base(R + "Config.WeaponConfig")
W_HEAD = "\t\t-- Server validation tolerances (NetworkConfig holds the transport bounds).\n\t\tValidation = {\n"
W_TAIL = "\t\t\tHistoryDuration = 1.0, -- seconds of hitbox history kept per combatant\n\t\t},\n"
a3, b3 = between(wc, W_HEAD, W_TAIL)
weapon_block = wc[a3:b3]
weapon_inner = weapon_block[len(W_HEAD):-len("\t\t},\n")]
INTERVAL_LINE = "\t\t\tIntervalTolerance = 0.015, -- ClientTime spacing may undershoot the fire interval by this (s)\n"
assert weapon_inner.count(INTERVAL_LINE) == 1
weapon_moved = weapon_inner.replace(INTERVAL_LINE, "")
MUZZLE_OLD = "\t\t\tMuzzleSlack = 2, -- studs on top of NetworkConfig.MaxMuzzleOffset\n"
assert weapon_moved.count(MUZZLE_OLD) == 1
weapon_moved = weapon_moved.replace(MUZZLE_OLD, "\t\t\tMuzzleSlack = 2, -- studs on top of Network.MaxMuzzleOffset (below)\n")
weapon_shell = (
    "\t\t-- (audit 2026-11-12, D4 / shared#3) the server's shot checks moved to the server-only\n"
    "\t\t-- SecurityService.ValidationConfig (Weapon). IntervalTolerance stays: ShooterRules (client prediction) reads it.\n"
    "\t\tValidation = {\n" + INTERVAL_LINE + "\t\t},\n"
)

sw = base(R + "Config.SubWeaponConfig")
SW_HEAD = "\t\t-- Server validation of RequestThrowBomb (NetworkConfig holds the transport bounds).\n\t\tValidation = {\n"
SW_TAIL = "\t\t\tOriginLeadVelocitySpan = 0.1,\n\t\t},\n"
a4, b4 = between(sw, SW_HEAD, SW_TAIL)
sub_block = sw[a4:b4]
sub_inner = sub_block[len(SW_HEAD):-len("\t\t},\n")]
sub_shell = (
    "\t\t-- (audit 2026-11-12, D4 / shared#3) the server's throw checks (RequestThrowBomb) moved to the server-only\n"
    "\t\t-- SecurityService.ValidationConfig (SubWeapon).\n"
)
SW_NOTE_OLD = "\t-- \"Cooldown\". The ink cost and Validation.MinThrowInterval stay. Rollback: 0 (off).\n"
SW_NOTE_NEW = "\t-- \"Cooldown\". The ink cost and the throw spacing (server ValidationConfig.SubWeapon) stay. Rollback: 0 (off).\n"

mc = base(R + "Config.MeleeConfig")
M_BLOCK = (
    "\tServer = {\n"
    "\t\tRangeSlack = 0.75, -- studs: positions still differ a little after the rewind\n"
    "\t\tAngleSlack = 15, -- degrees: the server's aim is the request's or the relayed one, a few frames old\n"
    "\t\tCooldownSlack = 0.05, -- s: client and server round their clocks differently\n"
    "\t},\n"
)
assert mc.count(M_BLOCK) == 1
melee_inner = M_BLOCK[len("\tServer = {\n"):-len("\t},\n")]  # two tabs: becomes the module's Melee block as is

nc = base(R + "Config.NetworkConfig")
N_LINE = "\tMaxMuzzleOffset = 6.32, -- studs from the chest a claimed muzzle may be (INKWAVE 1.58 m)\n"
assert nc.count(N_LINE) == 1

module = (
    "--!strict\n"
    "--[[\n"
    "\tValidationConfig — (audit 2026-11-12, D4 / shared#3) the server's checking tolerances for client-owned movement,\n"
    "\tsquid states, shots, throws and melee swings. SERVER ONLY: they moved here from the Shared configs every client\n"
    "\tloads (PlayerConfig.Movement.Validation and .Squid.Validation, WeaponConfig.Framework.Validation,\n"
    "\tSubWeaponConfig.Framework.Validation, MeleeConfig.Server, NetworkConfig.MaxMuzzleOffset), so a client no longer\n"
    "\treads the exact limits. Pure data (no yields at require), deep-frozen like the configs.\n"
    "\tTwo fields stay in Shared because client / Shared code reads them; they are re-read here so a server reader keeps\n"
    "\tone table: Movement.SpeedWindow (Shared/Movement/Slide) and Weapon.IntervalTolerance (ShooterRules). SlideConfig.Server\n"
    "\tand NetworkConfig's Schema / RequestGate bounds stay in Shared (client or Shared code reads them).\n"
    "]]\n\n"
    "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\n\n"
    "local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)\n"
    "local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)\n"
    "local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)\n\n"
    "return Immutable.deepFreeze({\n"
    "\t-- was PlayerConfig.Movement.Validation: server sanity checks on client-owned movement (MovementValidationService).\n"
    "\t-- Reports only.\n"
    "\tMovement = {\n"
    + outdent(move_moved)
    + "\t\tSpeedWindow = PlayerConfig.Movement.Validation.SpeedWindow, -- stays in Shared (Shared/Movement/Slide reads it)\n"
    "\t},\n\n"
    "\t-- was PlayerConfig.Squid.Validation: server validation of squid states (MovementValidationService). Latency tolerant,\n"
    "\t-- never trusting.\n"
    "\tSquid = {\n"
    + outdent(squid_inner)
    + "\t},\n\n"
    "\t-- was WeaponConfig.Framework.Validation: server validation tolerances of shots (NetworkConfig holds the transport\n"
    "\t-- bounds).\n"
    "\tWeapon = {\n"
    + outdent(weapon_moved)
    + "\t\tIntervalTolerance = WeaponConfig.Framework.Validation.IntervalTolerance, -- stays in Shared (ShooterRules reads it)\n"
    "\t},\n\n"
    "\t-- was SubWeaponConfig.Framework.Validation: server validation of RequestThrowBomb.\n"
    "\tSubWeapon = {\n"
    + outdent(sub_inner)
    + "\t},\n\n"
    "\t-- was MeleeConfig.Server: the server's melee tolerances (WeaponService.Melee).\n"
    "\tMelee = {\n"
    + melee_inner
    + "\t},\n\n"
    "\t-- was NetworkConfig.MaxMuzzleOffset (the shot origin bound)\n"
    "\tNetwork = {\n"
    "\t\tMaxMuzzleOffset = 6.32, -- studs from the chest a claimed muzzle may be (INKWAVE 1.58 m)\n"
    "\t},\n"
    "})\n"
)
assert TAB not in module

M_HEADER_OLD = "\tits observed velocity (the shots' origin lead), plus Server.RangeSlack studs and Server.AngleSlack degrees.\n"
M_HEADER_NEW = "\tits observed velocity (the shots' origin lead), plus a range and an angle slack (server ValidationConfig.Melee).\n"

JOBS = [
    (R + "Config.PlayerConfig", [(move_block, move_shell), (squid_block, squid_shell)]),
    (R + "Config.WeaponConfig", [(weapon_block, weapon_shell)]),
    (R + "Config.SubWeaponConfig", [(SW_NOTE_OLD, SW_NOTE_NEW), (sub_block, sub_shell)]),
    (R + "Config.MeleeConfig", [
        (M_HEADER_OLD, M_HEADER_NEW),
        ("\tServer: { RangeSlack: number, AngleSlack: number, CooldownSlack: number },\n", ""),
        (M_BLOCK, ""),
        ("table.freeze(MeleeConfig.Server)\n", ""),
    ]),
    (R + "Config.NetworkConfig", [(N_LINE, "")]),
    # server readers
    (S + "MovementValidationService.MovementValidator", [
        ("\t            Squid.Validation.StateTimeout, or KidGround / SquidDry while the server keeps seeing\n",
         "\t            ValidationConfig.Squid.StateTimeout, or KidGround / SquidDry while the server keeps seeing\n"),
        ("local V = MOVEMENT.Validation\nlocal SQUID_V = PlayerConfig.Squid.Validation\n",
         f"local ValidationConfig = {REQ} {NOTE}\nlocal V = ValidationConfig.Movement\nlocal SQUID_V = ValidationConfig.Squid\n"),
    ]),
    (S + "MovementValidationService", [
        ("\tserver cannot support for Squid.Validation.StateTimeout is demoted (SetState) to the plausible one.\n",
         "\tserver cannot support for ValidationConfig.Squid.StateTimeout is demoted (SetState) to the plausible one.\n"),
        ("local V = PlayerConfig.Movement.Validation\n", f"local V = {REQ}.Movement {NOTE}\n"),
    ]),
    (S + "SpecialService.InkTempest", [
        ("local MAX_RISE_SPEED = PlayerConfig.Movement.Validation.MaxRiseSpeed\n",
         f"local MAX_RISE_SPEED = {REQ}.Movement.MaxRiseSpeed {NOTE}\n"),
    ]),
    (S + "WeaponService.FireValidator", [
        ("local VALIDATION = WeaponConfig.Framework.Validation\n", f"local VALIDATION = {REQ}.Weapon {NOTE}\n"),
    ]),
    (S + "WeaponService.Archetypes.Common.ServerKit", [
        ("local VALIDATION = FRAMEWORK.Validation\n", f"local VALIDATION = {REQ}.Weapon {NOTE}\n"),
    ]),
    (S + "WeaponService", [
        ("local VALIDATION = FRAMEWORK.Validation\n", f"local ValidationConfig = {REQ} {NOTE}\nlocal VALIDATION = ValidationConfig.Weapon\n"),
        ("local MAX_MUZZLE_DISTANCE = NetworkConfig.MaxMuzzleOffset + VALIDATION.MuzzleSlack",
         "local MAX_MUZZLE_DISTANCE = ValidationConfig.Network.MaxMuzzleOffset + VALIDATION.MuzzleSlack"),
    ]),
    (S + "WeaponService.Melee", [
        ("local VALIDATION = WeaponData.Framework.Validation\n",
         f"local ValidationConfig = {REQ} {NOTE}\nlocal VALIDATION = ValidationConfig.Weapon\n"),
        ("CooldownSlack = MeleeConfig.Server.CooldownSlack,", "CooldownSlack = ValidationConfig.Melee.CooldownSlack,"),
        ("Range = MeleeConfig.Range + MeleeConfig.Server.RangeSlack,", "Range = MeleeConfig.Range + ValidationConfig.Melee.RangeSlack,"),
        ("HalfAngle = MeleeConfig.HalfAngle + MeleeConfig.Server.AngleSlack,", "HalfAngle = MeleeConfig.HalfAngle + ValidationConfig.Melee.AngleSlack,"),
    ]),
    (S + "ProjectileService", [
        ("local history = HitHistory.new(FRAMEWORK.Validation.HistoryDuration)\n",
         f"local history = HitHistory.new({REQ}.Weapon.HistoryDuration) {NOTE}\n"),
    ]),
    (S + "BombService", [
        ("local VALIDATION = FRAMEWORK.Validation\n", f"local VALIDATION = {REQ}.SubWeapon {NOTE}\n"),
    ]),
    # specs
    (T + "Bombs.GrenadeCooldown.spec", [
        ("local SPACING = SubWeaponConfig.Framework.Validation.MinThrowInterval + 0.05\n",
         f"local ValidationConfig = {REQ} {NOTE}\nlocal SPACING = ValidationConfig.SubWeapon.MinThrowInterval + 0.05\n"),
        ("t.expect(SubWeaponConfig.Framework.Validation.MinThrowInterval).toBeCloseTo(0.25, 1e-9)",
         "t.expect(ValidationConfig.SubWeapon.MinThrowInterval).toBeCloseTo(0.25, 1e-9)"),
    ]),
    (T + "Movement.Integration.Validation.spec", [("local V = PlayerConfig.Movement.Validation\n", f"local V = {REQ}.Movement {NOTE}\n")]),
    (T + "Movement.LagStalls.spec", [("local V = PlayerConfig.Movement.Validation\n", f"local V = {REQ}.Movement {NOTE}\n")]),
    (T + "Movement.MovementValidator.spec", [
        ("local V = PlayerConfig.Movement.Validation\n", f"local ValidationConfig = {REQ} {NOTE}\nlocal V = ValidationConfig.Movement\n"),
        ("t.expect(time).toBeGreaterThan(PlayerConfig.Squid.Validation.StateTimeout)",
         "t.expect(time).toBeGreaterThan(ValidationConfig.Squid.StateTimeout)"),
    ]),
    (T + "Movement.Slide.spec", [("local V = MOVEMENT.Validation\n", f"local V = {REQ}.Movement {NOTE}\n")]),
    (T + "QA.Probe.ThreeHitSplat.spec", [("local VALIDATION = WeaponData.Framework.Validation\n", f"local VALIDATION = {REQ}.Weapon {NOTE}\n")]),
    (T + "Security.Integration.SpecialAndLobbyExploits.spec", [
        ("local rise = PlayerConfig.Movement.Validation.MaxRiseSpeed", f"local rise = {REQ}.Movement.MaxRiseSpeed"),
    ]),
    (T + "Squid.Integration.SquidLive.spec", [
        ("local V = PlayerConfig.Movement.Validation\n", f"local ValidationConfig = {REQ} {NOTE}\nlocal V = ValidationConfig.Movement\n"),
        ("PlayerConfig.Squid.Validation.StateTimeout + 0.6", "ValidationConfig.Squid.StateTimeout + 0.6"),
    ]),
    (T + "Squid.SquidValidation.spec", [
        ("local V = PlayerConfig.Movement.Validation\nlocal SQUID_V = PlayerConfig.Squid.Validation\n",
         f"local ValidationConfig = {REQ} {NOTE}\nlocal V = ValidationConfig.Movement\nlocal SQUID_V = ValidationConfig.Squid\n"),
    ]),
    (T + "Weapons.Archetypes.ArchetypeConfig.spec", [
        ("local MUZZLE_BOUND = NetworkConfig.MaxMuzzleOffset + WeaponData.Framework.Validation.MuzzleSlack",
         f"local ValidationConfig = {REQ} {NOTE}\nlocal MUZZLE_BOUND = ValidationConfig.Network.MaxMuzzleOffset + ValidationConfig.Weapon.MuzzleSlack"),
    ]),
    (T + "Weapons.FireValidator.spec", [("local VALIDATION = WeaponData.Framework.Validation\n", f"local VALIDATION = {REQ}.Weapon {NOTE}\n")]),
    (T + "Weapons.Integration.WeaponLive.spec", [("local VALIDATION = WeaponData.Framework.Validation\n", f"local VALIDATION = {REQ}.Weapon {NOTE}\n")]),
    (T + "Weapons.OriginLead.spec", [
        ("local VALIDATION = FRAMEWORK.Validation\nlocal SUB_VALIDATION = SubWeaponConfig.Framework.Validation\n",
         f"local ValidationConfig = {REQ} {NOTE}\nlocal VALIDATION = ValidationConfig.Weapon\nlocal SUB_VALIDATION = ValidationConfig.SubWeapon\n"),
        ("local MAX_MUZZLE = NetworkConfig.MaxMuzzleOffset + VALIDATION.MuzzleSlack",
         "local MAX_MUZZLE = ValidationConfig.Network.MaxMuzzleOffset + VALIDATION.MuzzleSlack"),
    ]),
    (T + "Weapons.ShotGeometry.spec", [
        ("toBeLessThan(NetworkConfig.MaxMuzzleOffset)", f"toBeLessThan({REQ}.Network.MaxMuzzleOffset)"),
    ]),
    (T + "Weapons.WeaponConfig.spec", [
        ("\t\tt.expect(offset).toBeLessThan(NetworkConfig.MaxMuzzleOffset)\n\t\tt.expect(framework.MuzzleFallbackForward).toBeLessThan(NetworkConfig.MaxMuzzleOffset)\n",
         f"\t\tlocal maxMuzzle = {REQ}.Network.MaxMuzzleOffset {NOTE}\n\t\tt.expect(offset).toBeLessThan(maxMuzzle)\n\t\tt.expect(framework.MuzzleFallbackForward).toBeLessThan(maxMuzzle)\n"),
    ]),
]

# my own Audit/Server spec (its live copy is specs/ = the pushed text)
AUDIT_FUTURE = (T + "Audit.Server.FutureClientTime.spec", os.path.join(ROOT, "specs", "FutureClientTime.spec.lua"), [
    ("local AHEAD = WeaponConfig.Framework.Validation.MaxFutureSkew\n", f"local AHEAD = {REQ}.Weapon.MaxFutureSkew {NOTE}\n"),
])

os.makedirs(os.path.join(ROOT, "staged_s3"), exist_ok=True)
os.makedirs(os.path.join(ROOT, "shared3"), exist_ok=True)
md = ["# shared #3: the exact hunks (audit-server, built from the live copies pulled 22:27Z)", "",
      "Every `old` must match exactly once (tabs shown as ⇥ in the push). Before / after checksums are "
      "`(h * 31 + byte) mod 2^32` over the whole Source.", ""]
lua = [
    "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
    "local APPLY = true",
    "local out = {}",
    "local jobs = {",
]
items = [(p, None, h) for p, h in JOBS] + [AUDIT_FUTURE]
for path, src_file, hunks in items:
    raw = open(src_file, "rb").read() if src_file else open(os.path.join(BASE, path + ".lua"), "rb").read()
    text = raw.decode("utf-8")
    assert TAB not in text
    before = checksum(raw)
    for i, (old, new) in enumerate(hunks, 1):
        a = text.find(old)
        assert a >= 0, f"{path} hunk {i}: not found"
        assert text.find(old, a + len(old)) < 0, f"{path} hunk {i}: matches twice"
        text = text[:a] + new + text[a + len(old):]
    out_b = text.encode("utf-8")
    after = checksum(out_b)
    with open(os.path.join(ROOT, "staged_s3", path + ".lua"), "wb") as f:
        f.write(out_b)
    md.append(f"## {path}  {before} -> {after} ({len(raw)} -> {len(out_b)} bytes)")
    md.append("")
    lua.append(f'{{ "{path}", {before}, {after}, {{')
    for old, new in hunks:
        o, n = old.replace("\t", TAB), new.replace("\t", TAB)
        md += ["old:", "```lua", o.rstrip("\n"), "```", "new:", "```lua", n.rstrip("\n") if n else "(removed)", "```", ""]
        assert "]==]" not in o + n and not o.startswith("\n")
        nn = n if not n.startswith("\n") else n  # a new text starting with a newline would lose it in a long string
        assert not nn.startswith("\n")
        lua.append(f"\t{{ [==[{o}]==], [==[{n}]==] }},")
    lua.append("} },")
    print(f"{path}: {before} -> {after}")

mod_bytes = module.encode("utf-8")
mod_sum = checksum(mod_bytes)
with open(os.path.join(ROOT, "staged_s3", S + "SecurityService.ValidationConfig.lua"), "wb") as f:
    f.write(mod_bytes)
md += [f"## NEW {S}SecurityService.ValidationConfig  {mod_sum} ({len(mod_bytes)} bytes)", "", "```lua", module.rstrip("\n"), "```", ""]
with open(os.path.join(ROOT, "shared3", "HUNKS.md"), "w", encoding="utf-8") as f:
    f.write("\n".join(md) + "\n")
mod_lua = module.replace("\t", TAB)
assert "]=====]" not in mod_lua
lua += [
    "}",
    "for _, j in jobs do",
    "\tlocal r = H.splice(j[1], j[2], j[4], false)",
    '\tlocal want = "-> " .. tostring(j[3])',
    '\tassert(string.sub(r, -#want) == want, "unexpected: " .. r)',
    "end",
    "-- the new server module first (pure data), then every reader and config",
    f'assert(H.resolve("{S}SecurityService.ValidationConfig") == nil, "ValidationConfig already exists")',
    "local module = [=====[",
    mod_lua.rstrip("\n"),
    "]=====]",
    f'table.insert(out, H.write("{S[:-1]}.SecurityService", "ValidationConfig", "ModuleScript", module, APPLY))',
    f'assert(string.find(out[#out], " {mod_sum}$") ~= nil, out[#out])',
    "if APPLY then",
    f'\tlocal ok, err = pcall(require, H.resolve("{S}SecurityService.ValidationConfig") :: any)',
    '\tassert(ok, "ValidationConfig does not load: " .. tostring(err))',
    "\tfor _, j in jobs do",
    "\t\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
    "\tend",
    "end",
    'return table.concat(out, "\\n")',
]
chunk = "\n".join(lua) + "\n"
with open(os.path.join(SCRATCH, "batch_S3_shared3.lua"), "w", encoding="utf-8") as f:
    f.write(chunk)
print(f"ValidationConfig {len(mod_bytes)} bytes {mod_sum}; batch_S3_shared3.lua {len(chunk.encode('utf-8'))} bytes; jobs {len(items)}")
