# みんなでそだつ木：見た目を上げる案の「完成イメージ」を Blender で作って画像にする。
# 実行：blender.exe -b --factory-startup -P preview_scene.py -- <出力フォルダ>
# 形はすべてこのプログラムで作る（外部の素材は使わない）。
# マテリアルは、VCI の Standard でできること（色・金属・つや・凹凸・光る・すける）だけを使う。
# Blender の座標は Z が上。Unity の (x, y, z) は Blender の (x, z, y) に置く。
import bpy, bmesh, math, sys, os, random
from mathutils import Vector, Matrix

random.seed(7)
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(__file__)
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def U(x, y, z):  # Unity の位置 → Blender
    return Vector((x, z, y))

# ───────── マテリアル ─────────
def mat(name, color, metallic=0.0, rough=0.5, emit=None, emit_str=0.0, alpha=1.0, bump=None, gradient=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough
    p.inputs["Alpha"].default_value = alpha
    if emit:
        p.inputs["Emission Color"].default_value = (*emit, 1)
        p.inputs["Emission Strength"].default_value = emit_str
    if gradient:  # 高さで色を変える（Unity ではテクスチャに焼きこむ）
        tc = nt.nodes.new("ShaderNodeTexCoord")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        mr = nt.nodes.new("ShaderNodeMapRange")
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        nt.links.new(tc.outputs["Object"], sep.inputs[0])
        nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
        mr.inputs["From Min"].default_value = gradient[0]
        mr.inputs["From Max"].default_value = gradient[1]
        nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
        ramp.color_ramp.elements[0].color = (*gradient[2], 1)
        ramp.color_ramp.elements[1].color = (*gradient[3], 1)
        nt.links.new(ramp.outputs["Color"], p.inputs["Base Color"])
    if bump:  # 凹凸（Unity ではノーマルマップにする）
        scale, strength, stretch = bump
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = stretch
        nz = nt.nodes.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = scale
        nz.inputs["Detail"].default_value = 6
        b = nt.nodes.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = strength
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], nz.inputs["Vector"])
        nt.links.new(nz.outputs["Fac"], b.inputs["Height"])
        nt.links.new(b.outputs["Normal"], p.inputs["Normal"])
        if not gradient:  # みぞのところを少し暗く（Unity では色のテクスチャに入れる）
            mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"
            mix.inputs[6].default_value = (color[0] * 0.5, color[1] * 0.5, color[2] * 0.5, 1)
            mix.inputs[7].default_value = (*color, 1)
            cr = nt.nodes.new("ShaderNodeMapRange")
            cr.inputs["From Min"].default_value = 0.4; cr.inputs["From Max"].default_value = 0.55
            nt.links.new(nz.outputs["Fac"], cr.inputs["Value"])
            nt.links.new(cr.outputs["Result"], mix.inputs[0])
            nt.links.new(mix.outputs[2], p.inputs["Base Color"])
    return m

M_BARK = mat("Bark", (0.58, 0.42, 0.30), rough=0.75, bump=(22.0, 1.0, (1.0, 1.0, 0.15)))
M_LEAF = mat("Leaf", (0.7, 0.9, 0.7), rough=0.38, bump=(14.0, 0.12, (1, 1, 1)),
             gradient=(-0.45, 0.45, (0.16, 0.58, 0.55), (0.66, 0.94, 0.60)))  # 下は青緑、上はミント
M_SOIL = mat("Soil", (0.50, 0.40, 0.33), rough=0.9, bump=(20.0, 0.3, (1, 1, 1)))
M_STEM = mat("FruitStem", (0.45, 0.55, 0.30), rough=0.6)
M_SMALLLEAF = mat("FruitLeaf", (0.45, 0.82, 0.55), rough=0.35)
M_CAN = mat("Can", (0.98, 0.72, 0.80), rough=0.18)
M_CAN_DARK = mat("CanRose", (0.80, 0.52, 0.60), metallic=0.3, rough=0.3)
M_HOLE = mat("CanHole", (0.10, 0.06, 0.08), rough=0.9)
M_STICKER = mat("Sticker", (1.0, 0.98, 0.93), rough=0.5)
M_STICKER_LEAF = mat("StickerLeaf", (0.40, 0.75, 0.62), rough=0.5)
M_GROUND = mat("Ground", (0.05, 0.09, 0.13), rough=0.95)

FRUIT_COLORS = [
    ("赤", (1.00, 0.30, 0.40)), ("青", (0.35, 0.58, 1.00)), ("黄", (1.00, 0.85, 0.30)),
    ("橙", (1.00, 0.55, 0.25)), ("紫", (0.65, 0.42, 0.98)),
]
def fruit_mat(i, color):
    # 少しすけた、つやつやの宝石。内側からほんのり光る（グミ・宝石の感じ）
    return mat("Fruit%d" % i, color, rough=0.05, alpha=0.9, emit=color, emit_str=0.25)
M_FRUITS = [fruit_mat(i, c) for i, (_, c) in enumerate(FRUIT_COLORS)]
M_GOLD = mat("Gold", (1.00, 0.80, 0.36), metallic=1.0, rough=0.16, emit=(0.45, 0.33, 0.08), emit_str=1.0)
M_SILVER = mat("Silver", (0.90, 0.92, 0.97), metallic=0.85, rough=0.12, emit=(0.30, 0.32, 0.36), emit_str=0.8)

def rainbow_mat():
    # 虹：カット面ごとに少しちがう色（ホログラムのかけら風）。Unity では面ごとの色をテクスチャにする
    m = mat("Rainbow", (1, 1, 1), rough=0.06, alpha=0.88)
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    attr = nt.nodes.new("ShaderNodeAttribute"); attr.attribute_name = "facet"
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cols = [(1.0, 0.62, 0.75), (1.0, 0.86, 0.55), (0.62, 1.0, 0.74), (0.55, 0.85, 1.0), (0.80, 0.64, 1.0)]
    cr.elements[0].position = 0.0; cr.elements[0].color = (*cols[0], 1)
    cr.elements[1].position = 1.0; cr.elements[1].color = (*cols[0], 1)
    for k, c in enumerate(cols[1:], 1):
        e = cr.elements.new(k / len(cols)); e.color = (*c, 1)
    nt.links.new(attr.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], p.inputs["Base Color"])
    nt.links.new(ramp.outputs["Color"], p.inputs["Emission Color"])
    p.inputs["Emission Strength"].default_value = 0.45
    return m
M_RAINBOW = rainbow_mat()

# ───────── 形を作る道具 ─────────
def link(obj):
    bpy.context.collection.objects.link(obj)
    return obj

def tube(name, pts, radii, material, res=10, bevel_res=5):
    """点をなめらかにつなぐ、太さが変わる管（幹・枝・注ぎ口・持ち手）"""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.resolution_u = res
    cu.bevel_depth = 1.0
    cu.bevel_resolution = bevel_res
    cu.use_fill_caps = True
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for bp, p, r in zip(sp.bezier_points, pts, radii):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
        bp.radius = r
    ob = link(bpy.data.objects.new(name, cu))
    ob.data.materials.append(material)
    return ob

def blob(name, center, size, material, lump=0.12, seed=0):
    """少しでこぼこした葉のかたまり"""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=size / 2)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    ob = link(bpy.data.objects.new(name, me))
    ob.location = center
    ob.data.materials.append(material)
    tex = bpy.data.textures.new(name + "Noise", "CLOUDS")
    tex.noise_scale = 0.35 * size
    tex.noise_depth = 1
    d = ob.modifiers.new("Lump", "DISPLACE")
    d.texture = tex
    d.strength = lump * size
    d.mid_level = 0.5
    d.texture_coords = "GLOBAL"
    ob.modifiers.new("Smooth", "SUBSURF").levels = 1
    for poly in me.polygons:
        poly.use_smooth = True
    return ob

def leaf_shape(name, length, width, material, thickness=0.004):
    """葉っぱ1枚（先がとがった、少し反った形）"""
    bm = bmesh.new()
    n = 10
    top, bot = [], []
    for k in range(n + 1):
        t = k / n
        w = width * math.sin(math.pi * t) ** 0.8 * (1 - 0.25 * t)
        y = length * t
        bend = 0.15 * length * (t ** 2)
        top.append(bm.verts.new((w / 2, y, bend + thickness)))
        bot.append(bm.verts.new((-w / 2, y, bend)))
    mid = [bm.verts.new((0, length * k / n, 0.12 * length * (k / n) ** 2 + 0.006)) for k in range(n + 1)]
    for k in range(n):
        bm.faces.new((bot[k], bot[k + 1], mid[k + 1], mid[k]))
        bm.faces.new((mid[k], mid[k + 1], top[k + 1], top[k]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    ob = link(bpy.data.objects.new(name, me))
    ob.data.materials.append(material)
    ob.modifiers.new("Thick", "SOLIDIFY").thickness = thickness
    return ob

def teardrop_gem(name, height, material, facet_attr=False):
    """しずく形の宝石：上が細く下がふっくら。カット面が見えるように面をたいらにする"""
    seg, rings = 8, 7
    bm = bmesh.new()
    top = bm.verts.new((0, 0, height / 2))
    bottom = bm.verts.new((0, 0, -height / 2))
    ring_verts = []
    for r in range(1, rings):
        t = r / rings                      # 0=上, 1=下
        z = height / 2 - height * t
        # しずく：上はとがり、下はまるい
        rad = height * 0.34 * (math.sin(math.pi * t) ** 0.9) * (0.35 + 0.65 * t ** 0.6)
        off = (math.pi / seg) * (r % 2)    # 段ごとに半分ずらして、宝石のカットらしく
        ring_verts.append([bm.verts.new((rad * math.cos(2 * math.pi * s / seg + off),
                                         rad * math.sin(2 * math.pi * s / seg + off), z)) for s in range(seg)])
    for s in range(seg):
        bm.faces.new((top, ring_verts[0][s], ring_verts[0][(s + 1) % seg]))
        bm.faces.new((bottom, ring_verts[-1][(s + 1) % seg], ring_verts[-1][s]))
    for r in range(len(ring_verts) - 1):
        a, b = ring_verts[r], ring_verts[r + 1]
        for s in range(seg):
            if r % 2 == 0:
                bm.faces.new((a[s], b[s], b[(s + 1) % seg]))
                bm.faces.new((a[s], b[(s + 1) % seg], a[(s + 1) % seg]))
            else:
                bm.faces.new((a[s], b[(s - 1) % seg], b[s]))
                bm.faces.new((a[s], b[s], a[(s + 1) % seg]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    if facet_attr:
        at = me.attributes.new("facet", "FLOAT", "FACE")
        for k, poly in enumerate(me.polygons):
            at.data[k].value = random.random()
    ob = link(bpy.data.objects.new(name, me))
    ob.data.materials.append(material)
    return ob

def fruit(name, pos, material, rainbow=False, height=0.14):
    """実：しずく形の宝石＋へた＋小さな葉っぱ1枚"""
    gem = teardrop_gem(name, height, material, facet_attr=rainbow)
    gem.location = pos
    gem.rotation_euler = (0, 0, random.uniform(0, 1))
    top = pos + Vector((0, 0, height / 2))
    tube(name + "Stem", [top - Vector((0, 0, 0.01)), top + Vector((0.004, 0, 0.014)), top + Vector((0.012, 0, 0.026))],
         [0.005, 0.004, 0.0032], M_STEM, res=6, bevel_res=2)
    lf = leaf_shape(name + "Leaf", 0.042, 0.024, M_SMALLLEAF)
    lf.location = top + Vector((0.004, 0, 0.012))
    lf.rotation_euler = (math.radians(-35), 0, math.radians(random.uniform(-70, -20)))
    return gem

# ───────── 木（段階5：約3m）─────────
def build_tree(origin=Vector((0, 0, 0))):
    O = origin
    # 盛り土
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=1.0)
    me = bpy.data.meshes.new("Mound"); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    mound = link(bpy.data.objects.new("Mound", me)); mound.scale = (0.70, 0.70, 0.06); mound.location = O
    mound.data.materials.append(M_SOIL)
    # 幹：根元が広がり、上に行くほど細く、少し曲がる
    tube("Trunk", [O + U(0, -0.02, 0), O + U(0.02, 0.5, 0.01), O + U(-0.03, 1.2, -0.02), O + U(0.01, 1.8, 0.02), O + U(0, 2.25, 0)],
         [0.13, 0.085, 0.07, 0.055, 0.035], M_BARK)
    # 根：4本、地面にもぐるように
    for k in range(4):
        a = math.radians(90 * k + 25 + random.uniform(-15, 15))
        d = Vector((math.sin(a), math.cos(a), 0))
        tube("Root%d" % k, [O + U(0, 0.22, 0) + d * 0.02, O + U(0, 0.06, 0) + d * 0.16, O + U(0, -0.03, 0) + d * 0.30],
             [0.05, 0.035, 0.012], M_BARK, res=8)
    # 枝：先に行くほど細く、上にしなる
    for i in range(5):
        a = math.radians(72 * i + 10)
        d = Vector((math.sin(a), math.cos(a), 0))
        y0, y1 = 1.05 + 0.05 * i, 1.85 + 0.04 * i
        reach = 0.85 + 0.05 * (i % 2)
        start = O + U(0, y0, 0)
        mid = O + U(0, (y0 + y1) / 2 - 0.02, 0) + d * reach * 0.55
        end = O + U(0, y1, 0) + d * reach
        tube("Branch%d" % i, [start, mid, end], [0.05, 0.032, 0.018], M_BARK)
        # 葉のかたまり：大きさを少しずつ変えて、ふぞろいに
        c = end + Vector((0, 0, 0.05))
        s = 0.78 * random.uniform(0.92, 1.08)
        blob("Leaves%d" % i, c, s, M_LEAF, seed=i)
        blob("Leaves%da" % i, c + d * s * 0.30 + Vector((0, 0, -s * 0.15)), s * 0.6, M_LEAF)
        side = Vector((-d.y, d.x, 0))
        blob("Leaves%db" % i, c - side * s * 0.33 + Vector((0, 0, -s * 0.1)), s * 0.55, M_LEAF)
    blob("LeavesTop", O + U(0, 2.55, 0), 0.92, M_LEAF)
    blob("LeavesTop2", O + U(0.22, 2.40, 0.15), 0.6, M_LEAF)
    blob("LeavesTop3", O + U(-0.25, 2.35, -0.1), 0.55, M_LEAF)
    # 実：今の Lua と同じ場所（枝先の葉の下）
    mats = M_FRUITS[:3] + [M_GOLD, M_RAINBOW]
    for i in range(5):
        a = math.radians(72 * i + 10)
        reach = 0.85 + 0.05 * (i % 2) + 0.05
        p = O + U(math.sin(a) * reach, 1.85 + 0.04 * i - 0.42, math.cos(a) * reach)
        fruit("Fruit%d" % i, p, mats[i], rainbow=(mats[i] is M_RAINBOW))

# ───────── じょうろ ─────────
def lathe(name, profile, material, seg=48):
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
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    ob = link(bpy.data.objects.new(name, me))
    ob.data.materials.append(material)
    return ob

def build_can(origin, yaw=0.0):
    parts = []
    # 胴：下がまるく、肩がなだらかで、口が少しすぼまる（直径約12cm・高さ約13cm）
    prof = [(0.0, 0.0), (0.045, 0.0), (0.056, 0.006), (0.060, 0.02), (0.061, 0.06), (0.058, 0.095),
            (0.050, 0.115), (0.036, 0.127), (0.028, 0.13), (0.027, 0.136), (0.0, 0.136)]
    parts.append(lathe("CanBody", prof, M_CAN))
    # 水を入れる口：ふたの上に、ふちが立ち上がった輪と、暗い穴
    mouth = lathe("Mouth", [(0.018, 0.134), (0.024, 0.134), (0.025, 0.143), (0.022, 0.146), (0.0175, 0.143), (0.0175, 0.134)], M_CAN)
    for poly in mouth.data.polygons: poly.use_smooth = True
    parts.append(mouth)
    hole = lathe("MouthHole", [(0.0, 0.1365), (0.0176, 0.1365), (0.0176, 0.137), (0.0, 0.137)], M_HOLE, seg=32)
    parts.append(hole)
    # 注ぎ口：胴の下から、カーブしながら細くなる
    parts.append(tube("Spout", [Vector((0, 0.04, 0.03)), Vector((0, 0.10, 0.07)), Vector((0, 0.15, 0.13)), Vector((0, 0.175, 0.175))],
                      [0.014, 0.010, 0.008, 0.0075], M_CAN))
    # はす口：先が広がった形
    rose = lathe("Rose", [(0.0, 0.0), (0.008, 0.0), (0.012, 0.012), (0.022, 0.026), (0.022, 0.03), (0.0, 0.03)], M_CAN_DARK, seg=32)
    rose.location = (0, 0.172, 0.17)
    rose.rotation_euler = (math.radians(-50), 0, 0)
    parts.append(rose)
    # はす口の穴（小さな点を並べる）
    for ring, cnt in ((0.0, 1), (0.009, 6), (0.016, 10)):
        for k in range(cnt):
            a = 2 * math.pi * k / cnt
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.0022, segments=8, ring_count=6,
                                                 location=(ring * math.cos(a), ring * math.sin(a), 0.03))
            h = bpy.context.active_object
            h.data.materials.append(M_SOIL)
            h.parent = rose
            parts.append(h)
    # 持ち手：輪の形（上から後ろへ）
    parts.append(tube("Handle", [Vector((0, 0.02, 0.128)), Vector((0, -0.01, 0.19)), Vector((0, -0.075, 0.15)), Vector((0, -0.052, 0.075))],
                      [0.008, 0.008, 0.008, 0.009], M_CAN))
    # 横のシール：白いふちの、まるいシールに葉っぱのマーク
    st = lathe("Sticker", [(0.0, 0.0), (0.022, 0.0), (0.022, 0.0015), (0.0, 0.0015)], M_STICKER, seg=32)
    st.location = (0.0605, 0.0, 0.06); st.rotation_euler = (0, math.radians(90), 0)
    for poly in st.data.polygons: poly.use_smooth = False
    parts.append(st)
    lf = leaf_shape("StickerLeaf", 0.03, 0.016, M_STICKER_LEAF, thickness=0.001)
    lf.matrix_world = Matrix.Translation((0.0625, -0.006, 0.052)) @ Matrix.Rotation(math.radians(-25), 4, "X") @ Matrix.Rotation(math.radians(90), 4, "Y")
    lf.scale = (0.8, 0.8, 0.15)  # シールなので、うすく平らに
    parts.append(lf)
    root = bpy.data.objects.new("WateringCan", None); link(root)
    for p in parts:
        if p.parent is None:
            p.parent = root
    root.location = origin
    root.rotation_euler = (0, 0, yaw)
    return root

# ───────── キラキラ（イメージ。本番は Effekseer で作る）─────────
def star4(name, pos, size, color, strength=4.0):
    bm = bmesh.new()
    c = bm.verts.new((0, 0, 0))
    pts = []
    for k in range(8):
        a = math.pi / 4 * k
        r = size if k % 2 == 0 else size * 0.18
        pts.append(bm.verts.new((r * math.cos(a), 0, r * math.sin(a))))
    for k in range(8):
        bm.faces.new((c, pts[k], pts[(k + 1) % 8]))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = link(bpy.data.objects.new(name, me))
    m = bpy.data.materials.new(name + "M"); m.use_nodes = True
    nt = m.node_tree; nt.nodes.remove(nt.nodes["Principled BSDF"])
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*color, 1); em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    ob.data.materials.append(m)
    ob.location = pos
    return ob

SPARK_COLORS = [(1.0, 0.75, 0.85), (0.70, 0.90, 1.0), (1.0, 0.95, 0.65), (0.82, 0.74, 1.0), (0.72, 1.0, 0.86)]

def sparkles(center, cam_obj, count=26):
    for k in range(count):
        t = k / count
        a = t * math.pi * 5 + random.uniform(-0.3, 0.3)       # らせん
        r = 0.9 + 0.5 * math.sin(t * 7) + random.uniform(-0.15, 0.15)
        z = 0.4 + t * 2.6
        size = random.choice([0.03, 0.045, 0.06, 0.08])
        s = star4("Spark%d" % k, center + Vector((r * math.cos(a), r * math.sin(a), z)), size,
                  SPARK_COLORS[k % 5], strength=3.0 + 2.0 * random.random())
        con = s.constraints.new("TRACK_TO"); con.target = cam_obj
        con.track_axis = "TRACK_NEGATIVE_Y"; con.up_axis = "UP_Z"
    # 根元の、やわらかい光の輪
    bpy.ops.mesh.primitive_torus_add(major_radius=0.55, minor_radius=0.012, location=center + Vector((0, 0, 0.03)))
    ring = bpy.context.active_object
    m = bpy.data.materials.new("Ring"); m.use_nodes = True
    nt = m.node_tree; nt.nodes.remove(nt.nodes["Principled BSDF"])
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (0.75, 1.0, 0.92, 1); em.inputs["Strength"].default_value = 2.5
    nt.links.new(em.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    ring.data.materials.append(m)

# ───────── 場面・ライト・カメラ ─────────
def setup_world(strength=1.0):
    w = bpy.data.worlds.new("World"); scene.world = w; w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    grad = nt.nodes.new("ShaderNodeTexGradient")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    mr = nt.nodes.new("ShaderNodeMapRange")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    mr.inputs["From Min"].default_value = 0.45; mr.inputs["From Max"].default_value = 0.75
    nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
    ramp.color_ramp.elements[0].color = (0.010, 0.025, 0.04, 1)   # 下：暗い
    ramp.color_ramp.elements[1].color = (0.03, 0.10, 0.16, 1)     # 上：夜の青緑（VirtualCast の画面に近い色）
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength

def add_light(kind, loc, energy, size=1.0, color=(1, 1, 1), rot=None):
    ld = bpy.data.lights.new(kind + "L", kind)
    ld.energy = energy; ld.color = color
    if kind == "AREA": ld.size = size
    if kind == "SUN": ld.angle = math.radians(5)
    ob = link(bpy.data.objects.new(kind, ld)); ob.location = loc
    if rot: ob.rotation_euler = rot
    return ob

def add_camera(loc, target, lens=35):
    cd = bpy.data.cameras.new("Cam"); cd.lens = lens
    cam = link(bpy.data.objects.new("Cam", cd)); cam.location = loc
    tgt = bpy.data.objects.new("CamTarget", None); link(tgt); tgt.location = target
    c = cam.constraints.new("TRACK_TO"); c.target = tgt
    c.track_axis = "TRACK_NEGATIVE_Z"; c.up_axis = "UP_Y"
    scene.camera = cam
    return cam

def ground():
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -0.005))
    bpy.context.active_object.data.materials.append(M_GROUND)

def setup_render(w, h, samples):
    scene.render.engine = "CYCLES"
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"  # Unity に近い色の出方
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        for dev_type in ("OPTIX", "CUDA"):
            try:
                prefs.compute_device_type = dev_type
                prefs.get_devices()
                gpus = [d for d in prefs.devices if d.type == dev_type]
                if gpus:
                    for d in prefs.devices: d.use = (d.type == dev_type)
                    scene.cycles.device = "GPU"
                    print("RENDER DEVICE", dev_type)
                    break
            except Exception as e:
                print("device", dev_type, e)
    except Exception as e:
        print("GPU setup failed", e)

def render(path):
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("WROTE", path)

def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)

def standard_lights():
    add_light("SUN", (0, 0, 10), 2.2, color=(1.0, 0.97, 0.92), rot=(math.radians(45), 0, math.radians(35)))
    add_light("AREA", (-3, -3, 3), 250, size=3, color=(0.85, 0.95, 1.0))
    add_light("AREA", (3, 3, 4), 120, size=3, color=(0.9, 1.0, 0.95))

# 1) 全体：木・実・じょうろ・キラキラ
setup_world(1.0); ground(); standard_lights()
build_tree()
build_can(Vector((0.55, -0.45, 0.0)), yaw=math.radians(150))
# 看板（今のまま。盛り土が届かないかを見るために置く）：木から1.5m横、幅60cm
M_SIGN = mat("SignBoard", (1.00, 0.96, 0.86), rough=0.6)
M_POST = mat("SignPost", (0.55, 0.40, 0.28), rough=0.8)
bpy.ops.mesh.primitive_cube_add(location=(1.5, 0, 1.0)); sb = bpy.context.active_object
sb.scale = (0.30, 0.01, 0.425); sb.data.materials.append(M_SIGN)
bpy.ops.mesh.primitive_cylinder_add(radius=0.025, depth=0.575, location=(1.5, 0, 0.2875)); sp_ = bpy.context.active_object
sp_.data.materials.append(M_POST)
cam = add_camera((3.4, -5.8, 1.9), (0.5, 0, 1.3), lens=30)
sparkles(Vector((0, 0, 0)), cam)
setup_render(1600, 1000, 96)
render(os.path.join(OUT, "01_overview.png"))

# 2) 実の色見本：5色＋金・銀・虹
clear(); setup_world(0.8); ground(); standard_lights()
labels = [M_FRUITS[0], M_FRUITS[1], M_FRUITS[2], M_FRUITS[3], M_FRUITS[4], M_GOLD, M_SILVER, M_RAINBOW]
for k, m in enumerate(labels):
    fruit("Sample%d" % k, Vector(((k - 3.5) * 0.11, 0, 0.12)), m, rainbow=(m is M_RAINBOW))
add_camera((0.0, -1.25, 0.32), (0, 0, 0.13), lens=50)
setup_render(1600, 700, 128)
render(os.path.join(OUT, "02_fruits.png"))

# 3) じょうろのアップ
clear(); setup_world(0.8); ground(); standard_lights()
build_can(Vector((0, 0, 0)), yaw=math.radians(-25))
add_camera((0.36, -0.32, 0.30), (0, 0.04, 0.09), lens=50)
setup_render(1200, 1000, 128)
render(os.path.join(OUT, "03_can.png"))

# 4) 木の近く：幹・枝・葉の質感
clear(); setup_world(1.0); ground(); standard_lights()
build_tree()
add_camera((1.4, -2.2, 1.4), (0.2, 0, 1.5), lens=35)
setup_render(1400, 1000, 96)
render(os.path.join(OUT, "04_tree_close.png"))
