"""Generate a high-craft, watertight, Catmull-Clark subdivided & rigged 3D Dachshund (.glb)
matching the joyful Pixar/cute game-art style (open-mouth happy smile, pink tongue,
warm chestnut-amber eyes with corner sclera, round back-of-head, flared plush ears,
seamless 4 legs with 4-toe paws, red leather collar & gold medal tag).
"""

from __future__ import annotations

import io
import json
import math
import struct
from collections import defaultdict, deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image


# ==============================================================================
# 1. BONE HIERARCHY (Resting pose matches standing turnaround)
# ==============================================================================
BONES = [
    ("Root", -1, (0.0, 0.240, 0.000)),
    ("Spine", 0, (0.0, 0.245, -0.050)),
    ("Chest", 1, (0.0, 0.242, 0.145)),
    ("Neck", 2, (0.0, 0.340, 0.236)),
    ("Head", 3, (0.0, 0.500, 0.285)),
    ("EarL", 4, (-0.132, 0.545, 0.285)),
    ("EarR", 4, (0.132, 0.545, 0.285)),
    ("BlinkL", 4, (-0.055, 0.538, 0.410)),
    ("BlinkR", 4, (0.055, 0.538, 0.410)),
    ("Tongue", 4, (0.0, 0.456, 0.460)),
    ("CollarTag", 2, (0.0, 0.275, 0.335)),
    ("FrontLegL", 2, (-0.088, 0.215, 0.192)),
    ("FrontPawL", 11, (-0.090, 0.050, 0.205)),
    ("FrontLegR", 2, (0.088, 0.215, 0.192)),
    ("FrontPawR", 13, (0.090, 0.050, 0.205)),
    ("Pelvis", 1, (0.0, 0.248, -0.245)),
    ("HindLegL", 15, (-0.092, 0.220, -0.272)),
    ("HindHockL", 16, (-0.095, 0.092, -0.326)),
    ("HindLegR", 15, (0.092, 0.220, -0.272)),
    ("HindHockR", 18, (0.095, 0.092, -0.326)),
    ("Tail1", 15, (0.0, 0.265, -0.355)),
    ("Tail2", 20, (0.0, 0.185, -0.435)),
]
BONE_IDX = {name: i for i, (name, _, _) in enumerate(BONES)}


def _srgb_to_lin(rgb: Tuple[float, float, float]) -> List[float]:
    def c(v: float) -> float:
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return [c(rgb[0]), c(rgb[1]), c(rgb[2]), 1.0]


def _smoothstep(a: float, b: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - a) / (b - a))) if b != a else (1.0 if x >= a else 0.0)
    return t * t * (3.0 - 2.0 * t)


def _normalize_weights(w: Dict[int, float]) -> Dict[int, float]:
    items = sorted(((k, v) for k, v in w.items() if v > 1e-5), key=lambda kv: -kv[1])[:4]
    s = sum(v for _, v in items)
    if s <= 1e-8:
        return {0: 1.0}
    return {k: v / s for k, v in items}


def _blend_weights(list_w: List[Tuple[Dict[int, float], float]]) -> Dict[int, float]:
    out: Dict[int, float] = defaultdict(float)
    for w, fac in list_w:
        for b, bv in w.items():
            out[b] += bv * fac
    return _normalize_weights(out)


# ==============================================================================
# 2. QUAD CAGE BUILDER + CATMULL-CLARK SUBDIVISION
# ==============================================================================
class QuadCage:
    def __init__(self):
        self.verts: List[np.ndarray] = []
        self.weights: List[Dict[int, float]] = []
        self.faces: List[Tuple[int, int, int, int]] = []
        self.face_tags: List[str] = []

    def add_vert(self, pos, w: Dict[int, float]) -> int:
        idx = len(self.verts)
        self.verts.append(np.array(pos, dtype=np.float64))
        self.weights.append(_normalize_weights(w))
        return idx

    def add_quad(self, a: int, b: int, c: int, d: int, tag: str = "torso") -> int:
        idx = len(self.faces)
        self.faces.append((a, b, c, d))
        self.face_tags.append(tag)
        return idx

    def prune_unused(self) -> None:
        used = set()
        for f in self.faces:
            used.update(f)
        if len(used) == len(self.verts):
            return
        remap = {}
        new_v, new_w = [], []
        for vi in sorted(used):
            remap[vi] = len(new_v)
            new_v.append(self.verts[vi])
            new_w.append(self.weights[vi])
        self.verts = new_v
        self.weights = new_w
        self.faces = [tuple(remap[k] for k in f) for f in self.faces]

    def verify_closed_manifold(self) -> None:
        self.prune_unused()
        edge_count = defaultdict(int)
        dir_edge = defaultdict(int)
        for a, b, c, d in self.faces:
            quad = (a, b, c, d)
            assert len(set(quad)) == 4, f"Degenerate quad {quad}"
            for i in range(4):
                u, v = quad[i], quad[(i + 1) % 4]
                edge_count[tuple(sorted((u, v)))] += 1
                dir_edge[(u, v)] += 1
        bad = [(e, cnt) for e, cnt in edge_count.items() if cnt != 2]
        assert not bad, f"Non-manifold / boundary edges found ({len(bad)}): {bad[:8]}"
        bad_dir = [(e, cnt) for e, cnt in dir_edge.items() if cnt != 1]
        assert not bad_dir, f"Inconsistent winding on edges ({len(bad_dir)}): {bad_dir[:8]}"

        vol = 0.0
        for a, b, c, d in self.faces:
            va, vb, vc, vd = self.verts[a], self.verts[b], self.verts[c], self.verts[d]
            vol += np.dot(va, np.cross(vb, vc)) + np.dot(va, np.cross(vc, vd))
        assert vol > 0.0, f"Mesh inverted! Signed volume={vol:.6f}"


def catmull_clark(cage: QuadCage, levels: int = 2) -> QuadCage:
    cur = cage
    for _ in range(levels):
        cur.verify_closed_manifold()
        n_v = len(cur.verts)
        n_f = len(cur.faces)

        fp = [None] * n_f
        fp_w = [None] * n_f
        v_faces = [[] for _ in range(n_v)]
        edge_faces = defaultdict(list)

        for fi, (a, b, c, d) in enumerate(cur.faces):
            fp[fi] = 0.25 * (cur.verts[a] + cur.verts[b] + cur.verts[c] + cur.verts[d])
            fp_w[fi] = _blend_weights([(cur.weights[a], 0.25), (cur.weights[b], 0.25),
                                       (cur.weights[c], 0.25), (cur.weights[d], 0.25)])
            for k in (a, b, c, d):
                v_faces[k].append(fi)
            for i in range(4):
                u, v = (a, b, c, d)[i], (a, b, c, d)[(i + 1) % 4]
                edge_faces[tuple(sorted((u, v)))].append(fi)

        ep = {}
        ep_w = {}
        v_edges = [[] for _ in range(n_v)]
        for e, flist in edge_faces.items():
            u, v = e
            f0, f1 = flist[0], flist[1]
            ep[e] = 0.25 * (cur.verts[u] + cur.verts[v] + fp[f0] + fp[f1])
            ep_w[e] = _blend_weights([(cur.weights[u], 0.25), (cur.weights[v], 0.25),
                                      (fp_w[f0], 0.25), (fp_w[f1], 0.25)])
            v_edges[u].append(e)
            v_edges[v].append(e)

        nxt = QuadCage()
        orig_map = [0] * n_v
        for vi in range(n_v):
            fl = v_faces[vi]
            el = v_edges[vi]
            n = len(fl)
            f_avg = sum(fp[fi] for fi in fl) / n
            r_avg = sum(0.5 * (cur.verts[e[0]] + cur.verts[e[1]]) for e in el) / n
            new_p = (f_avg + 2.0 * r_avg + (n - 3.0) * cur.verts[vi]) / n
            orig_map[vi] = nxt.add_vert(new_p, cur.weights[vi])

        face_map = [nxt.add_vert(fp[fi], fp_w[fi]) for fi in range(n_f)]
        edge_map = {e: nxt.add_vert(ep[e], ep_w[e]) for e in edge_faces}

        for fi, (a, b, c, d) in enumerate(cur.faces):
            tag = cur.face_tags[fi]
            fv = face_map[fi]
            eab = edge_map[tuple(sorted((a, b)))]
            ebc = edge_map[tuple(sorted((b, c)))]
            ecd = edge_map[tuple(sorted((c, d)))]
            eda = edge_map[tuple(sorted((d, a)))]
            nxt.add_quad(orig_map[a], eab, fv, eda, tag)
            nxt.add_quad(orig_map[b], ebc, fv, eab, tag)
            nxt.add_quad(orig_map[c], ecd, fv, ebc, tag)
            nxt.add_quad(orig_map[d], eda, fv, ecd, tag)

        cur = nxt
    cur.verify_closed_manifold()
    return cur


# ==============================================================================
# 3. ANATOMICAL DACHSHUND QUAD CAGE (OPEN-MOUTH HAPPY SMILE + ROUND SKULL!)
# ==============================================================================
def _ring_point(center: np.ndarray, rx: float, ry: float, pitch_deg: float, angle_deg: float,
                squash_bot: float = 1.0, widen_bot: float = 1.0) -> np.ndarray:
    rad = math.radians(angle_deg)
    lx = math.sin(rad) * rx
    ly = math.cos(rad) * ry
    if ly < 0.0:
        ly *= squash_bot
        lx *= widen_bot
    pr = math.radians(pitch_deg)
    wy = ly * math.cos(pr)
    wz = -ly * math.sin(pr)
    return center + np.array([lx, wy, wz], dtype=np.float64)


def _extrude_loop_to_cap(
    cage: QuadCage,
    loop: List[int],
    levels: List[Tuple[List[np.ndarray], Dict[int, float]]],
    cap_center: np.ndarray,
    cap_w: Dict[int, float],
    tag: str,
) -> None:
    n = len(loop)
    assert n == 8
    prev = list(loop)
    for pts, w in levels:
        assert len(pts) == n
        curr = [cage.add_vert(p, w) for p in pts]
        for i in range(n):
            ni = (i + 1) % n
            cage.add_quad(prev[i], prev[ni], curr[ni], curr[i], tag)
        prev = curr

    vc = cage.add_vert(cap_center, cap_w)
    for k in (0, 2, 4, 6):
        k1 = (k + 1) % 8
        k2 = (k + 2) % 8
        cage.add_quad(prev[k], prev[k1], prev[k2], vc, tag)


def _cube_to_sphere(x: float, y: float, z: float) -> Tuple[float, float, float]:
    x2, y2, z2 = x * x, y * y, z * z
    sx = x * math.sqrt(max(0.0, 1.0 - 0.5 * y2 - 0.5 * z2 + (y2 * z2) / 3.0))
    sy = y * math.sqrt(max(0.0, 1.0 - 0.5 * z2 - 0.5 * x2 + (z2 * x2) / 3.0))
    sz = z * math.sqrt(max(0.0, 1.0 - 0.5 * x2 - 0.5 * y2 + (x2 * y2) / 3.0))
    return sx, sy, sz


def build_dachshund_body() -> QuadCage:
    cage = QuadCage()
    angles_12 = [0, 32, 66, 98, 130, 156, 180, 204, 230, 262, 294, 328]

    # --------------------------------------------------------------------------
    # PART A: TORSO & NECK SPINE
    # --------------------------------------------------------------------------
    SLICES = [
        ("rump_back",    (0.0, 0.244, -0.352), 0.094, 0.084,  24.0, 0.96, 1.04, {BONE_IDX["Pelvis"]: 0.80, BONE_IDX["Tail1"]: 0.20}),
        ("hip_back",     (0.0, 0.252, -0.318), 0.126, 0.106,   8.0, 0.96, 1.05, {BONE_IDX["Pelvis"]: 1.0}),
        ("hip_mid",      (0.0, 0.254, -0.266), 0.132, 0.110,   0.0, 0.96, 1.05, {BONE_IDX["Pelvis"]: 0.95, BONE_IDX["Spine"]: 0.05}),
        ("hip_front",    (0.0, 0.258, -0.208), 0.122, 0.102,  -2.0, 0.96, 1.02, {BONE_IDX["Pelvis"]: 0.70, BONE_IDX["Spine"]: 0.30}),
        ("waist_tuck",   (0.0, 0.260, -0.112), 0.116, 0.096,   0.0, 0.92, 0.98, {BONE_IDX["Spine"]: 0.90, BONE_IDX["Pelvis"]: 0.10}),
        ("mid_rib",      (0.0, 0.242,  0.005), 0.128, 0.116,  -2.0, 1.02, 0.98, {BONE_IDX["Spine"]: 0.55, BONE_IDX["Chest"]: 0.45}),
        ("sh_back",      (0.0, 0.234,  0.115), 0.136, 0.128,  -6.0, 1.06, 0.96, {BONE_IDX["Chest"]: 0.85, BONE_IDX["Spine"]: 0.15}),
        ("sh_mid",       (0.0, 0.240,  0.192), 0.136, 0.130, -14.0, 1.08, 0.94, {BONE_IDX["Chest"]: 0.95, BONE_IDX["Neck"]: 0.05}),
        ("sh_front",     (0.0, 0.278,  0.248), 0.122, 0.120, -28.0, 1.10, 0.94, {BONE_IDX["Chest"]: 0.70, BONE_IDX["Neck"]: 0.30}),
        ("neck_collar",  (0.0, 0.352,  0.252), 0.104, 0.104, -52.0, 1.00, 0.98, {BONE_IDX["Neck"]: 0.85, BONE_IDX["Chest"]: 0.15}),
        ("neck_upper",   (0.0, 0.402,  0.260), 0.098, 0.096, -72.0, 1.00, 1.00, {BONE_IDX["Neck"]: 0.55, BONE_IDX["Head"]: 0.45}),
    ]

    rings: List[List[int]] = []
    for si, (sname, c, rx, ry, pitch, sq_b, wi_b, bw) in enumerate(SLICES):
        center = np.array(c, dtype=np.float64)
        ring = []
        for ai, ang in enumerate(angles_12):
            pt = _ring_point(center, rx, ry, pitch, ang, sq_b, wi_b)
            if sname == "sh_front" and ai in (5, 6, 7):
                pt += np.array([0.0, -0.048, 0.046])
            elif sname == "sh_mid" and ai in (5, 6, 7):
                pt += np.array([0.0, -0.022, 0.014])
            elif sname == "neck_collar" and ai in (5, 6, 7):
                pt += np.array([0.0, -0.016, 0.014])
            ring.append(cage.add_vert(pt, bw))
        rings.append(ring)

    skip_quads = set()
    for si in (6, 7):
        for sj in (3, 4, 7, 8):
            skip_quads.add((si, sj))
    for si in (1, 2):
        for sj in (3, 4, 7, 8):
            skip_quads.add((si, sj))

    for si in range(len(rings) - 1):
        r0, r1 = rings[si], rings[si + 1]
        tag = "neck" if si >= 8 else "torso"
        for j in range(12):
            if (si, j) in skip_quads:
                continue
            jn = (j + 1) % 12
            cage.add_quad(r0[j], r1[j], r1[jn], r0[jn], tag)

    # --------------------------------------------------------------------------
    # PART B: 4x8x6 QUAD-SPHERE SKULL (PLUMP ROUND HEAD + OPEN-MOUTH SMILE + EARS!)
    # --------------------------------------------------------------------------
    # NX=4 (ix 0..4), NY=8 (iy 0..8), NZ=6 (iz 0..6: 0=Back 后脑勺 .. 6=Face)
    # Front face holes:
    #   Upper Muzzle: ix in 1..3, iy in 4..6 (2x2)
    #   Mouth Cavity: ix in 1..3, iy in 3..4 (2x1 recessed warm oral pocket!)
    #   Lower Jaw:    ix in 1..3, iy in 1..3 (2x2)
    # Side Ear holes: iy in 4..6, iz in 2..4 (2x2)
    # Bottom Neck hole: ix in 1..3, iz in 1..5 (2x4)
    NX, NY, NZ = 4, 8, 6
    head_center = np.array([0.0, 0.532, 0.285], dtype=np.float64)
    uy_table = [-1.0, -0.82, -0.60, -0.40, -0.20, 0.00, 0.22, 0.64, 1.0]
    uz_table = [-1.0, -0.68, -0.32, 0.04, 0.40, 0.74, 1.0]
    head_verts: Dict[Tuple[int, int, int], int] = {}

    def get_head_vert(ix: int, iy: int, iz: int) -> int:
        key = (ix, iy, iz)
        if key in head_verts:
            return head_verts[key]
        ux = (ix - 2.0) / 2.0
        uy = uy_table[iy]
        uz = uz_table[iz]
        sx, sy, sz = _cube_to_sphere(ux, uy, uz)

        # Lush cute Q-style puppy head (round back-of-head extending to Z=0.140, crown ~0.668!)
        rx = 0.142
        ry = 0.136
        rz = 0.145

        # Plump happy smiling cheeks pushing up softly on sides!
        if sy < 0.20 and sz > -0.05:
            cheek_w = _smoothstep(0.20, -0.45, sy) * _smoothstep(-0.05, 0.70, sz)
            rx += 0.012 * cheek_w

        p = head_center + np.array([sx * rx, sy * ry, sz * rz], dtype=np.float64)

        # Recessed warm oral cavity wall shaped as a true U-smile crescent (no square box corners!)
        if iz == NZ and 1 <= ix <= 3 and 3 <= iy <= 4:
            if ix == 2:
                # Warm mouth back behind tongue (never a deep black pit!)
                p[2] -= 0.024
                p[1] -= 0.008
            else:
                # Taper outer corners inward & UP into smooth smiling cheek dimples!
                if iy == 3:
                    p[0] *= 0.86
                    p[2] -= 0.004
                    p[1] += 0.016
                else:
                    p[2] -= 0.010
                    p[1] += 0.012

        # Subtle happy cheek puff right below eye sockets
        if iz == NZ and iy == 5 and ix in (1, 3):
            p[1] += 0.003
            p[2] += 0.003

        if iy == 0 and iz >= 5:
            p[1] += 0.010

        if iy == 0 and 1 <= ix <= 3 and 1 <= iz <= 5:
            bw = {BONE_IDX["Head"]: 0.72, BONE_IDX["Neck"]: 0.28}
        else:
            bw = {BONE_IDX["Head"]: 1.0}

        vi = cage.add_vert(p, bw)
        head_verts[key] = vi
        return vi

    # 1. TOP (iy=NY, +Y)
    for ix in range(NX):
        for iz in range(NZ):
            cage.add_quad(
                get_head_vert(ix, NY, iz), get_head_vert(ix, NY, iz + 1),
                get_head_vert(ix + 1, NY, iz + 1), get_head_vert(ix + 1, NY, iz), "head"
            )
    # 2. BOTTOM (iy=0, -Y, skip neck 2x4)
    for ix in range(NX):
        for iz in range(NZ):
            if 1 <= ix <= 2 and 1 <= iz <= 4:
                continue
            cage.add_quad(
                get_head_vert(ix, 0, iz), get_head_vert(ix + 1, 0, iz),
                get_head_vert(ix + 1, 0, iz + 1), get_head_vert(ix, 0, iz + 1), "head"
            )
    # 3. BACK (iz=0, -Z: lush round 后脑勺!)
    for ix in range(NX):
        for iy in range(NY):
            cage.add_quad(
                get_head_vert(ix, iy, 0), get_head_vert(ix, iy + 1, 0),
                get_head_vert(ix + 1, iy + 1, 0), get_head_vert(ix + 1, iy, 0), "head"
            )
    # 4. FRONT (iz=NZ, +Z: skip Upper Muzzle iy in [4,5] and Lower Jaw iy in [1,2])
    for ix in range(NX):
        for iy in range(NY):
            if 1 <= ix <= 2 and ((4 <= iy <= 5) or (1 <= iy <= 2)):
                continue
            tag = "mouth_cavity" if (1 <= ix <= 2 and iy == 3) else "head"
            cage.add_quad(
                get_head_vert(ix, iy, NZ), get_head_vert(ix + 1, iy, NZ),
                get_head_vert(ix + 1, iy + 1, NZ), get_head_vert(ix, iy + 1, NZ), tag
            )
    # 5. RIGHT (ix=NX, +X: skip Ear iy in [4,5], iz in [2,3])
    for iy in range(NY):
        for iz in range(NZ):
            if 4 <= iy <= 5 and 2 <= iz <= 3:
                continue
            cage.add_quad(
                get_head_vert(NX, iy, iz), get_head_vert(NX, iy + 1, iz),
                get_head_vert(NX, iy + 1, iz + 1), get_head_vert(NX, iy, iz + 1), "head"
            )
    # 6. LEFT (ix=0, -X: skip Ear iy in [4,5], iz in [2,3])
    for iy in range(NY):
        for iz in range(NZ):
            if 4 <= iy <= 5 and 2 <= iz <= 3:
                continue
            cage.add_quad(
                get_head_vert(0, iy, iz), get_head_vert(0, iy, iz + 1),
                get_head_vert(0, iy + 1, iz + 1), get_head_vert(0, iy + 1, iz), "head"
            )

    # Connect neck_upper to 12-vertex Bottom Skull Hole
    head_neck_loop = [
        get_head_vert(2, 0, 1), get_head_vert(3, 0, 1), get_head_vert(3, 0, 2),
        get_head_vert(3, 0, 3), get_head_vert(3, 0, 4), get_head_vert(3, 0, 5),
        get_head_vert(2, 0, 5), get_head_vert(1, 0, 5), get_head_vert(1, 0, 4),
        get_head_vert(1, 0, 3), get_head_vert(1, 0, 2), get_head_vert(1, 0, 1),
    ]
    r_nu = rings[-1]
    for j in range(12):
        jn = (j + 1) % 12
        cage.add_quad(r_nu[j], head_neck_loop[j], head_neck_loop[jn], r_nu[jn], "neck")

    # --------------------------------------------------------------------------
    # PART C1: UPPER MUZZLE (Smiling Arched Lip + Tapered Snout!)
    # --------------------------------------------------------------------------
    upper_muz_loop = [
        get_head_vert(1, 4, NZ), get_head_vert(2, 4, NZ), get_head_vert(3, 4, NZ),
        get_head_vert(3, 5, NZ), get_head_vert(3, 6, NZ), get_head_vert(2, 6, NZ),
        get_head_vert(1, 6, NZ), get_head_vert(1, 5, NZ),
    ]
    muz_local_8 = [
        (-0.74, -0.74), (0.00, -1.00), (0.74, -0.74), (1.00, 0.00),
        ( 0.74,  0.74), (0.00,  1.00), (-0.74, 0.74), (-1.00, 0.00),
    ]
    # Lower center upper-lip pad under nose + upturned smiling cheek corners (clear below eyes!)
    upper_stages = [
        (0.504, 0.449, 0.073, 0.039),
        (0.508, 0.487, 0.063, 0.036),
        (0.510, 0.512, 0.045, 0.030),
    ]
    upper_levels = []
    for idx_m, (cy, cz, rx, ry) in enumerate(upper_stages):
        pts = []
        for ux, uy in muz_local_8:
            lx = ux * rx * (1.06 if uy < 0.0 else 0.88)
            ly = uy * ry
            # Center upper lip hangs gently low over tongue while corners sweep UP & outward into smile!
            if uy < -0.5 and abs(ux) < 0.28:
                ly -= 0.002
            elif uy < -0.2 and abs(ux) > 0.45:
                ly += 0.017 if idx_m == 0 else (0.012 if idx_m == 1 else 0.005)
            lz = cz - (0.012 if (uy < -0.2 and abs(ux) > 0.45) else 0.0)
            pts.append(np.array([lx, cy + ly, lz], dtype=np.float64))
        upper_levels.append((pts, {BONE_IDX["Head"]: 1.0}))
    _extrude_loop_to_cap(
        cage, upper_muz_loop, upper_levels,
        np.array([0.0, 0.509, 0.531]), {BONE_IDX["Head"]: 1.0}, "head"
    )

    # --------------------------------------------------------------------------
    # PART C2: LOWER JAW / CHIN (Tapered U-Shaped Smile Cradle Under Pink Tongue!)
    # --------------------------------------------------------------------------
    lower_jaw_loop = [
        get_head_vert(1, 1, NZ), get_head_vert(2, 1, NZ), get_head_vert(3, 1, NZ),
        get_head_vert(3, 2, NZ), get_head_vert(3, 3, NZ), get_head_vert(2, 3, NZ),
        get_head_vert(1, 3, NZ), get_head_vert(1, 2, NZ),
    ]
    jaw_stages = [
        (0.450, 0.444, 0.057, 0.021),
        (0.447, 0.478, 0.041, 0.018),
    ]
    jaw_levels = []
    for idx_j, (cy, cz, rx, ry) in enumerate(jaw_stages):
        pts = []
        for ux, uy in muz_local_8:
            lx = ux * rx
            ly = uy * ry
            # Gentle center dip under tongue + upturned outer U-smile arms hugging cheeks seamlessly!
            if uy > 0.5 and abs(ux) < 0.30:
                ly -= 0.004
            elif uy > 0.1 and abs(ux) > 0.50:
                ly += 0.016 if idx_j == 0 else 0.009
            pts.append(np.array([lx, cy + ly, cz], dtype=np.float64))
        jaw_levels.append((pts, {BONE_IDX["Head"]: 1.0}))
    _extrude_loop_to_cap(
        cage, lower_jaw_loop, jaw_levels,
        np.array([0.0, 0.447, 0.492]), {BONE_IDX["Head"]: 1.0}, "head"
    )

    # --------------------------------------------------------------------------
    # PART D: CHEEK-HUGGING PLUSH PUPPY EARS (Matches cheerful warm reference photo!)
    # --------------------------------------------------------------------------
    ear_local_r = [
        (-0.72, -0.72), (0.00, -1.00), (0.72, -0.72), (1.00, 0.00),
        ( 0.72,  0.72), (0.00,  1.00), (-0.72, 0.72), (-1.00, 0.00),
    ]
    ear_local_l = [
        (-0.72, -0.72), (-1.00, 0.00), (-0.72, 0.72), (0.00, 1.00),
        ( 0.72,  0.72), ( 1.00, 0.00), ( 0.72,-0.72), (0.00,-1.00),
    ]
    ear_r_loop = [
        get_head_vert(NX, 4, 2), get_head_vert(NX, 5, 2), get_head_vert(NX, 6, 2), get_head_vert(NX, 6, 3),
        get_head_vert(NX, 6, 4), get_head_vert(NX, 5, 4), get_head_vert(NX, 4, 4), get_head_vert(NX, 4, 3),
    ]
    ear_l_loop = [
        get_head_vert(0, 4, 2), get_head_vert(0, 4, 3), get_head_vert(0, 4, 4), get_head_vert(0, 5, 4),
        get_head_vert(0, 6, 4), get_head_vert(0, 6, 3), get_head_vert(0, 6, 2), get_head_vert(0, 5, 2),
    ]

    for side_name, sgn, loop, eloc in [
        ("ear_l", -1.0, ear_l_loop, ear_local_l),
        ("ear_r", +1.0, ear_r_loop, ear_local_r),
    ]:
        b_ear = BONE_IDX["EarL" if sgn < 0 else "EarR"]
        b_hd = BONE_IDX["Head"]
        # Soft cheek-hugging draped ears curling gently forward & slightly inward at tips
        ear_stages = [
            (sgn * 0.132, 0.585, 0.284, 0.025, 0.046, 0.004, {b_hd: 0.72, b_ear: 0.28}),
            (sgn * 0.15, 0.565, 0.307, 0.029, 0.054, 0.008, {b_ear: 0.63, b_hd: 0.37}),
            (sgn * 0.158, 0.505, 0.319, 0.029, 0.057, 0.011, {b_ear: 0.96, b_hd: 0.04}),
            (sgn * 0.177, 0.453, 0.347, 0.038, 0.079, 0.016, {b_ear: 1.0}),
            (sgn * 0.183, 0.404, 0.34, 0.039, 0.079, 0.015, {b_ear: 1.0}),
            (sgn * 0.18, 0.38, 0.353, 0.021, 0.038, 0.009, {b_ear: 1.0}),
        ]
        ear_levels = []
        ear_twist = math.radians(-sgn * 23.0)
        ct_e, st_e = math.cos(ear_twist), math.sin(ear_twist)
        for idx_s, (cx, cy, cz, tx, wz, cup, ew) in enumerate(ear_stages):
            pts = []
            for u_out, u_fwd in eloc:
                cup_off = -sgn * cup * (abs(u_fwd) ** 1.3)
                lx0 = sgn * u_out * tx + cup_off
                lz0 = u_fwd * wz
                lx = lx0 * ct_e + lz0 * st_e
                lz = -lx0 * st_e + lz0 * ct_e
                ly = (-0.008 if idx_s == 0 and u_out > 0.4 else 0.0) + u_out * 0.003
                pts.append(np.array([cx + lx, cy + ly, cz + lz], dtype=np.float64))
            ear_levels.append((pts, ew))
        _extrude_loop_to_cap(
            cage, loop, ear_levels,
            np.array([sgn * 0.178, 0.369, 0.349]), {b_ear: 1.0}, side_name
        )

    # --------------------------------------------------------------------------
    # PART E: RUMP CAP & CURVED TAIL + 4 CONNECTED ANATOMICAL LEGS
    # --------------------------------------------------------------------------
    rb = rings[0]
    rc_top = cage.add_vert([0.0, 0.256, -0.372], {BONE_IDX["Pelvis"]: 0.35, BONE_IDX["Tail1"]: 0.65})
    rc_mid = cage.add_vert([0.0, 0.218, -0.378], {BONE_IDX["Pelvis"]: 0.88, BONE_IDX["Tail1"]: 0.12})
    rc_bot = cage.add_vert([0.0, 0.184, -0.362], {BONE_IDX["Pelvis"]: 1.0})
    cage.add_quad(rb[2], rb[3], rc_mid, rc_top, "torso")
    cage.add_quad(rb[3], rb[4], rc_bot, rc_mid, "torso")
    cage.add_quad(rb[4], rb[5], rb[6], rc_bot, "torso")
    cage.add_quad(rb[10], rc_top, rc_mid, rb[9], "torso")
    cage.add_quad(rb[9], rc_mid, rc_bot, rb[8], "torso")
    cage.add_quad(rb[8], rc_bot, rb[6], rb[7], "torso")

    tail_loop = [rb[10], rb[11], rb[0], rb[1], rb[2], rc_top]
    tail_stages = [
        (np.array([0.0, 0.238, -0.402]), 0.048, 0.044, -26.0, {BONE_IDX["Tail1"]: 0.85, BONE_IDX["Pelvis"]: 0.15}),
        (np.array([0.0, 0.188, -0.442]), 0.038, 0.036, -28.0, {BONE_IDX["Tail1"]: 0.45, BONE_IDX["Tail2"]: 0.55}),
        (np.array([0.0, 0.154, -0.482]), 0.028, 0.026, -12.0, {BONE_IDX["Tail2"]: 0.88, BONE_IDX["Tail1"]: 0.12}),
        (np.array([0.0, 0.152, -0.514]), 0.017, 0.015,   4.0, {BONE_IDX["Tail2"]: 1.0}),
    ]
    tail_angs = [-110, -45, 0, 45, 110, 180]
    prev_t = tail_loop
    for tpos, trx, try_, tpitch, tw in tail_stages:
        curr_t = []
        for ang in tail_angs:
            rad = math.radians(ang)
            lx = math.sin(rad) * trx
            ly = math.cos(rad) * try_
            pr = math.radians(tpitch)
            wy = ly * math.cos(pr)
            wz = -ly * math.sin(pr)
            curr_t.append(cage.add_vert(tpos + np.array([lx, wy, wz]), tw))
        for i in range(6):
            ni = (i + 1) % 6
            cage.add_quad(prev_t[i], prev_t[ni], curr_t[ni], curr_t[i], "tail")
        prev_t = curr_t
    t_tip_c = cage.add_vert([0.0, 0.156, -0.526], {BONE_IDX["Tail2"]: 1.0})
    for k in (0, 2, 4):
        cage.add_quad(prev_t[k], prev_t[(k + 1) % 6], prev_t[(k + 2) % 6], t_tip_c, "tail")

    def make_limb_levels(specs, side_sign: float):
        local_8 = [
            (0.76, -0.76), (1.00, 0.00), (0.76, 0.76), (0.00, 1.00),
            (-0.76, 0.76), (-1.00, 0.00), (-0.76, -0.76), (0.00, -1.00),
        ]
        out = []
        for cx, cy, cz, rx, rz, tilt_x_deg, w in specs:
            pts = []
            tr = math.radians(tilt_x_deg)
            for uo, uf in local_8:
                lx = side_sign * uo * rx
                # The two leg openings wind in opposite directions. Mirror the
                # longitudinal coordinate too, keeping both paws outward-facing.
                lz = side_sign * uf * rz
                ly = -lz * math.sin(tr)
                lzz = lz * math.cos(tr)
                pts.append(np.array([cx + lx, cy + ly, cz + lzz], dtype=np.float64))
            out.append((pts, w))
        return out

    for side_name, sgn, loop in [
        ("fl", -1.0, [rings[8][9], rings[7][9], rings[6][9], rings[6][8], rings[6][7], rings[7][7], rings[8][7], rings[8][8]]),
        ("fr", +1.0, [rings[6][3], rings[7][3], rings[8][3], rings[8][4], rings[8][5], rings[7][5], rings[6][5], rings[6][4]]),
    ]:
        b_leg = BONE_IDX["FrontLegL" if sgn < 0 else "FrontLegR"]
        b_paw = BONE_IDX["FrontPawL" if sgn < 0 else "FrontPawR"]
        b_ch = BONE_IDX["Chest"]
        fl_specs = [
            (sgn * 0.096, 0.162, 0.188, 0.048, 0.060, 4.0, {b_ch: 0.45, b_leg: 0.55}),
            (sgn * 0.090, 0.110, 0.188, 0.042, 0.046, 2.0, {b_leg: 0.90, b_ch: 0.10}),
            (sgn * 0.088, 0.062, 0.194, 0.038, 0.042, 0.0, {b_leg: 0.50, b_paw: 0.50}),
            (sgn * 0.092, 0.026, 0.214, 0.052, 0.056, 0.0, {b_paw: 0.95, b_leg: 0.05}),
            (sgn * 0.092, 0.002, 0.216, 0.054, 0.060, 0.0, {b_paw: 1.0}),
        ]
        _extrude_loop_to_cap(
            cage, loop, make_limb_levels(fl_specs, sgn),
            np.array([sgn * 0.092, 0.000, 0.216]), {b_paw: 1.0}, f"leg_{side_name}"
        )

    for side_name, sgn, loop in [
        ("bl", -1.0, [rings[3][9], rings[2][9], rings[1][9], rings[1][8], rings[1][7], rings[2][7], rings[3][7], rings[3][8]]),
        ("br", +1.0, [rings[1][3], rings[2][3], rings[3][3], rings[3][4], rings[3][5], rings[2][5], rings[1][5], rings[1][4]]),
    ]:
        b_leg = BONE_IDX["HindLegL" if sgn < 0 else "HindLegR"]
        b_hock = BONE_IDX["HindHockL" if sgn < 0 else "HindHockR"]
        b_pel = BONE_IDX["Pelvis"]
        bl_specs = [
            (sgn * 0.100, 0.172, -0.268, 0.050, 0.068, -6.0, {b_pel: 0.45, b_leg: 0.55}),
            (sgn * 0.095, 0.125, -0.292, 0.040, 0.048, 14.0, {b_leg: 0.85, b_hock: 0.15}),
            (sgn * 0.095, 0.086, -0.324, 0.035, 0.040, 16.0, {b_hock: 0.70, b_leg: 0.30}),
            (sgn * 0.096, 0.046, -0.302, 0.035, 0.038, -10.0, {b_hock: 0.95, b_leg: 0.05}),
            (sgn * 0.096, 0.022, -0.278, 0.048, 0.052, 0.0, {b_hock: 1.0}),
            (sgn * 0.096, 0.002, -0.275, 0.050, 0.056, 0.0, {b_hock: 1.0}),
        ]
        _extrude_loop_to_cap(
            cage, loop, make_limb_levels(bl_specs, sgn),
            np.array([sgn * 0.096, 0.000, -0.275]), {b_hock: 1.0}, f"leg_{side_name}"
        )

    return cage


# ==============================================================================
# 4. POST-SUBDIVISION SCULPTING + EYES, NOSE, TONGUE, TEETH, COLLAR & TAG
# ==============================================================================
def sculpt_and_find_eyes(cage: QuadCage) -> List[Tuple[np.ndarray, float]]:
    pts = np.array(cage.verts, dtype=np.float64)

    eye_positions = []
    for sx in (-1.0, 1.0):
        target_pt = np.array([sx * 0.062, 0.548, 0.416])
        best_idx = int(np.argmin(np.linalg.norm(pts - target_pt[None, :], axis=1)))
        surf_p = pts[best_idx].copy()
        eye_positions.append((surf_p, sx))

    for i, p in enumerate(cage.verts):
        x, y, z = p[0], p[1], p[2]

        # 1. Gentle orbital eye socket recess + soft cheek cushion below eye!
        for surf_p, sx in eye_positions:
            d = math.sqrt((x - surf_p[0]) ** 2 + ((y - surf_p[1]) * 1.1) ** 2 + ((z - surf_p[2]) * 1.1) ** 2)
            if d < 0.035:
                fall = _smoothstep(0.035, 0.0, d)
                dir_in = np.array([sx * 0.01 - x, 0.560 - y, 0.300 - z])
                nrm = np.linalg.norm(dir_in)
                if nrm > 1e-6:
                    p += (dir_in / nrm) * (0.006 * fall)
            # Gentle smiling cheek lift right under the eye
            cd = math.sqrt((x - surf_p[0] * 1.06) ** 2 + ((y - (surf_p[1] - 0.036)) * 1.5) ** 2 + ((z - (surf_p[2] - 0.002)) * 1.2) ** 2)
            if cd < 0.028:
                p[1] += 0.004 * _smoothstep(0.028, 0.0, cd)
                p[2] += 0.003 * _smoothstep(0.028, 0.0, cd)

        # 2. Cute 4-toe paw rounding (matching reference photo!) + flat ground sole
        if y < 0.038:
            for px_c, pz_c in ((-0.092, 0.216), (0.092, 0.216), (-0.096, -0.275), (0.096, -0.275)):
                dx = x - px_c
                dz = z - pz_c
                if abs(dx) < 0.085 and abs(dz) < 0.085:
                    if dz > 0.004:
                        ang = math.atan2(dx, dz)
                        if abs(ang) < 1.25:
                            # 4 distinct cute rounded toes across front (-0.9, -0.3, +0.3, +0.9 rad)
                            lobe = max(0.0, math.cos(ang * (math.pi / 0.52) - math.pi * 0.5)) ** 1.2
                            # Symmetric 4 lobes: sin(ang * pi / 0.52)^2 peaks at ±0.26, ±0.78!
                            lobe = (math.cos((abs(ang) - 0.27) * (math.pi / 0.54)) if abs(ang) < 0.54 else math.cos((abs(ang) - 0.80) * (math.pi / 0.54)))
                            lobe = max(0.0, lobe) ** 1.3
                            cleft = max(0.0, 1.0 - lobe) ** 2.2
                            height_fac = _smoothstep(0.036, 0.012, y) * _smoothstep(0.0, 0.006, y)
                            rad_xy = math.sqrt(dx * dx + dz * dz)
                            if rad_xy > 0.015:
                                ux, uz = dx / rad_xy, dz / rad_xy
                                disp = (0.003 * lobe - 0.002 * cleft) * height_fac
                                p[0] += ux * disp
                                p[2] += uz * disp
                                p[1] += 0.003 * lobe * height_fac
                    break
            if y < 0.0045:
                p[1] = max(0.0, y * 0.22)

        cage.verts[i] = p

    return eye_positions


def build_uv_sphere(center: Tuple[float, float, float], radii: Tuple[float, float, float],
                    yaw_deg: float, pitch_deg: float, bone_idx: int,
                    rings: int = 16, segs: int = 24):
    verts, norms, uvs, joints, weights, indices = [], [], [], [], [], []
    cy_r = math.radians(yaw_deg)
    cp_r = math.radians(pitch_deg)
    ry_m = np.array([[math.cos(cy_r), 0, math.sin(cy_r)], [0, 1, 0], [-math.sin(cy_r), 0, math.cos(cy_r)]])
    rx_m = np.array([[1, 0, 0], [0, math.cos(cp_r), -math.sin(cp_r)], [0, math.sin(cp_r), math.cos(cp_r)]])
    rot = ry_m @ rx_m
    c = np.array(center, dtype=np.float64)
    rx, ry, rz = radii

    for r in range(rings + 1):
        v = r / rings
        phi = v * math.pi
        sp, cp = math.sin(phi), math.cos(phi)
        for s in range(segs + 1):
            u = s / segs
            theta = (u - 0.5) * 2.0 * math.pi
            lx = sp * math.sin(theta)
            ly = cp
            lz = sp * math.cos(theta)
            local_p = np.array([lx * rx, ly * ry, lz * rz])
            local_n = np.array([lx / rx, ly / ry, lz / rz])
            local_n /= np.linalg.norm(local_n)
            verts.append(c + rot @ local_p)
            norms.append(rot @ local_n)
            uvs.append([u, v])
            joints.append([bone_idx, 0, 0, 0])
            weights.append([1.0, 0.0, 0.0, 0.0])

    stride = segs + 1
    for r in range(rings):
        for s in range(segs):
            a = r * stride + s
            b = a + 1
            c_i = a + stride
            d = c_i + 1
            # Each UV pole shares its position across all longitudes.
            # Keep the one non-degenerate triangle per segment in the end rows.
            if r < rings - 1:
                indices.extend([a, c_i, d])
            if r > 0:
                indices.extend([a, d, b])

    return (
        np.array(verts, dtype=np.float32),
        np.array(norms, dtype=np.float32),
        np.array(uvs, dtype=np.float32),
        np.array(joints, dtype=np.uint8),
        np.array(weights, dtype=np.float32),
        np.array(indices, dtype=np.uint16),
    )


def build_wet_nose_mesh():
    cage = QuadCage()
    cx, cy, cz = 0.0, 0.515, 0.512
    w_hb = {BONE_IDX["Head"]: 1.0}
    pts_b = [
        (0.000, 0.016, -0.010), (0.022, 0.014, -0.012),
        (0.028, 0.002, -0.012), (0.016, -0.014, -0.010),
        (0.000, -0.016, -0.008), (-0.016, -0.014, -0.010),
        (-0.028, 0.002, -0.012), (-0.022, 0.014, -0.012),
    ]
    pts_f = [
        (0.000, 0.014, 0.010), (0.019, 0.012, 0.008),
        (0.024, 0.001, 0.007), (0.012, -0.010, 0.008),
        (0.000, -0.012, 0.010), (-0.012, -0.010, 0.008),
        (-0.024, 0.001, 0.007), (-0.019, 0.012, 0.008),
    ]
    rb = [cage.add_vert((cx + x, cy + y, cz + z), w_hb) for x, y, z in pts_b]
    rf = [cage.add_vert((cx + x, cy + y, cz + z), w_hb) for x, y, z in pts_f]
    cb = cage.add_vert((cx, cy, cz - 0.016), w_hb)
    cf = cage.add_vert((cx, cy + 0.001, cz + 0.014), w_hb)
    for i in range(8):
        ni = (i + 1) % 8
        cage.add_quad(rb[ni], rb[i], rf[i], rf[ni], "nose")
    for k in (0, 2, 4, 6):
        k1, k2 = (k + 1) % 8, (k + 2) % 8
        cage.add_quad(rb[k], rb[k1], rb[k2], cb, "nose")
        cage.add_quad(rf[k2], rf[k1], rf[k], cf, "nose")
    sub = catmull_clark(cage, levels=2)
    for i, p in enumerate(sub.verts):
        for sx in (-1.0, 1.0):
            nd = math.sqrt((p[0] - sx * 0.010) ** 2 + (p[1] - (cy - 0.001)) ** 2 + (p[2] - (cz + 0.010)) ** 2)
            if nd < 0.008:
                p[2] -= 0.0035 * _smoothstep(0.008, 0.0, nd)
        sub.verts[i] = p
    return _quad_cage_to_arrays(sub)


def build_happy_tongue_mesh():
    """Plump wide Catmull-Clark curved puppy tongue filling the cheerful U-smile!"""
    cage = QuadCage()
    w_tg = {BONE_IDX["Tongue"]: 1.0}
    slices = [
        (0.436, 0.478, 0.036, 0.010,   4.0),
        (0.456, 0.476, 0.039, 0.011, -12.0),
        (0.476, 0.466, 0.035, 0.009, -26.0),
        (0.492, 0.453, 0.023, 0.006, -38.0),
    ]
    local_8 = [
        (-0.74, -0.74), (0.00, -1.00), (0.74, -0.74), (1.00, 0.00),
        ( 0.74,  0.74), (0.00,  1.00), (-0.74, 0.74), (-1.00, 0.00),
    ]
    rings_t = []
    for cz, cy, rx, ry, pitch in slices:
        pr = math.radians(pitch)
        row = []
        for ux, uy in local_8:
            lx = ux * rx
            ly = uy * ry
            if uy > 0.5 and abs(ux) < 0.25:
                ly -= 0.0025
            wy = ly * math.cos(pr)
            wz = -ly * math.sin(pr)
            row.append(cage.add_vert((lx, cy + wy, cz + wz), w_tg))
        rings_t.append(row)

    for si in range(len(rings_t) - 1):
        r0, r1 = rings_t[si], rings_t[si + 1]
        for i in range(8):
            ni = (i + 1) % 8
            cage.add_quad(r0[i], r0[ni], r1[ni], r1[i], "tongue")
    cb = cage.add_vert((0.0, 0.473, 0.430), w_tg)
    cf = cage.add_vert((0.0, 0.448, 0.498), w_tg)
    for k in (0, 2, 4, 6):
        k1, k2 = (k + 1) % 8, (k + 2) % 8
        cage.add_quad(rings_t[0][k2], rings_t[0][k1], rings_t[0][k], cb, "tongue")
        cage.add_quad(rings_t[-1][k], rings_t[-1][k1], rings_t[-1][k2], cf, "tongue")
    sub = catmull_clark(cage, levels=2)
    return _quad_cage_to_arrays(sub, simple_uv=True)


def build_tiny_teeth_mesh():
    """Subtle cute rounded ivory-white puppy teeth peeking cleanly inside the open smile."""
    parts = []
    b_hd = BONE_IDX["Head"]
    # Two cute upper corner canine buds + gentle small front tooth bar
    specs = [
        ((-0.025, 0.483, 0.474), (0.0042, 0.0060, 0.0042)),
        (( 0.025, 0.483, 0.474), (0.0042, 0.0060, 0.0042)),
        ((-0.011, 0.485, 0.484), (0.0048, 0.0038, 0.0035)),
        (( 0.000, 0.485, 0.486), (0.0052, 0.0038, 0.0035)),
        (( 0.011, 0.485, 0.484), (0.0048, 0.0038, 0.0035)),
    ]
    all_v, all_n, all_u, all_j, all_w, all_i = [], [], [], [], [], []
    v_off = 0
    for c, rad in specs:
        v, n, u, j, w, idx = build_uv_sphere(c, rad, 0.0, 0.0, b_hd, 6, 8)
        all_v.append(v); all_n.append(n); all_u.append(u); all_j.append(j); all_w.append(w)
        all_i.append(idx + v_off)
        v_off += len(v)
    return (
        np.concatenate(all_v), np.concatenate(all_n), np.concatenate(all_u),
        np.concatenate(all_j), np.concatenate(all_w), np.concatenate(all_i).astype(np.uint16),
    )


def build_collar_and_tag(body_cage: QuadCage):
    neck_verts = set()
    for fi, f in enumerate(body_cage.faces):
        if body_cage.face_tags[fi] == "neck":
            neck_verts.update(f)
    pts_neck = np.array([body_cage.verts[vi] for vi in neck_verts], dtype=np.float64)

    c_orig = np.array([0.0, 0.362, 0.258], dtype=np.float64)
    nrm_plane = np.array([0.0, math.sin(math.radians(74.0)), math.cos(math.radians(74.0))])
    nrm_plane /= np.linalg.norm(nrm_plane)
    u_ax = np.array([1.0, 0.0, 0.0])
    v_ax = np.cross(nrm_plane, u_ax)
    v_ax /= np.linalg.norm(v_ax)

    rel = pts_neck - c_orig
    axial_d = rel @ nrm_plane
    px = rel @ u_ax
    py = rel @ v_ax
    rad_all = np.sqrt(px * px + py * py)
    near = np.abs(axial_d) < 0.028
    ang_near = np.arctan2(py[near], px[near])
    rad_near = rad_all[near]

    n_seg = 36
    ring_radii = []
    for s in range(n_seg):
        a = (s / n_seg) * 2.0 * math.pi - math.pi
        da = np.abs((ang_near - a + math.pi) % (2.0 * math.pi) - math.pi)
        sel = rad_near[da < 0.34]
        r_surf = float(np.percentile(sel, 71)) - 0.001 if len(sel) else 0.098
        ring_radii.append(r_surf)

    for _ in range(19):
        ring_radii = [
            0.25 * ring_radii[(i - 1) % n_seg] + 0.50 * ring_radii[i] + 0.25 * ring_radii[(i + 1) % n_seg]
            for i in range(n_seg)
        ]

    prof = [
        (-0.009, -0.018),
        ( 0.008, -0.016),
        ( 0.011, -0.008),
        ( 0.011,  0.008),
        ( 0.008,  0.016),
        (-0.009,  0.018),
    ]
    collar_cage = QuadCage()
    w_col = {BONE_IDX["Neck"]: 0.85, BONE_IDX["Chest"]: 0.15}
    rings_c = []
    for s in range(n_seg):
        a = (s / n_seg) * 2.0 * math.pi - math.pi
        r_base = ring_radii[s]
        dir_r = math.cos(a) * u_ax + math.sin(a) * v_ax
        row = []
        for ro, ao in prof:
            p = c_orig + dir_r * (r_base + ro) + nrm_plane * (ao*1.54)
            row.append(collar_cage.add_vert(p, w_col))
        rings_c.append(row)

    for s in range(n_seg):
        sn = (s + 1) % n_seg
        r0, r1 = rings_c[s], rings_c[sn]
        for k in range(len(prof)):
            kn = (k + 1) % len(prof)
            collar_cage.add_quad(r0[k], r1[k], r1[kn], r0[kn], "collar")

    s_front = n_seg // 4
    r_front = ring_radii[s_front] + 0.011
    front_pt = c_orig - v_ax * r_front

    tag_cage = QuadCage()
    w_tag = {BONE_IDX["CollarTag"]: 1.0}
    ring_center = front_pt + np.array([0.0, -0.010, 0.008])

    tr_seg, tr_sub = 12, 6
    R_loop, r_loop = 0.010, 0.0032
    loop_rings = []
    for s in range(tr_seg):
        a = s / tr_seg * 2.0 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        row = []
        for k in range(tr_sub):
            b = k / tr_sub * 2.0 * math.pi
            cb, sb = math.cos(b), math.sin(b)
            p = ring_center + np.array([sb * r_loop, sa * (R_loop + cb * r_loop), ca * (R_loop + cb * r_loop)])
            row.append(tag_cage.add_vert(p, w_tag))
        loop_rings.append(row)
    for s in range(tr_seg):
        sn = (s + 1) % tr_seg
        for k in range(tr_sub):
            kn = (k + 1) % tr_sub
            tag_cage.add_quad(loop_rings[s][k], loop_rings[sn][k], loop_rings[sn][kn], loop_rings[s][kn], "tag")

    medal_c = ring_center + np.array([0.0, -0.032, 0.006])
    m_rad = 0.028
    m_segs = 18
    m_layers = [(-0.0046, m_rad * 0.80), (-0.0020, m_rad), (0.0020, m_rad), (0.0046, m_rad * 0.80)]
    m_rings = []
    for dz, mr in m_layers:
        row = []
        for s in range(m_segs):
            a = s / m_segs * 2.0 * math.pi
            p = medal_c + np.array([math.cos(a) * mr, math.sin(a) * mr, dz])
            row.append(tag_cage.add_vert(p, w_tag))
        m_rings.append(row)
    for li in range(len(m_rings) - 1):
        for s in range(m_segs):
            sn = (s + 1) % m_segs
            tag_cage.add_quad(m_rings[li][s], m_rings[li + 1][s], m_rings[li + 1][sn], m_rings[li][sn], "tag")
    mc_back = tag_cage.add_vert(medal_c + np.array([0.0, 0.0, -0.0050]), w_tag)
    mc_front = tag_cage.add_vert(medal_c + np.array([0.0, 0.0, 0.0050]), w_tag)
    for s in range(0, m_segs, 2):
        s1, s2 = (s + 1) % m_segs, (s + 2) % m_segs
        tag_cage.add_quad(m_rings[0][s], m_rings[0][s1], m_rings[0][s2], mc_back, "tag")
        tag_cage.add_quad(m_rings[-1][s2], m_rings[-1][s1], m_rings[-1][s], mc_front, "tag")

    return _quad_cage_to_arrays(collar_cage, simple_uv=True), _quad_cage_to_arrays(tag_cage, simple_uv=True), ring_center


def _quad_cage_to_arrays(cage: QuadCage, simple_uv: bool = False):
    verts = np.array(cage.verts, dtype=np.float32)
    n_v = len(verts)
    norms = np.zeros((n_v, 3), dtype=np.float64)
    tris = []
    for a, b, c, d in cage.faces:
        tris.append((a, b, c))
        tris.append((a, c, d))
        va, vb, vc, vd = cage.verts[a], cage.verts[b], cage.verts[c], cage.verts[d]
        n1 = np.cross(vb - va, vc - va)
        n2 = np.cross(vc - va, vd - va)
        for idx, nv in ((a, n1 + n2), (b, n1), (c, n1 + n2), (d, n2)):
            norms[idx] += nv
    ln = np.linalg.norm(norms, axis=1, keepdims=True)
    norms = (norms / np.maximum(ln, 1e-8)).astype(np.float32)

    uvs = np.full((n_v, 2), 0.5, dtype=np.float32)
    if simple_uv:
        uvs[:, 0] = np.clip(verts[:, 0] * 2.0 + 0.5, 0.05, 0.95)
        uvs[:, 1] = np.clip(verts[:, 1] * 2.0, 0.05, 0.95)

    joints = np.zeros((n_v, 4), dtype=np.uint8)
    weights = np.zeros((n_v, 4), dtype=np.float32)
    for vi, wdict in enumerate(cage.weights):
        for k, (bi, bv) in enumerate(list(wdict.items())[:4]):
            joints[vi, k] = bi
            weights[vi, k] = bv

    return verts, norms, uvs, joints, weights, np.array(tris, dtype=np.uint16).reshape(-1)


# ==============================================================================
# 5. SEAMLESS UV CHART PACKING + 3D-SPACE FUR TEXTURE PAINTING (1024x1024!)
# ==============================================================================
def unwrap_and_paint_fur(cage: QuadCage, eye_positions: List[Tuple[np.ndarray, float]], tex_size: int = 1024):
    n_f = len(cage.faces)
    n_v = len(cage.verts)
    verts_np = np.array(cage.verts, dtype=np.float64)

    v_norms = np.zeros((n_v, 3), dtype=np.float64)
    f_norms = np.zeros((n_f, 3), dtype=np.float64)
    for fi, (a, b, c, d) in enumerate(cage.faces):
        fn = np.cross(verts_np[b] - verts_np[a], verts_np[c] - verts_np[a]) + \
             np.cross(verts_np[c] - verts_np[a], verts_np[d] - verts_np[a])
        fn = fn / max(np.linalg.norm(fn), 1e-8)
        f_norms[fi] = fn
        for vi in (a, b, c, d):
            v_norms[vi] += fn
    v_norms /= np.maximum(np.linalg.norm(v_norms, axis=1, keepdims=True), 1e-8)

    buckets = []
    for fi in range(n_f):
        nx, ny, nz = f_norms[fi]
        ax, ay, az = abs(nx), abs(ny), abs(nz)
        if ax >= ay and ax >= az:
            nb = 0 if nx >= 0 else 1
        elif ay >= ax and ay >= az:
            nb = 2 if ny >= 0 else 3
        else:
            nb = 4 if nz >= 0 else 5
        buckets.append((cage.face_tags[fi], nb))

    edge_adj = defaultdict(list)
    for fi, (a, b, c, d) in enumerate(cage.faces):
        q = (a, b, c, d)
        for i in range(4):
            edge_adj[tuple(sorted((q[i], q[(i + 1) % 4])))].append(fi)
    face_nbrs = [[] for _ in range(n_f)]
    for fl in edge_adj.values():
        if len(fl) == 2:
            face_nbrs[fl[0]].append(fl[1])
            face_nbrs[fl[1]].append(fl[0])

    visited = [False] * n_f
    charts = []
    for fi in range(n_f):
        if visited[fi]:
            continue
        bkey = buckets[fi]
        comp = []
        dq = deque([fi])
        visited[fi] = True
        while dq:
            cur = dq.popleft()
            comp.append(cur)
            for nb_f in face_nbrs[cur]:
                if not visited[nb_f] and buckets[nb_f] == bkey:
                    visited[nb_f] = True
                    dq.append(nb_f)
        charts.append((bkey[1], comp))

    def proj_2d(p: np.ndarray, nb: int) -> Tuple[float, float]:
        x, y, z = p[0], p[1], p[2]
        if nb == 0: return (-z, y)
        if nb == 1: return (z, y)
        if nb == 2: return (x, -z)
        if nb == 3: return (x, z)
        if nb == 4: return (x, y)
        return (-x, y)

    chart_data = []
    for nb, flist in charts:
        vset = set()
        for fi in flist:
            vset.update(cage.faces[fi])
        pts2 = {vi: proj_2d(verts_np[vi], nb) for vi in vset}
        us = [p[0] for p in pts2.values()]
        vs = [p[1] for p in pts2.values()]
        umin, umax = min(us), max(us)
        vmin, vmax = min(vs), max(vs)
        chart_data.append({"nb": nb, "faces": flist, "pts2": pts2, "umin": umin, "vmin": vmin,
                           "w": max(umax - umin, 1e-4), "h": max(vmax - vmin, 1e-4)})

    chart_data.sort(key=lambda c: -c["h"])
    pad_uv = 10 / tex_size
    total_area = sum((c["w"] + 0.02) * (c["h"] + 0.02) for c in chart_data)
    uv_scale = min(1.8, 0.72 / max(math.sqrt(total_area), 1e-4))
    while True:
        cx_uv, cy_uv, row_h = pad_uv, pad_uv, 0.0
        fits = True
        placements = []
        for c in chart_data:
            cw, ch = c["w"] * uv_scale, c["h"] * uv_scale
            if cx_uv + cw + pad_uv > 1.0:
                cx_uv = pad_uv
                cy_uv += row_h + pad_uv
                row_h = 0.0
            if cy_uv + ch + pad_uv > 1.0:
                fits = False
                break
            placements.append((cx_uv, cy_uv, cw, ch))
            cx_uv += cw + pad_uv
            row_h = max(row_h, ch)
        if fits:
            break
        uv_scale *= 0.92

    out_pos, out_nrm, out_uv, out_jnt, out_wgt, out_idx = [], [], [], [], [], []
    tri_3d = []

    for c, (ox, oy, _, _) in zip(chart_data, placements):
        v_map = {}
        for fi in c["faces"]:
            a, b, cc, d = cage.faces[fi]
            tag = cage.face_tags[fi]
            for vi in (a, b, cc, d):
                if vi not in v_map:
                    new_i = len(out_pos)
                    v_map[vi] = new_i
                    u2, v2 = c["pts2"][vi]
                    out_pos.append(verts_np[vi])
                    out_nrm.append(v_norms[vi])
                    out_uv.append([ox + (u2 - c["umin"]) * uv_scale, oy + (v2 - c["vmin"]) * uv_scale])
                    ji, wi = [0, 0, 0, 0], [0.0, 0.0, 0.0, 0.0]
                    for k, (bi, bv) in enumerate(list(cage.weights[vi].items())[:4]):
                        ji[k], wi[k] = bi, bv
                    out_jnt.append(ji)
                    out_wgt.append(wi)
            ia, ib, ic, id_ = v_map[a], v_map[b], v_map[cc], v_map[d]
            out_idx.extend([ia, ib, ic, ia, ic, id_])
            for t0, t1, t2 in ((ia, ib, ic), (ia, ic, id_)):
                tri_3d.append((out_uv[t0], out_uv[t1], out_uv[t2],
                               out_pos[t0], out_pos[t1], out_pos[t2],
                               out_nrm[t0], out_nrm[t1], out_nrm[t2], tag))

    W = H = tex_size
    pos_buf = np.zeros((H, W, 3), dtype=np.float64)
    nrm_buf = np.zeros((H, W, 3), dtype=np.float64)
    mask_buf = np.zeros((H, W), dtype=bool)
    mouth_buf = np.zeros((H, W), dtype=bool)

    for uv0, uv1, uv2, p0, p1, p2, n0, n1, n2, tag in tri_3d:
        x0, y0 = uv0[0] * W, uv0[1] * H
        x1, y1 = uv1[0] * W, uv1[1] * H
        x2, y2 = uv2[0] * W, uv2[1] * H
        minx = max(0, int(math.floor(min(x0, x1, x2))) - 1)
        maxx = min(W - 1, int(math.ceil(max(x0, x1, x2))) + 1)
        miny = max(0, int(math.floor(min(y0, y1, y2))) - 1)
        maxy = min(H - 1, int(math.ceil(max(y0, y1, y2))) + 1)
        if maxx < minx or maxy < miny:
            continue
        denom = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(denom) < 1e-7:
            continue
        xs = np.arange(minx, maxx + 1, dtype=np.float64) + 0.5
        ys = np.arange(miny, maxy + 1, dtype=np.float64) + 0.5
        gx, gy = np.meshgrid(xs, ys)
        w0 = ((y1 - y2) * (gx - x2) + (x2 - x1) * (gy - y2)) / denom
        w1 = ((y2 - y0) * (gx - x2) + (x0 - x2) * (gy - y2)) / denom
        w2 = 1.0 - w0 - w1
        inside = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        if not np.any(inside):
            continue
        w0i, w1i, w2i = w0[inside][:, None], w1[inside][:, None], w2[inside][:, None]
        pos_buf[miny:maxy+1, minx:maxx+1][inside] = w0i * p0 + w1i * p1 + w2i * p2
        nrm_buf[miny:maxy+1, minx:maxx+1][inside] = w0i * n0 + w1i * n1 + w2i * n2
        mask_buf[miny:maxy+1, minx:maxx+1][inside] = True
        if tag == "mouth_cavity":
            mouth_buf[miny:maxy+1, minx:maxx+1][inside] = True

    cur_m = mask_buf.copy()
    for _ in range(8):
        grown = cur_m.copy()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            shifted_m = np.roll(cur_m, (dy, dx), axis=(0, 1))
            fill = shifted_m & (~grown)
            if np.any(fill):
                pos_buf[fill] = np.roll(pos_buf, (dy, dx), axis=(0, 1))[fill]
                nrm_buf[fill] = np.roll(nrm_buf, (dy, dx), axis=(0, 1))[fill]
                mouth_buf[fill] = np.roll(mouth_buf, (dy, dx), axis=(0, 1))[fill]
                grown |= fill
        cur_m = grown

    px = pos_buf[:, :, 0]
    py = pos_buf[:, :, 1]
    pz = pos_buf[:, :, 2]
    ax = np.abs(px)
    nlen = np.maximum(np.linalg.norm(nrm_buf, axis=2), 1e-8)
    nx = nrm_buf[:, :, 0] / nlen
    ny = nrm_buf[:, :, 1] / nlen
    nz = nrm_buf[:, :, 2] / nlen

    def np_smoothstep(a, b, val):
        t = np.clip((val - a) / (b - a), 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)

    # Rich Pixar-style Dachshund colors (natural warm hazelnut-caramel + honey-tan, stays warm in twilight ACES!)
    c_main = np.array([0.527, 0.324, 0.219])       # Warm Sunlit Hazelnut-Caramel Coat
    c_dark = np.array([0.49, 0.294, 0.189])       # Soft Cocoa dorsal & outer ear
    c_tan = np.array([0.755, 0.534, 0.345])        # Honey-Tan cheeks, brows, chest & paws
    c_cream = np.array([0.811, 0.613, 0.438])      # Subtle warm buttery-tan highlights
    c_crease = np.array([0.18, 0.09, 0.06])     # Crisp smile corner / eye lash / toe creases
    c_mouth = np.array([0.31, 0.121, 0.113])      # Warm coral-rose inner mouth (never cold black pit!)
    c_pad = np.array([0.24, 0.13, 0.09])        # Cocoa paw pads

    col = np.broadcast_to(c_main, (H, W, 3)).copy()

    # 1. Smooth Spatial Coat Shading (dark outer ear & dorsal, slightly warmer velvety inner ear)
    dorsal = np_smoothstep(0.25, 0.90, ny) * np_smoothstep(-0.38, 0.36, pz)
    ear_region = np_smoothstep(0.112, 0.151, ax) * np_smoothstep(0.15, 0.21, pz) * np_smoothstep(0.61, 0.53, py)
    tail_region = np_smoothstep(-0.365, -0.43, pz) * np_smoothstep(-0.1, 0.65, ny)
    dark_w = np.clip(dorsal * 0.28 + ear_region * 0.86 + tail_region * 0.34, 0.0, 0.97)
    col = col * (1.0 - dark_w[..., None]) + c_dark * dark_w[..., None]

    # 2. Classic Tan Markings (Eyebrows, Muzzle & Cheeks, Two-Lobe Butterfly Chest Bib, Legs & 4-Toe Paws!)
    ep0 = eye_positions[1][0]
    brow_x, brow_y, brow_z = abs(ep0[0]) * 0.88, ep0[1] + 0.053, ep0[2] - 0.013
    brow_d = np.sqrt(((ax - brow_x) / 0.018) ** 2 + ((py - brow_y + (ax-brow_x)*.24) / 0.014) ** 2 + ((pz - brow_z) / 0.025) ** 2)
    w_brow = np_smoothstep(1.06, 0.67, brow_d) * 0.96

    muzzle_mask = np_smoothstep(0.375, 0.437, pz) * np_smoothstep(0.552, 0.519, py) * np_smoothstep(0.123, 0.060, ax)
    cheek_tan = np_smoothstep(0.31, 0.41, pz) * np_smoothstep(0.538, 0.495, py) * np_smoothstep(0.131, 0.067, ax) * 0.94
    w_muzzle = np.clip(np.maximum(muzzle_mask, cheek_tan), 0.0, 1.0)

    # Iconic Two-Lobe Butterfly/Heart Chest Markings directly on actual front chest surface (pz~0.265)!
    chest_lobe = np.sqrt(((ax - 0.048) / 0.048) ** 2 + ((py - 0.208) / 0.070) ** 2 + ((pz - 0.352) / 0.074) ** 2)
    chest_mid = np.sqrt((ax / 0.065) ** 2 + ((py - 0.188) / 0.075) ** 2 + ((pz - 0.34) / 0.065) ** 2)
    w_chest = np.clip(np.maximum(np_smoothstep(1.22, 0.42, chest_lobe), np_smoothstep(1.12, 0.44, chest_mid) * 0.78), 0.0, 1.0) * np_smoothstep(-0.22, 0.25, nz)

    paw_tan = np_smoothstep(0.135, 0.030, py) * np_smoothstep(0.05, 0.16, np.where(py < 0.140, 1.0, 0.0))
    inner_leg_tan = np_smoothstep(0.118, 0.050, ax) * np_smoothstep(0.22, 0.05, py) * 0.72
    w_paws = np.clip(np.maximum(paw_tan, inner_leg_tan), 0.0, 1.0)

    belly_tan = np_smoothstep(-0.35, -0.82, ny) * np_smoothstep(0.095, 0.02, ax) * np_smoothstep(-0.30, 0.22, pz) * 0.58

    w_tan_all = np.clip(np.maximum.reduce([w_brow, w_muzzle, w_chest, w_paws, belly_tan]), 0.0, 1.0)
    col = col * (1.0 - w_tan_all[..., None]) + c_tan * w_tan_all[..., None]

    w_cream = np.clip(
        0.26 * np_smoothstep(0.86, 0.20, brow_d)
        + 0.34 * np_smoothstep(0.44, 0.49, pz) * np_smoothstep(0.506, 0.468, py) * np_smoothstep(0.058, 0.01, ax)
        + 0.30 * np_smoothstep(0.82, 0.22, chest_lobe)
        + 0.32 * np_smoothstep(0.050, 0.008, py) * np_smoothstep(-0.1, 0.4, nz),
        0.0, 0.48
    )
    col = col * (1.0 - w_cream[..., None]) + c_cream * w_cream[..., None]

    # Delicate dark-espresso lash outline framing each orbital socket!
    eye_d = np.sqrt((ax - abs(ep0[0])) ** 2 + ((py - ep0[1]) * 0.95) ** 2 + (pz - ep0[2]) ** 2)
    lash_ring = np_smoothstep(0.041, 0.032, eye_d) * np_smoothstep(0.020, 0.028, eye_d) * np_smoothstep(-0.2, 0.4, py - ep0[1] + 0.022)
    col = col * (1.0 - lash_ring[..., None] * 0.72) + c_crease * (lash_ring[..., None] * 0.72)

    # 3. Oral Cavity & Upward-Sweeping Cheerful Smile Creases (strictly tapered parabolic crescent!)
    ax_sm = np.clip(ax / 0.043, 0.0, 1.5)
    smile_top = 0.486 + 0.017 * (ax_sm ** 1.5)
    smile_bot = 0.458 + 0.045 * (ax_sm ** 1.75)
    in_crescent = (py >= smile_bot) & (py <= smile_top) & (ax < 0.043) & (pz > 0.415) & (pz < 0.478)
    in_oral = in_crescent & (mouth_buf | ((py < 0.490) & (ny < -0.35)) | ((py > 0.464) & (ny > 0.22)) | ((pz < 0.456) & (nz > 0.30)))
    col = np.where(in_oral[..., None], c_mouth, col)

    # Smooth curved smile line hugging the lower lip edge and sweeping UP into happy cheek dimples!
    t_sm = np.clip((ax - 0.024) / 0.036, 0.0, 1.0)
    smile_corner_y = 0.474 + 0.031 * (t_sm ** 1.52)
    corner_d = np.abs(py - smile_corner_y)
    smile_fold = np_smoothstep(0.006, 0.002, corner_d) * np_smoothstep(0.022, 0.030, ax) * np_smoothstep(0.070, 0.059, ax) * np_smoothstep(0.397, 0.426, pz) * np_smoothstep(0.481, 0.447, pz)
    col = col * (1.0 - smile_fold[..., None] * 0.9) + c_crease * (smile_fold[..., None] * 0.9)

    # 4. 4-Toe Paw Creases & Cocoa Paw Pads
    for px_c, pz_c in ((0.092, 0.216), (0.096, -0.275)):
        dx = ax - px_c
        dz = pz - pz_c
        in_paw = (np.abs(dx) < 0.072) & (np.abs(dz) < 0.072) & (py < 0.036)
        ang = np.arctan2(dx, np.maximum(dz, 1e-4))
        # 3 toe dividers at ang = 0, +0.52, -0.52
        toe_cleft = np.minimum(np.abs(ang), np.minimum(np.abs(ang - 0.52), np.abs(ang + 0.52)))
        c_mark = np.where(in_paw & (dz > 0.014), np_smoothstep(0.09, 0.015, toe_cleft) * np_smoothstep(0.034, 0.012, py) * 0.76, 0.0)
        col = col * (1.0 - c_mark[..., None]) + c_crease * c_mark[..., None]
        pad_w = np.where(in_paw & (py < 0.007), np_smoothstep(-0.60, -0.90, ny) * np_smoothstep(0.046, 0.022, np.sqrt(dx * dx + dz * dz)), 0.0)
        col = col * (1.0 - pad_w[..., None]) + c_pad * pad_w[..., None]

    # 5. Soft Silky Fur Grain + Gentle AO (kept light under face so face NEVER looks gloomy!)
    fur_u = px * 130.0 + np.sin(pz * 35.0) * 1.2
    fur_v = py * 110.0 + pz * 36.0
    stroke = (
        0.50 * np.sin(fur_u * 1.7 + np.cos(fur_v * 0.9) * 2.2)
        + 0.32 * np.sin(fur_u * 3.4 - fur_v * 1.3)
        + 0.18 * np.cos(fur_v * 5.2 + px * 180.0)
    )
    # Tapered coat direction runs down the ears and along the back.
    strand = (py * (1-ear_region) + px * ear_region) * 780 + 3.5*stroke
    fine = np.sin(strand) * np.cos(1.73*strand + pz*59)
    col *= 1.0 + (stroke*.016 + fine*.038)[...,None]
    for x,y in [(.036,.494),(.046,.499),(.039,.504)]:
        dot = np_smoothstep(.0028, .001, np.hypot(ax-x, py-y)) * np_smoothstep(.45,.475,pz)
        col *= 1.0 - .30*dot[...,None]

    ao = np.ones((H, W), dtype=np.float64)
    ao -= 0.14 * np_smoothstep(0.18, 0.11, py) * np_smoothstep(-0.15, -0.75, ny)
    ao -= 0.12 * ear_region * np_smoothstep(0.1, -0.65, nx * np.sign(px))
    col *= np.clip(ao, 0.78, 1.0)[..., None]

    col_u8 = np.clip(col * 255.0, 0, 255).astype(np.uint8)
    alpha_u8 = np.full((H, W, 1), 255, dtype=np.uint8)
    fur_img = Image.fromarray(np.concatenate([col_u8, alpha_u8], axis=2), mode="RGBA")
    buf_png = io.BytesIO()
    fur_img.save(buf_png, format="PNG")

    return (
        np.array(out_pos, dtype=np.float32),
        np.array(out_nrm, dtype=np.float32),
        np.array(out_uv, dtype=np.float32),
        np.array(out_jnt, dtype=np.uint8),
        np.array(out_wgt, dtype=np.float32),
        np.array(out_idx, dtype=np.uint16),
        buf_png.getvalue(),
    )


def make_lid_texture() -> bytes:
    W = H = 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    du = (xx / W - 0.5) * 6.0
    dv = (yy / H - 0.5) * 3.0
    col = np.broadcast_to(np.array([0.52, 0.28, 0.14]), (H, W, 3)).copy()
    lash_y = 0.22 - 0.36 * (du * du)
    d_lash = np.abs(dv - lash_y)
    lash = np.clip((0.08 - d_lash) / 0.03, 0.0, 1.0) * np.clip((0.68 - np.abs(du)) / 0.12, 0.0, 1.0)
    col = col * (1.0 - lash[..., None] * 0.88) + np.array([0.10, 0.05, 0.03]) * (lash[..., None] * 0.88)
    img = Image.fromarray(np.clip(col * 255.0, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


def make_eye_texture() -> bytes:
    """Deep espresso eyes, amber lower iris, twin reflections on the cornea."""
    yy, xx = np.mgrid[0:256, 0:256].astype(float)
    u, v = (xx - 128) * np.pi / 128, (yy - 128) * np.pi / 256
    r = np.hypot(u, v)
    amber = np.clip((v + 0.06) * 1.6, 0, 1) * np.clip((1.13 - r) * 5, 0, 1) * np.clip((r - 0.56) * 8, 0, 1)
    col = np.array([0.095, 0.051, 0.065]) + np.array([0.46, 0.259, 0.085]) * amber[...,None]
    col += np.exp(-((v + 0.56)**2 + u**2) * 4)[...,None] * np.array([0.19, 0.14, 0.14])
    # Cream sclera around the limbal line, with a gentle amber iris.
    rim = np.clip((r-1.027)*10.,0.,1.)[...,None]
    sclera = np.array([.699,.652,.583]) * (1.0 - .72 * np.clip((r-1.29)/.33,0.,1.))[...,None]
    col = col*(1.-rim)+sclera*rim
    for x, y, radius, strength in [(-0.24, -0.29, 0.195, 1.0), (0.31, 0.21, 0.103, 0.93)]:
        light = np.clip((radius - np.hypot(u - x, v - y)) * 26, 0, 1)[...,None] * strength
        col = col * (1-light) + np.array([1., 0.995, 0.97]) * light
    img = Image.fromarray(np.clip(col * 255.0, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


# ==============================================================================
# 6. ASSEMBLE & EXPORT GLB (WITH SKELETON3D + EMBEDDED TEXTURES)
# ==============================================================================
def build_dachshund_glb(out_path: str) -> None:
    print("1/4 Building watertight Quad-Sphere head (open smile) + torso quad control cage...")
    cage = build_dachshund_body()
    cage.verify_closed_manifold()

    print("2/4 Running 2 passes of Catmull-Clark subdivision + snapping eye sockets...")
    sub = catmull_clark(cage, levels=2)
    eye_positions = sculpt_and_find_eyes(sub)
    print(f"    Subdivided body: {len(sub.verts)} verts, {len(sub.faces)} quads")
    print(f"    Detected eye socket centers: L={np.round(eye_positions[0][0], 4)}, R={np.round(eye_positions[1][0], 4)}")

    print("3/4 Unwrapping zero-overlap charts & painting 1024x1024 warm fur texture...")
    body_mesh = unwrap_and_paint_fur(sub, eye_positions, tex_size=1024)
    eye_png = make_eye_texture()
    lid_png = make_lid_texture()

    print("4/4 Building nose, Pixar eyes, blink lids, happy tongue, collar & gold tag...")
    nose_mesh = build_wet_nose_mesh()
    tongue_mesh = build_happy_tongue_mesh()

    # Set the eyes into the skull. Tilt their tangent planes to follow the cheeks.
    def eye(side, lid):
        point = eye_positions[int(side > 0)][0] + np.array([side * .0005, .0045, -.011])
        r = .0015 if lid else 0.
        bone = ("BlinkL" if side < 0 else "BlinkR") if lid else "Head"
        return point, build_uv_sphere(point, (.031+r, .031+r, .017+r),
                                     side * 13., -2., BONE_IDX[bone], 24, 32)
    ep_l, eye_l = eye(-1, False)
    ep_r, eye_r = eye(1, False)
    _, lid_l = eye(-1, True)
    _, lid_r = eye(1, True)

    nose_mesh[0][:] = (nose_mesh[0] - [0,.515,.512]) * [1.15,1.18,1.63] + [0,.519,.526]
    tongue_mesh[0][:] = (tongue_mesh[0] - [0,.478,.436]) * [.59,.89,1.15] + [0,.474,.436]

    collar_mesh, tag_mesh, ring_center = build_collar_and_tag(sub)

    bones_local = list(BONES)
    bones_local[BONE_IDX["BlinkL"]] = ("BlinkL", BONE_IDX["Head"], tuple(ep_l))
    bones_local[BONE_IDX["BlinkR"]] = ("BlinkR", BONE_IDX["Head"], tuple(ep_r))
    bones_local[BONE_IDX["CollarTag"]] = ("CollarTag", BONE_IDX["Chest"], tuple(ring_center))

    meshes_spec = [
        ("BodyFur", body_mesh[:6], 0),
        ("WetNose", nose_mesh, 2),
        ("EyeL", eye_l, 1),
        ("EyeR", eye_r, 1),
        ("LidL", lid_l, 5),
        ("LidR", lid_r, 5),
        ("TongueMesh", tongue_mesh, 6),
        ("Collar", collar_mesh, 3),
        ("GoldTag", tag_mesh, 4),
    ]

    # Raised paw print on the front of the brass charm.
    for i, (dx,dy,r) in enumerate([(0,-.005,.010),(-.012,.005,.0048),(0,.011,.005),(.012,.005,.0048)]):
        coord = ring_center + [dx,dy-.032,.011]
        stamp = build_uv_sphere(coord, (r, r*.90, .002), 0, 0, BONE_IDX["CollarTag"], 8, 12)
        meshes_spec.append(("PawStamp%d" % i, stamp, 2))

    # Apply the same puppy proportions to the skin, accessories and bind pose.
    # Keep paws grounded, shorten the legs, broaden the skull and extend the back.
    def shape(points):
        x, y, z = points.T
        def smooth(a,b,t):
            t = np.clip((t-a)/(b-a),0,1)
            return t*t*(3-2*t)
        head = smooth(.28,.46,y) * smooth(.035,.155,z)
        foot = 1-smooth(.04,.14,y)
        tail = smooth(-.358,-.526,z)
        return np.stack([x*(1.095 + .085*head + .142*foot + .14*head*smooth(.421,.458,z)*(1-smooth(.483,.512,y))),
                         y - .053*smooth(0,.165,y) - .025*smooth(.31,.44,y)*smooth(.04,.15,z)
                         + .19*head*(y-.5) + tail*.145,
                         z*1.14 + head*.018 - .125*tail - head*.24*np.maximum(z-.415,0.)],axis=1)
    for name, (pos, nrm, *_), _ in meshes_spec:
        # Transform normals by the local inverse transpose of the deformation.
        eps = .0001
        base = pos.astype(float)
        jac = np.stack([(shape(base+d)-shape(base-d))/(2*eps) for d in np.eye(3)*eps],axis=1)
        transformed = np.linalg.solve(jac, nrm[...,None])[...,0]
        nrm[:] = transformed / np.maximum(np.linalg.norm(transformed,axis=1,keepdims=True),1e-8)
        pos[:] = shape(base)
    bones_local = [(name,parent,tuple(shape(np.array([point]))[0])) for name,parent,point in bones_local]
    bin_chunks: List[bytes] = []
    def add_bytes(b: bytes) -> Tuple[int, int]:
        off = sum(len(c) for c in bin_chunks)
        bin_chunks.append(b + b"\x00" * ((-len(b)) % 4))
        return off, len(b)

    buffer_views = []
    accessors = []

    def add_bv(b: bytes, target: int = 0) -> int:
        off, ln = add_bytes(b)
        bv = {"buffer": 0, "byteOffset": off, "byteLength": ln}
        if target:
            bv["target"] = target
        idx = len(buffer_views)
        buffer_views.append(bv)
        return idx

    def add_acc(bv: int, comp_type: int, count: int, atype: str, vmin=None, vmax=None) -> int:
        acc = {"bufferView": bv, "componentType": comp_type, "count": count, "type": atype}
        if vmin is not None:
            acc["min"], acc["max"] = vmin, vmax
        idx = len(accessors)
        accessors.append(acc)
        return idx

    bv_fur_png = add_bv(body_mesh[6])
    bv_eye_png = add_bv(eye_png)
    bv_lid_png = add_bv(lid_png)

    ibms = []
    nodes = [{"name": "DachshundArmature", "children": [1] + list(range(1 + len(bones_local), 1 + len(bones_local) + len(meshes_spec)))}]
    for bi, (bname, bparent, bpos) in enumerate(bones_local):
        if bparent < 0:
            local_t = list(bpos)
        else:
            ppos = bones_local[bparent][2]
            local_t = [bpos[0] - ppos[0], bpos[1] - ppos[1], bpos[2] - ppos[2]]
        children_b = [ci + 1 for ci, (_, cp, _) in enumerate(bones_local) if cp == bi]
        nd = {"name": bname, "translation": [round(v, 6) for v in local_t]}
        if children_b:
            nd["children"] = children_b
        nodes.append(nd)
        m = np.eye(4, dtype=np.float32)
        m[0, 3], m[1, 3], m[2, 3] = -bpos[0], -bpos[1], -bpos[2]
        ibms.append(m.T.copy())

    acc_ibm = add_acc(add_bv(np.stack(ibms, axis=0).astype(np.float32).tobytes()), 5126, len(bones_local), "MAT4")

    gltf_meshes = []
    for mi, (mname, (pos, nrm, uv, jnt, wgt, idx), mat_i) in enumerate(meshes_spec):
        ap = add_acc(add_bv(pos.tobytes(), 34962), 5126, len(pos), "VEC3", pos.min(axis=0).tolist(), pos.max(axis=0).tolist())
        an = add_acc(add_bv(nrm.tobytes(), 34962), 5126, len(nrm), "VEC3")
        au = add_acc(add_bv(uv.tobytes(), 34962), 5126, len(uv), "VEC2")
        aj = add_acc(add_bv(jnt.tobytes(), 34962), 5121, len(jnt), "VEC4")
        aw = add_acc(add_bv(wgt.tobytes(), 34962), 5126, len(wgt), "VEC4")
        ai = add_acc(add_bv(idx.tobytes(), 34963), 5123, len(idx), "SCALAR")
        gltf_meshes.append({
            "name": mname,
            "primitives": [{
                "attributes": {"POSITION": ap, "NORMAL": an, "TEXCOORD_0": au, "JOINTS_0": aj, "WEIGHTS_0": aw},
                "indices": ai,
                "material": mat_i,
            }],
        })
        nodes.append({"name": mname, "mesh": mi, "skin": 0})

    bin_blob = b"".join(bin_chunks)
    gltf = {
        "asset": {"version": "2.0", "generator": "FindYou_Dachshund_Sculptor_v6"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": nodes,
        "skins": [{"inverseBindMatrices": acc_ibm, "joints": list(range(1, 1 + len(bones_local))), "skeleton": 1}],
        "meshes": gltf_meshes,
        "materials": [
            {"name": "FurMat", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.78}},
            {"name": "EyeMat", "pbrMetallicRoughness": {"baseColorTexture": {"index": 1}, "metallicFactor": 0.06, "roughnessFactor": 0.06}},
            {"name": "NoseMat", "pbrMetallicRoughness": {"baseColorFactor": _srgb_to_lin((0.21, 0.15, 0.15)), "metallicFactor": 0.05, "roughnessFactor": 0.16}},
            {"name": "CollarMat", "pbrMetallicRoughness": {"baseColorFactor": _srgb_to_lin((0.84, 0.16, 0.16)), "metallicFactor": 0.05, "roughnessFactor": 0.42}},
            {"name": "GoldTagMat", "emissiveFactor": [0.06, 0.045, 0.01], "pbrMetallicRoughness": {"baseColorFactor": _srgb_to_lin((1.0, 0.82, 0.30)), "metallicFactor": 0.40, "roughnessFactor": 0.28}},
            {"name": "LidMat", "pbrMetallicRoughness": {"baseColorTexture": {"index": 2}, "metallicFactor": 0.0, "roughnessFactor": 0.80}},
            {"name": "TongueMat", "pbrMetallicRoughness": {"baseColorFactor": _srgb_to_lin((0.92, 0.40, 0.46)), "metallicFactor": 0.0, "roughnessFactor": 0.34}},
            {"name": "TeethMat", "pbrMetallicRoughness": {"baseColorFactor": _srgb_to_lin((0.97, 0.94, 0.89)), "metallicFactor": 0.0, "roughnessFactor": 0.25}},
        ],
        "textures": [{"source": 0}, {"source": 1}, {"source": 2}],
        "images": [
            {"bufferView": bv_fur_png, "mimeType": "image/png"},
            {"bufferView": bv_eye_png, "mimeType": "image/png"},
            {"bufferView": bv_lid_png, "mimeType": "image/png"},
        ],
        "buffers": [{"byteLength": len(bin_blob)}],
        "bufferViews": buffer_views,
        "accessors": accessors,
    }

    j_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    j_bytes += b" " * ((-len(j_bytes)) % 4)
    total_len = 12 + 8 + len(j_bytes) + 8 + len(bin_blob)
    header = struct.pack("<III", 0x46546C67, 2, total_len)
    c_json = struct.pack("<II", len(j_bytes), 0x4E4F534A) + j_bytes
    c_bin = struct.pack("<II", len(bin_blob), 0x004E4942) + bin_blob
    Path(out_path).parent.mkdir(parents=True, exist_ok=True)
    Path(out_path).write_bytes(header + c_json + c_bin)
    print(f"DONE! Saved {out_path} ({total_len / 1024:.1f} KB)")


if __name__ == "__main__":
    build_dachshund_glb(str(Path(__file__).parent / "assets" / "dachshund.glb"))
