"""Optional item: stage points under the MapName / Description title (DESIGNER_TITLE 0.0198..0.40 x 0.0306..0.2222)."""
import math
import numpy as np
import cam as C

TITLE = (0.0198, 0.0306, 0.40, 0.2222)


def ndc(cf, f, p):
    v = np.asarray(p) - cf.p
    depth = float(np.dot(v, cf.look))
    t = math.tan(math.radians(f['Fov']) / 2)
    return float(np.dot(v, cf.right)) / depth / (t * f['Aspect']), float(np.dot(v, cf.up)) / depth / t


def inside(x, y):
    fx, fy = (x + 1) / 2, (1 - y) / 2
    return TITLE[0] <= fx <= TITLE[2] and TITLE[1] <= fy <= TITLE[3]


for name, st in C.STAGES.items():
    for down in ((0, 0, 1), (0, 0, -1)):
        for an, a in (('16:9', 16 / 9), ('4:3', 4 / 3), ('16:10', 1.6), ('1:1', 1.0)):
            f = C.fit(st, np.array(down, float), a)
            res = []
            for cur in ((0, 0), (-1, -1), (-0.5, -1), (0, -1), (-1, -0.5), (-0.7, -0.7)):
                look = C.new_look()
                g = C.look_goal(f, cur)
                for _ in range(200):
                    look = C.step_look(look, g, 1 / 60)
                cf, _ = C.look_pose(f, look['P'])
                n = 0
                tot = 0
                for i in range(21):
                    for j in range(21):
                        for y in (st['FloorY'], st['RoofY']):
                            p = (st['MinX'] + (st['MaxX'] - st['MinX']) * i / 20, y, st['MinZ'] + (st['MaxZ'] - st['MinZ']) * j / 20)
                            x, yy = ndc(cf, f, p)
                            tot += 1
                            n += inside(x, yy)
                res.append(f'{cur}: {n}/{tot}')
            print(name, down, an, ' | '.join(res))
