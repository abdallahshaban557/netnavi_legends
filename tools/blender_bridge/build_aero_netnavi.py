"""Master-grade MegaMan.EXE / Aero.EXE 3D character builder for Blender 5.3.1.

Built with real 3D character modeling techniques:
  - True continuous quad-topology bodysuit (seamless neck -> torso -> waist -> pelvis -> thighs)
  - True quad-extruded anatomical gloved fists (seamless palm + individually extruded curled fingers
    + individually extruded thumb emerging cleanly from the side of the palm — zero tube seams, zero blobs!)
  - Crisp hard-surface beveled armor cuffs (Edge Crease + Subsurf for sharp MegaMan.EXE chamfers)
  - Chiseled MegaMan.EXE helmet (flush beveled forehead block, crown stripe, twin cyan ribs,
    deep-navy V-brow, chamfered flat-disc dual-tone ear-caps with dark seam, razor-sharp hair blades)
  - High-res 1024x1024 UV-painted emerald anime eyes (deep emerald gradient, crisp thin lash, vivid highlights)
    and warm golden-peach anime face texture with sculpted 3D nose, delicate lips, and confident smirk
  - Exact MegaMan.EXE chest Navi emblem (gold bezel, recessed crimson core with crisp dark Y-hex mark)
  - Glossy golden form-fitting shoulder armor with inner collarbone straps & sculpted dual-vent backpack
"""

import math
import os
import bmesh
import bpy
import mathutils
import numpy as np

PROJECT_ROOT = "/Users/abdallahshaban/dev/github/netnavi_legends"
TEX_DIR = os.path.join(PROJECT_ROOT, "blender", "textures")
os.makedirs(TEX_DIR, exist_ok=True)


# =============================================================================
# 1. SCENE RESET & COLLECTIONS
# =============================================================================

def reset_scene():
    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

    for block in (
        bpy.data.meshes,
        bpy.data.materials,
        bpy.data.armatures,
        bpy.data.lights,
        bpy.data.cameras,
        bpy.data.images,
    ):
        for item in list(block):
            if item.users == 0:
                block.remove(item)

    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)


def make_collection(name: str):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link_to_col(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


# =============================================================================
# 2. HIGH-RES 1024x1024 ANIME EYE & FACE TEXTURES (EXACT REFERENCE LIKENESS)
# =============================================================================

def _smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _blend(dst, src, alpha):
    a = alpha[..., None]
    return dst * (1.0 - a) + src * a


def generate_anime_eye_texture(size: int = 1024) -> bpy.types.Image:
    """Exact MegaMan.EXE statue anime eye: wide vibrant emerald iris, crisp curved anime lash, gleaming highlights."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    # u in [-1, 1]: -1 = outer temple corner, +1 = inner nose corner; v in [-1, 1]: -1 bottom, +1 top
    u = (x / (size - 1)) * 2.0 - 1.0
    v = (y / (size - 1)) * 2.0 - 1.0

    # Pure bright crisp white sclera with subtle soft top shadow under helmet brow
    rgb = np.ones((size, size, 3), dtype=np.float32)
    rgb[..., 0] = 0.99
    rgb[..., 1] = 0.995
    rgb[..., 2] = 1.00
    top_ao = _smoothstep(0.38, 0.92, v) * 0.22
    rgb = _blend(rgb, np.array([0.70, 0.76, 0.85], dtype=np.float32), top_ao)

    # Full, heroic MegaMan.EXE emerald iris shifted cleanly inward (+u) -> crisp bright white outer sclera, narrow inner!
    ic_u, ic_v = 0.22, -0.02
    ir_u, ir_v = 0.64, 0.86
    du = (u - ic_u) / ir_u
    dv = (v - ic_v) / ir_v
    r_iris = np.sqrt(du * du + dv * dv)

    # 1. Crisp deep forest-green outer iris border
    rim_mask = 1.0 - _smoothstep(0.95, 1.01, r_iris)
    rgb = _blend(rgb, np.array([0.008, 0.16, 0.04], dtype=np.float32), rim_mask)

    # 2. Saturated vivid emerald-green anime iris gradient (deep dark forest top -> glowing bright emerald bottom!)
    iris_mask = 1.0 - _smoothstep(0.87, 0.93, r_iris)
    gt = np.clip((dv + 1.0) * 0.5, 0.0, 1.0)  # 0 bottom .. 1 top
    c_bot = np.array([0.12, 0.98, 0.20], dtype=np.float32)
    c_mid = np.array([0.01, 0.68, 0.10], dtype=np.float32)
    c_top = np.array([0.006, 0.18, 0.04], dtype=np.float32)
    iris_col = np.where(
        gt[..., None] < 0.50,
        c_bot * (1.0 - gt[..., None] / 0.50) + c_mid * (gt[..., None] / 0.50),
        c_mid * (1.0 - (gt[..., None] - 0.50) / 0.50) + c_top * ((gt[..., None] - 0.50) / 0.50),
    )
    rgb = _blend(rgb, iris_col, iris_mask)

    # 3. Luminous bright green-lime lower-iris crescent glow
    c_du = (u - ic_u) / (ir_u * 0.72)
    c_dv = (v - (ic_v - 0.42)) / (ir_v * 0.28)
    c_mask = (1.0 - _smoothstep(0.35, 0.95, np.sqrt(c_du * c_du + c_dv * c_dv))) * iris_mask * 0.85
    rgb = _blend(rgb, np.array([0.42, 1.0, 0.36], dtype=np.float32), c_mask)

    # 4. Crisp dark deep-emerald vertical pupil
    p_du = (u - ic_u) / (ir_u * 0.36)
    p_dv = (v - (ic_v + 0.02)) / (ir_v * 0.44)
    p_mask = 1.0 - _smoothstep(0.86, 1.03, np.sqrt(p_du * p_du + p_dv * p_dv))
    rgb = _blend(rgb, np.array([0.005, 0.06, 0.02], dtype=np.float32), p_mask)

    # 5. Upper-iris glossy dark shade under eyelid
    top_iris_sh = _smoothstep(0.28, 0.82, dv) * iris_mask * 0.55
    rgb = _blend(rgb, np.array([0.004, 0.08, 0.02], dtype=np.float32), top_iris_sh)

    # 6. Crisp big white anime specular highlight (upper-outer corner!) + smaller lower inner bounce dot
    h1_du = (u - (ic_u - 0.25)) / 0.205
    h1_dv = (v - (ic_v + 0.30)) / 0.265
    h1_mask = 1.0 - _smoothstep(0.82, 1.01, np.sqrt(h1_du * h1_du + h1_dv * h1_dv))
    rgb = _blend(rgb, np.array([1.0, 1.0, 1.0], dtype=np.float32), h1_mask * 0.99)

    h2_du = (u - (ic_u + 0.22)) / 0.072
    h2_dv = (v - (ic_v - 0.34)) / 0.085
    h2_mask = 1.0 - _smoothstep(0.78, 1.04, np.sqrt(h2_du * h2_du + h2_dv * h2_dv))
    rgb = _blend(rgb, np.array([0.92, 1.0, 0.92], dtype=np.float32), h2_mask * 0.92)

    # 7. Crisp curved dark-navy/black anime upper eyelash hugging the upper lid cleanly
    lash_v = 0.85 - 0.22 * (u * u) - 0.06 * u
    lash_w = 0.105 * (1.0 - 0.28 * np.clip(u, 0.0, 1.0))
    lash_mask = _smoothstep(lash_v - lash_w, lash_v - lash_w + 0.032, v)
    rgb = _blend(rgb, np.array([0.03, 0.03, 0.05], dtype=np.float32), lash_mask)

    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)

    img_path = os.path.join(TEX_DIR, "aero_anime_eye.png")
    img = bpy.data.images.new("AeroAnimeEyeTex", width=size, height=size, alpha=True)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = img_path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def generate_anime_face_texture(size: int = 1024) -> bpy.types.Image:
    """Warm creamy sunlit golden-peach RenderHub statue anime skin with delicate cheek warmth & confident smirk."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    u = x / (size - 1)
    v = y / (size - 1)

    # Richer warm creamy-peach sunlit anime skin (prevents pale chalkiness under AgX!)
    rgb = np.zeros((size, size, 3), dtype=np.float32)
    rgb[..., 0] = 1.00
    rgb[..., 1] = 0.72
    rgb[..., 2] = 0.50

    # Soft warm shadow right under the helmet brow line
    brow_sh = _smoothstep(0.62, 0.82, v) * 0.22
    rgb = _blend(rgb, np.array([0.76, 0.44, 0.28], dtype=np.float32), brow_sh)

    # Warm golden-apricot jaw/chin contour shading
    jaw_sh = (1.0 - _smoothstep(0.04, 0.24, v)) * 0.22
    rgb = _blend(rgb, np.array([0.82, 0.48, 0.30], dtype=np.float32), jaw_sh)

    # Subtle warm peachy-coral cheek blush below outer corners of eyes
    for side in (-1.0, 1.0):
        cu = 0.5 + side * 0.130
        cv = 0.368
        d = np.sqrt(((u - cu) / 0.070) ** 2 + ((v - cv) / 0.050) ** 2)
        blush = (1.0 - _smoothstep(0.10, 1.0, d)) * 0.22
        rgb = _blend(rgb, np.array([0.98, 0.48, 0.36], dtype=np.float32), blush)

    # Crisp subtle warm shadow beneath the cute pointed anime nose tip
    nd = np.sqrt(((u - 0.5) / 0.016) ** 2 + ((v - 0.322) / 0.009) ** 2)
    nose_sh = (1.0 - _smoothstep(0.10, 1.0, nd)) * 0.28
    rgb = _blend(rgb, np.array([0.62, 0.32, 0.20], dtype=np.float32), nose_sh)

    # Exact MegaMan.EXE confident anime smirk: compact width, slight asymmetric upward lift!
    du_m = (u - 0.5) / 0.042
    in_mouth = np.abs(du_m) <= 1.0
    mouth_v = 0.218 + 0.0210 * (du_m ** 2) + 0.0075 * du_m
    taper = np.sqrt(np.clip(1.0 - du_m ** 2, 0.0, 1.0))

    # Subtle natural lower lip warmth
    ll_d = np.sqrt(((u - 0.5) / 0.030) ** 2 + ((v - (mouth_v - 0.011)) / 0.011) ** 2)
    rgb = _blend(rgb, np.array([0.95, 0.52, 0.40], dtype=np.float32), (1.0 - _smoothstep(0.15, 1.0, ll_d)) * 0.22)

    # Crisp confident smile crease
    dist_v = np.abs(v - mouth_v)
    line_half = 0.0032 * (0.42 + 0.58 * taper)
    mouth_mask = (1.0 - _smoothstep(line_half * 0.45, line_half * 1.45, dist_v)) * in_mouth.astype(np.float32)
    rgb = _blend(rgb, np.array([0.42, 0.16, 0.10], dtype=np.float32), mouth_mask * 0.92)

    # Soft sculptural shadow right below lower lip
    lip_d = np.sqrt(((u - 0.5) / 0.020) ** 2 + ((v - 0.188) / 0.009) ** 2)
    rgb = _blend(rgb, np.array([0.70, 0.38, 0.24], dtype=np.float32), (1.0 - _smoothstep(0.10, 1.0, lip_d)) * 0.22)

    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)

    img_path = os.path.join(TEX_DIR, "aero_face_skin.png")
    img = bpy.data.images.new("AeroFaceSkinTex", width=size, height=size, alpha=True)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = img_path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


# =============================================================================
# 3. EXACT STATUE MATERIALS (SOFT SATIN ARMOR + MATTE BODYSUIT + BRUSHED GOLD)
# =============================================================================

def _srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _hex(hex_str: str):
    h = hex_str.lstrip("#")
    return tuple(_srgb_to_linear(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (1.0,)


def make_pbr_material(
    name: str,
    color_hex: str,
    metallic: float = 0.0,
    roughness: float = 0.55,
    specular: float = 0.25,
    coat: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
    image: bpy.types.Image = None,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = _hex(color_hex)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if emission_hex and emission_strength > 0:
        bsdf.inputs["Emission Color"].default_value = _hex(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        tex.location = (-360, 260)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if emission_strength > 0 and emission_hex is None:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_materials():
    eye_img = generate_anime_eye_texture(1024)
    face_img = generate_anime_face_texture(1024)
    return {
        # Rich, saturated cobalt-cerulean MegaMan.EXE armor (matte-satin, zero plastic clearcoat!)
        "PrimaryArmor": make_pbr_material(
            "PrimaryArmor", "#1056D4", metallic=0.04, roughness=0.46, specular=0.28, coat=0.0
        ),
        "PrimaryDeep": make_pbr_material(
            "PrimaryDeep", "#142488", metallic=0.10, roughness=0.44, specular=0.26, coat=0.0
        ),
        # Pure vivid golden-yellow armor (high green channel, zero blue -> bright sunlit MegaMan.EXE yellow under AgX!)
        "SecondaryTrim": make_pbr_material(
            "SecondaryTrim", "#FFE000", metallic=0.06, roughness=0.34, specular=0.38, coat=0.0,
            emission_hex="#FFD400", emission_strength=0.10
        ),
        # Deep velvety indigo-navy bodysuit
        "UndersuitNavy": make_pbr_material(
            "UndersuitNavy", "#121030", metallic=0.0, roughness=0.86, specular=0.10, coat=0.0
        ),
        # Vibrant pale-aqua/mint MegaMan.EXE trim
        "SuitStripe": make_pbr_material(
            "SuitStripe", "#4EE8D4", metallic=0.02, roughness=0.52, specular=0.20, coat=0.0,
            emission_hex="#34D8C4", emission_strength=0.08
        ),
        # Deep rich ruby-crimson (ear discs, chest emblem core, jetpack nozzles)
        "GlowCore": make_pbr_material(
            "GlowCore", "#D21610", metallic=0.04, roughness=0.42, specular=0.24, coat=0.0,
            emission_hex="#D61810", emission_strength=0.11
        ),
        "FaceSkin": make_pbr_material(
            "FaceSkin", "#FFBC88", metallic=0.0, roughness=0.86, specular=0.08, coat=0.0,
            emission_hex="#D87442", emission_strength=0.04, image=face_img
        ),
        "EyeMaterial": make_pbr_material(
            "EyeMaterial", "#FFFFFF", metallic=0.0, roughness=0.90, specular=0.0, coat=0.0,
            emission_strength=0.28, image=eye_img
        ),
        "BootSole": make_pbr_material(
            "BootSole", "#0C1022", metallic=0.0, roughness=0.88, specular=0.08, coat=0.0
        ),
    }


# =============================================================================
# 4. GEOMETRY HELPERS (CRISP BEVELED HARD-SURFACE + ORGANIC QUAD TOPOLOGY)
# =============================================================================

def _set_smooth(obj):
    if obj.type == "MESH" and obj.data:
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
        obj.data.update()


def _assign_mat(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def _add_subsurf(obj, levels=2, render_levels=2):
    mod = obj.modifiers.new("Subdivision", "SUBSURF")
    mod.levels = levels
    mod.render_levels = render_levels
    return mod


def _add_bevel(obj, width=0.0025, segments=2):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32.0)
    return mod


def create_loft_mesh(
    name,
    rings,
    segments=32,
    cap_bottom=True,
    cap_top=True,
    mat=None,
    col=None,
    subsurf=1,
    crease_rings=None,
):
    """Smooth loft along Z with optional hard-surface edge creasing on specific ring indices!"""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bm = bmesh.new()
    crease_layer = bm.edges.layers.float.new("crease_edge")
    crease_set = set(crease_rings or ())

    ring_verts = []
    for r in rings:
        z = r["z"]
        rx = r["rx"]
        ry_f = r.get("ry_f", r.get("ry", rx))
        ry_b = r.get("ry_b", r.get("ry", rx))
        x_off = r.get("x_off", 0.0)
        y_off = r.get("y_off", 0.0)
        se = r.get("se", 2.02)
        fn = r.get("fn", None)
        tilt_x = r.get("tilt_x", 0.0)
        tilt_y = r.get("tilt_y", 0.0)

        row = []
        for i in range(segments):
            theta = (i / segments) * math.tau
            st = math.sin(theta)
            ct = math.cos(theta)
            sx = math.copysign(abs(st) ** (2.0 / se), st)
            sy = math.copysign(abs(ct) ** (2.0 / se), ct)
            ry = ry_f if ct >= 0 else ry_b
            scale = fn(theta) if fn else 1.0
            px = x_off + sx * rx * scale
            py = y_off - sy * ry * scale
            pz = z + sx * tilt_x - sy * tilt_y
            row.append(bm.verts.new((px, py, pz)))
        ring_verts.append(row)

    for ri in range(len(ring_verts) - 1):
        r0 = ring_verts[ri]
        r1 = ring_verts[ri + 1]
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    if cap_bottom and ring_verts:
        first = ring_verts[0]
        c_pos = sum((v.co for v in first), mathutils.Vector()) / len(first)
        center_v = bm.verts.new(c_pos)
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((first[j], first[i], center_v))
    if cap_top and ring_verts:
        last = ring_verts[-1]
        c_pos = sum((v.co for v in last), mathutils.Vector()) / len(last)
        center_v = bm.verts.new(c_pos)
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((last[i], last[j], center_v))

    bm.edges.ensure_lookup_table()
    if crease_set:
        for ri in crease_set:
            if 0 <= ri < len(ring_verts):
                rv = ring_verts[ri]
                for i in range(segments):
                    e = bm.edges.get((rv[i], rv[(i + 1) % segments]))
                    if e:
                        e[crease_layer] = 0.85

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    _set_smooth(obj)
    if mat:
        _assign_mat(obj, mat)
    if col:
        link_to_col(obj, col)
    else:
        bpy.context.scene.collection.objects.link(obj)
    if subsurf > 0:
        _add_subsurf(obj, subsurf, subsurf)
    return obj


def create_hard_dome_panel(
    name,
    center,
    rx,
    rz,
    ry_front,
    ry_back,
    thickness,
    center_lat,
    hw_start,
    hw_mid,
    hw_end,
    phi_start,
    phi_end,
    len_segs=18,
    wid_segs=4,
    mat=None,
    col=None,
):
    """Crisp, flat-faced beveled hard-surface armor panel hugging the helmet dome (NOT puffy toothpaste!)."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bm = bmesh.new()
    cx, cy, cz = center

    def sample(u, v, outer):
        w0 = (1.0 - v) ** 2
        w1 = 2.0 * (1.0 - v) * v
        w2 = v ** 2
        hw = hw_start * w0 + hw_mid * w1 + hw_end * w2
        lat = max(-1.42, min(1.42, center_lat + (u * 2.0 - 1.0) * hw))
        phi = phi_start + v * (phi_end - phi_start)
        cl = math.cos(lat)
        nx = math.sin(lat)
        nz = cl * math.cos(phi)
        ny = cl * math.sin(phi)
        # Crisp flat top surface with slight clean chamfer at edges!
        off = thickness if outer else -thickness * 0.45
        ry = ry_front if ny <= 0 else ry_back
        return mathutils.Vector((cx + nx * (rx + off), cy + ny * (ry + off), cz + nz * (rz + off)))

    outer_grid, inner_grid = [], []
    for iv in range(len_segs + 1):
        v = iv / len_segs
        o_row, i_row = [], []
        for iu in range(wid_segs + 1):
            u = iu / wid_segs
            o_row.append(bm.verts.new(sample(u, v, True)))
            i_row.append(bm.verts.new(sample(u, v, False)))
        outer_grid.append(o_row)
        inner_grid.append(i_row)

    for iv in range(len_segs):
        for iu in range(wid_segs):
            bm.faces.new((outer_grid[iv][iu], outer_grid[iv][iu + 1], outer_grid[iv + 1][iu + 1], outer_grid[iv + 1][iu]))
            bm.faces.new((inner_grid[iv][iu + 1], inner_grid[iv][iu], inner_grid[iv + 1][iu], inner_grid[iv + 1][iu + 1]))
    for iv in range(len_segs):
        bm.faces.new((outer_grid[iv][0], outer_grid[iv + 1][0], inner_grid[iv + 1][0], inner_grid[iv][0]))
        bm.faces.new((outer_grid[iv + 1][-1], outer_grid[iv][-1], inner_grid[iv][-1], inner_grid[iv + 1][-1]))
    for iu in range(wid_segs):
        bm.faces.new((outer_grid[0][iu + 1], outer_grid[0][iu], inner_grid[0][iu], inner_grid[0][iu + 1]))
        bm.faces.new((outer_grid[-1][iu], outer_grid[-1][iu + 1], inner_grid[-1][iu + 1], inner_grid[-1][iu]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    _set_smooth(obj)
    if mat:
        _assign_mat(obj, mat)
    if col:
        link_to_col(obj, col)
    _add_bevel(obj, width=0.0022, segments=2)
    return obj


# =============================================================================
# 5. PARALLEL-TRANSPORT QUAD-SUBD GLOVED FIST (100% SOLID, ANATOMICAL, SEAMLESS!)
# =============================================================================

def build_quad_subd_gloved_fist(name, side, wrist_center, mat, col):
    """Builds ONE continuous, anatomically exact anime gloved fist using parallel-transport frames!

    Guarantees:
      - Zero jagged wrist step (wrist tapers smoothly out of gauntlet opening)
      - Zero flattened/paper-thin fingertips (every finger joint uses an exact perpendicular frame!)
      - Zero pinched/twisted thumb or shading crease (thumb uses parallel-transport perpendicular rings
        extruded seamlessly from the front-inner palm quad, curving naturally over curled index/middle!)
      - Clean, plump, heroic MegaMan.EXE closed fist silhouette from front, 3/4, outer, and inner angles!
    """
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bm = bmesh.new()

    wx, wy, wz = wrist_center
    # Subtle natural inward fist rotation around Z (thumb faces slightly inward-front like statue!)
    yaw = side * 0.16
    cyaw, syaw = math.cos(yaw), math.sin(yaw)

    def V(lx, ly, lz):
        # Local hand space: +lx outer back, -lx inner palm, -ly front (thumb/index), +ly back (pinky), +lz wrist
        rx = lx * cyaw - ly * syaw
        ry = lx * syaw + ly * cyaw
        return bm.verts.new((wx + side * rx, wy + ry, wz + lz))

    def P(lx, ly, lz):
        return mathutils.Vector((lx, ly, lz))

    # 5 Y stations across hand width (index side -0.034 .. pinky side +0.034)
    ys = [-0.034, -0.017, 0.000, 0.017, 0.033]

    def make_hand_slice(lz, x_out, x_in, y_scale=1.0, y_shift=0.0, arch=0.004, corner_tuck=0.006):
        outer, inner = [], []
        for idx, y0 in enumerate(ys):
            u = (idx / 4.0) * 2.0 - 1.0  # -1..+1
            dome = (1.0 - u * u) * arch
            yy = y0 * y_scale + y_shift
            tuck = (u * u) * corner_tuck
            outer.append(V(x_out + dome - tuck, yy, lz))
            inner.append(V(x_in - dome * 0.55 + tuck, yy, lz))
        return outer, inner

    # Smooth continuous wrist-to-palm-to-knuckles profile (wrist neck tucks cleanly inside smooth gauntlet rim!)
    slices = [
        make_hand_slice(+0.028, 0.025, -0.025, y_scale=0.80, arch=0.005, corner_tuck=0.006),  # 0: inside gauntlet
        make_hand_slice(-0.002, 0.029, -0.029, y_scale=0.90, arch=0.005, corner_tuck=0.006),  # 1: clean wrist exit
        make_hand_slice(-0.028, 0.034, -0.032, y_scale=1.04, y_shift=-0.001, arch=0.006, corner_tuck=0.006),  # 2: mid-palm
        make_hand_slice(-0.054, 0.033, -0.025, y_scale=1.03, y_shift=-0.001, arch=0.007, corner_tuck=0.005),  # 3: knuckles
    ]

    def ring_of(s):
        o, inn = s
        return o + list(reversed(inn))  # 10 verts around perimeter

    for si in range(len(slices) - 1):
        r0 = ring_of(slices[si])
        r1 = ring_of(slices[si + 1])
        n = len(r0)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    # Cap top wrist inside gauntlet
    o0, i0 = slices[0]
    for k in range(4):
        bm.faces.new((o0[k], i0[k], i0[k + 1], o0[k + 1]))

    # 1. EXTRUDE 4 PLUMP CURLED FINGERS USING EXACT PERPENDICULAR FRAMES (NEVER FLATTENS!)
    ok, ik = slices[3]
    # Centerline points in (lx, lz) for a plump, tightly curled anime gloved fist:
    # Starts at knuckle (lx=+0.008, lz=-0.056) -> down proximal -> bends 90 deg at PIP -> curls INWARD (-lx) -> tucks up into palm!
    finger_specs = [
        # (scale_len, y_fill, thickness_r)
        (1.00, 0.94, 0.0112),  # Index
        (1.06, 0.95, 0.0115),  # Middle
        (0.98, 0.94, 0.0110),  # Ring
        (0.84, 0.92, 0.0098),  # Pinky
    ]
    B_axis = mathutils.Vector((0.0, 1.0, 0.0))  # constant side axis along hand width

    for k, (slen, y_fill, f_rad) in enumerate(finger_specs):
        q0, q1, q2, q3 = ok[k], ok[k + 1], ik[k + 1], ik[k]
        y_a = ys[k] * 1.03 - 0.001
        y_b = ys[k + 1] * 1.03 - 0.001
        yc = 0.5 * (y_a + y_b)
        hy = 0.5 * (y_b - y_a) * y_fill

        # Smooth anatomical tightly-clenched finger centerline (zero peephole, solid fist!)
        pts = [
            P(+0.011, yc, -0.054),                              # 0: MCP base (matches knuckle center)
            P(+0.016, yc, -0.054 - 0.020 * slen),               # 1: proximal shaft (full solid outer fist wall!)
            P(+0.004, yc, -0.054 - 0.033 * slen),               # 2: PIP knuckle (plump rounded bottom of fist)
            P(-0.014, yc, -0.054 - 0.028 * slen),               # 3: middle phalanx curling tightly inward
            P(-0.016, yc, -0.054 - 0.012 * slen),               # 4: distal fingertip pressed firmly into palm!
        ]
        radii_n = [f_rad * 1.08, f_rad * 1.06, f_rad * 1.02, f_rad * 0.96, f_rad * 0.84]
        radii_y = [hy * 0.96, hy * 0.94, hy * 0.92, hy * 0.88, hy * 0.76]

        rings = [[q0, q1, q2, q3]]
        for pi in range(1, len(pts)):
            if pi < len(pts) - 1:
                tang = (pts[pi + 1] - pts[pi - 1]).normalized()
            else:
                tang = (pts[pi] - pts[pi - 1]).normalized()
            # Outward normal strictly perpendicular to tangent & B_axis:
            # When tang=(0,0,-1) & B=(0,1,0): tang.cross(B) = (+1, 0, 0) (matches +lx outer!)
            norm = tang.cross(B_axis).normalized()
            rn = radii_n[pi]
            ry = radii_y[pi]
            c = pts[pi]
            # Order matches [q0 (out-front), q1 (out-back), q2 (in-back), q3 (in-front)]!
            v0 = c + norm * rn - B_axis * ry
            v1 = c + norm * rn + B_axis * ry
            v2 = c - norm * rn + B_axis * ry
            v3 = c - norm * rn - B_axis * ry
            rings.append([V(v0.x, v0.y, v0.z), V(v1.x, v1.y, v1.z), V(v2.x, v2.y, v2.z), V(v3.x, v3.y, v3.z)])

        for ci in range(len(rings) - 1):
            a, b = rings[ci], rings[ci + 1]
            for i in range(4):
                j = (i + 1) % 4
                bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.faces.new((rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]))

    # 2. EXTRUDE SOLID ANATOMICAL THUMB USING PARALLEL-TRANSPORT PERPENDICULAR FRAMES!
    # Remove front palm quad between slices[1] and slices[2]
    o1, i1 = slices[1]
    o2, i2 = slices[2]
    front_face = bm.faces.get((o1[0], i1[0], i2[0], o2[0])) or bm.faces.get((o2[0], i2[0], i1[0], o1[0]))
    if front_face:
        bm.faces.remove(front_face)

    # Match winding of front_face: outer perimeter runs o -> reversed(inn), so the front-facing quad had
    # [i1[0], o1[0], o2[0], i2[0]] CCW from outside (-Y)! Let's keep [o1[0], o2[0], i2[0], i1[0]]
    # and orient extrusion faces consistently (recalc_face_normals guarantees outward normals cleanly!).
    t_base = [o1[0], o2[0], i2[0], i1[0]]

    # Anatomical thumb centerline in hand-local space:
    # Emerges cleanly from front palm quad, swells as thenar muscle, passes cleanly beside index MCP,
    # then wraps snugly INWARD & BACKWARD (-lx, +ly) across the front of the curled index & middle fingers!
    t_pts = [
        P(-0.001, -0.033, -0.014),  # 0: center of front palm socket
        P(-0.007, -0.043, -0.032),  # 1: plump thenar eminence emerging smoothly from palm
        P(-0.013, -0.048, -0.053),  # 2: thumb MCP knuckle cleanly distinct alongside index finger
        P(-0.018, -0.044, -0.070),  # 3: thumb IP joint curving snugly inward over curled index
        P(-0.023, -0.031, -0.076),  # 4: distal shaft pressing firmly onto curled index/middle
        P(-0.022, -0.017, -0.074),  # 5: plump rounded thumb tip resting over middle finger!
    ]
    # Radii (r_out_in along N, r_up_dn along U): plump & round everywhere!
    t_radii = [
        (0.024, 0.015),  # 0 (unused, replaced by t_base)
        (0.019, 0.014),  # 1: thenar pad
        (0.0145, 0.0135),  # 2: MCP knuckle
        (0.0135, 0.0128),  # 3: IP joint
        (0.0122, 0.0115),  # 4: distal shaft
        (0.0095, 0.0090),  # 5: rounded tip
    ]

    # Parallel transport frame initialized to EXACTLY match t_base = [o1[0](+N,+U), o2[0](+N,-U), i2[0](-N,-U), i1[0](-N,+U)]!
    T_prev = mathutils.Vector((0.0, -1.0, 0.0))  # forward (-Y) out of front palm face
    N_cur = mathutils.Vector((1.0, 0.0, 0.0))    # +lx (outer)
    U_cur = mathutils.Vector((0.0, 0.0, 1.0))    # +lz (up)

    t_rings = [t_base]
    for pi in range(1, len(t_pts)):
        if pi < len(t_pts) - 1:
            T_cur = (t_pts[pi + 1] - t_pts[pi - 1]).normalized()
        else:
            T_cur = (t_pts[pi] - t_pts[pi - 1]).normalized()
        q_rot = T_prev.rotation_difference(T_cur)
        N_cur = (q_rot @ N_cur).normalized()
        U_cur = (q_rot @ U_cur).normalized()
        # Re-orthogonalize cleanly
        U_cur = (U_cur - T_cur * U_cur.dot(T_cur)).normalized()
        N_cur = U_cur.cross(T_cur).normalized()
        # Keep N_cur continuity with previous N
        if N_cur.dot(q_rot @ mathutils.Vector((1, 0, 0)) if pi == 1 else N_cur) < 0:
            N_cur = -N_cur
        T_prev = T_cur

        rn, ru = t_radii[pi]
        c = t_pts[pi]
        v0 = c + N_cur * rn + U_cur * ru  # matches o1[0] (+N, +U)
        v1 = c + N_cur * rn - U_cur * ru  # matches o2[0] (+N, -U)
        v2 = c - N_cur * rn - U_cur * ru  # matches i2[0] (-N, -U)
        v3 = c - N_cur * rn + U_cur * ru  # matches i1[0] (-N, +U)
        t_rings.append([V(v0.x, v0.y, v0.z), V(v1.x, v1.y, v1.z), V(v2.x, v2.y, v2.z), V(v3.x, v3.y, v3.z)])

    for ci in range(len(t_rings) - 1):
        a, b = t_rings[ci], t_rings[ci + 1]
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new((t_rings[-1][0], t_rings[-1][1], t_rings[-1][2], t_rings[-1][3]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    _set_smooth(obj)
    _assign_mat(obj, mat)
    link_to_col(obj, col)
    _add_subsurf(obj, 2, 2)
    return obj


# =============================================================================
# 6. BUILD FULL MEGAMAN.EXE STATUE CHARACTER
# =============================================================================

def build_head_and_face(mats, col_head):
    """Sculpts the exact MegaMan.EXE youthful anime head, delicate pointed nose, subtle smirk & tall emerald eyes."""
    # Larger heroic anime head scale matching ~4.8-head statue proportions!
    hz = 1.408
    ry_down = 0.112  # chin at Z = 1.296
    ry_up = 0.132    # cranium at Z = 1.540

    def sstep(e0, e1, x):
        t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
        return t * t * (3.0 - 2.0 * t)

    ys = [
        -0.110, -0.104, -0.097, -0.089, -0.080, -0.072, -0.065, -0.058,
        -0.052, -0.046, -0.040, -0.034, -0.029, -0.024, -0.019, -0.013,
        -0.006, 0.002, 0.012, 0.022, 0.034, 0.046, 0.060, 0.080, 0.104, 0.126,
    ]
    rings = []
    for y in ys:
        ny = max(-0.992, min(0.992, y / (ry_down if y < 0 else ry_up)))
        sr = math.sqrt(max(0.0, 1.0 - ny * ny))
        p_front = 2.85 if ny < 0 else 2.0
        sr_front = max(0.0, 1.0 - abs(ny) ** p_front) ** (1.0 / p_front)
        p_x = 2.15 if ny < 0 else 2.0
        sr_x = max(0.0, 1.0 - abs(ny) ** p_x) ** (1.0 / p_x)

        jaw = 1.0 - sstep(-0.94, 0.15, ny)
        forehead_tuck = sstep(0.034, 0.098, y)

        # Sleek cute anime cheek-to-pointed-chin curve matching statue!
        rx = 0.123 * sr_x * (1.0 - 0.35 * jaw * jaw)
        ry_f = 0.120 * sr_front * (1.0 - 0.10 * jaw * jaw) * (1.0 - 0.14 * forehead_tuck)
        ry_b = 0.122 * sr * (1.0 - 0.16 * jaw)
        y_off = -0.002 - 0.012 * (1.0 - sstep(-0.82, 0.24, ny)) + 0.007 * forehead_tuck

        eye_env = math.exp(-((y - 0.002) / 0.044) ** 2)
        dy_nose = y - (-0.030)
        sy_nose = 0.019 if dy_nose >= 0 else 0.0068
        nose_env = math.exp(-((dy_nose / sy_nose) ** 2))
        bridge_env = math.exp(-((y - (-0.008)) / 0.022) ** 2)
        phil_env = math.exp(-((y - (-0.044)) / 0.0068) ** 2)
        ulip_env = math.exp(-((y - (-0.052)) / 0.0065) ** 2)
        mcrease_env = math.exp(-((y - (-0.058)) / 0.0038) ** 2)
        llip_env = math.exp(-((y - (-0.065)) / 0.0072) ** 2)
        cleft_env = math.exp(-((y - (-0.075)) / 0.0068) ** 2)
        chin_env = math.exp(-((y - (-0.088)) / 0.014) ** 2)
        cheek_env = math.exp(-((y - (-0.040)) / 0.030) ** 2)
        inv_ry = 1.0 / max(0.045, ry_f)

        def make_fn(
            _eye=eye_env, _nose=nose_env, _br=bridge_env, _ph=phil_env,
            _ul=ulip_env, _mc=mcrease_env, _ll=llip_env, _cl=cleft_env, _ch=chin_env, _ck=cheek_env, _inv=inv_ry
        ):
            def fn(theta):
                a = theta - math.tau if theta > math.pi else theta
                if abs(a) > 1.45:
                    return 1.0
                eye_sock = _eye * (math.exp(-((a - 0.39) / 0.28) ** 2) + math.exp(-((a + 0.39) / 0.28) ** 2))
                nose_tip = _nose * math.exp(-((a / 0.088) ** 2))
                nose_br = _br * math.exp(-((a / 0.074) ** 2))
                phil = _ph * math.exp(-((a / 0.14) ** 2))
                ulip = _ul * math.exp(-((a / 0.25) ** 2))
                mcrease = _mc * math.exp(-((a / 0.26) ** 2))
                llip = _ll * math.exp(-((a / 0.24) ** 2))
                cleft = _cl * math.exp(-((a / 0.22) ** 2))
                chin = _ch * math.exp(-((a / 0.24) ** 2))
                cheek = _ck * (math.exp(-((a - 0.56) / 0.34) ** 2) + math.exp(-((a + 0.56) / 0.34) ** 2))
                delta = (
                    -0.0052 * eye_sock
                    + 0.0215 * nose_tip
                    + 0.0062 * nose_br
                    - 0.0024 * phil
                    + 0.0036 * ulip
                    - 0.0025 * mcrease
                    + 0.0044 * llip
                    - 0.0026 * cleft
                    + 0.0036 * chin
                    + 0.0042 * cheek
                )
                return 1.0 + delta * _inv
            return fn

        rings.append({
            "z": hz + y,
            "rx": rx,
            "ry_f": ry_f,
            "ry_b": ry_b,
            "y_off": y_off,
            "se": 2.02,
            "fn": make_fn(),
        })

    head_obj = create_loft_mesh("Aero_Face_Head", rings, segments=48, mat=mats["FaceSkin"], col=col_head, subsurf=1)

    bm = bmesh.new()
    bm.from_mesh(head_obj.data)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            theta = math.atan2(co.x, -co.y)
            u = 0.5 + (theta / math.pi) * 0.5
            v = max(0.0, min(1.0, (co.z - (hz - 0.110)) / 0.232))
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(head_obj.data)
    bm.free()

    # Tall curved recessed MegaMan.EXE emerald anime eyes
    eye_objs = []
    for side, suffix in ((1.0, "L"), (-1.0, "R")):
        mesh = bpy.data.meshes.new(f"Aero_Eye_{suffix}")
        eye_obj = bpy.data.objects.new(f"Aero_Eye_{suffix}", mesh)
        bm = bmesh.new()
        uv_layer = bm.loops.layers.uv.verify()

        seg_u, seg_v = 20, 20
        rx_e, rz_e = 0.0385, 0.0445
        curve_x, curve_z = 0.106, 0.155

        grid = []
        for iv in range(seg_v + 1):
            tv = (iv / seg_v) * 2.0 - 1.0
            row = []
            for iu in range(seg_u + 1):
                tu = (iu / seg_u) * 2.0 - 1.0
                if math.hypot(tu, tv) > 1e-6:
                    ang = math.atan2(tv, tu)
                    ca, sa = math.cos(ang), math.sin(ang)
                    p = 2.40
                    rad = min(1.0, max(abs(tu), abs(tv)))
                    ox = math.copysign(abs(ca) ** (2.0 / p), ca) * rad
                    oz = math.copysign(abs(sa) ** (2.0 / p), sa) * rad
                else:
                    ox, oz = 0.0, 0.0
                px = ox * rx_e
                pz = oz * rz_e
                py = (px * px) / (2.0 * curve_x) + (pz * pz) / (2.0 * curve_z)
                v = bm.verts.new((px, py, pz))
                row.append((v, ox, oz))
            grid.append(row)

        for iv in range(seg_v):
            for iu in range(seg_u):
                v00, ox00, oz00 = grid[iv][iu]
                v10, ox10, oz10 = grid[iv][iu + 1]
                v11, ox11, oz11 = grid[iv + 1][iu + 1]
                v01, ox01, oz01 = grid[iv + 1][iu]
                f = bm.faces.new((v00, v10, v11, v01))
                for loop, (ox, oz) in zip(f.loops, ((ox00, oz00), (ox10, oz10), (ox11, oz11), (ox01, oz01))):
                    u_tex = 0.5 - side * ox * 0.5
                    v_tex = 0.5 + oz * 0.5
                    loop[uv_layer].uv = (u_tex, v_tex)

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()

        eye_obj.location = (side * 0.0445, -0.1155, hz + 0.002)
        eye_obj.rotation_euler = (-0.05, side * 0.03, side * 0.37)
        _set_smooth(eye_obj)
        _assign_mat(eye_obj, mats["EyeMaterial"])
        link_to_col(eye_obj, col_head)
        eye_objs.append(eye_obj)

    return head_obj, eye_objs


def build_helmet(mats, col_helmet):
    """Builds the crisp hard-surface MegaMan.EXE helmet matching all 3 statue views."""
    hz = 1.408
    parts = []

    # 1. Bold voluminous rounded helmet dome with crisp lower cheek/brow rim hugging top of eyes!
    dome_rings = [
        {"z": hz - 0.058, "rx": 0.094, "ry_f": 0.018, "ry_b": 0.104, "y_off": 0.022, "se": 2.04},
        {"z": hz - 0.034, "rx": 0.140, "ry_f": 0.036, "ry_b": 0.160, "y_off": 0.030, "se": 2.05, "tilt_y": -0.012},
        {"z": hz + 0.008, "rx": 0.160, "ry_f": 0.078, "ry_b": 0.176, "y_off": 0.020, "se": 2.05, "tilt_y": -0.008},
        {"z": hz + 0.042, "rx": 0.166, "ry_f": 0.151, "ry_b": 0.180, "y_off": 0.008, "se": 2.06},
        {"z": hz + 0.108, "rx": 0.164, "ry_f": 0.153, "ry_b": 0.178, "y_off": 0.010, "se": 2.05},
        {"z": hz + 0.170, "rx": 0.136, "ry_f": 0.128, "ry_b": 0.152, "y_off": 0.012, "se": 2.04},
        {"z": hz + 0.212, "rx": 0.084, "ry_f": 0.084, "ry_b": 0.102, "y_off": 0.014, "se": 2.02},
        {"z": hz + 0.232, "rx": 0.034, "ry_f": 0.038, "ry_b": 0.046, "y_off": 0.015, "se": 2.0},
    ]
    parts.append(create_loft_mesh("Aero_Helmet_Dome", dome_rings, segments=40, mat=mats["PrimaryArmor"], col=col_helmet, subsurf=1, crease_rings=[3]))

    # 2. Chiseled deep-navy central V-brow visor framing top of both eyes cleanly (determined anime expression!)
    mesh = bpy.data.meshes.new("Aero_Helmet_VBrow")
    vbrow = bpy.data.objects.new("Aero_Helmet_VBrow", mesh)
    bm = bmesh.new()
    arc_segs, h_segs = 16, 3
    rx_b, ry_b, h_b, thick = 0.144, 0.139, 0.046, 0.016
    outer_g, inner_g = [], []
    for iv in range(h_segs + 1):
        v = iv / h_segs
        w0, w1, w2 = (1 - v) ** 2, 2 * (1 - v) * v, v ** 2
        arc = 0.06 * w0 + 0.56 * w1 + 1.18 * w2
        r_sc = 0.93 * w0 + 1.0 * w1 + 1.06 * w2
        o_row, i_row = [], []
        for iu in range(arc_segs + 1):
            u = iu / arc_segs
            a = (-0.5 + u) * arc
            cu = 1.0 - (2.0 * u - 1.0) ** 2
            y_bow = -0.016 * (1.0 - v) + 0.002 * v
            pz = hz + 0.030 + (v * 2.0 - 1.0) * (h_b * 0.5) + y_bow * cu
            for is_out, row in ((True, o_row), (False, i_row)):
                t_off = 0.0 if is_out else -thick
                px = math.sin(a) * (rx_b * r_sc + t_off)
                py = 0.010 - math.cos(a) * (ry_b * r_sc + t_off)
                row.append(bm.verts.new((px, py, pz)))
        outer_g.append(o_row)
        inner_g.append(i_row)
    for iv in range(h_segs):
        for iu in range(arc_segs):
            bm.faces.new((outer_g[iv][iu], outer_g[iv][iu + 1], outer_g[iv + 1][iu + 1], outer_g[iv + 1][iu]))
            bm.faces.new((inner_g[iv][iu + 1], inner_g[iv][iu], inner_g[iv + 1][iu], inner_g[iv + 1][iu + 1]))
    for iv in range(h_segs):
        bm.faces.new((outer_g[iv][0], outer_g[iv + 1][0], inner_g[iv + 1][0], inner_g[iv][0]))
        bm.faces.new((outer_g[iv + 1][-1], outer_g[iv][-1], inner_g[iv][-1], inner_g[iv + 1][-1]))
    for iu in range(arc_segs):
        bm.faces.new((outer_g[0][iu + 1], outer_g[0][iu], inner_g[0][iu], inner_g[0][iu + 1]))
        bm.faces.new((outer_g[-1][iu], outer_g[-1][iu + 1], inner_g[-1][iu + 1], inner_g[-1][iu]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    _set_smooth(vbrow)
    _assign_mat(vbrow, mats["UndersuitNavy"])
    link_to_col(vbrow, col_helmet)
    _add_bevel(vbrow, width=0.0018, segments=2)
    parts.append(vbrow)

    # 3. Crisp flat-faced beveled Golden Forehead Shield + Crown Stripe (exact statue proportions!)
    parts.append(
        create_hard_dome_panel(
            "Aero_Helmet_ForeheadBlock",
            center=(0.0, 0.009, hz + 0.040),
            rx=0.168, rz=0.192, ry_front=0.157, ry_back=0.188,
            thickness=0.0075, center_lat=0.0,
            hw_start=0.258, hw_mid=0.258, hw_end=0.254,
            phi_start=-1.52, phi_end=-1.18,
            len_segs=10, wid_segs=4, mat=mats["SecondaryTrim"], col=col_helmet,
        )
    )
    parts.append(
        create_hard_dome_panel(
            "Aero_Helmet_CrownStripe",
            center=(0.0, 0.009, hz + 0.040),
            rx=0.168, rz=0.192, ry_front=0.157, ry_back=0.188,
            thickness=0.0080, center_lat=0.0,
            hw_start=0.254, hw_mid=0.236, hw_end=0.182,
            phi_start=-1.05, phi_end=1.26,
            len_segs=18, wid_segs=4, mat=mats["SecondaryTrim"], col=col_helmet,
        )
    )

    # 4. Crisp beveled Wide Pale-Cyan Side Ribs hugging the crown & forehead panels down to the front brow edge!
    for side, suf in ((1.0, "L"), (-1.0, "R")):
        parts.append(
            create_hard_dome_panel(
                f"Aero_Helmet_SideRib_{suf}",
                center=(0.0, 0.009, hz + 0.040),
                rx=0.169, rz=0.193, ry_front=0.158, ry_back=0.189,
                thickness=0.0095, center_lat=side * 0.425,
                hw_start=0.105, hw_mid=0.100, hw_end=0.080,
                phi_start=-1.52, phi_end=1.18,
                len_segs=20, wid_segs=4, mat=mats["SuitStripe"], col=col_helmet,
            )
        )

    # 5. Sleek Chamfered Flat-Disc Dual-Tone Ear-Cups (hugging closer to helmet, clean engraved seam!)
    ear_rings = [
        {"z": -0.020, "rx": 0.072, "ry": 0.075, "se": 2.04},
        {"z": 0.000, "rx": 0.079, "ry": 0.082, "se": 2.04},
        {"z": 0.020, "rx": 0.073, "ry": 0.076, "se": 2.04},
        {"z": 0.026, "rx": 0.062, "ry": 0.064, "se": 2.02},
    ]
    disc_rings = [
        {"z": 0.012, "rx": 0.059, "ry": 0.061, "se": 2.02},
        {"z": 0.028, "rx": 0.059, "ry": 0.061, "se": 2.02},
        {"z": 0.032, "rx": 0.054, "ry": 0.056, "se": 2.02},
    ]
    for side, suf in ((1.0, "L"), (-1.0, "R")):
        ear_outer = create_loft_mesh(
            f"Aero_EarCap_{suf}", ear_rings, segments=40, mat=mats["SecondaryTrim"], col=col_helmet, subsurf=0
        )
        _add_bevel(ear_outer, width=0.0022, segments=2)
        ear_outer.location = (side * 0.146, 0.006, hz + 0.004)
        ear_outer.rotation_euler = (0.0, side * (math.pi / 2 + 0.10), 0.0)
        parts.append(ear_outer)

        ear_disc = create_loft_mesh(
            f"Aero_EarDisc_{suf}", disc_rings, segments=40, mat=mats["GlowCore"], col=col_helmet, subsurf=0
        )
        _add_bevel(ear_disc, width=0.0018, segments=2)
        ear_disc.location = ear_outer.location
        ear_disc.rotation_euler = ear_outer.rotation_euler
        parts.append(ear_disc)

        # Crisp edge-to-edge engraved dark seam across the flat crimson ear disc (cleanly inside bevel rim!)
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        seam = bpy.context.active_object
        seam.name = f"Aero_EarSeam_{suf}"
        seam.scale = (0.003, 0.098, 0.0042)
        rot_m = mathutils.Euler(ear_outer.rotation_euler, "XYZ").to_matrix()
        seam.location = mathutils.Vector(ear_outer.location) + rot_m @ mathutils.Vector((0.0, 0.0, 0.0315))
        seam.rotation_euler = (0.38, side * 0.10, 0.0)
        _assign_mat(seam, mats["UndersuitNavy"])
        link_to_col(seam, col_helmet)
        parts.append(seam)

    # 6. Razor-sharp dark navy hair blades sweeping BACK, UPWARD & SLIGHTLY OUTWARD (visible in 3/4 view!)
    spike_specs = [
        (1.0, "L1", 0.295, 0.018, 0.036, (0.088, 0.120, hz - 0.004), (-1.16, 0.56, 0.36)),
        (1.0, "L2", 0.220, 0.015, 0.026, (0.082, 0.124, hz - 0.032), (-1.34, 0.62, 0.30)),
        (-1.0, "R1", 0.295, 0.018, 0.036, (-0.088, 0.120, hz - 0.004), (-1.16, -0.56, -0.36)),
        (-1.0, "R2", 0.220, 0.015, 0.026, (-0.082, 0.124, hz - 0.032), (-1.34, -0.62, -0.30)),
        (0.0, "C", 0.175, 0.020, 0.018, (0.0, 0.144, hz - 0.022), (-1.24, 0.0, 0.0)),
    ]
    for _side, tag, length, rx0, ry0, loc, rot in spike_specs:
        s_rings = [
            {"z": 0.0, "rx": rx0, "ry": ry0, "se": 2.4},
            {"z": length * 0.35, "rx": rx0 * 0.72, "ry": ry0 * 0.70, "se": 2.4},
            {"z": length * 0.72, "rx": rx0 * 0.32, "ry": ry0 * 0.30, "se": 2.2},
            {"z": length, "rx": 0.0015, "ry": 0.0015, "se": 2.0},
        ]
        sp = create_loft_mesh(f"Aero_HairSpike_{tag}", s_rings, segments=10, mat=mats["UndersuitNavy"], col=col_helmet, subsurf=0)
        sp.location = loc
        sp.rotation_euler = rot
        parts.append(sp)

    return parts


def build_seamless_bodysuit_and_emblem(mats, col_body):
    """Builds a sleek, slender articulated MegaMan.EXE bodysuit (pelvis+torso + hip-ball thighs), flush stripes & chest Navi mark."""
    parts = {}

    # 1. Sleek slender athletic torso + neck + sculpted pelvis (clean subsurf loft, ~1.4k tris — zero heavy voxel bloat!)
    torso_rings = [
        {"z": 0.766, "rx": 0.056, "ry_f": 0.064, "ry_b": 0.068, "y_off": 0.004, "se": 2.04},
        {"z": 0.818, "rx": 0.118, "ry_f": 0.080, "ry_b": 0.094, "y_off": 0.004, "se": 2.08},
        {"z": 0.878, "rx": 0.116, "ry_f": 0.080, "ry_b": 0.090, "y_off": 0.002, "se": 2.06},
        {"z": 0.950, "rx": 0.094, "ry_f": 0.074, "ry_b": 0.072, "y_off": -0.008, "se": 2.04},
        {"z": 1.020, "rx": 0.100, "ry_f": 0.082, "ry_b": 0.076, "y_off": -0.010, "se": 2.04},
        {"z": 1.110, "rx": 0.124, "ry_f": 0.096, "ry_b": 0.086, "y_off": -0.010, "se": 2.06},
        {"z": 1.190, "rx": 0.138, "ry_f": 0.102, "ry_b": 0.092, "y_off": -0.008, "se": 2.08},
        {"z": 1.248, "rx": 0.120, "ry_f": 0.076, "ry_b": 0.080, "y_off": 0.0, "se": 2.04, "tilt_y": 0.012},
        {"z": 1.276, "rx": 0.052, "ry_f": 0.050, "ry_b": 0.054, "y_off": 0.002, "se": 2.02},
        {"z": 1.325, "rx": 0.042, "ry_f": 0.042, "ry_b": 0.046, "y_off": 0.002, "se": 2.02},
        {"z": 1.362, "rx": 0.042, "ry_f": 0.044, "ry_b": 0.046, "y_off": 0.0, "se": 2.02},
    ]
    torso_obj = create_loft_mesh("Aero_BodySuit", torso_rings, segments=32, mat=mats["UndersuitNavy"], col=col_body, subsurf=1)
    parts["torso"] = [torso_obj]

    # Articulated slender thighs with smooth hip-ball upper caps nested seamlessly inside pelvis + knee ball at bottom!
    for side, suf, key in ((1.0, "L", "thigh_pos"), (-1.0, "R", "thigh_neg")):
        thigh_rings = [
            {"z": 0.428, "rx": 0.042, "ry_f": 0.046, "ry_b": 0.044, "x_off": side * 0.126, "y_off": 0.002, "se": 2.02},
            {"z": 0.460, "rx": 0.047, "ry_f": 0.051, "ry_b": 0.049, "x_off": side * 0.124, "y_off": 0.002, "se": 2.04},
            {"z": 0.575, "rx": 0.053, "ry_f": 0.057, "ry_b": 0.055, "x_off": side * 0.110, "y_off": -0.001, "se": 2.05},
            {"z": 0.705, "rx": 0.062, "ry_f": 0.068, "ry_b": 0.072, "x_off": side * 0.092, "y_off": 0.002, "se": 2.06},
            {"z": 0.818, "rx": 0.068, "ry_f": 0.076, "ry_b": 0.084, "x_off": side * 0.069, "y_off": 0.004, "se": 2.06},
            {"z": 0.868, "rx": 0.054, "ry_f": 0.062, "ry_b": 0.066, "x_off": side * 0.056, "y_off": 0.003, "se": 2.04},
        ]
        th_obj = create_loft_mesh(f"Aero_Thigh_{suf}", thigh_rings, segments=26, mat=mats["UndersuitNavy"], col=col_body, subsurf=1)

        # Clean thigh outer aqua stripe (moves WITH thigh during runs/dashes!)
        th_stripe_rings = [
            {"z": 0.458, "rx": 0.005, "ry": 0.011, "x_off": side * 0.168, "y_off": 0.002, "se": 2.5},
            {"z": 0.625, "rx": 0.005, "ry": 0.013, "x_off": side * 0.158, "y_off": 0.000, "se": 2.5},
            {"z": 0.765, "rx": 0.006, "ry": 0.015, "x_off": side * 0.141, "y_off": 0.002, "se": 2.5},
            {"z": 0.825, "rx": 0.006, "ry": 0.018, "x_off": side * 0.130, "y_off": 0.002, "se": 2.5},
        ]
        th_st = create_loft_mesh(f"Aero_ThighStripe_{suf}", th_stripe_rings, segments=12, mat=mats["SuitStripe"], col=col_body, subsurf=1)
        parts[key] = [th_obj, th_st]

    # 2. Flush sculpted Aqua-Mint sweeping torso flank panels (bold hourglass wing meeting thigh stripe seamlessly!)
    for side, suf in ((1.0, "L"), (-1.0, "R")):
        stripe_rings = [
            {"z": 0.818, "rx": 0.006, "ry": 0.018, "x_off": side * 0.128, "y_off": 0.002, "se": 2.5},
            {"z": 0.860, "rx": 0.007, "ry": 0.024, "x_off": side * 0.118, "y_off": 0.000, "se": 2.5},
            {"z": 0.950, "rx": 0.008, "ry": 0.044, "x_off": side * 0.095, "y_off": -0.012, "se": 2.6},
            {"z": 1.045, "rx": 0.008, "ry": 0.056, "x_off": side * 0.104, "y_off": -0.018, "se": 2.6},
            {"z": 1.125, "rx": 0.007, "ry": 0.042, "x_off": side * 0.124, "y_off": -0.014, "se": 2.6},
            {"z": 1.182, "rx": 0.005, "ry": 0.014, "x_off": side * 0.136, "y_off": -0.008, "se": 2.5},
        ]
        parts["torso"].append(create_loft_mesh(f"Aero_SuitStripe_{suf}", stripe_rings, segments=14, mat=mats["SuitStripe"], col=col_body, subsurf=1))

    # 3. EXACT MegaMan.EXE Chest Navi Emblem (beveled flat gold bezel + recessed crimson core + solid dark hex + 3 channels!)
    emblem_loc = mathutils.Vector((0.0, -0.104, 1.150))
    bezel_rings = [
        {"z": -0.010, "rx": 0.062, "ry": 0.062, "se": 2.0},
        {"z": 0.012, "rx": 0.062, "ry": 0.062, "se": 2.0},
        {"z": 0.016, "rx": 0.056, "ry": 0.056, "se": 2.0},
        {"z": 0.012, "rx": 0.044, "ry": 0.044, "se": 2.0},
    ]
    bezel = create_loft_mesh("Aero_ChestEmblem_Bezel", bezel_rings, segments=40, cap_top=False, mat=mats["SecondaryTrim"], col=col_body, subsurf=0)
    _add_bevel(bezel, width=0.0018, segments=2)
    bezel.location = emblem_loc
    bezel.rotation_euler = (math.pi / 2 + 0.10, 0.0, 0.0)
    parts["torso"].append(bezel)

    core_rings = [
        {"z": -0.004, "rx": 0.046, "ry": 0.046, "se": 2.0},
        {"z": 0.012, "rx": 0.046, "ry": 0.046, "se": 2.0},
        {"z": 0.0145, "rx": 0.043, "ry": 0.043, "se": 2.0},
    ]
    core = create_loft_mesh("Aero_ChestEmblem_Core", core_rings, segments=36, mat=mats["GlowCore"], col=col_body, subsurf=0)
    core.location = emblem_loc
    core.rotation_euler = (math.pi / 2 + 0.10, 0.0, 0.0)
    parts["torso"].append(core)

    # Solid dark hexagonal center hub + 3 radiating black channels dividing the crimson emblem into 3 iconic sectors!
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=6, radius=0.0165, depth=0.006,
        location=(0.0, -0.116, 1.150), rotation=(math.pi / 2 + 0.10, 0.0, 0.0)
    )
    hex_hub = bpy.context.active_object
    hex_hub.name = "Aero_EmblemHex"
    _assign_mat(hex_hub, mats["UndersuitNavy"])
    link_to_col(hex_hub, col_body)
    parts["torso"].append(hex_hub)

    for idx, ang in enumerate((0.0, math.tau / 3.0, math.tau * 2.0 / 3.0)):
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        bar = bpy.context.active_object
        bar.name = f"Aero_EmblemLine_{idx}"
        bar.scale = (0.0046, 0.005, 0.036)
        bar.location = (math.sin(ang) * 0.029, -0.116, 1.150 + math.cos(ang) * 0.029)
        bar.rotation_euler = (0.10, ang, 0.0)
        _assign_mat(bar, mats["UndersuitNavy"])
        link_to_col(bar, col_body)
        parts["torso"].append(bar)

    # Crisp aqua inverted triangle directly beneath chest emblem
    tri_rings = [
        {"z": 1.050, "rx": 0.0018, "ry": 0.004, "y_off": -0.102, "se": 2.0},
        {"z": 1.094, "rx": 0.021, "ry": 0.005, "y_off": -0.105, "se": 2.5},
    ]
    parts["torso"].append(create_loft_mesh("Aero_ChestTriangle", tri_rings, segments=12, mat=mats["SuitStripe"], col=col_body, subsurf=0))

    return parts


def build_armor_hands_boots_backpack(mats, col_armor, col_pack):
    """Builds form-fitting gold shoulder plates, crisp beveled gauntlets & boots, true quad-SubD gloved fists, & jetpack."""
    parts = {
        "upper_arm_pos": [],
        "upper_arm_neg": [],
        "forearm_pos": [],
        "forearm_neg": [],
        "hand_pos": [],
        "hand_neg": [],
        "shin_pos": [],
        "shin_neg": [],
        "back_jetpack": [],
    }

    for side, suf, tag in ((1.0, "L", "pos"), (-1.0, "R", "neg")):
        sx = side * 0.160
        # 1. Smooth Continuous Form-Fitting Golden Shoulder Armor (tucked inner edge so arm raises cleanly in battle!)
        sh_rings = [
            {"z": 1.116, "rx": 0.044, "ry_f": 0.048, "ry_b": 0.046, "x_off": sx + side * 0.006, "y_off": -0.002, "se": 2.15},
            {"z": 1.174, "rx": 0.052, "ry_f": 0.056, "ry_b": 0.054, "x_off": sx + side * 0.002, "y_off": -0.004, "se": 2.15},
            {"z": 1.222, "rx": 0.054, "ry_f": 0.054, "ry_b": 0.050, "x_off": sx - side * 0.012, "y_off": -0.006, "se": 2.12},
            {"z": 1.244, "rx": 0.036, "ry_f": 0.034, "ry_b": 0.034, "x_off": sx - side * 0.036, "y_off": -0.012, "se": 2.06},
            {"z": 1.248, "rx": 0.018, "ry_f": 0.018, "ry_b": 0.018, "x_off": sx - side * 0.050, "y_off": -0.016, "se": 2.04},
        ]
        parts[f"upper_arm_{tag}"].append(
            create_loft_mesh(f"Aero_ShoulderCap_{suf}", sh_rings, segments=32, mat=mats["SecondaryTrim"], col=col_armor, subsurf=1, crease_rings=[0])
        )

        # 2. Sleek slim navy upper arm (with rounded elbow ball cap so elbow bends seamlessly!)
        ua_rings = [
            {"z": 0.962, "rx": 0.026, "ry": 0.028, "x_off": sx + side * 0.042, "se": 2.02},
            {"z": 0.985, "rx": 0.031, "ry": 0.033, "x_off": sx + side * 0.036, "se": 2.04},
            {"z": 1.075, "rx": 0.035, "ry": 0.038, "x_off": sx + side * 0.016, "se": 2.04},
            {"z": 1.165, "rx": 0.037, "ry": 0.039, "x_off": sx + side * 0.004, "se": 2.04},
        ]
        parts[f"upper_arm_{tag}"].append(
            create_loft_mesh(f"Aero_UpperArm_{suf}", ua_rings, segments=20, mat=mats["UndersuitNavy"], col=col_armor, subsurf=1)
        )

        # 3. RAZOR-CRISP Hard-Surface Beveled Forearm Gauntlet (clean smooth beveled wrist cuff around hand neck!)
        fx = sx + side * 0.044
        hx = fx + side * 0.012
        cuff_rings = [
            {"z": 0.788, "rx": 0.027, "ry_f": 0.030, "ry_b": 0.030, "x_off": hx, "se": 2.04},
            {"z": 0.790, "rx": 0.034, "ry_f": 0.037, "ry_b": 0.037, "x_off": hx, "se": 2.06},
            {"z": 0.875, "rx": 0.045, "ry_f": 0.048, "ry_b": 0.047, "x_off": fx + side * 0.005, "se": 2.10},
            {"z": 0.946, "rx": 0.052, "ry_f": 0.054, "ry_b": 0.053, "x_off": fx, "se": 2.10},
            # Razor-crisp 2-tier flat flared conical cuff (subsurf=0 + 48 segs + BEVEL!)
            {"z": 0.949, "rx": 0.060, "ry_f": 0.062, "ry_b": 0.061, "x_off": fx, "se": 2.10},
            {"z": 0.976, "rx": 0.062, "ry_f": 0.064, "ry_b": 0.063, "x_off": fx, "se": 2.10},
            {"z": 0.979, "rx": 0.056, "ry_f": 0.058, "ry_b": 0.057, "x_off": fx, "se": 2.10},
            {"z": 0.983, "rx": 0.064, "ry_f": 0.066, "ry_b": 0.065, "x_off": fx, "se": 2.10},
            {"z": 1.012, "rx": 0.066, "ry_f": 0.068, "ry_b": 0.067, "x_off": fx, "se": 2.10},
            {"z": 1.014, "rx": 0.036, "ry_f": 0.038, "ry_b": 0.038, "x_off": fx, "se": 2.04},
        ]
        gauntlet = create_loft_mesh(
            f"Aero_Gauntlet_{suf}", cuff_rings, segments=48, mat=mats["PrimaryArmor"], col=col_armor, subsurf=0
        )
        _add_bevel(gauntlet, width=0.0020, segments=2)
        parts[f"forearm_{tag}"].append(gauntlet)

        # Flush deep-indigo rectangular armor badge matching gauntlet cone slope cleanly!
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fx + side * 0.045, -0.023, 0.902))
        badge = bpy.context.active_object
        badge.name = f"Aero_GauntletBadge_{suf}"
        badge.scale = (0.007, 0.024, 0.044)
        badge.rotation_euler = (-0.06, side * 0.11, -side * 0.45)
        _assign_mat(badge, mats["PrimaryDeep"])
        link_to_col(badge, col_armor)
        _add_bevel(badge, width=0.0014, segments=2)
        parts[f"forearm_{tag}"].append(badge)

        # 4. PARALLEL-TRANSPORT ANATOMICAL SUBDIVISION GLOVED FIST!
        parts[f"hand_{tag}"].append(
            build_quad_subd_gloved_fist(
                f"Aero_Hand_{suf}", side, (hx, 0.0, 0.788), mats["PrimaryArmor"], col_armor
            )
        )

        # 5. RAZOR-CRISP Hard-Surface Beveled MegaMan.EXE Athletic Boots!
        bx = side * 0.130
        boot_rings = [
            {"z": 0.018, "rx": 0.064, "ry_f": 0.150, "ry_b": 0.068, "x_off": bx, "y_off": -0.026, "se": 2.25},
            {"z": 0.056, "rx": 0.062, "ry_f": 0.132, "ry_b": 0.064, "x_off": bx, "y_off": -0.020, "se": 2.18},
            {"z": 0.098, "rx": 0.049, "ry_f": 0.072, "ry_b": 0.052, "x_off": bx, "y_off": -0.006, "se": 2.08},
            {"z": 0.220, "rx": 0.054, "ry_f": 0.058, "ry_b": 0.058, "x_off": bx, "y_off": 0.0, "se": 2.06},
            {"z": 0.365, "rx": 0.064, "ry_f": 0.068, "ry_b": 0.066, "x_off": bx, "y_off": 0.0, "se": 2.08},
            {"z": 0.404, "rx": 0.068, "ry_f": 0.072, "ry_b": 0.070, "x_off": bx, "y_off": 0.0, "se": 2.08},
            # Razor-crisp 2-tier flat flared conical boot cuff (subsurf=0 + 48 segs + BEVEL!)
            {"z": 0.408, "rx": 0.080, "ry_f": 0.084, "ry_b": 0.082, "x_off": bx, "y_off": 0.0, "se": 2.10},
            {"z": 0.440, "rx": 0.084, "ry_f": 0.088, "ry_b": 0.086, "x_off": bx, "y_off": 0.0, "se": 2.10},
            {"z": 0.444, "rx": 0.076, "ry_f": 0.080, "ry_b": 0.078, "x_off": bx, "y_off": 0.0, "se": 2.10},
            {"z": 0.449, "rx": 0.088, "ry_f": 0.092, "ry_b": 0.090, "x_off": bx, "y_off": 0.0, "se": 2.10},
            {"z": 0.484, "rx": 0.092, "ry_f": 0.096, "ry_b": 0.094, "x_off": bx, "y_off": 0.0, "se": 2.10},
            {"z": 0.486, "rx": 0.049, "ry_f": 0.052, "ry_b": 0.052, "x_off": bx, "y_off": 0.0, "se": 2.04},
        ]
        boot = create_loft_mesh(
            f"Aero_Boot_{suf}", boot_rings, segments=48, mat=mats["PrimaryArmor"], col=col_armor, subsurf=0
        )
        _add_bevel(boot, width=0.0022, segments=2)
        parts[f"shin_{tag}"].append(boot)

        # Clean dark boot outsole sitting flat on Z = 0.000
        sole_rings = [
            {"z": 0.000, "rx": 0.064, "ry_f": 0.152, "ry_b": 0.068, "x_off": bx, "y_off": -0.026, "se": 2.28},
            {"z": 0.020, "rx": 0.066, "ry_f": 0.154, "ry_b": 0.070, "x_off": bx, "y_off": -0.026, "se": 2.28},
        ]
        sole = create_loft_mesh(f"Aero_BootSole_{suf}", sole_rings, segments=40, mat=mats["BootSole"], col=col_armor, subsurf=0)
        _add_bevel(sole, width=0.0018, segments=2)
        parts[f"shin_{tag}"].append(sole)

        # Flush deep-indigo rectangular shin armor badge on front of boot
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bx, -0.066, 0.345))
        sbadge = bpy.context.active_object
        sbadge.name = f"Aero_ShinBadge_{suf}"
        sbadge.scale = (0.032, 0.008, 0.052)
        sbadge.rotation_euler = (-0.06, 0.0, 0.0)
        _assign_mat(sbadge, mats["PrimaryDeep"])
        link_to_col(sbadge, col_armor)
        _add_bevel(sbadge, width=0.0014, segments=2)
        parts[f"shin_{tag}"].append(sbadge)

    # 6. Crisp Dual-Vent Battle Network Back Jetpack (crimson inner vents on BOTH top & bottom nozzles!)
    pack_core_rings = [
        {"z": 1.060, "rx": 0.066, "ry_f": 0.020, "ry_b": 0.042, "y_off": 0.095, "se": 2.18},
        {"z": 1.155, "rx": 0.082, "ry_f": 0.024, "ry_b": 0.048, "y_off": 0.098, "se": 2.18},
        {"z": 1.225, "rx": 0.060, "ry_f": 0.018, "ry_b": 0.032, "y_off": 0.094, "se": 2.12},
    ]
    parts["back_jetpack"].append(create_loft_mesh("Aero_Backpack_Core", pack_core_rings, segments=20, mat=mats["PrimaryDeep"], col=col_pack, subsurf=1))

    pod_rings = [
        {"z": -0.105, "rx": 0.030, "ry": 0.032, "se": 2.10},
        {"z": -0.035, "rx": 0.038, "ry": 0.040, "se": 2.10},
        {"z": 0.075, "rx": 0.034, "ry": 0.036, "se": 2.10},
        {"z": 0.125, "rx": 0.026, "ry": 0.028, "se": 2.06},
    ]
    for side, suf in ((1.0, "L"), (-1.0, "R")):
        pod = create_loft_mesh(f"Aero_JetPod_{suf}", pod_rings, segments=22, mat=mats["PrimaryArmor"], col=col_pack, subsurf=1, crease_rings=[0, 3])
        pod.location = (side * 0.072, 0.128, 1.168)
        pod.rotation_euler = (-0.22, -side * 0.24, 0.0)
        parts["back_jetpack"].append(pod)

        # Glowing crimson lower nozzle & top intake core!
        for tag_v, off_z, rad in (("Bot", -0.106, 0.020), ("Top", 0.124, 0.017)):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=rad)
            noz = bpy.context.active_object
            noz.name = f"Aero_JetVent_{suf}_{tag_v}"
            rot_m = mathutils.Euler(pod.rotation_euler, "XYZ").to_matrix()
            noz.location = mathutils.Vector(pod.location) + rot_m @ mathutils.Vector((0.0, 0.0, off_z))
            _set_smooth(noz)
            _assign_mat(noz, mats["GlowCore"])
            link_to_col(noz, col_pack)
            parts["back_jetpack"].append(noz)

    return parts


def build_humanoid_armature(col_rig):
    arm_data = bpy.data.armatures.new("Aero_Armature")
    arm_obj = bpy.data.objects.new("Aero_Armature", arm_data)
    link_to_col(arm_obj, col_rig)
    arm_obj.show_in_front = False

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent=None, connect=False):
        b = eb.new(name)
        b.head = head
        b.tail = tail
        if parent:
            b.parent = parent
            b.use_connect = connect
        return b

    root = add_bone("Root", (0, 0, 0.0), (0, 0, 0.20))
    pelvis = add_bone("Pelvis", (0, 0, 0.84), (0, 0, 0.96), root)
    spine = add_bone("Spine", (0, 0, 0.96), (0, 0, 1.12), pelvis, True)
    chest = add_bone("Chest", (0, 0, 1.12), (0, 0, 1.26), spine, True)
    neck = add_bone("Neck", (0, 0, 1.26), (0, 0, 1.35), chest, True)
    add_bone("Head", (0, 0, 1.35), (0, 0, 1.64), neck, True)

    for side, suf in ((1.0, "L"), (-1.0, "R")):
        sh = add_bone(f"Shoulder.{suf}", (side * 0.05, 0, 1.21), (side * 0.160, 0, 1.20), chest)
        ua = add_bone(f"UpperArm.{suf}", (side * 0.160, 0, 1.20), (side * 0.202, 0, 0.99), sh, True)
        fa = add_bone(f"Forearm.{suf}", (side * 0.202, 0, 0.99), (side * 0.214, 0, 0.78), ua, True)
        add_bone(f"Hand.{suf}", (side * 0.214, 0, 0.78), (side * 0.216, 0, 0.70), fa, True)

        th = add_bone(f"Thigh.{suf}", (side * 0.082, 0, 0.84), (side * 0.128, 0, 0.47), pelvis)
        shn = add_bone(f"Shin.{suf}", (side * 0.128, 0, 0.47), (side * 0.130, 0, 0.09), th, True)
        add_bone(f"Foot.{suf}", (side * 0.130, 0, 0.09), (side * 0.130, -0.14, 0.02), shn, True)

    bpy.ops.object.mode_set(mode="OBJECT")
    arm_obj.hide_set(True)
    return arm_obj


def setup_studio_lighting_and_viewport(col_lights):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    world = scene.world or bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.048, 0.050, 0.056, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    def add_area_light(name, loc, target, energy, color, size_x, size_y):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.color = color
        ldata.shape = "RECTANGLE"
        ldata.size = size_x
        ldata.size_y = size_y
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = loc
        direction = mathutils.Vector(target) - mathutils.Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        link_to_col(lobj, col_lights)
        return lobj

    add_area_light("Studio_Key", (-1.8, -2.4, 2.6), (0.0, 0.0, 1.15), 255.0, (1.0, 0.98, 0.94), 1.8, 2.2)
    add_area_light("Studio_Fill", (2.3, -2.1, 1.7), (0.0, 0.0, 1.05), 115.0, (1.0, 0.94, 0.88), 2.2, 2.4)
    add_area_light("Studio_Rim", (1.4, 2.2, 2.4), (0.0, 0.0, 1.25), 185.0, (0.80, 0.92, 1.0), 1.4, 1.8)

    # Iconic circular beveled statue pedestal with golden rim ticks (exact match to RenderHub!)
    ped_rings = [
        {"z": -0.060, "rx": 0.44, "ry": 0.44, "se": 2.0},
        {"z": -0.008, "rx": 0.39, "ry": 0.39, "se": 2.0},
        {"z": 0.000, "rx": 0.37, "ry": 0.37, "se": 2.0},
    ]
    ped_mat = make_pbr_material("StudioPedestal", "#13294B", metallic=0.25, roughness=0.52, specular=0.24)
    tick_mat = make_pbr_material("PedestalTick", "#FFD400", metallic=0.30, roughness=0.40, specular=0.32)
    create_loft_mesh("Studio_Pedestal", ped_rings, segments=48, mat=ped_mat, col=col_lights, subsurf=0)

    for i in range(16):
        ang = (i / 16.0) * math.tau
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        tick = bpy.context.active_object
        tick.name = f"Pedestal_Tick_{i}"
        tick.scale = (0.032, 0.012, 0.016)
        tick.location = (math.sin(ang) * 0.415, -math.cos(ang) * 0.415, -0.032)
        tick.rotation_euler = (-0.42, 0.0, ang)
        _assign_mat(tick, tick_mat)
        link_to_col(tick, col_lights)

    wm = bpy.context.window_manager
    if wm:
        for window in wm.windows:
            if not window.screen:
                continue
            for area in window.screen.areas:
                if area.type == "VIEW_3D":
                    space = area.spaces.active
                    space.shading.type = "MATERIAL"
                    space.shading.use_scene_lights = True
                    space.shading.use_scene_world = True
                    space.overlay.show_extras = False
                    space.overlay.show_bones = False
                    space.overlay.show_relationship_lines = False
                    r3d = space.region_3d
                    if r3d:
                        r3d.view_location = mathutils.Vector((0.0, 0.0, 0.90))
                        r3d.view_distance = 2.65
                        r3d.view_rotation = mathutils.Euler((math.radians(78), 0.0, math.radians(-22)), "XYZ").to_quaternion()


def export_articulated_game_glb(limb_groups, glb_path):
    """Creates a clean 14-node articulated, per-limb-merged, pivot-aligned GLB for Flutter Scene!

    Each limb group is duplicated, modifiers applied, joined into ONE multi-material mesh
    (preserving PrimaryArmor, SecondaryTrim, SuitStripe, GlowCore, FaceSkin, EyeMaterial, etc.),
    and its origin shifted to its exact anatomical joint pivot!
    Temp export objects are removed afterward so the editable .blend stays untouched.
    """
    tmp_col = make_collection("_TMP_GLB_EXPORT")
    created = []
    deps = bpy.context.evaluated_depsgraph_get()

    for part_name, pivot_bl, src_objs in limb_groups:
        clones = []
        for src in src_objs:
            ev = src.evaluated_get(deps)
            me = bpy.data.meshes.new_from_object(ev)
            dup = bpy.data.objects.new(f"_exp_{src.name}", me)
            dup.matrix_world = src.matrix_world.copy()
            tmp_col.objects.link(dup)
            clones.append(dup)

        bpy.ops.object.select_all(action="DESELECT")
        for c in clones:
            c.select_set(True)
        bpy.context.view_layer.objects.active = clones[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(clones) > 1:
            bpy.ops.object.join()

        merged = bpy.context.active_object
        merged.name = part_name
        merged.data.name = f"{part_name}_Mesh"

        # Shift mesh vertices so object origin sits at exact anatomical joint pivot `pivot_bl`!
        px, py, pz = pivot_bl
        shift = mathutils.Matrix.Translation((-px, -py, -pz))
        merged.data.transform(shift)
        merged.location = (px, py, pz)
        created.append(merged)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in created:
        obj.select_set(True)

    os.makedirs(os.path.dirname(glb_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
    )

    # Clean up temporary export objects & collection
    for obj in created:
        me = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if me.users == 0:
            bpy.data.meshes.remove(me)
    bpy.data.collections.remove(tmp_col)
    bpy.ops.object.select_all(action="DESELECT")
    print(f"Exported articulated 14-limb game GLB: {glb_path} ({os.path.getsize(glb_path)} bytes)")


def main():
    reset_scene()
    col_body = make_collection("01_Body_Suit")
    col_head = make_collection("02_Head_Face")
    col_helmet = make_collection("03_Helmet")
    col_armor = make_collection("04_Armor_Gauntlets_Boots")
    col_pack = make_collection("05_Back_Jetpack")
    col_rig = make_collection("06_Rig_Armature")
    col_lights = make_collection("07_Studio_Lights")

    mats = create_materials()
    body_parts = build_seamless_bodysuit_and_emblem(mats, col_body)
    head_obj, eye_objs = build_head_and_face(mats, col_head)
    helmet_parts = build_helmet(mats, col_helmet)
    armor_parts = build_armor_hands_boots_backpack(mats, col_armor, col_pack)
    build_humanoid_armature(col_rig)
    setup_studio_lighting_and_viewport(col_lights)

    # Export clean articulated 14-limb game GLB with exact anatomical joint pivots!
    limb_groups = [
        ("Part_Torso", (0.0, 0.0, 0.84), body_parts["torso"]),
        ("Part_HeadFace", (0.0, 0.0, 1.32), [head_obj] + eye_objs),
        ("Part_Helmet", (0.0, 0.0, 1.32), helmet_parts),
        ("Part_UpperArm_PosX", (0.160, 0.0, 1.20), armor_parts["upper_arm_pos"]),
        ("Part_UpperArm_NegX", (-0.160, 0.0, 1.20), armor_parts["upper_arm_neg"]),
        ("Part_Forearm_PosX", (0.204, 0.0, 0.99), armor_parts["forearm_pos"]),
        ("Part_Forearm_NegX", (-0.204, 0.0, 0.99), armor_parts["forearm_neg"]),
        ("Part_Hand_PosX", (0.216, 0.0, 0.788), armor_parts["hand_pos"]),
        ("Part_Hand_NegX", (-0.216, 0.0, 0.788), armor_parts["hand_neg"]),
        ("Part_Thigh_PosX", (0.082, 0.0, 0.82), body_parts["thigh_pos"]),
        ("Part_Thigh_NegX", (-0.082, 0.0, 0.82), body_parts["thigh_neg"]),
        ("Part_ShinBoot_PosX", (0.128, 0.0, 0.47), armor_parts["shin_pos"]),
        ("Part_ShinBoot_NegX", (-0.128, 0.0, 0.47), armor_parts["shin_neg"]),
        ("Part_BackJetpack", (0.0, 0.09, 1.15), armor_parts["back_jetpack"]),
    ]
    glb_path = os.path.join(PROJECT_ROOT, "assets", "models", "aero_netnavi.glb")
    export_articulated_game_glb(limb_groups, glb_path)

    blend_path = os.path.join(PROJECT_ROOT, "blender", "aero_netnavi.blend")
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Built master-grade Aero.EXE live in Blender and saved {blend_path}!")


main()
