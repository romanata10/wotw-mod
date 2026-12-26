#!/usr/bin/env python3
"""Генератор минимальных Source MDL-примитивов (v48) для аддона WOTW.

Собирает prim_sphere / prim_box / prim_cyl / prim_cone:
  .mdl (studiohdr v48, 1 кость, 1 текстура, 1 bodypart/model/mesh,
        1 animdesc + 1 seqdesc с константной позой)
  .vvd (vertexFileHeader v4, жирные вершины по 48 байт + тангенты)
  .dx90.vtx (FileHeader v7, плотная упаковка, Vertex_t по 9 байт)
Раскладки структур — по studio.h из Source SDK 2013 и optimize.h (wiki VTX).
Диаметр всех примитивов = 2, центр в начале координат.
"""
import math
import os
import struct

CHECKSUM = 0x1234ABCD
OUT_MODEL_DIR = "wotw_tripods/models/wotw"
OUT_MAT_DIR = "wotw_tripods/materials/models/wotw"


# ----------------------------------------------------------------------------
# Геометрия: (pos, normal, uv), треугольники наружу
# ----------------------------------------------------------------------------
def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _norm(a):
    l = math.sqrt(_dot(a, a)) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


def _fix_winding(verts, tris):
    out = []
    for a, b, c in tris:
        fn = _cross(_sub(verts[b][0], verts[a][0]), _sub(verts[c][0], verts[a][0]))
        ref = tuple(verts[a][1][i] + verts[b][1][i] + verts[c][1][i] for i in range(3))
        if _dot(fn, ref) < 0:
            b, c = c, b
        out.append((a, b, c))
    return out


def _check_volume(verts, tris):
    v = 0.0
    for a, b, c in tris:
        v += _dot(verts[a][0], _cross(verts[b][0], verts[c][0]))
    assert v > 0, f"отрицательный объём {v} — обмотка перевёрнута"
    return v / 6.0


def sphere(stacks=12, slices=18):
    verts = [((0.0, 0.0, 1.0), (0.0, 0.0, 1.0), (0.5, 1.0))]
    rings = []
    for i in range(1, stacks):
        t = i / stacks * math.pi
        z, r = math.cos(t), math.sin(t)
        ring = []
        for j in range(slices):
            a = j / slices * 2 * math.pi
            p = (r * math.cos(a), r * math.sin(a), z)
            ring.append(len(verts))
            verts.append((p, _norm(p), (j / slices, 1 - i / stacks)))
        rings.append(ring)
    bot = len(verts)
    verts.append(((0.0, 0.0, -1.0), (0.0, 0.0, -1.0), (0.5, 0.0)))
    tris = []
    r0 = rings[0]
    for j in range(slices):
        tris.append((0, r0[j], r0[(j + 1) % slices]))
    for i in range(len(rings) - 1):
        ra, rb = rings[i], rings[i + 1]
        for j in range(slices):
            j1 = (j + 1) % slices
            tris.append((ra[j], rb[j], rb[j1]))
            tris.append((ra[j], rb[j1], ra[j1]))
    rl = rings[-1]
    for j in range(slices):
        tris.append((bot, rl[(j + 1) % slices], rl[j]))
    return verts, _fix_winding(verts, tris)


def box():
    verts, tris = [], []
    faces = [
        ((1, 0, 0), (0, 1, 0), (0, 0, 1)),
        ((-1, 0, 0), (0, 0, 1), (0, 1, 0)),
        ((0, 1, 0), (0, 0, 1), (1, 0, 0)),
        ((0, -1, 0), (1, 0, 0), (0, 0, 1)),
        ((0, 0, 1), (1, 0, 0), (0, 1, 0)),
        ((0, 0, -1), (0, 1, 0), (1, 0, 0)),
    ]
    for n, u, v in faces:
        base = len(verts)
        for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            p = tuple(n[i] + su * u[i] + sv * v[i] for i in range(3))
            verts.append(((float(p[0]), float(p[1]), float(p[2])),
                          (float(n[0]), float(n[1]), float(n[2])),
                          ((su + 1) / 2, (sv + 1) / 2)))
        tris.append((base, base + 1, base + 2))
        tris.append((base, base + 2, base + 3))
    return verts, _fix_winding(verts, tris)


def cylinder(segs=20):
    verts, tris = [], []
    top, bot = [], []
    for j in range(segs):
        a = j / segs * 2 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        top.append(len(verts)); verts.append(((ca, sa, 1.0), (ca, sa, 0.0), (j / segs, 1.0)))
        bot.append(len(verts)); verts.append(((ca, sa, -1.0), (ca, sa, 0.0), (j / segs, 0.0)))
    for j in range(segs):
        j1 = (j + 1) % segs
        tris.append((bot[j], top[j], top[j1]))
        tris.append((bot[j], top[j1], bot[j1]))
    for sgn, ring in ((1.0, top), (-1.0, bot)):
        ci = len(verts)
        verts.append(((0.0, 0.0, sgn), (0.0, 0.0, sgn), (0.5, 0.5)))
        rim = []
        for idx in ring:
            p = verts[idx][0]
            rim.append(len(verts))
            verts.append((p, (0.0, 0.0, sgn), (p[0] * 0.5 + 0.5, p[1] * 0.5 + 0.5)))
        for j in range(segs):
            j1 = (j + 1) % segs
            tris.append((ci, rim[j], rim[j1]))
    return verts, _fix_winding(verts, tris)


def cone(segs=20):
    verts, tris = [], []
    apex = len(verts)
    verts.append(((0.0, 0.0, 1.0), (0.0, 0.0, 1.0), (0.5, 1.0)))
    ring = []
    for j in range(segs):
        a = j / segs * 2 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        ring.append(len(verts))
        verts.append(((ca, sa, -1.0), _norm((ca, sa, 0.5)), (j / segs, 0.0)))
    for j in range(segs):
        tris.append((apex, ring[(j + 1) % segs], ring[j]))
    ci = len(verts)
    verts.append(((0.0, 0.0, -1.0), (0.0, 0.0, -1.0), (0.5, 0.5)))
    rim = []
    for idx in ring:
        p = verts[idx][0]
        rim.append(len(verts))
        verts.append((p, (0.0, 0.0, -1.0), (p[0] * 0.5 + 0.5, p[1] * 0.5 + 0.5)))
    for j in range(segs):
        tris.append((ci, rim[j], rim[(j + 1) % segs]))
    return verts, _fix_winding(verts, tris)


# ----------------------------------------------------------------------------
# Бинарный строитель с заплатками офсетов
# ----------------------------------------------------------------------------
class B:
    def __init__(self):
        self.buf = bytearray()
        self.marks = {}
        self.fixups = []  # (pos, base, key)

    def __len__(self):
        return len(self.buf)

    def i(self, v): self.buf += struct.pack("<i", v)
    def u(self, v): self.buf += struct.pack("<I", v)
    def f(self, v): self.buf += struct.pack("<f", v)
    def s(self, v): self.buf += struct.pack("<h", v)
    def v3(self, t): self.buf += struct.pack("<fff", *t)
    def q4(self, t): self.buf += struct.pack("<ffff", *t)
    def raw(self, b): self.buf += b
    def zeros(self, n): self.buf += b"\x00" * n
    def mark(self, name): self.marks[name] = len(self.buf)
    def here(self): return len(self.buf)

    def align4(self):
        while len(self.buf) % 4:
            self.buf += b"\x00"

    def patch_i(self, pos, v): struct.pack_into("<i", self.buf, pos, v)
    def patch_f(self, pos, v): struct.pack_into("<f", self.buf, pos, v)

    def ref_str(self, key, base):
        """поле i32 = stringAbs[key] - base (base = старт структуры-владельца)"""
        pos = len(self.buf)
        self.fixups.append((pos, base, key))
        self.i(0)


class Strings:
    def __init__(self):
        self.items = []  # (key, bytes)
        self.abs = {}

    def add(self, key, data: bytes):
        self.items.append((key, data))

    def layout(self, b: B):
        for key, data in self.items:
            self.abs[key] = b.here()
            b.raw(data)


def name64(s: str) -> bytes:
    raw = s.encode("ascii")[:63]
    return raw + b"\x00" * (64 - len(raw))


BONE_SIZE = 216
HITBOXSET_SIZE = 12
TEXTURE_SIZE = 64
BODYPART_SIZE = 16
MODEL_SIZE = 148
MESH_SIZE = 116
ANIMDESC_SIZE = 100
ANIM_SIZE = 16
BONE_FLAGS_USED = 0x00000400  # BONE_USED_BY_VERTEX_LOD0
SEQDESC_SIZE = 212


def build_mdl(internal_name, verts, tris):
    n = len(verts)
    b = B()
    strs = Strings()
    for key, s in [("bone", "root"), ("empty", ""), ("tex", "prim"),
                   ("cdtex", "models/wotw/"), ("anim", "idle"),
                   ("seq", "idle"), ("actname", ""), ("body", "body"),
                   ("animblock", "")]:
        strs.add(key, s.encode() + b"\x00")
    strs.add("bonetable", b"\x01\x00")

    bounds = (1.0, 1.0, 1.0)
    radius = max(math.sqrt(sum(c * c for c in v[0])) for v in verts)

    # ---- заголовок (поля-индексы патчим в конце) ----
    hdr = {}
    b.u(0x54534449)          # 'IDST'
    b.i(48)                  # version
    b.i(CHECKSUM)
    b.raw(name64(internal_name))
    hdr["length"] = b.here(); b.i(0)
    b.v3((0, 0, 0)); b.v3((0, 0, 0))
    b.v3((-1, -1, -1)); b.v3((1, 1, 1))
    b.v3((-1, -1, -1)); b.v3((1, 1, 1))
    b.i(0x01)                # flags: AUTOGENERATED_HITBOX
    b.i(1); hdr["boneindex"] = b.here(); b.i(0)
    b.i(0); b.i(0)           # bonecontrollers
    b.i(1); hdr["hitboxsetindex"] = b.here(); b.i(0)
    b.i(1); hdr["localanimindex"] = b.here(); b.i(0)
    b.i(1); hdr["localseqindex"] = b.here(); b.i(0)
    b.i(0); b.i(0)           # activitylistversion, eventsindexed
    b.i(1); hdr["textureindex"] = b.here(); b.i(0)
    b.i(1); hdr["cdtextureindex"] = b.here(); b.i(0)
    b.i(1); b.i(1); hdr["skinindex"] = b.here(); b.i(0)
    b.i(1); hdr["bodypartindex"] = b.here(); b.i(0)
    b.i(0); b.i(0)           # attachments
    b.i(0); b.i(0); b.i(0)   # nodes
    b.i(0); b.i(0)           # flexdesc
    b.i(0); b.i(0)           # flexcontrollers
    b.i(0); b.i(0)           # flexrules
    b.i(0); b.i(0)           # ikchains
    b.i(0); b.i(0)           # mouths
    b.i(0); b.i(0)           # poseparameters
    b.mark("surfacepropindex"); b.ref_str("empty", 0)
    b.i(0); b.i(0)           # keyvalue
    b.i(0); b.i(0)           # iklocks
    b.f(0.0); b.i(0)         # mass, contents
    b.i(0); b.i(0)           # includemodels
    b.i(0)                   # virtualModel
    b.mark("animblockname"); b.ref_str("animblock", 0)
    b.i(0); b.i(0)           # animblocks
    b.i(0)                   # animblockModel
    b.mark("bonetable"); b.ref_str("bonetable", 0)
    b.i(0); b.i(0)           # pVertexBase, pIndexBase
    b.raw(b"\x00\x00\x00\x00")  # byte x4: lightdot/rootLOD/numAllowed/unused
    b.i(0)                   # unused4
    b.i(0); b.i(0)           # flexcontrollerui
    b.f(1.0 / 4096.0)        # flVertAnimFixedPointScale
    b.i(0)                   # unused3[1]
    b.i(0)                   # studiohdr2index
    hdr_size = b.here()

    # ---- кость ----
    b.align4(); bone_start = b.here()
    b.ref_str("bone", bone_start)
    b.i(-1)
    for _ in range(6): b.i(-1)
    b.v3((0, 0, 0)); b.q4((0, 0, 0, 1)); b.v3((0, 0, 0))
    b.v3((1, 1, 1)); b.v3((1, 1, 1))
    for row in ((1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0)):
        b.buf += struct.pack("<ffff", *row)
    b.q4((0, 0, 0, 1))
    b.i(BONE_FLAGS_USED); b.i(0); b.i(0); b.i(0)
    b.ref_str("empty", bone_start)
    b.i(0)
    b.zeros(8 * 4)
    assert b.here() - bone_start == BONE_SIZE, (b.here() - bone_start, BONE_SIZE)

    # ---- хитбокс-сет (пустой) ----
    b.align4(); hb_start = b.here()
    b.ref_str("empty", hb_start); b.i(0); b.i(0)
    assert b.here() - hb_start == HITBOXSET_SIZE

    # ---- cdtextures: массив офсетов от начала файла ----
    b.align4(); cd_start = b.here()
    b.ref_str("cdtex", 0)

    # ---- скины ----
    b.align4(); skin_start = b.here()
    b.raw(struct.pack("<h", 0))

    # ---- текстура ----
    b.align4(); tex_start = b.here()
    b.ref_str("tex", tex_start)
    b.i(0); b.i(1); b.i(0); b.i(0); b.i(0)
    b.zeros(10 * 4)
    assert b.here() - tex_start == TEXTURE_SIZE

    # ---- bodypart ----
    b.align4(); bp_start = b.here()
    b.ref_str("body", bp_start)
    b.i(1); b.i(0)
    modelindex_pos = b.here(); b.i(0)
    assert b.here() - bp_start == BODYPART_SIZE

    # ---- модель ----
    b.align4(); model_start = b.here()
    b.raw(name64(internal_name))
    b.i(0); b.f(radius)
    b.i(1)
    meshindex_pos = b.here(); b.i(0)
    b.i(n); b.i(0); b.i(0)             # numvertices, vertexindex, tangentsindex
    b.i(0); b.i(0); b.i(0); b.i(0)     # attachments, eyeballs
    b.zeros(8 + 8 * 4)                 # vertexdata + unused[8]
    assert b.here() - model_start == MODEL_SIZE

    # ---- меш ----
    b.align4(); mesh_start = b.here()
    b.i(0)                             # material (texture index)
    modelindex_mesh_pos = b.here(); b.i(0)
    b.i(n); b.i(0)                     # numvertices, vertexoffset
    b.i(0); b.i(0)                     # flexes
    b.i(0); b.i(0); b.i(0)             # materialtype/param, meshid
    b.v3((0, 0, 0))                    # center
    b.i(0)                             # vertexdata.modelvertexdata
    for _ in range(8): b.i(n)          # numLODVertexes
    b.zeros(8 * 4)
    assert b.here() - mesh_start == MESH_SIZE

    # ---- animdesc ----
    b.align4(); ad_start = b.here()
    b.i(-ad_start)                     # baseptr -> header(0)
    b.ref_str("anim", ad_start)
    b.f(30.0); b.i(0); b.i(1)          # fps, flags, numframes
    b.i(0); b.i(0)                     # movements
    b.zeros(6 * 4)                     # unused1
    b.i(0)
    animindex_pos = b.here(); b.i(0)
    b.i(0); b.i(0); b.i(0)             # ikrules
    b.i(0); b.i(0)                     # hierarchy
    b.i(0); b.i(0)                     # sections
    b.s(0); b.s(0)                     # zeroframespan/count
    b.i(0); b.f(0.0)                   # zeroframeindex, stalltime
    assert b.here() - ad_start == ANIMDESC_SIZE

    # ---- anim: RAWPOS|RAWROT, единичная поза (12 байт нулей) ----
    b.align4(); anim_start = b.here()
    b.raw(bytes([0, 0x03]) + struct.pack("<h", 0))
    b.raw(b"\x00" * 12)
    assert b.here() - anim_start == ANIM_SIZE

    # ---- seqdesc ----
    b.align4(); seq_start = b.here()
    b.i(-seq_start)
    b.ref_str("seq", seq_start)
    b.ref_str("actname", seq_start)
    b.i(0x01)                          # flags LOOPING
    b.i(0); b.i(1)                     # activity, actweight
    b.i(0); b.i(0)                     # events
    b.v3((-1, -1, -1)); b.v3((1, 1, 1))
    b.i(1)                             # numblends
    animindexindex_pos = b.here(); b.i(0)
    b.i(0)                             # movementindex
    b.i(1); b.i(1)                     # groupsize
    b.i(0); b.i(0)                     # paramindex
    b.f(0.0); b.f(0.0); b.f(0.0); b.f(0.0)  # paramstart/end
    b.i(0)                             # paramparent
    b.f(0.2); b.f(0.2)                 # fadein/out
    b.i(0); b.i(0); b.i(0)             # nodes/flags
    b.f(0.0); b.f(0.0); b.f(0.0)       # phases, lastframe
    b.i(-1); b.i(-1)                   # nextseq, pose
    b.i(0)                             # numikrules
    b.i(0); b.i(0)                     # autolayers
    weightlist_pos = b.here(); b.i(0)
    b.i(0); b.i(0); b.i(0)             # posekey, iklocks
    b.i(0); b.i(0)                     # keyvalue
    b.i(0); b.i(0); b.i(0)             # cyclepose, activitymodifiers
    b.zeros(5 * 4)
    assert b.here() - seq_start == SEQDESC_SIZE

    # ---- blends + boneweights ----
    b.align4(); blends_start = b.here()
    b.raw(struct.pack("<h", 0))
    b.align4(); weights_start = b.here()
    b.f(1.0)

    # ---- строки ----
    b.align4()
    strs.layout(b)

    # ---- заплатки ----
    b.patch_i(hdr["length"], b.here())
    b.patch_i(hdr["boneindex"], bone_start)
    b.patch_i(hdr["hitboxsetindex"], hb_start)
    b.patch_i(hdr["localanimindex"], ad_start)
    b.patch_i(hdr["localseqindex"], seq_start)
    b.patch_i(hdr["textureindex"], tex_start)
    b.patch_i(hdr["cdtextureindex"], cd_start)
    b.patch_i(hdr["skinindex"], skin_start)
    b.patch_i(hdr["bodypartindex"], bp_start)
    b.patch_i(modelindex_pos, model_start - bp_start)
    b.patch_i(meshindex_pos, mesh_start - model_start)
    b.patch_i(modelindex_mesh_pos, model_start - mesh_start)
    b.patch_i(animindex_pos, anim_start - ad_start)
    b.patch_i(animindexindex_pos, blends_start - seq_start)
    b.patch_i(weightlist_pos, weights_start - seq_start)
    for pos, base, key in b.fixups:
        b.patch_i(pos, strs.abs[key] - base)

    print(f"{internal_name}: hdr={hdr_size} файл={b.here()} байт, вершин={n}, трис={len(tris)}")
    return bytes(b.buf)


def build_vvd(verts):
    n = len(verts)
    out = bytearray()
    vert_start = 64
    tang_start = vert_start + 48 * n
    out += struct.pack("<IIII", 0x56534449, 4, CHECKSUM, 1)
    out += struct.pack("<8I", n, 0, 0, 0, 0, 0, 0, 0)
    out += struct.pack("<IIII", 0, 0, vert_start, tang_start)
    assert len(out) == 64
    for pos, normal, uv in verts:
        out += struct.pack("<fffBBB", 1.0, 0.0, 0.0, 0, 0, 0)
        out += bytes([1])                      # numbones
        out += struct.pack("<fff", *pos)
        out += struct.pack("<fff", *normal)
        out += struct.pack("<ff", *uv)
    assert len(out) == tang_start
    for pos, normal, uv in verts:
        arb = (0.0, 0.0, 1.0) if abs(normal[2]) < 0.9 else (1.0, 0.0, 0.0)
        t = _norm(_cross(normal, arb))
        out += struct.pack("<ffff", t[0], t[1], t[2], 1.0)
    return bytes(out)


def build_vtx(verts, tris):
    n = len(verts)
    idx = [i for t in tris for i in t]
    body_part_off = 36
    model_off = body_part_off + 8
    lod_off = model_off + 8
    mesh_off = lod_off + 12
    sg_off = mesh_off + 9
    vert_off = sg_off + 25
    idx_off = vert_off + 9 * n
    strip_off = idx_off + 2 * len(idx)
    out = bytearray()
    out += struct.pack("<i", 7)        # version
    out += struct.pack("<i", 64)       # vertCacheSize
    out += struct.pack("<H", 3)        # maxBonesPerStrip
    out += struct.pack("<H", 3)        # maxBonesPerTri
    out += struct.pack("<i", 3)        # maxBonesPerVert
    out += struct.pack("<i", CHECKSUM)
    out += struct.pack("<i", 1)        # numLODs
    out += struct.pack("<i", 0)        # materialReplacementListOffset
    out += struct.pack("<i", 1)        # numBodyParts
    out += struct.pack("<i", body_part_off)
    assert len(out) == 36
    # Офсеты вложенных структур VTX относительны началу родительской структуры
    out += struct.pack("<ii", 1, model_off - body_part_off)   # BodyPartHeader
    out += struct.pack("<ii", 1, lod_off - model_off)         # ModelHeader
    out += struct.pack("<iif", 1, mesh_off - lod_off, 0.0)    # ModelLODHeader
    out += struct.pack("<iiB", 1, sg_off - mesh_off, 0)       # MeshHeader (9 байт, плотно)
    assert len(out) == sg_off
    out += struct.pack("<iiiiiiB", n, vert_off - sg_off, len(idx), idx_off - sg_off,
                       1, strip_off - sg_off, 0x02)
    assert len(out) == vert_off
    for i in range(n):  # Vertex_t по 9 байт
        out += struct.pack("<BBBBHBBB", 0, 0, 0, 1, i, 0, 0, 0)
    assert len(out) == idx_off
    for i in idx:
        out += struct.pack("<H", i)
    assert len(out) == strip_off
    out += struct.pack("<iiiihBii", len(idx), 0, n, 0, 1, 0x01, 0, 0)
    return bytes(out)


def main():
    os.makedirs(OUT_MODEL_DIR, exist_ok=True)
    os.makedirs(OUT_MAT_DIR, exist_ok=True)
    prims = {
        "prim_sphere": sphere(),
        "prim_box": box(),
        "prim_cyl": cylinder(),
        "prim_cone": cone(),
    }
    for name, (verts, tris) in prims.items():
        vol = _check_volume(verts, tris)
        mdl = build_mdl(name, verts, tris)
        vvd = build_vvd(verts)
        vtx = build_vtx(verts, tris)
        for ext, data in ((".mdl", mdl), (".vvd", vvd), (".dx90.vtx", vtx)):
            path = os.path.join(OUT_MODEL_DIR, name + ext)
            with open(path, "wb") as f:
                f.write(data)
        print(f"{name}: verts={len(verts)} tris={len(tris)} volume={vol:.3f} "
              f"mdl={len(mdl)} vvd={len(vvd)} vtx={len(vtx)}")
    vmt = '"VertexLitGeneric"\n{\n\t"$color" "255 255 255"\n}\n'
    with open(os.path.join(OUT_MAT_DIR, "prim.vmt"), "w") as f:
        f.write(vmt)
    print("OK")


if __name__ == "__main__":
    main()
