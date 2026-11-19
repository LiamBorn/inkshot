# vector tracing: marching squares -> simplified closed loops -> SVG path data (1080-space coordinates)
import numpy as np
def contours(F, level=0.5):
    P = np.pad(F.astype(float), 1, mode='constant', constant_values=min(F.min(), level - 1))
    B = P >= level
    code = (B[:-1, :-1] * 1) + (B[:-1, 1:] * 2) + (B[1:, 1:] * 4) + (B[1:, :-1] * 8)
    ys, xs = np.nonzero((code != 0) & (code != 15))
    def pt(e):
        y, x, k = e
        if k == 0: a, b = P[y, x], P[y, x + 1]; t = (level - a) / (b - a); return (x + t - 1.0, y - 1.0)
        a, b = P[y, x], P[y + 1, x]; t = (level - a) / (b - a); return (x - 1.0, y + t - 1.0)
    adj = {}
    def link(a, b):
        adj.setdefault(a, []).append(b); adj.setdefault(b, []).append(a)
    for y, x, c in zip(ys.tolist(), xs.tolist(), code[ys, xs].tolist()):
        T, R, Bo, L = (y, x, 0), (y, x + 1, 1), (y + 1, x, 0), (y, x, 1)
        if c in (1, 14): link(L, T)
        elif c in (2, 13): link(T, R)
        elif c in (3, 12): link(L, R)
        elif c in (4, 11): link(R, Bo)
        elif c in (6, 9): link(T, Bo)
        elif c in (7, 8): link(L, Bo)
        elif c in (5, 10):
            m = (P[y, x] + P[y, x + 1] + P[y + 1, x] + P[y + 1, x + 1]) / 4 >= level
            if (c == 5) == m: link(L, Bo); link(T, R)
            else: link(L, T); link(R, Bo)
    seen = set(); loops = []
    for s in adj:
        if s in seen: continue
        loop = [s]; seen.add(s); prev = None; cur = s
        while True:
            nx = [n for n in adj[cur] if n != prev]
            if not nx: break
            n = nx[0]
            if n == s and len(loop) > 2: break
            if n in seen:
                alt = [m for m in nx if m not in seen]
                if not alt: break
                n = alt[0]
            seen.add(n); loop.append(n); prev, cur = cur, n
        if len(loop) >= 3: loops.append([pt(e) for e in loop])
    return loops
def area(L):
    A = np.array(L); x, y = A[:, 0], A[:, 1]; return 0.5 * float(np.dot(x, np.roll(y, 1)) - np.dot(y, np.roll(x, 1)))
def _dp(P, tol):
    keep = np.zeros(len(P), bool); keep[[0, -1]] = True; st = [(0, len(P) - 1)]
    while st:
        a, b = st.pop()
        if b <= a + 1: continue
        A, B = P[a], P[b]; d = B - A; L = np.hypot(*d); Q = P[a + 1:b] - A
        dist = np.hypot(Q[:, 0], Q[:, 1]) if L < 1e-9 else np.abs(d[0] * Q[:, 1] - d[1] * Q[:, 0]) / L
        i = int(np.argmax(dist))
        if dist[i] > tol: keep[a + 1 + i] = True; st += [(a, a + 1 + i), (a + 1 + i, b)]
    return P[keep]
def simplify(L, tol):
    P = np.array(L, float); i0 = int(np.argmin(P[:, 0] + P[:, 1])); P = np.roll(P, -i0, axis=0)
    j = int(np.argmax(np.hypot(*(P - P[0]).T)))
    a = _dp(P[:j + 1], tol); b = _dp(np.vstack([P[j:], P[:1]]), tol)
    return np.vstack([a[:-1], b[:-1]])
def f(v):
    s = ('%.2f' % v).rstrip('0').rstrip('.'); return '0' if s in ('-0', '') else s
def path(loops, off=(0, 0)):
    return ''.join('M' + ' L'.join(f(x - off[0]) + ' ' + f(y - off[1]) for x, y in P) + 'Z' for P in loops)
def trace(field, level=0.5, scale=0.5, minarea=6.0, tol=0.3, origin=(0, 0)):
    res = []
    for L in contours(field, level):
        A = np.array(L) * scale + np.array(origin, float)
        if abs(area(A)) < minarea: continue
        S = simplify(A, tol)
        if len(S) >= 3: res.append(S)
    return res
