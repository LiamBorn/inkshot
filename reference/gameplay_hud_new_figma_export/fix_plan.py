"""GameplayHUDNew plan fixes (run once on plan_raw.lua, before prepare.py). From reference/gameplay_hud_new/PLAN.md §2:
- C1 abilities: Figma draws each slot rotated -90 with its insides turned back; Roblox can't clip inside a rotated
  frame, so AbilityX/G/Z are straightened (Base keeps r=-90 so its art looks the same, Names / Count / Key are
  re-positioned upright). New parts: Clip (110x110, clips the liquid only) > Cooldown (the Figma fill, anchored to the
  bottom, height = time left), Icon (empty, oversized 126x116 at (-8,-34), filled by the binder). Layer order:
  Base, Clip, Icon, Names, Count, Key (Count / Key in front of the icon, outlined dark). The Slot wrapper is dropped.
- C2 gun slots: straightened the same way (Base r=-90). Render is oversized: 120 % x 124 % of the slot at (-8 %, -36 %),
  tilted -12 deg. The slot numbers move to GunSlots.Numbers (Num1-3), a layer above all three slots, outlined dark.
- C3 WeaponName: 420 px, right edge kept (long names), texts right-aligned; Bar is sized by the binder.
- C5 KeyBar: EmoteLabel reads "Emote" (the binder swaps to "Drop" while carrying the flag), 64 px right-aligned;
  the Menu keycap reads "K".
- C11 HP texts unchanged (Cur / Max filled by code).
- C13 roster: HP.Fill becomes a native frame (gradient #DAFA19 -> #6AF105, white inner rim); the Figma OVERLAY rim
  can't be native, so it is a 0.7-transparent white UIStroke. Rank 46.4 px, Kills 64 px ("100"), centred.
- Room for longer values: Points Score 100 px, Clock Time 90 px ("10:00"), CoinFeed texts 320 px (left kept, left-aligned),
  Callout Team 320 px (right kept) / Rest 900 px (left kept), Version 520 px.
- C7 Countdown.Ring: a white picture tinted #D8FFCA (post_prepare.py whitens it) so the code can tint it red.
- rects.txt drops the 12 roster Fill pictures (rects_raw.txt keeps the planner's copy)."""
import os, re, sys
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import load, save, head, names, get, sub, align, widen

lines = load("plan_raw.lua")
nm = names(lines)
byi = {head(l)[0]: l for l in lines}
next_i = max(byi) + 1
dropped_imgs = []
OUT = '{10,7,18,0,2.5}'


def new_i():
    global next_i
    next_i += 1
    return next_i - 1


def setf(line, key, value):
    """Set a scalar field, adding it after the head if it is missing."""
    if re.search(r"[{,]" + key + r"=", line):
        return sub(line, key, value)
    return re.sub(r'(n="\w+")', r'\1,%s=%s' % (key, value), line, count=1)


def unrot(cx, cy, size):
    """A point in a -90-rotated square slot's own frame -> the upright slot's frame."""
    return cy, size - cx


def fmt(v):
    return "%g" % round(v, 2)


out = []
skip = set()
# ---------------------------------------------------------------- abilities (rebuilt as a block)
ability_blocks = {}
for A in [i for i, (n, p) in nm.items() if n in ("AbilityX", "AbilityG", "AbilityZ")]:
    kids = lambda p: [i for i, (n, pp) in nm.items() if pp == p]
    slot = [i for i in kids(A) if nm[i][0] == "Slot"][0]
    base = [i for i in kids(slot) if nm[i][0] == "Base"][0]
    names_i = [i for i in kids(slot) if nm[i][0] == "Names"][0]
    key = [i for i in kids(A) if nm[i][0] == "Key"][0]
    cool = [i for i in kids(A) if nm[i][0] == "Cooldown"][0]
    fill = [i for i in kids(cool) if nm[i][0] == "Fill"][0]
    count = [i for i in kids(cool) if nm[i][0] == "Count"][0]
    sub_names = []
    stack = [names_i]
    while stack:
        x = stack.pop(0)
        sub_names.append(x)
        stack += sorted(kids(x))
    skip |= {slot, base, key, cool, fill, count} | set(sub_names)
    a = re.sub(r",r=-90", "", byi[A])
    blk = [a]
    blk.append(sub(sub(sub(byi[base], "p", A), "cx", "55"), "cy", "55").replace('n="Base",', 'n="Base",r=-90,'))
    clip, cd = new_i(), new_i()
    blk.append('{i=%d,p=%d,k="F",n="Clip",cx=55,cy=55,w=110,h=110,corner=5,clip=1}' % (clip, A))
    # Cooldown: the Figma fill (in the slot's turned frame, its width = time left) -> upright, height = time left
    frac = get(byi[fill], "w") / 110.0
    h = round(110 * frac, 1)
    grad = re.search(r"grad=\{rot=[-\d.]+,(keys=\{.*?\}\})\}", byi[fill]).group(1)
    blk.append('{i=%d,p=%d,k="F",n="Cooldown",cx=55,cy=%s,w=110,h=%s,grad={rot=90,%s},corner=5}' % (cd, clip, fmt(110 - h / 2), fmt(h), grad))
    blk.append('{i=%d,p=%d,k="L",n="Icon",cx=55,cy=24,w=126,h=116}' % (new_i(), A))
    # Names: Slot shares the ability's box, so its frame is the ability's turned frame
    ncx, ncy = unrot(get(byi[names_i], "cx"), get(byi[names_i], "cy"), 110)
    nl = sub(sub(sub(byi[names_i], "p", A), "cx", fmt(ncx)), "cy", fmt(ncy))
    blk.append(re.sub(r",r=90", "", nl))
    blk += [byi[x] for x in sub_names[1:]]
    # Count: Cooldown's box starts at the slot's top-left in every slot (x 0 .. w, y 0 .. 110)
    c0x = get(byi[cool], "cx") - get(byi[cool], "w") / 2
    c0y = get(byi[cool], "cy") - get(byi[cool], "h") / 2
    ccx, ccy = unrot(get(byi[count], "cx") + c0x, get(byi[count], "cy") + c0y, 110)
    cl = sub(sub(sub(byi[count], "p", A), "cx", fmt(ccx)), "cy", fmt(ccy))
    cl = re.sub(r",r=90", "", cl)
    cl = widen(cl, 64, "C")
    cl = cl.rstrip("}") + ",tstroke=%s}" % OUT if "tstroke" not in cl else cl
    blk.append(cl)
    kcx, kcy = unrot(get(byi[key], "cx"), get(byi[key], "cy"), 110)
    kl = sub(sub(byi[key], "cx", fmt(kcx)), "cy", fmt(kcy))
    kl = widen(re.sub(r",r=90", "", kl), 24, "C")
    blk.append(kl.rstrip("}") + ",tstroke=%s}" % OUT)
    ability_blocks[A] = blk

# ---------------------------------------------------------------- gun slots
gun = [i for i, (n, p) in nm.items() if n == "GunSlots"][0]
slots = {n: i for i, (n, p) in nm.items() if p == gun and n.startswith("Slot")}
numbers_lines = []
for sname, S in sorted(slots.items()):
    size = get(byi[S], "w")
    kids = [i for i, (n, p) in nm.items() if p == S]
    badge = [i for i in kids if nm[i][0] == "Badge"][0]
    keyt = [i for i, (n, p) in nm.items() if p == badge][0]
    skip |= {badge, keyt}
    bx, by = unrot(get(byi[badge], "cx"), get(byi[badge], "cy"), size)
    gx = get(byi[S], "cx") - size / 2 + bx
    gy = get(byi[S], "cy") - size / 2 + by
    t = re.search(r',t="(\d)"', byi[keyt]).group(1)
    numbers_lines.append('{i=%d,p=NUMBERS,k="T",n="Num%s",cx=%s,cy=%s,w=20,h=23.1,ts=23.1,t="%s",tstroke=%s,tshadow={0,1,0,0,0,0.4}}'
                         % (new_i(), t, fmt(gx), fmt(gy), t, OUT))

# ---------------------------------------------------------------- the rest, line by line
wn = [i for i, (n, p) in nm.items() if n == "WeaponName"][0]
for line in lines:
    i, p, k, n = head(line)
    if i in skip:
        continue
    if i in ability_blocks:
        out += ability_blocks[i]
        continue
    parent = nm.get(p, ("", 0))[0]
    gp = nm.get(nm.get(p, ("", 0))[1], ("", 0))[0]
    if n == "Fill" and parent == "HP":
        dropped_imgs.append(re.search(r'img="(R\d+)"', line).group(1))
        line = '{i=%d,p=%d,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11}' % (i, p)
    elif n == "Rank":
        line = widen(line, 46.4, "C")
    elif n == "Kills":
        line = widen(line, 64, "C")
    elif n == "Score" and k == "T":
        line = widen(line, 100, "C")
    elif n == "Time" and parent == "Clock":
        line = widen(line, 90, "C")
    elif n == "Text" and parent in ("Line1", "Line2"):
        line = align(widen(line, 320, "L"), "L")
    elif n == "Team" and parent == "Callout":
        line = align(widen(line, 320, "R"), "R")
    elif n == "Rest" and parent == "Callout":
        line = align(widen(line, 900, "L"), "L")
    elif n == "Label" and parent == "Version":
        line = widen(line, 520, "C")
    elif i in slots.values():
        line = re.sub(r",r=-90", "", line)
    elif n == "Base" and parent.startswith("Slot") and gp == "GunSlots":
        line = line.replace('n="Base",', 'n="Base",r=-90,')
    elif n == "Render" and parent.startswith("Slot"):
        s = get(byi[p], "w")
        line = re.sub(r",r=90", "", line)
        line = sub(sub(sub(sub(line, "cx", fmt(0.52 * s)), "cy", fmt(0.26 * s)), "w", fmt(1.2 * s)), "h", fmt(1.24 * s))
        line = line.replace('n="Render",', 'n="Render",r=-12,')
    elif i == wn:
        line = sub(widen(line, 420, "R"), "cx", fmt(get(line, "cx") + get(line, "w") / 2 - 210))
    elif p == wn:                                      # the five rarity states fill the 420 px frame
        line = sub(sub(line, "cx", "210"), "w", "420")
    elif nm.get(p, ("", 0))[1] == wn and n == "Bar":
        line = sub(line, "cx", fmt(get(line, "cx") + 248))
    elif nm.get(p, ("", 0))[1] == wn and n == "Text":
        line = align(widen(sub(line, "cx", fmt(get(line, "cx") + 248)), 420, "R"), "R")
    elif n == "EmoteLabel":
        line = align(widen(line.replace('t="Drop"', 't="Emote"'), 64, "R"), "R")
    elif n == "Ring" and parent == "Countdown":           # C7: whitened by post_prepare.py so the binder can turn it red
        line = line.replace('n="Ring",', 'n="Ring",tint={216,255,202},')
    elif n == "Key" and parent == "MenuKey":
        line = line.replace(',t="M"', ',t="K"')
    out.append(line)
# Numbers: the last child of GunSlots, covering its box, above every slot
numbers_i = new_i()
def under(i, anc):
    while i:
        if i == anc:
            return True
        i = nm.get(i, ("", 0))[1]
    return False
last = max(idx for idx, l in enumerate(out) if under(head(l)[0], gun))
gw, gh = get(byi[gun], "w"), get(byi[gun], "h")
block = ['{i=%d,p=%d,k="F",n="Numbers",cx=%s,cy=%s,w=%s,h=%s}' % (numbers_i, gun, fmt(gw / 2), fmt(gh / 2), fmt(gw), fmt(gh))]
block += [l.replace("p=NUMBERS", "p=%d" % numbers_i) for l in numbers_lines]
out[last + 1:last + 1] = block

save("plan_fixed.lua", out)
if not os.path.exists("rects_raw.txt"):
    os.rename("rects.txt", "rects_raw.txt")
rects = [r for r in open("rects_raw.txt").read().strip().split(";") if r.split()[0] not in dropped_imgs]
open("rects.txt", "w").write(";".join(rects))
print(len(out), "lines;", len(dropped_imgs), "HP fill pictures dropped;", len(rects), "rects left; next i", next_i)
