# video frame 2000x1301 -> game viewport x 1..1998, y 109.5..1240 -> 1920x1080
X0, Y0, X1, Y1 = 1.0, 109.5, 1998.0, 1240.0
SX = 1920 / (X1 - X0); SY = 1080 / (Y1 - Y0)
BOX = (X0, Y0, X1, Y1)
def to_ref(x, y): return ((x - X0) * SX, (y - Y0) * SY)
def to_src(X, Y): return (X / SX + X0, Y / SY + Y0)
