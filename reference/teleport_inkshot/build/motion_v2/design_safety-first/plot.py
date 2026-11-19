"""A tiny line-chart helper on PIL (no matplotlib on this Mac)."""
from PIL import Image, ImageDraw


class Chart:
    def __init__(self, w, h, title, xlabel, ylabel):
        self.w, self.h, self.title, self.xl, self.yl = w, h, title, xlabel, ylabel
        self.items = []

    def series(self, pts, color, label, dots=False):
        self.items.append((list(pts), color, label, dots))

    def save(self, path):
        pad_l, pad_r, pad_t, pad_b = 70, 20, 40, 50
        allp = [p for s, _, _, _ in self.items for p in s]
        x0, x1 = min(p[0] for p in allp), max(p[0] for p in allp)
        y0, y1 = min(p[1] for p in allp), max(p[1] for p in allp)
        if y1 - y0 < 1e-9:
            y1 = y0 + 1
        m = (y1 - y0) * 0.06; y0 -= m; y1 += m
        img = Image.new('RGB', (self.w, self.h), (255, 255, 255))
        d = ImageDraw.Draw(img)
        X = lambda x: pad_l + (x - x0) / (x1 - x0) * (self.w - pad_l - pad_r)
        Y = lambda y: self.h - pad_b - (y - y0) / (y1 - y0) * (self.h - pad_t - pad_b)
        d.rectangle([pad_l, pad_t, self.w - pad_r, self.h - pad_b], outline=(200, 200, 200))
        for i in range(6):
            yv = y0 + (y1 - y0) * i / 5
            d.line([pad_l, Y(yv), self.w - pad_r, Y(yv)], fill=(235, 235, 235))
            d.text((5, Y(yv) - 6), f'{yv:7.2f}', fill=(90, 90, 90))
            xv = x0 + (x1 - x0) * i / 5
            d.text((X(xv) - 12, self.h - pad_b + 6), f'{xv:.2f}', fill=(90, 90, 90))
        if y0 < 0 < y1:
            d.line([pad_l, Y(0), self.w - pad_r, Y(0)], fill=(180, 180, 180))
        d.text((pad_l, 10), self.title, fill=(20, 20, 20))
        d.text((self.w // 2, self.h - 18), self.xl, fill=(60, 60, 60))
        d.text((5, pad_t - 18), self.yl, fill=(60, 60, 60))
        for k, (pts, col, label, dots) in enumerate(self.items):
            if dots:
                for x, y in pts:
                    d.ellipse([X(x) - 3, Y(y) - 3, X(x) + 3, Y(y) + 3], fill=col)
            elif len(pts) > 1:
                d.line([(X(x), Y(y)) for x, y in pts], fill=col, width=2)
            d.rectangle([self.w - 330, pad_t + 8 + 16 * k, self.w - 318, pad_t + 18 + 16 * k], fill=col)
            d.text((self.w - 312, pad_t + 6 + 16 * k), label, fill=(30, 30, 30))
        img.save(path)
