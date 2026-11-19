"""Geometry checks for the feel-first Tilt look: stage frame, safety scale, worst corners over the screen square,
chase (the floor / mid-height spot under a settled cursor), stage-centre drift, look-vector change, visual size of
the tilt (floor short-edge turn, wall lean, px). 3 maps x 2 downs x 5 aspects. Writes geometry.json."""
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tilt as T  # noqa: E402
M = T.M

ASPECTS = [('16:9', 16 / 9), ('19.5:9', 19.5 / 9), ('4:3', 4 / 3), ('21:9', 21 / 9), ('16:10', 16 / 10)]
H = 1080


def run(cfg=None, aspects=ASPECTS, verbose=True):
    cfg = cfg or T.TILT
    out = []
    for name, st in M.STAGES.items():
        for flip in (1, -1):
            down = (st['Down'][0] * flip, 0, st['Down'][2] * flip)
            for an, a in aspects:
                f = M.fit(st, down, a)
                fr = T.frame(f, st)
                sig = T.safety_sigma(f, st, fr, cfg)
                w = T.worst_over_screen(f, st, fr, sig, cfg)
                W = a * H
                rc0, look0 = T.rest_cam(f)
                # chase: settled cursor on the floor point / a point half the box height above it, over the stage frame
                chase_floor = chase_mid = 0.0
                centre_dx = centre_dy = 0.0
                look_change = 0.0
                for i in range(-4, 5):
                    for j in range(-4, 5):
                        cx = fr['MidX'] + fr['HalfX'] * i / 4
                        cy = fr['MidY'] + fr['HalfY'] * j / 4
                        rc, _ = T.tilt_pose(f, fr, cx, cy, sig, cfg)
                        g = M.ground_under(f, cx, cy)
                        x, y, _ = T.project(rc, f['Fov'], a, g)
                        chase_floor = max(chase_floor, math.hypot((x - cx) * W / 2, (-y - cy) * H / 2))
                        hm = (st['RoofY'] - st['FloorY']) / 2
                        # a point hm above the floor that sits under the cursor at rest (along the rest ray)
                        dv = T.sub(g, rc0.pos)
                        s = (g[1] + hm - rc0.pos[1]) / dv[1]
                        pm = T.add(rc0.pos, T.mul(dv, s))
                        x2, y2, _ = T.project(rc, f['Fov'], a, pm)
                        chase_mid = max(chase_mid, math.hypot((x2 - cx) * W / 2, (-y2 - cy) * H / 2))
                        xc, yc, _ = T.project(rc, f['Fov'], a, look0)
                        centre_dx = max(centre_dx, abs(xc) * W / 2)
                        centre_dy = max(centre_dy, abs(yc) * H / 2)
                        look_change = max(look_change, math.degrees(math.acos(max(-1, min(1, T.dot(rc.look, rc0.look))))))
                # angle and visual size at the stage's side edge (u = 1) and at the max
                b1, _ = T.angles(fr, fr['MidX'] + fr['HalfX'], fr['MidY'], sig, cfg)
                p1 = math.radians(55)
                k1 = math.tan(b1) * math.cos(p1)
                bm = sig * cfg['Bank']
                km = math.tan(bm) * math.cos(p1)
                half_px = fr['HalfX'] * W / 2
                row = dict(map=name, down=down[2], aspect=an, distance=round(f['Distance'], 1), shift=round(f['Shift'], 1),
                           frame={k: round(v, 3) for k, v in fr.items()}, half_px=round(half_px), halfY_px=round(fr['HalfY'] * H / 2),
                           sigma=round(sig, 3),
                           worst=dict(x=round(w[0], 3), bottom=round(w[1], 3), top=round(w[2], 3)),
                           chase_floor_px=round(chase_floor, 1), chase_midheight_px=round(chase_mid, 1),
                           centre_drift_px=(round(centre_dx), round(centre_dy)), look_change_deg=round(look_change, 1),
                           bank_edge_deg=round(math.degrees(b1), 1), bank_max_deg=round(math.degrees(bm), 1),
                           floor_turn_edge_deg=round(math.degrees(math.atan(k1)), 1), floor_turn_max_deg=round(math.degrees(math.atan(km)), 1),
                           wall_lean_max_deg=round(math.degrees(math.atan(math.tan(bm) / math.cos(p1))), 1),
                           shear_px_at_frame_edge_max=round(km * half_px), deg_per_px_centre=round(math.degrees(cfg['Bank']) * sig * 1.5 / cfg['Reach'] / half_px, 4))
                out.append(row)
                if verbose:
                    print(f"{name:14s} down {down[2]:+.0f} {an:6s} sigma {sig:.3f} frame halfX {fr['HalfX']:.3f} ({half_px:4.0f}px) halfY {fr['HalfY']:.3f} "
                          f"worst |x| {w[0]:.3f} y {w[1]:+.3f}..{w[2]:+.3f} | chase floor {chase_floor:4.1f}px mid {chase_mid:4.1f}px | centre drift "
                          f"({centre_dx:3.0f},{centre_dy:3.0f})px | look chg {look_change:4.1f} | bank edge {math.degrees(b1):4.1f} max {math.degrees(bm):4.1f}")
    return out


if __name__ == '__main__':
    rows = run()
    with open(os.path.join(HERE, 'geometry.json'), 'w') as fh:
        json.dump(dict(config={k: (math.degrees(v) if k in ('Bank', 'Pitch') else v) for k, v in T.TILT.items()}, rows=rows), fh, indent=1)
