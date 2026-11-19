"""Response curve of the proposal vs the clip's measured bank (per frame) and v1's yaw."""
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import geom as G
from plot import Chart
rows = json.load(open(os.path.join(os.path.dirname(HERE), 'tools', 'final_rows.json')))
P = G.PROPOSAL
ch = Chart(1000, 560, 'Left/right look amount vs cursor x: proposal bank 18x - 3x^3 (15 at the edge) vs clip vs v1', 'cursor x (-1 left edge .. 1 right edge)', 'degrees')
ch.series([(r['cur_x'], r['bank']) for r in rows if r['cur_x'] is not None], (120, 120, 120), 'clip: measured bank per frame (|x| <= 0.70)', dots=True)
xs = [i / 100 for i in range(-100, 101)]
ch.series([(x, math.degrees(G.look_angles(P, x, 0, 1)[0])) for x in xs], (30, 110, 220), 'proposal: bank (tray tilt)')
ch.series([(x, 17.36 * x) for x in xs if abs(x) <= 0.7], (230, 140, 30), 'clip fit 17.4 x (measured range)')
ch.series([(x, 11 * x) for x in xs], (220, 80, 60), 'v1: yaw 11 x (about the vertical)')
ch.save(os.path.join(HERE, 'plot_response_curve.png'))
ch = Chart(1000, 460, 'Up/down look amount vs cursor y (y down): proposal vs v1', 'cursor y (-1 top .. 1 bottom)', 'pitch change (deg, + steeper)')
ch.series([(y, math.degrees(G.look_angles(P, 0, y, 1)[2])) for y in xs], (40, 170, 90), 'proposal: +12y-2y^3 below, +9.6y-1.6y^3 above')
ch.series([(y, 5 * y) for y in xs], (220, 80, 60), 'v1: 5 y')
ch.series([(y, 13 * y) for y in xs if abs(y) <= 0.1], (120, 120, 120), 'clip ~13 y (|y| <= 0.09 only)')
ch.save(os.path.join(HERE, 'plot_pitch_curve.png'))
print('ok')
