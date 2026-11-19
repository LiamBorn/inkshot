from frame import *
add_arc('arc a150 vQ hQS b60', ahead=150.0, pv='smoother', ph='mixQS', b0=math.radians(60), b1=math.radians(180), rho_max=4.0)
names = ['turn (live)', 'arc a150 vQ hQS b60']
study_launch(names, (60,), seeded=False, n_facing=24, cursors=[(0.0, 0.0)])
study_launch(names, (30, 60, 144), seeded=True, n_facing=24, cursors=[(0.0, 0.0)])
