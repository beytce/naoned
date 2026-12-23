"""Ce que la caméra fixe ne montre pas (étape 38) : lit le relevé de view_dump.gd et cherche les endroits où l'on
marche mais où quelque chose, au sud, cache le personnage (vue à 45°, nord en haut).
Les maisons s'abaissent et les feuillages s'effacent pendant le jeu : on ne compte ici que ce qui reste debout.
python3 tools/preview/view_audit.py dossier [image.png]"""
import json
import struct
import sys
from multiprocessing import Pool
import numpy as np

X0, Y0, COLS, ROWS = -432, -1230, 1440, 1590
K = 2  # cases par mètre


def raster(path):
    top = np.full((ROWS * K, COLS * K), -99.0, np.float32)
    leaf = top.copy()
    raw = open(path, "rb").read()
    at = 0
    while at < len(raw):
        nv, ni = struct.unpack_from("<II", raw, at); at += 8
        v = np.frombuffer(raw, np.float32, nv * 3, at).reshape(-1, 3); at += nv * 12
        uv = np.frombuffer(raw, np.float32, nv * 2, at).reshape(-1, 2); at += nv * 8
        h = np.frombuffer(raw, np.float32, nv, at); at += nv * 4
        idx = np.frombuffer(raw, np.int32, ni, at).reshape(-1, 3); at += ni * 4
        pat = np.rint(uv[idx[:, 0], 0]).astype(int)
        free = h[idx[:, 0]] == 0
        for want, grid in ((free & (pat != 8) & (pat != 39), top), (free & (pat == 8), leaf)):
            t = v[idx[want]]
            if not len(t):
                continue
            edge = np.max(np.linalg.norm(t - np.roll(t, 1, axis=1), axis=2), axis=1)
            n = np.clip(np.ceil(edge * K * 1.2).astype(int), 1, 160)
            for k in np.unique(n):
                tt = t[n == k]
                i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1)); ok = i + j <= k
                a, b = i[ok] / k, j[ok] / k
                for s in range(0, len(tt), max(1, 4000000 // len(a))):
                    q = tt[s:s + max(1, 4000000 // len(a))]
                    p = q[:, None, 0] + (q[:, None, 1] - q[:, None, 0]) * a[None, :, None] + (q[:, None, 2] - q[:, None, 0]) * b[None, :, None]
                    p = p.reshape(-1, 3)
                    cx = np.floor((p[:, 0] - X0) * K).astype(int); cy = np.floor((p[:, 2] - Y0) * K).astype(int)
                    good = (cx >= 0) & (cy >= 0) & (cx < COLS * K) & (cy < ROWS * K)
                    np.maximum.at(grid, (cy[good], cx[good]), p[good, 1])
    return top, leaf


def main():
    folder = sys.argv[1]
    with Pool(4) as pool:
        parts = pool.map(raster, ["%s/tris_%d.bin" % (folder, i) for i in range(1, 5)])
    top = np.max([p[0] for p in parts], axis=0); leaf = np.max([p[1] for p in parts], axis=0)
    fl = np.concatenate([np.fromfile("%s/floor_%d.bin" % (folder, i), np.float32) for i in range(1, 5)]).reshape(ROWS, COLS, 2)
    report(folder, top, leaf, fl)


def shade(grid, fl, up=1.1):
    """Vrai là où un personnage (à up mètres du sol) est caché par la grille, vue à 45° depuis le sud."""
    ground = np.repeat(np.repeat(fl[:, :, 0], K, 0), K, 1)
    eye = ground + up
    hid = np.zeros(grid.shape, bool)
    for d in range(1, 26 * K):
        row = np.full(grid.shape, -99.0, np.float32)
        row[:-d] = grid[d:]
        hid |= row > eye + d / K
    return hid


def report(folder, top, leaf, fl):
    from scipy import ndimage
    walk = np.repeat(np.repeat(fl[:, :, 1] > 0, K, 0), K, 1)
    hid = shade(top, fl) & walk
    hid = ndimage.binary_opening(hid, np.ones((2, 2)))
    lab, n = ndimage.label(hid)
    size = ndimage.sum(hid, lab, range(1, n + 1)) / K / K
    print("%.0f m2 cachés sur %.0f (%.2f %%), %d endroits, %d de plus de 6 m2" % (hid.sum() / 4, walk.sum() / 4, 100 * hid.sum() / walk.sum(), n, (size > 6).sum()))
    at = ndimage.center_of_mass(hid, lab, range(1, n + 1))
    for i in np.argsort(-size)[:70]:
        print("  %5.0f m2 en (%.0f, %.0f)" % (size[i], at[i][1] / K + X0, at[i][0] / K + Y0))
    seen = {}
    for kind, name, x, y in json.load(open(folder + "/places.json")):
        cx, cy = int((x - X0) * K), int((y - Y0) * K)
        if not (0 <= cx < COLS * K and 0 <= cy < ROWS * K):
            continue
        a = seen.setdefault(kind, [0, []]); a[0] += 1
        if shade_at(top, fl, cx, cy):
            a[1].append("%s (%.0f, %.0f)" % (name, x, y))
    for kind, (n, bad) in seen.items():
        print("%s : %d cachés sur %d  %s" % (kind, len(bad), n, " ; ".join(bad[:40])))
    np.save(folder + "/hidden.npy", hid)


def shade_at(grid, fl, cx, cy, up=1.1):
    g = fl[cy // K, cx // K, 0] + up
    return any(cy + d < grid.shape[0] and grid[cy + d, cx] > g + d / K for d in range(1, 26 * K))


if __name__ == "__main__":
    main()
