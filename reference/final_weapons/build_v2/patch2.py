import os, json
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'code'))
E = [
(r'''		-- the tabs' colours and their halftone
		for i, n in N.Tabs do
''', r'''		-- (2026-11-08) FAVORITE: white while it's on, like the open tab
		if N.Favorite ~= nil then
			local favOn = N.Favorite.On.V
			local favButton: any = P.Favorite
			favButton.ImageColor3 = C.Tab:Lerp(C.White, favOn)
			if P.FavoriteLabel ~= nil then
				P.FavoriteLabel.TextColor3 = C.White:Lerp(C.Black, favOn)
			end
		end
		-- the tabs' colours and their halftone
		for i, n in N.Tabs do
'''),
(r'''			parts.LockCoin = first(lock, "Coin")
''', r'''			parts.LockCoin = first(lock, "Coin")
			parts.LockShade, parts.LockShadeSel = first(lock, "Shade"), first(lock, "ShadeSel") -- (2026-11-08) the dark shade, in each look's shape
'''),
(r'''					return inst ~= p[name] and ((name == "Lock" and inst == p.LockIcon) or inst.Name == "UiFxHitArea")
''', r'''					return inst ~= p[name] and ((name == "Lock" and (inst == p.LockIcon or (p.LockShadeSel ~= nil and (inst == p.LockShade or inst == p.LockShadeSel)))) or inst.Name == "UiFxHitArea")
'''),
(r'''		if p.LockIcon ~= nil then
			faders.LockIcon = Motion.fader(p.LockIcon)
		end
''', r'''		if p.LockIcon ~= nil then
			faders.LockIcon = Motion.fader(p.LockIcon)
		end
		if p.LockShadeSel ~= nil and p.LockShade ~= nil then
			faders.LockShade = Motion.fader(p.LockShade)
			faders.LockShadeSel = Motion.fader(p.LockShadeSel)
		end
'''),
(r'''			elseif name == "LockIcon" then
				a *= math.clamp(c.LockV.V, 0, 1) * c.LockA.V
''', r'''			elseif name == "LockIcon" then
				a *= math.clamp(c.LockV.V, 0, 1) * c.LockA.V
			elseif name == "LockShade" then
				a *= math.clamp(c.LockV.V, 0, 1) * restIn
			elseif name == "LockShadeSel" then
				a *= math.clamp(c.LockV.V, 0, 1) * selIn
'''),
]
name='WeaponsScreenFinal.lua'
s=open(name,encoding='utf-8').read()
for a,b in E:
    assert s.count(a)==1,(a[:60],s.count(a))
    s=s.replace(a,b)
open(name,'w',encoding='utf-8').write(s)
h=0
b=s.encode('utf-8')
for x in b: h=(h*31+x)%4294967296
print(name,len(b),h)
t=open('../template_weapons.lua',encoding='utf-8').read()
a='''	box(icon, 69.7, 43, 35, 40.95, CARD, CARD)
'''
assert t.count(a)==1
t=t.replace(a,a+'''	local shadeSel = shade:Clone() -- the Selected look's shape: the dark shade over a selected locked card
	shadeSel.Name = "ShadeSel"
	shadeSel.Image = A.sel_face
	shadeSel.ImageColor3 = Color3.fromHex("0B0B10")
	shadeSel.ImageTransparency = 0.28
	shadeSel.ZIndex = 1
	shadeSel.Parent = lock
	box(shadeSel, 5, 5, 165, 166, CARD, CARD)
''')
a2='''local UI = game.StarterGui.UI
local live = UI.WeaponsScreen
'''
assert t.count(a2)==1
open('../template_weapons.lua','w',encoding='utf-8').write(t)
print('template ok')
