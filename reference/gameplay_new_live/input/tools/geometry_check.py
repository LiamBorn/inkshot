#!/usr/bin/env python3
"""Offline port of TouchLayout's maths (after the 2026-10-14 edit) to pre-check MELEE / SLIDE / EMOTE / BOARD on every
TouchLayout.spec viewport, with the live HUD's map card at its TouchPosition (scale of the full screen, aspect 256:339)."""
import math

VIEWPORTS = [(844,390),(667,375),(932,430),(896,414),(800,360),(915,412),(740,360),(640,360),(1024,768),(1180,820),
             (1366,1024),(1280,800),(962,601),(1920,1080),(390,844),(375,667),(768,1024),(1280,720),(2560,1080),
             (1131,770),(1435,770)]
BUTTONS = {"Fire":((-266,-120),180),"Squid":((-441,-95),130),"Jump":((-91,-95),130),"SubWeapon":((-441,-245),116),
           "Special":((-91,-245),116),"Reload":((-200,-272),84),"Zoom":((-330,-272),84),
           "Melee":((-200,-372),84),"Slide":((-91,-372),94)}
SLOP = 14
def hud_scale(w,h):
    s = min(w/1920,h/1080); s = max(s, min(w/1600,h/760)); return min(max(s,0.35),4)
def touch_scale(hs): return min(max(hs,0.35),0.72)
def circle_rect(c,r,rect,gap=0):
    (x0,y0,x1,y1)=rect; x0-=gap;y0-=gap;x1+=gap;y1+=gap
    nx=min(max(c[0],x0),x1); ny=min(max(c[1],y0),y1)
    return math.hypot(c[0]-nx,c[1]-ny) < r
def rects(a,b,gap=0): return a[0] < b[2]+gap and b[0] < a[2]+gap and a[1] < b[3]+gap and b[1] < a[3]+gap
def card(w,h):
    sw, sh = 0.0932291672*w, 0.219444439*h
    ratio = 256/339
    if sw/sh > ratio: sw = sh*ratio
    else: sh = sw/ratio
    cx, cy = 0.0591145828*w, 0.211574078*h
    return (cx-sw/2, cy-sh/2, cx+sw/2, cy+sh/2)
bad = 0
for (w,h) in VIEWPORTS:
    hs = hud_scale(w,h); sc = touch_scale(hs); portrait = h > w
    lift = -270 if portrait else 0
    btn = {n:((w+o[0]*sc, h+(o[1]+lift)*sc), s/2*sc) for n,(o,s) in BUTTONS.items()}
    stick = ((340*sc, h+(-200+lift)*sc), 125*sc)
    m = card(w,h)
    settings = (m[2]+14*hs, m[1], m[2]+14*hs+112*hs, m[1]+112*hs)
    inspect = (settings[0], settings[3]+14*hs, settings[2], settings[3]+14*hs+112*hs)
    emote = (m[0], m[3]+14*hs, m[0]+112*hs, m[3]+14*hs+112*hs)
    board = (emote[0], emote[3]+14*hs, emote[2], emote[3]+14*hs+112*hs)
    killfeed = (0.78*w, 0.08*h, 0.99*w, 0.37*h)
    probs = []
    for name,r in (("Emote",emote),("Board",board)):
        if r[2] > w or r[3] > h: probs.append(name+" off screen")
        for other,(c,rad) in list(btn.items())+[("Stick",stick)]:
            if circle_rect(c,rad,r): probs.append(f"{other} x {name}")
        for oname,o in (("Settings",settings),("Inspect",inspect),("Card",m)):
            if rects(r,o): probs.append(f"{name} x {oname}")
    if rects(emote,board): probs.append("Emote x Board")
    for name in ("Melee","Slide"):
        c,rad = btn[name]
        if circle_rect(c,rad,killfeed,2): probs.append(name+" x KillFeedZone")
        for other,(c2,r2) in btn.items():
            if other != name and math.hypot(c[0]-c2[0],c[1]-c2[1]) < rad+r2: probs.append(f"{name} x {other}")
        if c[1]-rad < 0 or c[0]+rad > w: probs.append(name+" off screen")
    # special top edge still special
    sc_, sr = btn["Special"]; top = (sc_[0], sc_[1]-(sr+SLOP*sc/2))
    best=None;bd=1e9
    for n,(c,r) in btn.items():
        d=math.hypot(top[0]-c[0],top[1]-c[1])
        if d <= r+SLOP*sc and d < bd: best=n;bd=d
    if best != "Special": probs.append("Special top edge -> "+str(best))
    # old zone check (inset) for info
    print(f"{w}x{h} hs={hs:.3f} card=({m[0]:.0f},{m[1]:.0f},{m[2]:.0f},{m[3]:.0f}) emote y {emote[1]:.0f}-{emote[3]:.0f} board y {board[1]:.0f}-{board[3]:.0f} slide top {btn['Slide'][0][1]-btn['Slide'][1]:.0f} kf bottom {0.37*h:.0f} stick top {stick[0][1]-stick[1]:.0f} {'OK' if not probs else probs}")
    bad += len(probs)
print("problems:", bad)
