"""두 화면에서 달라진 곳을 상자(%)로 찾는다."""
import numpy as np
from PIL import Image
from collections import deque
W = 132
def boxes(a_path, b_path):
    a = Image.open(a_path).convert('RGB'); b = Image.open(b_path).convert('RGB')
    h = round(W * a.height / a.width)
    A = np.asarray(a.resize((W, h), Image.BOX), dtype=int); B = np.asarray(b.resize((W, h), Image.BOX), dtype=int)
    m = np.abs(A - B).max(axis=2) > 14
    m[:int(h * .055)] = False                      # 상태 막대(시각) 빼기
    d = m.copy()                                    # 2칸 넓혀 가까운 조각 잇기
    for dy in (-2, -1, 1, 2): d |= np.roll(m, dy, 0)
    for dx in (-2, -1, 1, 2): d |= np.roll(d, dx, 1)
    seen = np.zeros_like(d); out = []
    for y, x in zip(*np.nonzero(d)):
        if seen[y, x]: continue
        q = deque([(y, x)]); seen[y, x] = True; y0 = y1 = y; x0 = x1 = x; n = 0
        while q:
            cy, cx = q.popleft(); n += 1
            y0, y1, x0, x1 = min(y0, cy), max(y1, cy), min(x0, cx), max(x1, cx)
            for ny, nx in ((cy+1, cx), (cy-1, cx), (cy, cx+1), (cy, cx-1)):
                if 0 <= ny < h and 0 <= nx < W and d[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True; q.append((ny, nx))
        if m[y0:y1+1, x0:x1+1].sum() >= 4: out.append([x0, y0, x1 + 1, y1 + 1])
    merged = True                                   # 겹치는 상자 합치기
    while merged:
        merged = False
        for i in range(len(out)):
            for j in range(i + 1, len(out)):
                p, r = out[i], out[j]
                if p[0] <= r[2] + 1 and r[0] <= p[2] + 1 and p[1] <= r[3] + 1 and r[1] <= p[3] + 1:
                    out[i] = [min(p[0], r[0]), min(p[1], r[1]), max(p[2], r[2]), max(p[3], r[3])]; out.pop(j); merged = True; break
            if merged: break
    return [(x0 / W * 100, y0 / h * 100, (x1 - x0) / W * 100, (y1 - y0) / h * 100) for x0, y0, x1, y1 in out]
if __name__ == '__main__':
    import sys; print(boxes(sys.argv[1], sys.argv[2]))
