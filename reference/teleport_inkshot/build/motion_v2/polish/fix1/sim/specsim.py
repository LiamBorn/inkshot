"""Python mirror of the new spec tests on the chosen Arc crane (the work copy's arcBlend), to pick thresholds before
Studio is back.  python3 specsim.py"""
import frame as F
from frame import *

KW = dict(ahead=150.0, lead_ahead=96.0, rho_max=4.0, pv='smoother', ph='mixQS', b0=math.radians(60), b1=math.radians(180), tip_max=4.0)


def arc(g, pose, look, e, turn=None):
    return blend_arc(g, pose, look, e, turn, **KW)


STAGES = {
    'Tidewater': dict(MinX=-100, MaxX=100, MinZ=-176, MaxZ=176, FloorY=0.0, RoofY=20.0),
    'TestArena': dict(MinX=-68, MaxX=68, MinZ=-100, MaxZ=100, FloorY=2.0, RoofY=24.0),
}


def facing(spot, heading):
    h = math.radians(heading)
    flat = np.array([-math.sin(h), 0.0, -math.cos(h)])
    eye = np.asarray(spot, float) + np.array([0, 5.0, 0]) - flat * 11
    return C.look_at(eye, eye + flat * math.cos(math.radians(12)) - np.array([0, math.sin(math.radians(12)), 0]))


def framing_spec():
    dt = 1 / 60
    for name, st in STAGES.items():
        fit = C.fit(st, DOWN, 16 / 9)
        corners = []
        for x in (st['MinX'], st['MaxX']):
            for z in (st['MinZ'], st['MaxZ']):
                for y in (st['FloorY'], st['RoofY']):
                    corners.append(np.array([x, y, z], float))
        centre = np.array([(st['MinX'] + st['MaxX']) / 2, (st['FloorY'] + st['RoofY']) / 2, (st['MinZ'] + st['MaxZ']) / 2])
        spots = [(0, st['FloorY'] + 4, st['MaxZ'] - 26), (0, st['FloorY'] + 4, (st['MinZ'] + st['MaxZ']) / 2), (st['MaxX'] * 0.8, st['FloorY'] + 4, st['MaxZ'] * 0.34)]
        for gname, heads in (("stage's way", (0, 22.5, -22.5, 45, -45)), ('sideways', (90, -90))):
            boxed = counted = 0
            fails = []
            for si, spot in enumerate(spots):
                for hd in heads:
                    for cursor in ((0.0, 0.0), (1.0, 0.0)):
                        g = facing(spot, hd)
                        goal = C.look_goal(fit, cursor)
                        k = 0.0
                        while True:
                            k = min(1.0, k + min(dt, 0.05) / C.OPEN_TIME)
                            if k >= 1:
                                break
                            pose, look = C.look_pose(fit, goal, C.crane_orbit(k, None))
                            cf, _, u = arc(g, pose, look, C.ease(k))
                            fov = 70 + (30 - 70) * u
                            if k >= 0.25:
                                counted += 1
                                ok = True
                                for p in corners:
                                    x, y, fr = project(cf, fov, 16 / 9, p)
                                    if not fr or abs(x) > 1 or abs(y) > 1:
                                        ok = False
                                        break
                                boxed += ok
                            if k >= 0.4:
                                x, y, fr = project(cf, fov, 16 / 9, centre)
                                if not fr or abs(x) > 1 or abs(y) > 1:
                                    fails.append((si, hd, cursor, round(k, 2), round(x, 2), round(y, 2)))
            print(f'{name:9s} {gname:12s}: box {boxed / counted * 100:5.1f}%  centre fails {len(fails)} {fails[:3]}')


if __name__ == '__main__':
    framing_spec()
