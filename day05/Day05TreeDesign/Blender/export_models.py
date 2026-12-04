# みんなでそだつ木（6回目：見た目を上げる）：本番用の形とテクスチャを作って、Unity 用に書き出す。
# 実行：blender.exe -b --factory-startup -P export_models.py -- <Unity の Assets/Day04SharedTree フォルダ> [確認画像のフォルダ]
#
# 書き出すもの
#   Models/*.json   … 形（頂点・法線・UV・三角形）。Unity の組み立てプログラムが読んで Mesh にする
#   Textures/*.png  … 木の皮・土（色と凹凸）、葉のグラデーション、実のカット面
# 形・テクスチャはすべてこのプログラムで作る（外部の素材は使わない）。完成イメージは preview_scene.py。
#
# 座標：形は Blender（Z が上）で作り、書き出すときに Unity（Y が上）に直す。
#   Unity (x, y, z) ＝ Blender (x, z, y)。左右の向きが変わるので、三角形の向きを逆にする。
import bpy, bmesh, math, sys, os, json, random, struct, zlib
import numpy as np
from mathutils import Vector, Matrix, noise

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ASSETS = args[0] if args else os.path.join(os.path.dirname(__file__), "out")
CHECK_DIR = args[1] if len(args) > 1 else None
MODEL_DIR = os.path.join(ASSETS, "Models")
TEX_DIR = os.path.join(ASSETS, "Textures")
os.makedirs(MODEL_DIR, exist_ok=True)
os.makedirs(TEX_DIR, exist_ok=True)

def U(x, y, z):  # Unity の位置 → Blender
    return Vector((x, z, y))

# ───────────────────────── 書き出し用の入れもの ─────────────────────────
class Part:
    """1つの Mesh（Unity では 1つの MeshRenderer・1つのマテリアル）"""
    def __init__(self, name):
        self.name = name
        self.pos, self.nrm, self.uv, self.tri = [], [], [], []

    def add_bmesh(self, bm, flat=False, normals=None, uvs=None):
        """bmesh を足す。flat：面ごとに角を立てる（宝石のカット面）。
        normals：頂点ごとの法線（なければ計算）。uvs：頂点ごとの UV（なければ loop の UV か (0,0)）"""
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.normal_update()
        bm.verts.ensure_lookup_table()
        uv_layer = bm.loops.layers.uv.active
        index = {}
        for f in bm.faces:
            ids = []
            for loop in f.loops:
                v = loop.vert
                if uvs is not None:
                    uv = uvs[v.index]
                elif uv_layer is not None:
                    uv = tuple(loop[uv_layer].uv)
                else:
                    uv = (0.0, 0.0)
                n = f.normal if flat else (normals[v.index] if normals is not None else v.normal)
                key = (v.index, round(uv[0], 5), round(uv[1], 5)) if not flat else None
                if key is not None and key in index:
                    ids.append(index[key])
                    continue
                k = len(self.pos)
                self.pos.append(Vector(v.co))
                self.nrm.append(Vector(n).normalized())
                self.uv.append(uv)
                if key is not None:
                    index[key] = k
                ids.append(k)
            self.tri.append(ids)

    def to_json(self):
        verts, nrms, uvs, tris = [], [], [], []
        for p in self.pos:
            verts += [round(p.x, 5), round(p.z, 5), round(p.y, 5)]   # Blender → Unity
        for n in self.nrm:
            nrms += [round(n.x, 4), round(n.z, 4), round(n.y, 4)]
        for u in self.uv:
            uvs += [round(u[0], 5), round(u[1], 5)]
        for a, b, c in self.tri:
            tris += [a, c, b]                                        # 左右が変わるので、向きを逆にする
        return {"name": self.name, "vertices": verts, "normals": nrms, "uvs": uvs, "triangles": tris}

    def to_object(self, material=None):
        """確認の画像を作るための Blender の物体"""
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(p) for p in self.pos], [], [tuple(t) for t in self.tri])
        me.update()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(ob)
        if material:
            ob.data.materials.append(material)
        for p in me.polygons:
            p.use_smooth = True
        return ob

PARTS = {}
def part(name):
    if name not in PARTS:
        PARTS[name] = Part(name)
    return PARTS[name]

# ───────────────────────── 形を作る道具 ─────────────────────────
def spline(pts, samples=8):
    """点をなめらかにつなぐ（Catmull-Rom）。（位置, 何番目の区間か, 区間の中の割合）のリスト"""
    P = [pts[0] * 2 - pts[1]] + list(pts) + [pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        last = (i == len(P) - 3)
        for s in range(samples + (1 if last else 0)):
            t = s / samples
            t2, t3 = t * t, t * t * t
            p = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
            out.append((p, i - 1, t))
    return out

def tube(target, pts, radii, seg=10, samples=8, v_scale=0.6, cap=True):
    """太さが変わる管（幹・枝・根・注ぎ口・持ち手・へた）"""
    path = spline([Vector(p) for p in pts], samples)
    rad = [radii[i] + (radii[min(i + 1, len(radii) - 1)] - radii[i]) * t for _, i, t in path]
    centers = [p for p, _, _ in path]
    # 管の向き（となりの点を見て決め、ねじれないように前の向きを引きつぐ）
    tangents = []
    for k in range(len(centers)):
        a = centers[max(k - 1, 0)]; b = centers[min(k + 1, len(centers) - 1)]
        tangents.append((b - a).normalized())
    up = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
    normal = tangents[0].cross(up).normalized()
    bm = bmesh.new()
    rings, nrms, uvs = [], [], []
    length = 0.0
    for k, c in enumerate(centers):
        t = tangents[k]
        normal = (normal - t * normal.dot(t)).normalized()
        binormal = t.cross(normal)
        if k > 0:
            length += (c - centers[k - 1]).length
        ring = []
        for j in range(seg + 1):
            a = 2 * math.pi * j / seg
            d = normal * math.cos(a) + binormal * math.sin(a)
            v = bm.verts.new(c + d * rad[k])
            ring.append(v); nrms.append(d); uvs.append((j / seg, length / v_scale))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for j in range(seg):
            bm.faces.new((rings[k][j], rings[k][j + 1], rings[k + 1][j + 1], rings[k + 1][j]))
    if cap:  # 先のふた
        c = bm.verts.new(centers[-1] + tangents[-1] * rad[-1] * 0.3)
        nrms.append(tangents[-1]); uvs.append((0.5, length / v_scale))
        for j in range(seg):
            bm.faces.new((rings[-1][j], rings[-1][j + 1], c))
    bm.verts.index_update()
    target.add_bmesh(bm, normals=nrms, uvs=uvs)
    bm.free()

def blob(target, center, size, lump=0.10, seed=0):
    """少しでこぼこした葉のかたまり。UV の v は高さ（テクスチャで、下は青緑・上はミント）"""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=size / 2)
    off = Vector((seed * 7.31, seed * 3.17, seed * 5.53))
    for v in bm.verts:
        n = v.co.normalized()
        d = noise.noise(n * 2.2 + off) * 0.7 + noise.noise(n * 4.5 + off) * 0.3
        v.co = n * (size / 2) * (1 + lump * d)
    bm.normal_update()
    bm.verts.index_update()
    uvs = [(0.5, min(max(0.5 + v.co.z / 0.9, 0.02), 0.98)) for v in bm.verts]
    for v in bm.verts:
        v.co += center
    target.add_bmesh(bm, uvs=uvs)
    bm.free()

def leaf(target, base, length, width, m, thickness=0.003):
    """葉っぱ1枚（先がとがって、少し反る）。表と裏がある"""
    bm = bmesh.new()
    n = 10
    top, bot, mid = [], [], []
    for k in range(n + 1):
        t = k / n
        w = width * math.sin(math.pi * t) ** 0.8 * (1 - 0.25 * t)
        y = length * t
        bend = 0.15 * length * t * t
        top.append(bm.verts.new((w / 2, y, bend)))
        bot.append(bm.verts.new((-w / 2, y, bend)))
        mid.append(bm.verts.new((0, y, 0.12 * length * t * t + 0.004)))
    for k in range(n):
        bm.faces.new((bot[k], bot[k + 1], mid[k + 1], mid[k]))
        bm.faces.new((mid[k], mid[k + 1], top[k + 1], top[k]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thickness)
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    bmesh.ops.translate(bm, vec=base, verts=bm.verts)
    target.add_bmesh(bm)
    bm.free()

def lathe(target, profile, seg=40, loc=Vector((0, 0, 0)), m=Matrix.Identity(4), flat=False):
    """横から見た形（半径, 高さ）を、ぐるっと回して作る"""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * s / seg), r * math.sin(2 * math.pi * s / seg), z)) for s in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for s in range(seg):
            bm.faces.new((a[s], a[(s + 1) % seg], b[(s + 1) % seg], b[s]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    bmesh.ops.translate(bm, vec=loc, verts=bm.verts)
    target.add_bmesh(bm, flat=flat)
    bm.free()

def sphere(target, center, radius, seg=8, rings=6):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=radius)
    bmesh.ops.translate(bm, vec=center, verts=bm.verts)
    target.add_bmesh(bm)
    bm.free()

# ───────────────────────── 盛り土（どの段階でも出ている）─────────────────────────
def build_mound():
    # 半径約70cm（看板の板の端は木から約1.2mなので、届かない）。平たく、ふちがなだらか
    bm = bmesh.new()
    rings, seg = 10, 48
    center = bm.verts.new((0, 0, 0.06))
    prev = None
    verts = [center]
    uvs = [(0.5, 0.5)]
    for k in range(1, rings + 1):
        r = 0.70 * k / rings
        z = 0.06 * math.cos(0.5 * math.pi * (k / rings)) ** 1.5 - 0.005
        ring = []
        for s in range(seg):
            a = 2 * math.pi * s / seg
            x, y = r * math.cos(a), r * math.sin(a)
            zz = z + 0.006 * noise.noise(Vector((x * 6, y * 6, 1.3)))
            v = bm.verts.new((x, y, zz))
            ring.append(v); uvs.append((0.5 + x / 0.7 * 1.5, 0.5 + y / 0.7 * 1.5))
        if prev is None:
            for s in range(seg):
                bm.faces.new((center, ring[s], ring[(s + 1) % seg]))
        else:
            for s in range(seg):
                bm.faces.new((prev[s], ring[s], ring[(s + 1) % seg], prev[(s + 1) % seg]))
        prev = ring
    bm.verts.index_update()
    part("Mound").add_bmesh(bm, uvs=uvs)
    bm.free()

# ───────────────────────── 木（段階1〜5）─────────────────────────
# 高さ・枝の場所は、今の木（Day04SharedTreeBuilder.cs の BuildStage1〜5）と同じにする。
# 実がなる場所（main.lua の fruitSlots）は、段階5の枝先の葉の下。
def build_stage1():
    bark, leaves = part("Stage1Bark"), part("Stage1Leaves")
    tube(bark, [U(0, -0.01, 0), U(0.004, 0.04, 0), U(0, 0.08, 0)], [0.006, 0.005, 0.004], seg=8, samples=6)
    # ふたば：本物の葉っぱの形を、左右に
    leaf(leaves, U(0, 0.078, 0), 0.05, 0.03, Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(math.radians(-20), 4, "X"))
    leaf(leaves, U(0, 0.078, 0), 0.05, 0.03, Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Rotation(math.radians(-20), 4, "X"))

def build_stage2():
    bark, leaves = part("Stage2Bark"), part("Stage2Leaves")
    tube(bark, [U(0, -0.01, 0), U(0.01, 0.12, 0), U(-0.005, 0.27, 0)], [0.016, 0.012, 0.008])
    blob(leaves, U(0, 0.31, 0), 0.17, seed=21)
    blob(leaves, U(0.05, 0.27, 0.03), 0.10, seed=22)
    blob(leaves, U(-0.05, 0.28, -0.02), 0.09, seed=23)

def build_stage3():
    bark, leaves = part("Stage3Bark"), part("Stage3Leaves")
    tube(bark, [U(0, -0.01, 0), U(0.01, 0.30, 0), U(-0.01, 0.62, 0)], [0.035, 0.026, 0.016])
    fork = U(0, 0.42, 0)
    tube(bark, [fork, U(-0.13, 0.55, 0.02), U(-0.24, 0.66, 0.04)], [0.018, 0.013, 0.009])
    tube(bark, [fork, U(0.13, 0.58, -0.02), U(0.24, 0.70, -0.04)], [0.018, 0.013, 0.009])
    blob(leaves, U(-0.26, 0.70, 0.04), 0.26, seed=31)
    blob(leaves, U(0.26, 0.74, -0.04), 0.26, seed=32)
    blob(leaves, U(0, 0.82, 0), 0.30, seed=33)
    blob(leaves, U(0.12, 0.76, 0.08), 0.16, seed=34)

def build_stage4():
    bark, leaves = part("Stage4Bark"), part("Stage4Leaves")
    tube(bark, [U(0, -0.01, 0), U(0.02, 0.6, 0.01), U(-0.02, 1.0, -0.01), U(0, 1.30, 0)], [0.07, 0.05, 0.04, 0.025])
    fork = U(0, 0.80, 0)
    for i in range(3):
        a = math.radians(120 * i + 20)
        d = Vector((math.sin(a), math.cos(a), 0))          # Unity の (sin, ?, cos) → Blender の (x, y)
        end = U(0, 1.30 + 0.05 * i, 0) + d * 0.50
        mid = U(0, 1.05 + 0.03 * i, 0) + d * 0.28
        tube(bark, [fork, mid, end], [0.032, 0.022, 0.013])
        c = end + Vector((0, 0, 0.04))
        blob(leaves, c, 0.52, seed=40 + i)
        blob(leaves, c + d * 0.16 + Vector((0, 0, -0.07)), 0.30, seed=45 + i)
    blob(leaves, U(0, 1.66, 0), 0.58, seed=49)

def build_stage5():
    rnd = random.Random(5)
    bark, leaves = part("Stage5Bark"), part("Stage5Leaves")
    # 幹：根元が広がり、上に行くほど細く、少し曲がる
    tube(bark, [U(0, -0.02, 0), U(0.02, 0.5, 0.01), U(-0.03, 1.2, -0.02), U(0.01, 1.8, 0.02), U(0, 2.25, 0)],
         [0.13, 0.085, 0.07, 0.055, 0.035], seg=14)
    # 根：4本、土にもぐるように
    for k in range(4):
        a = math.radians(90 * k + 25 + rnd.uniform(-15, 15))
        d = Vector((math.sin(a), math.cos(a), 0))
        tube(bark, [U(0, 0.22, 0) + d * 0.02, U(0, 0.06, 0) + d * 0.16, U(0, -0.04, 0) + d * 0.30],
             [0.05, 0.035, 0.012], seg=8, samples=6)
    # 枝：先に行くほど細く、上にしなる（BuildStage5 と同じ場所）
    for i in range(5):
        a = math.radians(72 * i + 10)
        d = Vector((math.sin(a), math.cos(a), 0))
        y0, y1 = 1.05 + 0.05 * i, 1.85 + 0.04 * i
        reach = 0.85 + 0.05 * (i % 2)
        start = U(0, y0, 0)
        mid = U(0, (y0 + y1) / 2 - 0.02, 0) + d * reach * 0.55
        end = U(0, y1, 0) + d * reach
        tube(bark, [start, mid, end], [0.05, 0.032, 0.018])
        c = end + Vector((0, 0, 0.05))
        s = 0.78 * rnd.uniform(0.92, 1.08)
        blob(leaves, c, s, seed=50 + i)
        blob(leaves, c + d * s * 0.30 + Vector((0, 0, -s * 0.15)), s * 0.6, seed=60 + i)
        side = Vector((-d.y, d.x, 0))
        blob(leaves, c - side * s * 0.33 + Vector((0, 0, -s * 0.1)), s * 0.55, seed=70 + i)
    blob(leaves, U(0, 2.55, 0), 0.92, seed=80)
    blob(leaves, U(0.22, 2.40, 0.15), 0.6, seed=81)
    blob(leaves, U(-0.25, 2.35, -0.1), 0.55, seed=82)

# ───────────────────────── 実 ─────────────────────────
GEM_HEIGHT = 0.14
CELLS = 8   # 実のカット面のテクスチャ：左半分 8×8 マス（白っぽい）、右半分 8×8 マス（虹）

def build_fruit():
    """しずく形の宝石＋へた＋小さな葉っぱ。実のまん中が原点（main.lua の fruitSlots の位置にくる）"""
    rnd = random.Random(8)
    seg, rings, h = 8, 7, GEM_HEIGHT
    bm = bmesh.new()
    top = bm.verts.new((0, 0, h / 2))
    bottom = bm.verts.new((0, 0, -h / 2))
    ring_verts = []
    for r in range(1, rings):
        t = r / rings
        z = h / 2 - h * t
        rad = h * 0.34 * (math.sin(math.pi * t) ** 0.9) * (0.35 + 0.65 * t ** 0.6)
        off = (math.pi / seg) * (r % 2)
        ring_verts.append([bm.verts.new((rad * math.cos(2 * math.pi * s / seg + off), rad * math.sin(2 * math.pi * s / seg + off), z)) for s in range(seg)])
    for s in range(seg):
        bm.faces.new((top, ring_verts[0][s], ring_verts[0][(s + 1) % seg]))
        bm.faces.new((bottom, ring_verts[-1][(s + 1) % seg], ring_verts[-1][s]))
    for r in range(len(ring_verts) - 1):
        a, b = ring_verts[r], ring_verts[r + 1]
        for s in range(seg):
            if r % 2 == 0:
                bm.faces.new((a[s], b[s], b[(s + 1) % seg])); bm.faces.new((a[s], b[(s + 1) % seg], a[(s + 1) % seg]))
            else:
                bm.faces.new((a[s], b[(s - 1) % seg], b[s])); bm.faces.new((a[s], b[s], a[(s + 1) % seg]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # カット面ごとに、テクスチャの1マスのまん中を指す（面ごとに少しちがう明るさ・色になる）
    uv_layer = bm.loops.layers.uv.new("uv")
    for f in bm.faces:
        cx, cy = rnd.randrange(CELLS), rnd.randrange(CELLS)
        uv = ((cx + 0.5) / CELLS * 0.5, (cy + 0.5) / CELLS)
        for loop in f.loops:
            loop[uv_layer].uv = uv
    part("FruitGem").add_bmesh(bm, flat=True)
    bm.free()
    tip = Vector((0, 0, h / 2))
    tube(part("FruitStem"), [tip - Vector((0, 0, 0.012)), tip + Vector((0.004, 0, 0.014)), tip + Vector((0.012, 0, 0.026))],
         [0.005, 0.004, 0.0032], seg=6, samples=4)
    leaf(part("FruitLeaf"), tip + Vector((0.004, 0, 0.012)), 0.042, 0.024,
         Matrix.Rotation(math.radians(-45), 4, "Z") @ Matrix.Rotation(math.radians(-35), 4, "X"))

# ───────────────────────── じょうろ ─────────────────────────
CAN_DROP = 0.068   # 今のじょうろ（胴のまん中が原点）と同じくらいの位置になるよう、全体を下げる

def build_can():
    o = Vector((0, 0, -CAN_DROP))
    pink = part("CanBody")
    # 胴：下がまるく、肩がなだらかで、口が少しすぼまる（直径約12cm・高さ約13cm）
    lathe(pink, [(0.0, 0.0), (0.045, 0.0), (0.056, 0.006), (0.060, 0.02), (0.061, 0.06), (0.058, 0.095),
                 (0.050, 0.115), (0.036, 0.127), (0.028, 0.13), (0.027, 0.136), (0.0, 0.136)], loc=o)
    # 水を入れる口：ふたの上に、ふちが立ち上がった輪
    lathe(pink, [(0.018, 0.134), (0.024, 0.134), (0.025, 0.143), (0.022, 0.146), (0.0175, 0.143), (0.0175, 0.134)], loc=o)
    # 注ぎ口：胴の下から、カーブしながら細くなる
    tube(pink, [o + Vector((0, 0.04, 0.03)), o + Vector((0, 0.10, 0.07)), o + Vector((0, 0.15, 0.13)), o + Vector((0, 0.175, 0.175))],
         [0.014, 0.010, 0.008, 0.0075], seg=12, cap=False)
    # 持ち手：輪の形
    tube(pink, [o + Vector((0, 0.02, 0.128)), o + Vector((0, -0.01, 0.19)), o + Vector((0, -0.075, 0.15)), o + Vector((0, -0.052, 0.075))],
         [0.008, 0.008, 0.008, 0.009], seg=10)
    # 口の中（暗い穴）
    lathe(part("CanHole"), [(0.0, 0.1365), (0.0176, 0.1365), (0.0176, 0.137), (0.0, 0.137)], seg=32, loc=o)
    # はす口：先が広がった形と、穴
    rose_loc = o + Vector((0, 0.172, 0.17))
    rose_rot = Matrix.Rotation(math.radians(-50), 4, "X")
    lathe(part("CanRose"), [(0.0, 0.0), (0.008, 0.0), (0.012, 0.012), (0.022, 0.026), (0.022, 0.03), (0.0, 0.03)],
          seg=32, loc=rose_loc, m=rose_rot)
    for ring, cnt in ((0.0, 1), (0.009, 6), (0.016, 10)):
        for k in range(cnt):
            a = 2 * math.pi * k / cnt
            sphere(part("CanHole"), rose_loc + rose_rot @ Vector((ring * math.cos(a), ring * math.sin(a), 0.03)), 0.0022)
    # 水が出る位置（はす口の先から少し前）
    axis = rose_rot @ Vector((0, 0, 1))
    MARKERS["SpoutTip"] = rose_loc + axis * 0.042
    # 横のシール：白いまるいシールに、葉っぱのマーク
    st_rot = Matrix.Rotation(math.radians(90), 4, "Y")
    lathe(part("Sticker"), [(0.0, 0.0), (0.022, 0.0), (0.022, 0.0015), (0.0, 0.0015)], seg=32,
          loc=o + Vector((0.0605, 0.0, 0.06)), m=st_rot, flat=True)
    leaf(part("StickerLeaf"), o + Vector((0.0625, -0.006, 0.052)), 0.03, 0.016,
         Matrix.Rotation(math.radians(-25), 4, "X") @ Matrix.Rotation(math.radians(90), 4, "Y")
         @ Matrix.Diagonal((0.8, 0.8, 0.15, 1)), thickness=0.001)

MARKERS = {}

# ───────────────────────── テクスチャ ─────────────────────────
def write_png(path, rgb):
    """rgb：高さ×幅×3（0〜1）。上の行が画像の上（UV の v=1）"""
    h, w, _ = rgb.shape
    data = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)
    raw = b"".join(b"\x00" + data[h - 1 - y].tobytes() for y in range(h))  # v=0 が下になるように、上下を入れかえる
    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) \
          + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    open(path, "wb").write(png)
    print("WROTE", path)

def tile_noise(w, h, gx, gy, rng):
    """つなぎ目の出ないノイズ（gx×gy マスの乱数を、なめらかにのばす）"""
    g = rng.random((gy, gx))
    ys = np.arange(h) / h * gy
    xs = np.arange(w) / w * gx
    y0 = np.floor(ys).astype(int); x0 = np.floor(xs).astype(int)
    fy = ys - y0; fx = xs - x0
    fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
    y1 = (y0 + 1) % gy; x1 = (x0 + 1) % gx
    a = g[np.ix_(y0, x0)]; b = g[np.ix_(y0, x1)]; c = g[np.ix_(y1, x0)]; d = g[np.ix_(y1, x1)]
    fx = fx[None, :]; fy = fy[:, None]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def normal_map(height, strength):
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5

def make_textures():
    rng = np.random.default_rng(7)
    S = 256
    # 木の皮：たてのすじ（よこは細かく、たてはゆっくり変わる）
    hb = 0.55 * tile_noise(S, S, 24, 3, rng) + 0.3 * tile_noise(S, S, 48, 8, rng) + 0.15 * tile_noise(S, S, 96, 24, rng)
    groove = np.clip((hb - 0.35) / 0.3, 0, 1)
    base, dark = np.array([0.62, 0.46, 0.34]), np.array([0.34, 0.24, 0.18])
    write_png(os.path.join(TEX_DIR, "BarkColor.png"), dark + (base - dark) * groove[..., None])
    write_png(os.path.join(TEX_DIR, "BarkNormal.png"), normal_map(hb, 18.0))
    # 土：細かいつぶつぶ
    hs = 0.5 * tile_noise(S, S, 16, 16, rng) + 0.3 * tile_noise(S, S, 40, 40, rng) + 0.2 * tile_noise(S, S, 96, 96, rng)
    sb, sd = np.array([0.58, 0.46, 0.38]), np.array([0.36, 0.28, 0.23])
    write_png(os.path.join(TEX_DIR, "SoilColor.png"), sd + (sb - sd) * np.clip((hs - 0.3) / 0.4, 0, 1)[..., None])
    write_png(os.path.join(TEX_DIR, "SoilNormal.png"), normal_map(hs, 12.0))
    # 葉：下は青緑、上はミント（v＝高さ）
    v = np.linspace(0, 1, 64)[:, None, None]
    bottom, top = np.array([0.16, 0.58, 0.55]), np.array([0.66, 0.94, 0.60])
    write_png(os.path.join(TEX_DIR, "LeafGradient.png"), np.broadcast_to(bottom + (top - bottom) * v, (64, 4, 3)).copy())
    # 実のカット面：左半分は白っぽい（色は Lua の SetColor でかける）、右半分は虹（虹の実だけ、Lua でずらして使う）
    C, px = CELLS, 8
    img = np.zeros((C * px, 2 * C * px, 3))
    pastel = [(1.0, 0.62, 0.75), (1.0, 0.86, 0.55), (0.62, 1.0, 0.74), (0.55, 0.85, 1.0), (0.80, 0.64, 1.0), (1.0, 1.0, 1.0)]
    for cy in range(C):
        for cx in range(C):
            g = rng.uniform(0.80, 1.0)
            img[cy * px:(cy + 1) * px, cx * px:(cx + 1) * px] = g
            img[cy * px:(cy + 1) * px, (C + cx) * px:(C + cx + 1) * px] = pastel[rng.integers(len(pastel))]
    write_png(os.path.join(TEX_DIR, "FruitFacets.png"), img[::-1])  # write_png で上下が入れかわるので、もとに戻す

# ───────────────────────── 実行 ─────────────────────────
bpy.ops.wm.read_factory_settings(use_empty=True)
build_mound()
build_stage1(); build_stage2(); build_stage3(); build_stage4(); build_stage5()
build_fruit()
build_can()
make_textures()

for p in PARTS.values():
    with open(os.path.join(MODEL_DIR, p.name + ".json"), "w", encoding="utf-8") as f:
        json.dump(p.to_json(), f, separators=(",", ":"))
    print("MODEL", p.name, "verts", len(p.pos), "tris", len(p.tri))
with open(os.path.join(MODEL_DIR, "Markers.json"), "w", encoding="utf-8") as f:
    # Unity の位置にして書く
    json.dump({"names": list(MARKERS.keys()),
               "positions": [c for v in MARKERS.values() for c in (round(v.x, 5), round(v.z, 5), round(v.y, 5))]}, f)

# ───────────────────────── 確認の画像（書き出した形そのものを並べる）─────────────────────────
if CHECK_DIR:
    os.makedirs(CHECK_DIR, exist_ok=True)
    def m(color, rough=0.5, metal=0.0):
        mt = bpy.data.materials.new("M"); mt.use_nodes = True
        p = mt.node_tree.nodes["Principled BSDF"]
        p.inputs["Base Color"].default_value = (*color, 1); p.inputs["Roughness"].default_value = rough
        p.inputs["Metallic"].default_value = metal
        return mt
    mats = {"Bark": m((0.5, 0.37, 0.27), 0.8), "Leaves": m((0.45, 0.82, 0.62), 0.4), "Mound": m((0.48, 0.38, 0.31), 0.9)}
    for i in range(1, 6):
        for kind in ("Bark", "Leaves"):
            ob = PARTS["Stage%d%s" % (i, kind)].to_object(mats[kind])
            ob.location = ((i - 3) * 2.6, 0, 0)
        mo = PARTS["Mound"].to_object(mats["Mound"]); mo.location = ((i - 3) * 2.6, 0, 0)
    for name, col in (("FruitGem", (1.0, 0.4, 0.5)), ("FruitStem", (0.45, 0.55, 0.3)), ("FruitLeaf", (0.45, 0.82, 0.55))):
        ob = PARTS[name].to_object(m(col, 0.1)); ob.location = (2.6 * 2 + 0.9, -0.8, 1.43); ob.scale = (3, 3, 3)
    for name, col in (("CanBody", (0.98, 0.72, 0.8)), ("CanHole", (0.1, 0.06, 0.08)), ("CanRose", (0.8, 0.52, 0.6)),
                      ("Sticker", (1, 0.98, 0.93)), ("StickerLeaf", (0.4, 0.75, 0.62))):
        ob = PARTS[name].to_object(m(col, 0.25)); ob.location = (2.6 * 2 + 0.9, -0.8, 0.4); ob.scale = (4, 4, 4)
    w = bpy.data.worlds.new("W"); bpy.context.scene.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.05, 0.09, 0.13, 1)
    ld = bpy.data.lights.new("S", "SUN"); ld.energy = 3
    lo = bpy.data.objects.new("S", ld); bpy.context.collection.objects.link(lo); lo.rotation_euler = (0.8, 0, 0.6)
    cd = bpy.data.cameras.new("C"); cd.lens = 28
    cam = bpy.data.objects.new("C", cd); bpy.context.collection.objects.link(cam)
    cam.location = (0.6, -11.0, 3.2); cam.rotation_euler = (math.radians(80), 0, 0)
    sc = bpy.context.scene; sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1800, 700
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = os.path.join(CHECK_DIR, "models_check.png")
    bpy.ops.render.render(write_still=True)
    print("WROTE", sc.render.filepath)
