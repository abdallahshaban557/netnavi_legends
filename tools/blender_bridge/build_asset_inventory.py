"""NetNavi Legends 3D — Complete Categorized Asset Inventory Showroom for Blender 5.3.1.

Builds a clean, museum-grade 3D showroom (`blender/netnavi_asset_inventory.blend`)
containing EVERY 3D component, character variant, helmet, back module, arm weapon,
projectile, elemental chip VFX, and battle stage in the game — organized into
clean Outliner Collections with 3D labels so every piece can be inspected,
soloed, edited, or exported individually.

Categories (Outliner Collections):
  01_Characters             - Aero.EXE, Crimson.EXE, Phantom.EXE + Exploded 14-Limb Base
  02_Helmets_and_Crests     - All 5 HelmetStyles (Aero Fin, Blade Crest, Cyber Visor, Valkyrie, Stealth Cowl)
  03_Back_Modules           - All 5 BackModuleStyles (Streamlined, Jet Thrusters, Holo Wings, Data Halo, Aegis Mantle)
  04_Arm_Weapons            - Mega Buster, Cannon, HiCannon, Cyber Sword, Laser Emitter
  05_Projectiles_and_Ammo   - Buster Shot, Charged Buster, Cannon Shell, HiCannon Shell, AirHoc, CrackerBomb, Slash Crescent, NeoLaser Beam, AreaGrab Spear
  06_Elemental_and_VFX      - FireTower, AquaWave, LightningBolt, WoodTornado, Meteor, Barrier Dome, Deletion Bubbles, Tile Impact Flare
  07_Arena_and_Stages       - Cyber Studio Pedestal + Full 6x3 Cyber Battle Arena Grid (Blue/Red/Cracked/Warning)
  08_Showroom_Lights_Labels - Studio 3-point lighting, matte showroom floor, and crisp 3D labels
"""

import math
import os
import bmesh
import bpy
import mathutils

PROJECT_ROOT = "/Users/abdallahshaban/dev/github/netnavi_legends"
MODELS_DIR = os.path.join(PROJECT_ROOT, "assets", "models")
GLB_PATH = os.path.join(MODELS_DIR, "aero_netnavi.glb")
INVENTORY_BLEND_PATH = os.path.join(PROJECT_ROOT, "blender", "netnavi_asset_inventory.blend")


# =============================================================================
# 1. SCENE RESET, COLLECTIONS & MATERIAL HELPERS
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
        bpy.data.curves,
    ):
        for item in list(block):
            if item.users == 0:
                block.remove(item)

    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)


def make_collection(name: str, parent=None):
    col = bpy.data.collections.new(name)
    if parent is None:
        bpy.context.scene.collection.children.link(col)
    else:
        parent.children.link(col)
    return col


def link_to_col(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def _srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _hex(hex_str: str, alpha: float = 1.0):
    h = hex_str.lstrip("#")
    return tuple(_srgb_to_linear(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (alpha,)


def make_mat(
    name: str,
    color_hex: str,
    metallic: float = 0.08,
    roughness: float = 0.44,
    specular: float = 0.28,
    emission_hex: str = None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = _hex(color_hex)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.0
    if emission_hex and emission_strength > 0:
        bsdf.inputs["Emission Color"].default_value = _hex(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else "HASHED"
    return mat


def create_palette():
    return {
        # Shared armor & hardware materials (matte-satin studio look)
        "cobalt": make_mat("Inv_CobaltArmor", "#1564DC", metallic=0.06, roughness=0.44, specular=0.30),
        "cobalt_deep": make_mat("Inv_CobaltDeep", "#142488", metallic=0.12, roughness=0.44, specular=0.26),
        "crimson": make_mat("Inv_CrimsonArmor", "#E5243B", metallic=0.08, roughness=0.42, specular=0.30),
        "crimson_deep": make_mat("Inv_CrimsonDeep", "#7B1020", metallic=0.12, roughness=0.44, specular=0.26),
        "violet": make_mat("Inv_VioletArmor", "#6C4CE6", metallic=0.08, roughness=0.42, specular=0.30),
        "violet_deep": make_mat("Inv_VioletDeep", "#352078", metallic=0.12, roughness=0.44, specular=0.26),
        "gold": make_mat("Inv_GoldTrim", "#FFE000", metallic=0.14, roughness=0.34, specular=0.38, emission_hex="#FFD400", emission_strength=0.08),
        "silver": make_mat("Inv_ChromeSilver", "#E4EBF5", metallic=0.45, roughness=0.26, specular=0.45),
        "pearl": make_mat("Inv_PearlWhite", "#F2F7FF", metallic=0.14, roughness=0.32, specular=0.36),
        "titanium": make_mat("Inv_BrushedTitanium", "#CBD8E8", metallic=0.82, roughness=0.24, specular=0.45),
        "navy": make_mat("Inv_UndersuitNavy", "#121030", metallic=0.0, roughness=0.86, specular=0.10),
        "gunmetal": make_mat("Inv_Gunmetal", "#252D40", metallic=0.76, roughness=0.28, specular=0.40),
        "sole": make_mat("Inv_BootSole", "#0C1022", metallic=0.0, roughness=0.88, specular=0.08),
        # Luminous trims & VFX materials
        "aqua": make_mat("Inv_AquaTrim", "#4EE8D4", metallic=0.02, roughness=0.48, emission_hex="#34D8C4", emission_strength=0.16),
        "cyan_glow": make_mat("Inv_CyanGlow", "#00E5FF", metallic=0.0, roughness=0.18, emission_hex="#00E5FF", emission_strength=2.2),
        "cyan_aura": make_mat("Inv_CyanAura", "#00E5FF", metallic=0.0, roughness=0.16, emission_hex="#00E5FF", emission_strength=1.4, alpha=0.42),
        "mint_glow": make_mat("Inv_MintGlow", "#00F5B8", metallic=0.0, roughness=0.18, emission_hex="#00F5B8", emission_strength=1.8),
        "mint_aura": make_mat("Inv_MintAura", "#00F5B8", metallic=0.0, roughness=0.16, emission_hex="#00F5B8", emission_strength=1.2, alpha=0.46),
        "red_core": make_mat("Inv_RubyCore", "#D61A14", metallic=0.04, roughness=0.40, emission_hex="#D61A14", emission_strength=0.18),
        "gold_glow": make_mat("Inv_GoldGlow", "#FFD426", metallic=0.0, roughness=0.18, emission_hex="#FFD426", emission_strength=2.0),
        "orange_glow": make_mat("Inv_OrangeGlow", "#FF7B00", metallic=0.0, roughness=0.18, emission_hex="#FF6D00", emission_strength=2.4),
        "orange_aura": make_mat("Inv_OrangeAura", "#FF5500", metallic=0.0, roughness=0.20, emission_hex="#FF4400", emission_strength=1.6, alpha=0.52),
        "magenta_glow": make_mat("Inv_MagentaGlow", "#E040FB", metallic=0.0, roughness=0.18, emission_hex="#E040FB", emission_strength=2.2),
        "magenta_aura": make_mat("Inv_MagentaAura", "#E040FB", metallic=0.0, roughness=0.16, emission_hex="#E040FB", emission_strength=1.4, alpha=0.38),
        "white_hot": make_mat("Inv_WhiteHot", "#FFFFFF", metallic=0.0, roughness=0.08, emission_hex="#FFFFFF", emission_strength=3.4),
        "water_outer": make_mat("Inv_WaterOuter", "#18C8FF", metallic=0.02, roughness=0.14, emission_hex="#00B8F0", emission_strength=0.8, alpha=0.62),
        "water_deep": make_mat("Inv_WaterDeep", "#0848A8", metallic=0.04, roughness=0.24, emission_hex="#0C60D8", emission_strength=0.35),
        "foam": make_mat("Inv_SeaFoam", "#F4FCFF", metallic=0.0, roughness=0.36, emission_hex="#D8F8FF", emission_strength=0.55),
        "yellow_elec": make_mat("Inv_ElecYellow", "#FFEE30", metallic=0.0, roughness=0.14, emission_hex="#FFE600", emission_strength=2.6, alpha=0.68),
        "tornado_outer": make_mat("Inv_TornadoOuter", "#18D878", metallic=0.0, roughness=0.22, emission_hex="#10C868", emission_strength=1.2, alpha=0.44),
        "tornado_inner": make_mat("Inv_TornadoInner", "#A8FFCC", metallic=0.0, roughness=0.18, emission_hex="#70FFB0", emission_strength=1.6, alpha=0.68),
        "leaf_lime": make_mat("Inv_LeafLime", "#76FF03", metallic=0.0, roughness=0.34, emission_hex="#64DD17", emission_strength=0.5),
        "leaf_emerald": make_mat("Inv_LeafEmerald", "#00C853", metallic=0.0, roughness=0.36, emission_hex="#00B248", emission_strength=0.35),
        "meteor_rock": make_mat("Inv_MeteorRock", "#1E1B3A", metallic=0.18, roughness=0.62, emission_hex="#5A1C3A", emission_strength=0.25),
        "cape_red": make_mat("Inv_CapeRed", "#D42034", metallic=0.02, roughness=0.84, specular=0.12),
        "plinth": make_mat("Inv_PlinthDark", "#12223C", metallic=0.24, roughness=0.52, specular=0.26),
        "plinth_trim": make_mat("Inv_PlinthTrim", "#1D4678", metallic=0.32, roughness=0.40, emission_hex="#00B8E6", emission_strength=0.25),
        "label_text": make_mat("Inv_LabelText", "#E8F6FF", metallic=0.0, roughness=0.40, emission_hex="#9CEEFF", emission_strength=0.65),
        "header_text": make_mat("Inv_HeaderText", "#FFE040", metallic=0.0, roughness=0.35, emission_hex="#FFD000", emission_strength=0.95),
        "panel_blue": make_mat("Inv_PanelBlue", "#14428C", metallic=0.22, roughness=0.38, emission_hex="#0078D4", emission_strength=0.14),
        "panel_red": make_mat("Inv_PanelRed", "#8C182A", metallic=0.22, roughness=0.38, emission_hex="#D41434", emission_strength=0.14),
        "panel_warn": make_mat("Inv_PanelWarn", "#C89808", metallic=0.20, roughness=0.35, emission_hex="#FFB800", emission_strength=0.55),
        "panel_crack": make_mat("Inv_PanelCrack", "#2B3248", metallic=0.15, roughness=0.68),
        "arena_frame": make_mat("Inv_ArenaFrame", "#0D1A30", metallic=0.38, roughness=0.42),
        "floor_matte": make_mat("Inv_ShowroomFloor", "#111520", metallic=0.08, roughness=0.78, specular=0.14),
    }


# =============================================================================
# 2. GEOMETRY PRIMITIVE & LOFT HELPERS
# =============================================================================

def _smooth(obj):
    if obj.type == "MESH" and obj.data:
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
        obj.data.update()


def _mat(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def _bevel(obj, width=0.004, segments=2):
    m = obj.modifiers.new("Bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(32.0)
    return m


def _subsurf(obj, levels=1):
    m = obj.modifiers.new("Subsurf", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    return m


def make_empty(name, loc, col, parent=None):
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = "PLAIN_AXES"
    e.empty_display_size = 0.08
    e.location = loc
    link_to_col(e, col)
    if parent:
        e.parent = parent
    return e


def add_label(text, loc, col, size=0.16, mat=None, rot_x=0.0, align_x="CENTER"):
    """Crisp architectural floor-mounted 3D showroom typography (never clips behind taller props!)."""
    curve = bpy.data.curves.new(name=f"Txt_{text[:20]}", type="FONT")
    curve.body = text
    curve.size = size
    curve.align_x = align_x
    curve.align_y = "CENTER"
    curve.extrude = size * 0.03
    obj = bpy.data.objects.new(f"Label_{text[:24]}", curve)
    obj.location = (loc[0], loc[1], 0.008)
    obj.rotation_euler = (rot_x, 0.0, 0.0)
    if mat:
        obj.data.materials.append(mat)
    obj.hide_select = True
    link_to_col(obj, col)
    return obj


def add_plinth(name, loc, radius, height, mats, col, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=36, radius=radius, depth=height, location=(loc[0], loc[1], height * 0.5))
    base = bpy.context.active_object
    base.name = f"{name}_Plinth"
    _smooth(base)
    _bevel(base, width=0.008, segments=2)
    _mat(base, mats["plinth"])
    link_to_col(base, col)
    if parent:
        base.parent = parent

    bpy.ops.mesh.primitive_torus_add(
        major_radius=radius * 0.94, minor_radius=0.008, major_segments=36, minor_segments=10,
        location=(loc[0], loc[1], height + 0.003),
    )
    ring = bpy.context.active_object
    ring.name = f"{name}_Ring"
    _smooth(ring)
    _mat(ring, mats["plinth_trim"])
    link_to_col(ring, col)
    if parent:
        ring.parent = parent
    return base


def create_loft(name, rings, segments=28, mat=None, col=None, parent=None, cap_bottom=True, cap_top=True, subsurf=0, bevel=0.0):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bm = bmesh.new()
    rows = []
    for r in rings:
        z = r["z"]
        rx = r["rx"]
        ry = r.get("ry", rx)
        xo = r.get("x", 0.0)
        yo = r.get("y", 0.0)
        se = r.get("se", 2.04)
        row = []
        for i in range(segments):
            th = (i / segments) * math.tau
            st, ct = math.sin(th), math.cos(th)
            sx = math.copysign(abs(st) ** (2.0 / se), st)
            sy = math.copysign(abs(ct) ** (2.0 / se), ct)
            row.append(bm.verts.new((xo + sx * rx, yo - sy * ry, z)))
        rows.append(row)
    for ri in range(len(rows) - 1):
        r0, r1 = rows[ri], rows[ri + 1]
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    if cap_bottom and rows:
        c = bm.verts.new(sum((v.co for v in rows[0]), mathutils.Vector()) / segments)
        for i in range(segments):
            bm.faces.new((rows[0][(i + 1) % segments], rows[0][i], c))
    if cap_top and rows:
        c = bm.verts.new(sum((v.co for v in rows[-1]), mathutils.Vector()) / segments)
        for i in range(segments):
            bm.faces.new((rows[-1][i], rows[-1][(i + 1) % segments], c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    _smooth(obj)
    if mat:
        _mat(obj, mat)
    if col:
        link_to_col(obj, col)
    if parent:
        obj.parent = parent
    if bevel > 0:
        _bevel(obj, width=bevel, segments=2)
    if subsurf > 0:
        _subsurf(obj, subsurf)
    return obj


def add_blade(name, length, root_w, tip_w, thick, sweep_y, loc, rot, mat, col, parent=None):
    """Crisp diamond-section swept anime blade/fin along +Z."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bm = bmesh.new()
    segs = 8
    rings = []
    for i in range(segs + 1):
        t = i / segs
        w = root_w * (1.0 - t) + tip_w * t
        th = thick * (1.0 - 0.72 * t)
        sy = sweep_y * (t ** 1.35)
        z = length * t
        rings.append([
            bm.verts.new((0.0, sy - w * 0.5, z)),
            bm.verts.new((th * 0.5, sy, z)),
            bm.verts.new((0.0, sy + w * 0.5, z)),
            bm.verts.new((-th * 0.5, sy, z)),
        ])
    for i in range(segs):
        a, b = rings[i], rings[i + 1]
        for k in range(4):
            nk = (k + 1) % 4
            bm.faces.new((a[k], a[nk], b[nk], b[k]))
    bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0]))
    tip_v = bm.verts.new((0.0, sweep_y, length + 0.012))
    for k in range(4):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % 4], tip_v))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = rot
    _smooth(obj)
    _mat(obj, mat)
    link_to_col(obj, col)
    if parent:
        obj.parent = parent
    return obj


def add_curved_band(name, rx, ry, height, thick, arc, loc, rot, mat, col, parent=None, segs=18):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bm = bmesh.new()
    outer_b, outer_t, inner_b, inner_t = [], [], [], []
    for i in range(segs + 1):
        u = i / segs
        a = (-0.5 + u) * arc
        sa, ca = math.sin(a), math.cos(a)
        outer_b.append(bm.verts.new((sa * rx, -ca * ry, -height * 0.5)))
        outer_t.append(bm.verts.new((sa * rx, -ca * ry, height * 0.5)))
        inner_b.append(bm.verts.new((sa * (rx - thick), -ca * (ry - thick), -height * 0.5)))
        inner_t.append(bm.verts.new((sa * (rx - thick), -ca * (ry - thick), height * 0.5)))
    for i in range(segs):
        bm.faces.new((outer_b[i], outer_b[i + 1], outer_t[i + 1], outer_t[i]))
        bm.faces.new((inner_b[i + 1], inner_b[i], inner_t[i], inner_t[i + 1]))
        bm.faces.new((outer_t[i], outer_t[i + 1], inner_t[i + 1], inner_t[i]))
        bm.faces.new((inner_b[i], inner_b[i + 1], outer_b[i + 1], outer_b[i]))
    bm.faces.new((inner_b[0], outer_b[0], outer_t[0], inner_t[0]))
    bm.faces.new((outer_b[-1], inner_b[-1], inner_t[-1], outer_t[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = rot
    _smooth(obj)
    _bevel(obj, width=0.002, segments=2)
    _mat(obj, mat)
    link_to_col(obj, col)
    if parent:
        obj.parent = parent
    return obj


def add_box(name, loc, scale, mat, col, parent=None, rot=(0, 0, 0), bevel=0.003):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    _mat(o, mat)
    if bevel > 0:
        _bevel(o, width=bevel, segments=2)
    link_to_col(o, col)
    if parent:
        o.parent = parent
    return o


def add_sphere(name, loc, radius, mat, col, parent=None, scale=(1, 1, 1), segs=18, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    _smooth(o)
    _mat(o, mat)
    link_to_col(o, col)
    if parent:
        o.parent = parent
    return o


def add_cyl(name, loc, radius, depth, mat, col, parent=None, rot=(0, 0, 0), verts=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    _smooth(o)
    _mat(o, mat)
    link_to_col(o, col)
    if parent:
        o.parent = parent
    return o


def add_torus(name, loc, major_r, minor_r, mat, col, parent=None, rot=(0, 0, 0), maj_s=28, min_s=10):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r, minor_radius=minor_r, major_segments=maj_s, minor_segments=min_s,
        location=loc, rotation=rot,
    )
    o = bpy.context.active_object
    o.name = name
    _smooth(o)
    _mat(o, mat)
    link_to_col(o, col)
    if parent:
        o.parent = parent
    return o


# =============================================================================
# 3. IMPORT MASTER BLENDER GLB TEMPLATE FOR CHARACTERS, HELMETS & BACKPACK
# =============================================================================

def load_glb_templates(tmp_col):
    """Imports our exact 14-limb `assets/models/aero_netnavi.glb` and indexes parts by name."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=GLB_PATH)
    after = set(bpy.data.objects) - before
    parts = {}
    for obj in list(after):
        if obj.type == "MESH" and obj.name.startswith("Part_"):
            # Clear glTF root parenting so world transform is baked cleanly
            mw = obj.matrix_world.copy()
            obj.parent = None
            obj.matrix_world = mw
            # Normalize Blender name without .001 suffix if any
            clean_key = obj.name.split(".")[0]
            parts[clean_key] = obj
            link_to_col(obj, tmp_col)
        else:
            bpy.data.objects.remove(obj, do_unlink=True)
    return parts


def clone_glb_part(templates, part_key, name, col, parent=None, mat_map=None, keep_loc=True):
    src = templates[part_key]
    obj = src.copy()
    obj.data = src.data.copy()
    obj.name = name
    if not keep_loc:
        obj.location = (0.0, 0.0, 0.0)
    if mat_map:
        for i, m in enumerate(obj.data.materials):
            if not m:
                continue
            for prefix, replacement in mat_map.items():
                if m.name.startswith(prefix):
                    obj.data.materials[i] = replacement
                    break
    link_to_col(obj, col)
    if parent:
        obj.parent = parent
    return obj


# =============================================================================
# 4. HELMET STYLE CRESTS & BACK MODULES (SHARED BETWEEN CHARACTERS & SHOWROOM!)
# =============================================================================

def attach_helmet_crest(style, parent, mats, col, head_z=1.408, accent_mat=None, sec_mat=None, deep_mat=None):
    accent_mat = accent_mat or mats["cyan_glow"]
    sec_mat = sec_mat or mats["gold"]
    deep_mat = deep_mat or mats["cobalt_deep"]

    if style == "blade_crest":
        for side in (-1.0, 1.0):
            add_blade(
                f"Crest_VFin_{'L' if side > 0 else 'R'}", 0.22, 0.044, 0.010, 0.016, 0.05,
                (side * 0.018, -0.155, head_z + 0.095), (0.24, side * 0.66, side * 0.22),
                mats["pearl"], col, parent=parent,
            )
        add_sphere("Crest_Gem", (0.0, -0.165, head_z + 0.088), 0.022, accent_mat, col, parent=parent, scale=(0.85, 0.55, 1.15))

    elif style == "cyber_visor":
        for side in (-1.0, 1.0):
            add_blade(
                f"Visor_Ant_{'L' if side > 0 else 'R'}", 0.17, 0.048, 0.012, 0.016, 0.09,
                (side * 0.072, -0.016, head_z + 0.172), (0.92, side * 0.18, 0.0),
                sec_mat, col, parent=parent,
            )
        add_curved_band(
            "Visor_ChinMask", 0.124, 0.132, 0.044, 0.012, math.pi * 0.54,
            (0.0, -0.012, head_z - 0.074), (0.0, 0.0, 0.0), deep_mat, col, parent=parent,
        )

    elif style == "valkyrie":
        for side in (-1.0, 1.0):
            add_blade(
                f"Valkyrie_Wing_{'L' if side > 0 else 'R'}", 0.24, 0.068, 0.014, 0.016, 0.08,
                (side * 0.176, 0.008, head_z + 0.036), (0.30, side * 0.48, side * 0.18),
                accent_mat, col, parent=parent,
            )
        add_curved_band(
            "Valkyrie_Diadem", 0.168, 0.164, 0.030, 0.011, math.pi * 0.54,
            (0.0, -0.004, head_z + 0.096), (0.0, 0.0, 0.0), mats["pearl"], col, parent=parent,
        )

    elif style == "stealth_cowl":
        add_curved_band(
            "Stealth_HoodCrown", 0.176, 0.176, 0.115, 0.016, math.pi * 0.96,
            (0.0, -0.004, head_z + 0.125), (0.0, 0.0, 0.0), deep_mat, col, parent=parent,
        )
        add_curved_band(
            "Stealth_LowerMask", 0.126, 0.134, 0.062, 0.012, math.pi * 0.64,
            (0.0, -0.010, head_z - 0.068), (0.0, 0.0, 0.0), mats["navy"], col, parent=parent,
        )


def build_draped_cape(name, parent, loc, fabric_mat, trim_mat, col):
    """Sculpted deeply-pleated Aegis Mantle cape matching the game's drapedCapeRaw."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bm = bmesh.new()
    w_segs, h_segs = 26, 14
    grid = []
    for ih in range(h_segs + 1):
        v = ih / h_segs  # 0 top .. 1 bottom hem
        rx = 0.155 * (1.0 - v) + 0.36 * v
        arc = math.pi * (0.86 * (1.0 - v) + 0.64 * v)
        z = -0.84 * v
        y_base = 0.095 + 0.22 * (v ** 1.25)
        row = []
        for iw in range(w_segs + 1):
            u = iw / w_segs
            a = (-0.5 + u) * arc
            pleat = math.sin(u * math.tau * 3.5) * 0.042 * (v ** 0.85)
            x = math.sin(a) * rx
            y = y_base + (1.0 - math.cos(a)) * 0.08 + pleat
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for ih in range(h_segs):
        for iw in range(w_segs):
            bm.faces.new((grid[ih][iw], grid[ih][iw + 1], grid[ih + 1][iw + 1], grid[ih + 1][iw]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    _smooth(obj)
    sol = obj.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = 0.009
    _mat(obj, fabric_mat)
    link_to_col(obj, col)
    obj.parent = parent

    # Shoulder collar clasp
    add_curved_band(
        f"{name}_Collar", 0.132, 0.105, 0.028, 0.010, math.pi * 1.15,
        (loc[0], loc[1] + 0.015, loc[2] + 0.012), (0.0, 0.0, math.pi), trim_mat, col, parent=parent,
    )
    return obj


def attach_back_module(style, parent, templates, mats, col, base_z=1.15, back_y=0.09, mat_map=None, glow_mat=None, fabric_mat=None, trim_mat=None):
    glow_mat = glow_mat or mats["cyan_aura"]
    fabric_mat = fabric_mat or mats["cape_red"]
    trim_mat = trim_mat or mats["silver"]

    if style == "jet_thrusters":
        jp = clone_glb_part(templates, "Part_BackJetpack", f"{parent.name}_Jetpack", col, parent=parent, mat_map=mat_map, keep_loc=False)
        jp.location = (0.0, back_y, base_z)
    elif style == "streamlined":
        add_box(f"{parent.name}_BackPlate", (0.0, back_y + 0.01, base_z), (0.14, 0.036, 0.18), mats["cobalt_deep"], col, parent=parent, bevel=0.008)
    elif style == "holo_wings":
        jp = clone_glb_part(templates, "Part_BackJetpack", f"{parent.name}_MiniPack", col, parent=parent, mat_map=mat_map, keep_loc=False)
        jp.location = (0.0, back_y, base_z)
        jp.scale = (0.76, 0.76, 0.76)
        for side in (-1.0, 1.0):
            add_blade(
                f"{parent.name}_UpperWing_{'L' if side > 0 else 'R'}", 0.56, 0.14, 0.024, 0.018, 0.12,
                (side * 0.065, back_y + 0.04, base_z + 0.055), (0.14, side * 1.16, -side * 0.24),
                glow_mat, col, parent=parent,
            )
            add_blade(
                f"{parent.name}_LowerWing_{'L' if side > 0 else 'R'}", 0.38, 0.10, 0.016, 0.014, 0.08,
                (side * 0.058, back_y + 0.04, base_z - 0.032), (0.12, side * 1.46, -side * 0.18),
                glow_mat, col, parent=parent,
            )
    elif style == "data_halo":
        add_torus(f"{parent.name}_HaloOuter", (0.0, back_y + 0.12, base_z + 0.06), 0.32, 0.016, mats["gold"], col, parent=parent, rot=(math.pi / 2, 0, 0))
        add_torus(f"{parent.name}_HaloInner", (0.0, back_y + 0.12, base_z + 0.06), 0.27, 0.011, mats["cyan_glow"], col, parent=parent, rot=(math.pi / 2, 0, 0))
        for i in range(4):
            a = i * math.pi / 2
            add_sphere(
                f"{parent.name}_Crystal_{i}",
                (math.cos(a) * 0.32, back_y + 0.12, base_z + 0.06 + math.sin(a) * 0.32),
                0.038, mats["pearl"], col, parent=parent, segs=8, rings=6,
            )
    elif style == "aegis_mantle":
        build_draped_cape(f"{parent.name}_Cape", parent, (0.0, back_y - 0.01, base_z + 0.08), fabric_mat, trim_mat, col)


# =============================================================================
# 5. CATEGORY BUILDERS (ROWS 1 .. 7)
# =============================================================================

def build_cat_01_characters(templates, mats, col, col_labels):
    """Row Y = 0.0: Aero.EXE, Crimson.EXE, Phantom.EXE + Exploded 14-Limb Base."""
    y = 0.0
    add_label("01 // CHARACTERS & MODULAR BASE", (-5.2, y - 1.35, 0.06), col_labels, size=0.28, mat=mats["header_text"], align_x="LEFT")

    configs = [
        (
            "Aero_EXE", -4.2, None, "aero_fin", "jet_thrusters",
            mats["cyan_glow"], mats["gold"], mats["cobalt_deep"], mats["cyan_aura"], mats["cobalt"], mats["gold"],
        ),
        (
            "Crimson_EXE", -1.6,
            {
                "PrimaryArmor": mats["crimson"],
                "PrimaryDeep": mats["crimson_deep"],
                "SecondaryTrim": mats["silver"],
                "SuitStripe": mats["gold"],
                "GlowCore": mats["gold_glow"],
            },
            "blade_crest", "aegis_mantle",
            mats["gold_glow"], mats["silver"], mats["crimson_deep"], mats["gold_glow"], mats["cape_red"], mats["silver"],
        ),
        (
            "Phantom_EXE", 1.0,
            {
                "PrimaryArmor": mats["violet"],
                "PrimaryDeep": mats["violet_deep"],
                "SecondaryTrim": mats["silver"],
                "SuitStripe": mats["mint_glow"],
                "GlowCore": mats["mint_glow"],
            },
            "cyber_visor", "holo_wings",
            mats["mint_glow"], mats["silver"], mats["violet_deep"], mats["mint_aura"], mats["violet"], mats["silver"],
        ),
    ]

    all_limb_keys = [
        "Part_Torso", "Part_HeadFace", "Part_Helmet",
        "Part_UpperArm_PosX", "Part_UpperArm_NegX",
        "Part_Forearm_PosX", "Part_Forearm_NegX",
        "Part_Hand_PosX", "Part_Hand_NegX",
        "Part_Thigh_PosX", "Part_Thigh_NegX",
        "Part_ShinBoot_PosX", "Part_ShinBoot_NegX",
    ]

    for label, x, mat_map, h_style, b_style, acc, sec, deep, wing_m, cape_m, trim_m in configs:
        root = make_empty(f"Char_{label}", (x, y, 0.08), col)
        add_plinth(f"Char_{label}", (x, y, 0.0), 0.56, 0.08, mats, col)
        for pk in all_limb_keys:
            clone_glb_part(templates, pk, f"{label}_{pk}", col, parent=root, mat_map=mat_map, keep_loc=True)
        attach_helmet_crest(h_style, root, mats, col, head_z=1.408, accent_mat=acc, sec_mat=sec, deep_mat=deep)
        attach_back_module(b_style, root, templates, mats, col, base_z=1.15, back_y=0.09, mat_map=mat_map, glow_mat=wing_m, fabric_mat=cape_m, trim_mat=trim_m)
        add_label(label.replace("_", "."), (x, y - 0.80, 0.05), col_labels, size=0.16, mat=mats["label_text"])

    # Exploded 14-Limb Technical Breakdown (x = +4.0)
    ex_x = 4.2
    ex_root = make_empty("Exploded_14_Limb_Rig", (ex_x, y, 0.08), col)
    add_plinth("Exploded_Rig", (ex_x, y, 0.0), 0.90, 0.08, mats, col)
    offsets = {
        "Part_Torso": (0.0, 0.0, 0.0),
        "Part_HeadFace": (0.0, 0.0, 0.24),
        "Part_Helmet": (0.0, 0.0, 0.48),
        "Part_BackJetpack": (0.0, 0.28, 0.08),
        "Part_UpperArm_PosX": (0.24, 0.0, 0.08),
        "Part_UpperArm_NegX": (-0.24, 0.0, 0.08),
        "Part_Forearm_PosX": (0.44, 0.0, -0.02),
        "Part_Forearm_NegX": (-0.44, 0.0, -0.02),
        "Part_Hand_PosX": (0.60, 0.0, -0.14),
        "Part_Hand_NegX": (-0.60, 0.0, -0.14),
        "Part_Thigh_PosX": (0.14, 0.0, -0.10),
        "Part_Thigh_NegX": (-0.14, 0.0, -0.10),
        "Part_ShinBoot_PosX": (0.24, 0.0, -0.22),
        "Part_ShinBoot_NegX": (-0.24, 0.0, -0.22),
    }
    for pk, (dx, dy, dz) in offsets.items():
        p = clone_glb_part(templates, pk, f"Exploded_{pk}", col, parent=ex_root, keep_loc=True)
        p.location = (p.location.x + dx, p.location.y + dy, p.location.z + dz)
    add_label("EXPLODED 14 LIMBS", (ex_x, y - 1.05, 0.05), col_labels, size=0.15, mat=mats["label_text"])


def build_cat_02_helmets(templates, mats, col, col_labels):
    """Row Y = 3.0: All 5 HelmetStyles on clean bust stands."""
    y = 3.0
    add_label("02 // HELMET STYLES (5)", (-5.2, y - 1.15, 0.06), col_labels, size=0.26, mat=mats["header_text"], align_x="LEFT")

    helmets = [
        ("AERO FIN", "aero_fin", None, mats["cyan_glow"], mats["gold"], mats["cobalt_deep"]),
        ("BLADE CREST", "blade_crest", {"PrimaryArmor": mats["crimson"], "SecondaryTrim": mats["silver"], "SuitStripe": mats["gold"]}, mats["gold_glow"], mats["silver"], mats["crimson_deep"]),
        ("CYBER VISOR", "cyber_visor", {"PrimaryArmor": mats["violet"], "SecondaryTrim": mats["silver"], "SuitStripe": mats["mint_glow"]}, mats["mint_glow"], mats["silver"], mats["violet_deep"]),
        ("VALKYRIE CROWN", "valkyrie", {"PrimaryArmor": mats["cobalt"], "SecondaryTrim": mats["gold"], "SuitStripe": mats["aqua"]}, mats["cyan_glow"], mats["gold"], mats["cobalt_deep"]),
        ("STEALTH COWL", "stealth_cowl", {"PrimaryArmor": mats["gunmetal"], "SecondaryTrim": mats["aqua"], "SuitStripe": mats["cyan_glow"]}, mats["cyan_glow"], mats["aqua"], mats["navy"]),
    ]

    for idx, (title, style, mat_map, acc, sec, deep) in enumerate(helmets):
        x = -4.4 + idx * 2.2
        add_plinth(f"Helmet_{style}", (x, y, 0.0), 0.42, 0.08, mats, col)
        # Sleek bust stand post
        add_cyl(f"Stand_{style}", (x, y, 0.36), 0.042, 0.56, mats["gunmetal"], col)
        root = make_empty(f"HelmetStyle_{style}", (x, y, 0.64), col)
        face = clone_glb_part(templates, "Part_HeadFace", f"{style}_HeadFace", col, parent=root, mat_map=mat_map, keep_loc=False)
        helm = clone_glb_part(templates, "Part_Helmet", f"{style}_Helmet", col, parent=root, mat_map=mat_map, keep_loc=False)
        face.location = (0.0, 0.0, 0.0)
        helm.location = (0.0, 0.0, 0.0)
        # Local head center is +0.088 above Part_Helmet pivot (1.32 -> 1.408)
        attach_helmet_crest(style, root, mats, col, head_z=0.088, accent_mat=acc, sec_mat=sec, deep_mat=deep)
        add_label(title, (x, y - 0.68, 0.05), col_labels, size=0.14, mat=mats["label_text"])


def build_cat_03_back_modules(templates, mats, col, col_labels):
    """Row Y = 5.6: All 5 BackModuleStyles facing viewer on display stands."""
    y = 5.6
    add_label("03 // BACK MODULES (5)", (-5.2, y - 1.15, 0.06), col_labels, size=0.26, mat=mats["header_text"], align_x="LEFT")

    modules = [
        ("STREAMLINED", "streamlined"),
        ("JET THRUSTERS", "jet_thrusters"),
        ("HOLO WINGS", "holo_wings"),
        ("DATA HALO", "data_halo"),
        ("AEGIS MANTLE", "aegis_mantle"),
    ]
    for idx, (title, style) in enumerate(modules):
        x = -4.4 + idx * 2.2
        add_plinth(f"BackMod_{style}", (x, y, 0.0), 0.46, 0.08, mats, col)
        add_cyl(f"BackStand_{style}", (x, y, 0.44), 0.032, 0.72, mats["gunmetal"], col)
        # Rotate 180 deg around Z so the BACK module faces forward (-Y) toward viewer!
        root = make_empty(f"BackModule_{style}", (x, y, 0.92), col)
        root.rotation_euler = (0.0, 0.0, math.pi)
        attach_back_module(style, root, templates, mats, col, base_z=0.0, back_y=0.0, glow_mat=mats["cyan_aura"], fabric_mat=mats["cape_red"], trim_mat=mats["gold"])
        add_label(title, (x, y - 0.72, 0.05), col_labels, size=0.14, mat=mats["label_text"])


def _build_arm_cuff(prefix, parent, primary_mat, trim_mat, col):
    rings = [
        {"z": 0.0, "rx": 0.072, "ry": 0.074, "se": 2.1},
        {"z": -0.032, "rx": 0.076, "ry": 0.078, "se": 2.1},
        {"z": -0.038, "rx": 0.066, "ry": 0.068, "se": 2.1},
        {"z": -0.044, "rx": 0.078, "ry": 0.080, "se": 2.1},
        {"z": -0.082, "rx": 0.074, "ry": 0.076, "se": 2.1},
    ]
    create_loft(f"{prefix}_Cuff", rings, segments=32, mat=primary_mat, col=col, parent=parent, bevel=0.002)
    add_torus(f"{prefix}_CuffTrim", (0.0, 0.0, -0.040), 0.072, 0.006, trim_mat, col, parent=parent)


def build_cat_04_arm_weapons(mats, col, col_labels):
    """Row Y = 8.6: Mega Buster, Cannon, HiCannon, Cyber Sword, Laser Emitter."""
    y = 8.6
    add_label("04 // ARM WEAPONS & MORPHS (5)", (-5.2, y - 1.25, 0.01), col_labels, size=0.26, mat=mats["header_text"], align_x="LEFT")

    def make_weapon_mount(name, x, title, yaw_deg=-52.0):
        add_plinth(name, (x, y, 0.0), 0.48, 0.08, mats, col)
        add_cyl(f"{name}_Post", (x, y, 0.36), 0.026, 0.56, mats["gunmetal"], col)
        # Centered directly above display stand at dramatic 3/4 showcase angle so full silhouette & bore read cleanly!
        root = make_empty(name, (x - 0.12, y + 0.14, 0.72), col)
        root.rotation_euler = (math.radians(-82), 0.0, math.radians(yaw_deg))
        add_label(title, (x, y - 0.78, 0.01), col_labels, size=0.14, mat=mats["label_text"])
        return root

    # 1. MEGA BUSTER MORPH
    mb = make_weapon_mount("Weapon_MegaBuster", -4.4, "MEGA BUSTER")
    _build_arm_cuff("MegaBuster", mb, mats["cobalt"], mats["aqua"], col)
    create_loft(
        "MegaBuster_Core",
        [
            {"z": -0.07, "rx": 0.064, "ry": 0.066, "se": 2.15},
            {"z": -0.14, "rx": 0.086, "ry": 0.088, "se": 2.2},
            {"z": -0.28, "rx": 0.092, "ry": 0.094, "se": 2.2},
            {"z": -0.40, "rx": 0.078, "ry": 0.080, "se": 2.2},
            {"z": -0.47, "rx": 0.064, "ry": 0.066, "se": 2.2},
        ],
        segments=32, mat=mats["gunmetal"], col=col, parent=mb, bevel=0.002,
    )
    for ang in (0.0, math.pi):
        add_curved_band("MegaBuster_Shroud", 0.102, 0.104, 0.31, 0.014, math.pi * 0.72, (0, 0, -0.26), (0, 0, ang), mats["cobalt"], col, parent=mb)
    for side in (-1.0, 1.0):
        add_box(f"MB_VentGlow_{side}", (side * 0.090, 0, -0.25), (0.014, 0.032, 0.16), mats["cyan_glow"], col, parent=mb)
        for vz in (-0.19, -0.25, -0.31):
            add_box(f"MB_Louver_{side}_{vz}", (side * 0.096, 0, vz), (0.016, 0.048, 0.012), mats["titanium"], col, parent=mb)
    add_box("MB_SightRail", (0, -0.104, -0.24), (0.022, 0.028, 0.20), mats["gunmetal"], col, parent=mb)
    create_loft(
        "MB_MuzzleRing",
        [{"z": -0.45, "rx": 0.076, "ry": 0.078}, {"z": -0.48, "rx": 0.078, "ry": 0.080}, {"z": -0.50, "rx": 0.064, "ry": 0.066}],
        segments=28, mat=mats["gold"], col=col, parent=mb, bevel=0.002,
    )
    add_sphere("MB_BoreGlow", (0, 0, -0.495), 0.048, mats["cyan_glow"], col, parent=mb, scale=(1, 1, 0.45))
    add_sphere("MB_BoreHot", (0, 0, -0.504), 0.026, mats["white_hot"], col, parent=mb, scale=(1, 1, 0.40))

    # 2 & 3. CANNON & HEAVY HICANNON
    for heavy, x_pos, title, name in (
        (False, -2.2, "CANNON", "Weapon_Cannon"),
        (True, 0.0, "HI-CANNON", "Weapon_HiCannon"),
    ):
        cn = make_weapon_mount(name, x_pos, title)
        sc = 1.15 if heavy else 1.0
        _build_arm_cuff(name, cn, mats["pearl"] if heavy else mats["cobalt"], mats["gold"] if heavy else mats["aqua"], col)
        create_loft(
            f"{name}_Barrel",
            [
                {"z": -0.08, "rx": 0.076 * sc, "ry": 0.076 * sc, "se": 2.15},
                {"z": -0.22, "rx": 0.118 * sc, "ry": 0.118 * sc, "se": 2.2},
                {"z": -0.48, "rx": 0.124 * sc, "ry": 0.124 * sc, "se": 2.2},
                {"z": -0.64, "rx": 0.098 * sc, "ry": 0.098 * sc, "se": 2.2},
            ],
            segments=32, mat=mats["navy"], col=col, parent=cn,
        )
        shroud_mat = mats["cobalt"] if not heavy else mats["crimson"]
        for ang in (0.0, math.pi):
            add_curved_band(f"{name}_Shroud", 0.136 * sc, 0.136 * sc, 0.40 * sc, 0.016, math.pi * 0.72, (0, 0, -0.36), (0, 0, ang), shroud_mat, col, parent=cn)
        for side in (-1.0, 1.0):
            add_box(f"{name}_Vent_{side}", (side * 0.126 * sc, 0, -0.36), (0.018, 0.044, 0.24), mats["orange_glow"], col, parent=cn)
            for vz in (-0.28, -0.36, -0.44):
                add_box(f"{name}_Louver_{side}_{vz}", (side * 0.134 * sc, 0, vz), (0.020, 0.056, 0.014), mats["titanium"], col, parent=cn)
        add_box(f"{name}_TopRail", (0, -0.145 * sc, -0.34), (0.032, 0.034, 0.28), mats["pearl"], col, parent=cn)
        create_loft(
            f"{name}_Muzzle",
            [{"z": -0.62, "rx": 0.110 * sc, "ry": 0.110 * sc}, {"z": -0.69, "rx": 0.114 * sc, "ry": 0.114 * sc}, {"z": -0.71, "rx": 0.092 * sc, "ry": 0.092 * sc}],
            segments=32, mat=mats["gold"] if heavy else mats["pearl"], col=col, parent=cn, bevel=0.002,
        )
        add_sphere(f"{name}_Core", (0, 0, -0.70), 0.072 * sc, mats["orange_glow"], col, parent=cn, scale=(1, 1, 0.48))
        add_sphere(f"{name}_Hot", (0, 0, -0.712), 0.044 * sc, mats["white_hot"], col, parent=cn, scale=(1, 1, 0.42))
        if heavy:
            for side in (-1.0, 1.0):
                add_blade(f"{name}_Fin_{side}", 0.36, 0.09, 0.02, 0.018, -0.08, (side * 0.165, 0, -0.22), (math.pi, 0, side * math.pi / 2), mats["gold"], col, parent=cn)
                add_cyl(f"{name}_Coil_{side}", (side * 0.118, -0.115, -0.40), 0.026, 0.28, mats["orange_glow"], col, parent=cn)
                for bz in (-0.33, -0.40, -0.47):
                    add_torus(f"{name}_CoilBand_{side}_{bz}", (side * 0.118, -0.115, bz), 0.030, 0.007, mats["titanium"], col, parent=cn)

    # 4. CYBER SWORD (KATANA) — angled cleanly sideways so full glowing katana blade reads dramatically!
    sw = make_weapon_mount("Weapon_CyberSword", 2.2, "CYBER SWORD", yaw_deg=-68.0)
    _build_arm_cuff("Sword", sw, mats["cobalt"], mats["gold"], col)
    add_cyl("Sword_EmitterSleeve", (0, 0, -0.18), 0.088, 0.20, mats["navy"], col, parent=sw)
    for ang in (0.0, math.pi):
        add_curved_band("Sword_Shell", 0.096, 0.096, 0.16, 0.014, math.pi * 0.72, (0, 0, -0.18), (0, 0, ang), mats["pearl"], col, parent=sw)
    add_box("Sword_Guard", (0, 0, -0.29), (0.075, 0.28, 0.042), mats["gold"], col, parent=sw, bevel=0.006)
    for zd in (-1.0, 1.0):
        add_blade(f"Sword_GuardFin_{zd}", 0.14, 0.052, 0.012, 0.016, 0.02, (0, zd * 0.12, -0.29), (zd * 0.55, 0, 0), mats["pearl"], col, parent=sw)
        add_sphere(f"Sword_Gem_{zd}", (0, zd * 0.15, -0.29), 0.024, mats["cyan_glow"], col, parent=sw)
    # Tri-layer glowing Cyber Katana blade!
    add_blade("Sword_BladeOuter", 0.96, 0.145, 0.012, 0.038, 0.07, (0, 0, -0.31), (math.pi, 0, 0), mats["cyan_aura"], col, parent=sw)
    add_blade("Sword_BladeMid", 0.93, 0.105, 0.009, 0.024, 0.065, (0, 0, -0.31), (math.pi, 0, 0), mats["cyan_glow"], col, parent=sw)
    add_blade("Sword_BladeCore", 0.89, 0.056, 0.006, 0.013, 0.06, (0, 0, -0.31), (math.pi, 0, 0), mats["white_hot"], col, parent=sw)

    # 5. LASER EMITTER (PRISM CANNON)
    ls = make_weapon_mount("Weapon_LaserEmitter", 4.4, "LASER EMITTER")
    _build_arm_cuff("Laser", ls, mats["cobalt"], mats["pearl"], col)
    add_cyl("Laser_Core", (0, 0, -0.26), 0.095, 0.34, mats["titanium"], col, parent=ls)
    for ang in (0.0, math.pi):
        add_curved_band("Laser_Shroud", 0.114, 0.114, 0.30, 0.015, math.pi * 0.72, (0, 0, -0.26), (0, 0, ang), mats["pearl"], col, parent=ls)
    add_torus("Laser_GoldCollar", (0, 0, -0.41), 0.118, 0.018, mats["gold"], col, parent=ls)
    for side in (-1.0, 1.0):
        add_blade(f"Laser_Prong_{side}", 0.34, 0.072, 0.018, 0.026, -0.05, (side * 0.115, 0, -0.40), (math.pi, side * 0.14, 0), mats["cobalt"], col, parent=ls)
        add_box(f"Laser_Rail_{side}", (side * 0.088, 0, -0.54), (0.014, 0.024, 0.22), mats["magenta_glow"], col, parent=ls)
        add_blade(f"Laser_Fin_{side}", 0.18, 0.044, 0.010, 0.014, 0.03, (side * 0.140, 0, -0.44), (math.pi, side * 0.18, 0), mats["gold"], col, parent=ls)
    add_sphere("Laser_FocalCore", (0, 0, -0.59), 0.060, mats["white_hot"], col, parent=ls, scale=(0.8, 0.8, 1.35), segs=8, rings=6)
    add_sphere("Laser_FocalAura", (0, 0, -0.59), 0.098, mats["magenta_aura"], col, parent=ls, scale=(0.85, 0.85, 1.35), segs=12, rings=8)


def build_cat_05_projectiles(mats, col, col_labels):
    """Row Y = 11.6: All 9 projectiles & munitions."""
    y = 11.6
    add_label("05 // PROJECTILES & BATTLE MUNITIONS (9)", (-6.4, y - 1.20, 0.01), col_labels, size=0.26, mat=mats["header_text"], align_x="LEFT")

    def mount(name, idx, title):
        x = -6.0 + idx * 1.50
        add_plinth(name, (x, y, 0.0), 0.36, 0.07, mats, col)
        root = make_empty(name, (x, y, 0.52), col)
        add_label(title, (x, y - 0.62, 0.05), col_labels, size=0.12, mat=mats["label_text"])
        return root

    # 1. Buster Shot (Tap)
    r = mount("Proj_BusterShot", 0, "BUSTER SHOT")
    add_sphere("BusterTap_Shell", (0, 0, 0), 0.13, mats["cyan_aura"], col, parent=r, scale=(1.8, 0.72, 0.72))
    add_sphere("BusterTap_Core", (0, 0, 0), 0.075, mats["white_hot"], col, parent=r, scale=(2.0, 0.62, 0.62))

    # 2. Charged Buster Lance
    r = mount("Proj_ChargedBuster", 1, "CHARGED SHOT")
    create_loft("Chg_Shell", [{"z": -0.34, "rx": 0.02}, {"z": -0.10, "rx": 0.14}, {"z": 0.16, "rx": 0.12}, {"z": 0.34, "rx": 0.01}], segments=20, mat=mats["gold_glow"], col=col, parent=r)
    r.rotation_euler = (0, math.pi / 2, 0)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        add_blade(f"Chg_Fin_{i}", 0.24, 0.06, 0.01, 0.012, 0.06, (math.cos(a) * 0.11, math.sin(a) * 0.11, -0.06), (math.pi, 0, a), mats["white_hot"], col, parent=r)

    # 3 & 4. Cannon Shell & HiCannon Shell
    for idx, heavy, title, name in ((2, False, "CANNON SHELL", "Proj_CannonShell"), (3, True, "HI-CANNON", "Proj_HiCannonShell")):
        r = mount(name, idx, title)
        sc = 1.22 if heavy else 0.96
        r.rotation_euler = (0, math.pi / 2, 0)
        create_loft(f"{name}_Body", [{"z": -0.22 * sc, "rx": 0.095 * sc}, {"z": 0.12 * sc, "rx": 0.105 * sc}], segments=24, mat=mats["pearl"] if heavy else mats["cobalt"], col=col, parent=r, bevel=0.002)
        create_loft(f"{name}_Nose", [{"z": 0.12 * sc, "rx": 0.105 * sc}, {"z": 0.28 * sc, "rx": 0.055 * sc}, {"z": 0.34 * sc, "rx": 0.012 * sc}], segments=24, mat=mats["gold"], col=col, parent=r)
        add_torus(f"{name}_Collar", (0, 0, 0.04 * sc), 0.108 * sc, 0.014 * sc, mats["orange_glow"], col, parent=r)
        for i in range(4):
            a = i * math.pi / 2 + math.pi / 4
            add_blade(f"{name}_Fin_{i}", 0.16 * sc, 0.075 * sc, 0.015 * sc, 0.014 * sc, 0.04, (math.cos(a) * 0.10 * sc, math.sin(a) * 0.10 * sc, -0.14 * sc), (math.pi / 2, 0, a), mats["gold"] if heavy else mats["aqua"], col, parent=r)
        create_loft(f"{name}_Tail", [{"z": -0.22 * sc, "rx": 0.08 * sc}, {"z": -0.46 * sc, "rx": 0.01}], segments=18, mat=mats["orange_aura"], col=col, parent=r)

    # 5. AirHoc Disc
    r = mount("Proj_AirHocDisc", 4, "AIRHOC DISC")
    create_loft("AirHoc_Body", [{"z": -0.05, "rx": 0.28}, {"z": 0.02, "rx": 0.30}, {"z": 0.06, "rx": 0.22}], segments=32, mat=mats["cobalt"], col=col, parent=r, bevel=0.003)
    add_torus("AirHoc_Rim", (0, 0, 0.0), 0.305, 0.026, mats["gold_glow"], col, parent=r)
    add_cyl("AirHoc_Hub", (0, 0, 0.05), 0.12, 0.04, mats["titanium"], col, parent=r)
    add_sphere("AirHoc_Core", (0, 0, 0.078), 0.085, mats["white_hot"], col, parent=r, scale=(1, 1, 0.45))
    for i in range(4):
        a = i * math.pi / 2
        add_box(f"AirHoc_Vane_{i}", (math.sin(a) * 0.20, math.cos(a) * 0.20, 0.06), (0.032, 0.10, 0.018), mats["cyan_glow"], col, parent=r, rot=(0, 0, -a + 0.32))

    # 6. CrackerBomb
    r = mount("Proj_CrackerBomb", 5, "CRACKER BOMB")
    add_sphere("Bomb_Body", (0, 0, 0), 0.24, mats["crimson"], col, parent=r)
    add_torus("Bomb_EqBand", (0, 0, 0), 0.245, 0.020, mats["titanium"], col, parent=r)
    add_torus("Bomb_MerBand", (0, 0, 0), 0.245, 0.016, mats["gold"], col, parent=r, rot=(math.pi / 2, 0, 0))
    add_cyl("Bomb_Collar", (0, 0, 0.24), 0.075, 0.06, mats["gold"], col, parent=r)
    add_sphere("Bomb_Fuse", (0, 0, 0.295), 0.065, mats["white_hot"], col, parent=r)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        add_sphere(f"Bomb_Lens_{i}", (math.cos(a) * 0.225, math.sin(a) * 0.225, 0), 0.056, mats["orange_glow"], col, parent=r)

    # 7. Slash Crescent (Cross-Slash)
    r = mount("Proj_SlashCrescent", 6, "SLASH CRESCENT")
    for idx_s, rot_y in enumerate((0.28, -0.42)):
        add_curved_band(f"Slash_Outer_{idx_s}", 0.44, 0.44, 0.065, 0.095, math.pi * 0.85, (0, 0.18, 0), (0, rot_y, 0), mats["cyan_aura"], col, parent=r, segs=22)
        add_curved_band(f"Slash_Core_{idx_s}", 0.44, 0.44, 0.026, 0.042, math.pi * 0.80, (0, 0.18, 0), (0, rot_y, 0), mats["white_hot"], col, parent=r, segs=22)

    # 8. NeoLaser Beam (scaled showcase segment)
    r = mount("Proj_NeoLaserBeam", 7, "NEOLASER BEAM")
    add_cyl("Neo_Aura", (0, 0, 0), 0.20, 1.15, mats["magenta_aura"], col, parent=r, rot=(0, math.pi / 2, 0))
    add_cyl("Neo_Sheath", (0, 0, 0), 0.12, 1.15, mats["magenta_glow"], col, parent=r, rot=(0, math.pi / 2, 0))
    add_cyl("Neo_Core", (0, 0, 0), 0.06, 1.18, mats["white_hot"], col, parent=r, rot=(0, math.pi / 2, 0))
    add_sphere("Neo_Bulb", (-0.54, 0, 0), 0.24, mats["magenta_aura"], col, parent=r)
    add_sphere("Neo_BulbHot", (-0.54, 0, 0), 0.13, mats["white_hot"], col, parent=r)

    # 9. AreaGrab Spear
    r = mount("Proj_AreaGrabSpear", 8, "AREAGRAB SPEAR")
    r.location.z = 0.08
    add_blade("Spear_BladeA", 0.56, 0.18, 0.01, 0.036, 0.0, (0, 0, 0.62), (math.pi, 0, 0), mats["cyan_glow"], col, parent=r)
    add_blade("Spear_BladeB", 0.54, 0.16, 0.01, 0.032, 0.0, (0, 0, 0.62), (math.pi, 0, math.pi / 2), mats["cyan_glow"], col, parent=r)
    add_blade("Spear_Core", 0.50, 0.075, 0.008, 0.018, 0.0, (0, 0, 0.60), (math.pi, 0, 0), mats["white_hot"], col, parent=r)
    add_torus("Spear_Guard", (0, 0, 0.64), 0.105, 0.022, mats["gold"], col, parent=r)
    add_cyl("Spear_Shaft", (0, 0, 0.96), 0.038, 0.60, mats["cobalt"], col, parent=r)
    add_sphere("Spear_Finial", (0, 0, 1.30), 0.068, mats["cyan_glow"], col, parent=r, scale=(0.8, 0.8, 1.45), segs=8, rings=6)


def build_cat_06_elemental_vfx(mats, col, col_labels):
    """Row Y = 15.0: FireTower, AquaWave, LightningBolt, WoodTornado, Meteor, Barrier, Deletion Bubbles, Tile Impact."""
    y = 15.0
    add_label("06 // ELEMENTAL ATTACKS & COMBAT VFX (8)", (-6.4, y - 1.32, 0.01), col_labels, size=0.26, mat=mats["header_text"], align_x="LEFT")

    def mount(name, idx, title):
        x = -5.95 + idx * 1.70
        add_plinth(name, (x, y, 0.0), 0.52, 0.07, mats, col)
        root = make_empty(name, (x, y, 0.07), col)
        add_label(title, (x, y - 0.78, 0.05), col_labels, size=0.125, mat=mats["label_text"])
        return root

    # 1. FireTower
    r = mount("VFX_FireTower", 0, "FIRE TOWER")
    create_loft("Fire_Outer", [{"z": 0.0, "rx": 0.42}, {"z": 0.45, "rx": 0.34}, {"z": 1.10, "rx": 0.24}, {"z": 1.65, "rx": 0.02}], segments=20, mat=mats["orange_aura"], col=col, parent=r)
    create_loft("Fire_Mid", [{"z": 0.02, "rx": 0.30}, {"z": 0.55, "rx": 0.22}, {"z": 1.38, "rx": 0.02}], segments=18, mat=mats["orange_glow"], col=col, parent=r)
    create_loft("Fire_Core", [{"z": 0.04, "rx": 0.16}, {"z": 0.65, "rx": 0.10}, {"z": 1.15, "rx": 0.01}], segments=14, mat=mats["white_hot"], col=col, parent=r)
    for i in range(4):
        a = i * math.pi / 2
        add_blade(f"Fire_Tongue_{i}", 0.55, 0.16, 0.015, 0.05, 0.14, (math.cos(a) * 0.30, math.sin(a) * 0.30, 0.15 + i * 0.24), (0.28, -0.22, a + 0.5), mats["gold_glow"] if i % 2 == 0 else mats["orange_glow"], col, parent=r)

    # 2. AquaWave
    r = mount("VFX_AquaWave", 1, "AQUA WAVE")
    add_curved_band("Wave_Arch", 0.48, 0.42, 0.85, 0.14, math.pi * 0.85, (0, 0.12, 0.48), (math.pi / 2, 0, math.pi / 2), mats["water_outer"], col, parent=r, segs=20)
    add_box("Wave_Keel", (0, 0.06, 0.14), (0.82, 0.46, 0.26), mats["water_deep"], col, parent=r, bevel=0.06)
    add_cyl("Wave_FoamLip", (0, -0.26, 0.88), 0.11, 0.86, mats["foam"], col, parent=r, rot=(0, math.pi / 2, 0))
    for xo in (-0.32, -0.16, 0.0, 0.16, 0.32):
        add_blade(f"Wave_Spray_{xo}", 0.26 if xo == 0 else 0.18, 0.11, 0.01, 0.035, 0.06, (xo, -0.30, 0.86), (-1.15, 0, 0), mats["foam"], col, parent=r)

    # 3. LightningBolt
    r = mount("VFX_LightningBolt", 2, "LIGHTNING BOLT")
    pts = [
        mathutils.Vector((0.12, 0.04, 1.85)),
        mathutils.Vector((-0.14, -0.04, 1.42)),
        mathutils.Vector((0.16, 0.05, 0.98)),
        mathutils.Vector((-0.12, -0.04, 0.56)),
        mathutils.Vector((0.08, 0.03, 0.22)),
        mathutils.Vector((0.0, 0.0, 0.02)),
    ]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        d = b - a
        mid = (a + b) * 0.5
        rot = d.normalized().to_track_quat("Z", "Y").to_euler()
        add_cyl(f"Bolt_Out_{i}", mid, 0.055 - i * 0.006, d.length + 0.04, mats["yellow_elec"], col, parent=r, rot=rot, verts=8)
        add_cyl(f"Bolt_Core_{i}", mid, 0.026 - i * 0.003, d.length + 0.05, mats["white_hot"], col, parent=r, rot=rot, verts=8)
    for fi, (start, end) in enumerate(((pts[1], pts[1] + mathutils.Vector((-0.32, 0.08, -0.34))), (pts[2], pts[2] + mathutils.Vector((0.34, -0.08, -0.32))))):
        d = end - start
        rot = d.normalized().to_track_quat("Z", "Y").to_euler()
        add_cyl(f"Bolt_Fork_{fi}", (start + end) * 0.5, 0.026, d.length, mats["yellow_elec"], col, parent=r, rot=rot, verts=8)
    add_sphere("Bolt_GroundFlash", (0, 0, 0.05), 0.14, mats["white_hot"], col, parent=r, scale=(1.5, 1.5, 0.45))

    # 4. WoodTornado
    r = mount("VFX_WoodTornado", 3, "WOOD TORNADO")
    create_loft("Tornado_Outer", [{"z": 0.0, "rx": 0.10}, {"z": 0.55, "rx": 0.26}, {"z": 1.25, "rx": 0.42}, {"z": 1.70, "rx": 0.50}], segments=22, mat=mats["tornado_outer"], col=col, parent=r, cap_top=False)
    create_loft("Tornado_Inner", [{"z": 0.04, "rx": 0.05}, {"z": 0.65, "rx": 0.14}, {"z": 1.55, "rx": 0.26}], segments=18, mat=mats["tornado_inner"], col=col, parent=r, cap_top=False)
    for i in range(8):
        a = i * math.pi / 4
        rad = 0.18 + i * 0.044
        add_blade(f"Tornado_Leaf_{i}", 0.24, 0.09, 0.01, 0.016, 0.04, (math.cos(a) * rad, math.sin(a) * rad, 0.18 + i * 0.18), (0.65, 1.15, a), mats["leaf_lime"] if i % 2 == 0 else mats["leaf_emerald"], col, parent=r)
    for rz, rr in ((0.36, 0.28), (0.90, 0.40), (1.42, 0.49)):
        add_torus(f"Tornado_Rib_{rz}", (0, 0, rz), rr, 0.014, mats["tornado_inner"], col, parent=r, rot=(0.22, -0.18, 0))

    # 5. Orbital Meteor
    r = mount("VFX_Meteor", 4, "ORBITAL METEOR")
    m_root = make_empty("Meteor_Angle", (0, 0, 0.72), col, parent=r)
    m_root.rotation_euler = (0.35, -0.45, 0.0)
    add_sphere("Meteor_Rock", (0, 0, 0), 0.26, mats["meteor_rock"], col, parent=m_root, segs=10, rings=7)
    add_sphere("Meteor_BowShock", (0, 0, -0.18), 0.26, mats["white_hot"], col, parent=m_root, scale=(1.05, 1.05, 0.65))
    create_loft("Meteor_TailOut", [{"z": -0.05, "rx": 0.30}, {"z": 0.95, "rx": 0.02}], segments=18, mat=mats["orange_aura"], col=col, parent=m_root)
    create_loft("Meteor_TailMid", [{"z": -0.05, "rx": 0.20}, {"z": 0.72, "rx": 0.01}], segments=16, mat=mats["gold_glow"], col=col, parent=m_root)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        add_blade(f"Meteor_ShockFin_{i}", 0.42, 0.11, 0.01, 0.02, 0.05, (math.cos(a) * 0.24, math.sin(a) * 0.24, -0.04), (0.24, 0, a), mats["gold_glow"], col, parent=m_root)

    # 6. Barrier Dome
    r = mount("VFX_BarrierDome", 5, "BARRIER DOME")
    add_sphere("Barrier_Shell", (0, 0, 0.56), 0.48, mats["cyan_aura"], col, parent=r, segs=18, rings=12)
    add_torus("Barrier_EqRing", (0, 0, 0.56), 0.49, 0.012, mats["cyan_glow"], col, parent=r)

    # 7. Deletion Bubbles Cluster
    r = mount("VFX_DeletionBubbles", 6, "DELETION BUBBLES")
    for idx_b, (bx, by, bz, br, hot) in enumerate((
        (0.0, 0.0, 0.55, 0.22, True),
        (-0.24, -0.10, 0.36, 0.15, False),
        (0.26, 0.08, 0.76, 0.16, False),
        (-0.18, 0.18, 0.88, 0.12, True),
        (0.18, -0.18, 0.28, 0.11, False),
    )):
        add_sphere(f"DelBubble_Out_{idx_b}", (bx, by, bz), br, mats["cyan_aura"], col, parent=r)
        add_sphere(f"DelBubble_Core_{idx_b}", (bx, by - br * 0.15, bz + br * 0.12), br * (0.52 if hot else 0.42), mats["white_hot"], col, parent=r)

    # 8. Tile Impact Flare
    r = mount("VFX_TileImpactFlare", 7, "TILE IMPACT")
    for side in (-1.0, 1.0):
        add_box(f"Impact_BarH_{side}", (0, side * 0.36, 0.04), (0.76, 0.045, 0.045), mats["cyan_glow"], col, parent=r)
        add_box(f"Impact_BarV_{side}", (side * 0.36, 0, 0.04), (0.045, 0.76, 0.045), mats["cyan_glow"], col, parent=r)
    for rot_z in (math.pi / 4, -math.pi / 4):
        add_box(f"Impact_Cross_{rot_z}", (0, 0, 0.06), (0.72, 0.06, 0.025), mats["white_hot"], col, parent=r, rot=(0, 0, rot_z))
    for sx, sy, sh in ((-0.22, -0.18, 0.62), (0.20, 0.16, 0.76), (-0.16, 0.22, 0.52), (0.20, -0.20, 0.68)):
        add_cyl(f"Impact_Streak_{sx}_{sy}", (sx, sy, sh * 0.5), 0.022, sh, mats["cyan_glow"], col, parent=r, verts=8)


def build_cat_07_arena_and_stages(mats, col, col_labels):
    """Row Y = 20.6: Cyber Studio Pedestal + Full 6x3 Cyber Battle Arena Grid (Blue/Red/Cracked/Warning)."""
    y = 20.6
    add_label("07 // ARENA & STAGES (2)", (-6.4, y - 2.65, 0.01), col_labels, size=0.26, mat=mats["header_text"], align_x="LEFT")

    # 1. Studio Showcase Pedestal (x = -4.2)
    px = -4.2
    ped = make_empty("Stage_StudioPedestal", (px, y, 0.0), col)
    create_loft(
        "StudioPed_Base",
        [{"z": 0.0, "rx": 1.15}, {"z": 0.14, "rx": 1.02}, {"z": 0.18, "rx": 0.96}],
        segments=48, mat=mats["plinth"], col=col, parent=ped, bevel=0.008,
    )
    add_torus("StudioPed_OuterGlow", (0, 0, 0.185), 0.90, 0.018, mats["cyan_glow"], col, parent=ped)
    add_torus("StudioPed_InnerGlow", (0, 0, 0.185), 0.52, 0.014, mats["aqua"], col, parent=ped)
    for i in range(16):
        ang = (i / 16.0) * math.tau
        add_box(
            f"StudioPed_Tick_{i}",
            (math.sin(ang) * 1.07, -math.cos(ang) * 1.07, 0.075),
            (0.085, 0.032, 0.042), mats["gold"], col, parent=ped, rot=(-0.42, 0, ang),
        )
    add_label("STUDIO PEDESTAL", (px, y - 1.55, 0.05), col_labels, size=0.16, mat=mats["label_text"])

    # 2. Full 6x3 Cyber Battle Arena Grid (x = +1.8)
    ax = 1.8
    arena = make_empty("Stage_CyberArenaGrid", (ax, y, 0.0), col)
    # Outer deck frame
    add_box("Arena_DeckBase", (0, 0, 0.06), (6.50, 3.35, 0.12), mats["arena_frame"], col, parent=arena, bevel=0.02)
    # Center glowing divider + perimeter trim
    add_box("Arena_CenterLine", (0, 0, 0.145), (0.045, 3.15, 0.035), mats["white_hot"], col, parent=arena, bevel=0.005)
    for side, mat_e in ((-1.0, mats["cyan_glow"]), (1.0, mats["crimson"])):
        add_box(f"Arena_EdgeX_{side}", (side * 1.58, -1.62, 0.14), (3.15, 0.055, 0.04), mat_e, col, parent=arena)
        add_box(f"Arena_EdgeXb_{side}", (side * 1.58, 1.62, 0.14), (3.15, 0.055, 0.04), mat_e, col, parent=arena)
        add_box(f"Arena_EdgeY_{side}", (side * 3.18, 0.0, 0.14), (0.055, 3.26, 0.04), mat_e, col, parent=arena)

    # 6 columns x 3 rows of Battle Network panels (showing Normal Blue, Normal Red, Cracked, and Warning!)
    tile_w, tile_d = 0.96, 0.96
    for col_i in range(6):
        for row_i in range(3):
            tx = (col_i - 2.5) * 1.03
            ty = (row_i - 1.0) * 1.03
            is_player = col_i < 3
            if col_i == 2 and row_i == 0:
                p_mat = mats["panel_crack"]
                tag = "Cracked"
            elif col_i == 3 and row_i == 2:
                p_mat = mats["panel_warn"]
                tag = "Warning"
            else:
                p_mat = mats["panel_blue"] if is_player else mats["panel_red"]
                tag = "Blue" if is_player else "Red"
            add_box(f"Panel_{col_i}_{row_i}_{tag}", (tx, ty, 0.145), (tile_w, tile_d, 0.07), p_mat, col, parent=arena, bevel=0.015)

    add_label("6x3 CYBER ARENA GRID (BLUE / RED / CRACKED / WARNING)", (ax, y - 2.05, 0.05), col_labels, size=0.16, mat=mats["label_text"])


# =============================================================================
# 6. SHOWROOM FLOOR, STUDIO LIGHTING & CLEAN VIEWPORT
# =============================================================================

def setup_showroom_stage(mats, col_stage):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    world = scene.world or bpy.data.worlds.new("InventoryWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.032, 0.038, 0.052, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    # Matte charcoal showroom floor covering all 7 rows
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.0, 10.6, -0.002))
    floor = bpy.context.active_object
    floor.name = "Showroom_Floor"
    floor.scale = (20.0, 30.0, 1.0)
    _mat(floor, mats["floor_matte"])
    floor.hide_select = True
    link_to_col(floor, col_stage)

    # Subtle row divider strips on showroom floor
    for row_y in (-1.6, 1.6, 4.3, 7.1, 10.1, 13.4, 17.6):
        bar = add_box(f"Floor_Divider_{row_y}", (0.0, row_y, 0.001), (14.5, 0.028, 0.004), mats["plinth_trim"], col_stage, bevel=0.0)
        bar.hide_select = True

    def add_area(name, loc, target, energy, color, sx, sy):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.color = color
        ld.shape = "RECTANGLE"
        ld.size = sx
        ld.size_y = sy
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = (mathutils.Vector(target) - mathutils.Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        lo.hide_select = True
        link_to_col(lo, col_stage)

    # Broad even gallery lighting across the entire showroom
    add_area("Showroom_Key_Front", (-5.5, -6.5, 9.5), (0.0, 5.0, 0.8), 4200.0, (1.0, 0.98, 0.94), 9.0, 9.0)
    add_area("Showroom_Key_Rear", (5.5, 14.0, 10.5), (0.0, 13.0, 0.8), 4400.0, (1.0, 0.97, 0.94), 10.0, 10.0)
    add_area("Showroom_Fill_Side", (10.0, 3.0, 7.5), (0.0, 8.0, 0.8), 2400.0, (0.86, 0.94, 1.0), 10.0, 8.0)

    # Configure clean viewport framing looking over the showroom from front-3/4 hero angle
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
                        r3d.view_location = mathutils.Vector((0.0, 7.8, 0.6))
                        r3d.view_distance = 17.5
                        r3d.view_rotation = mathutils.Euler((math.radians(56), 0.0, math.radians(-16)), "XYZ").to_quaternion()


def _join_children_to_origin_mesh(root_empty, out_name, tmp_col, extra_rot_euler=None, scale_factor=1.0):
    """Duplicates all descendant meshes of `root_empty`, bakes them into `root_empty`'s
    local coordinate space (centered at origin!), merges into ONE multi-material mesh,
    and prepares it for clean GLB export."""
    deps = bpy.context.evaluated_depsgraph_get()
    inv_root = root_empty.matrix_world.inverted()
    rot_m = mathutils.Euler(extra_rot_euler, "XYZ").to_matrix().to_4x4() if extra_rot_euler else mathutils.Matrix.Identity(4)
    sc_m = mathutils.Matrix.Diagonal((scale_factor, scale_factor, scale_factor, 1.0))
    xf_post = sc_m @ rot_m

    meshes = []

    def gather(obj):
        for ch in obj.children:
            if ch.type == "MESH":
                meshes.append(ch)
            gather(ch)

    gather(root_empty)
    if not meshes:
        return None

    clones = []
    for src in meshes:
        ev = src.evaluated_get(deps)
        me = bpy.data.meshes.new_from_object(ev)
        dup = bpy.data.objects.new(f"_exp_{src.name}", me)
        # Bake transform relative to `root_empty` so exported mesh is centered cleanly at (0,0,0)!
        dup.matrix_world = xf_post @ inv_root @ src.matrix_world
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
    merged.name = out_name
    merged.data.name = f"{out_name}_Mesh"
    merged.location = (0.0, 0.0, 0.0)
    merged.rotation_euler = (0.0, 0.0, 0.0)
    merged.scale = (1.0, 1.0, 1.0)
    return merged


def _export_glb_pack(objs, glb_path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        if o is not None:
            o.select_set(True)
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
    print(f"Exported {glb_path} ({os.path.getsize(glb_path)} bytes, {len([o for o in objs if o])} assets)")


def export_all_game_glbs(templates, mats):
    """Exports 3 clean, pivot-aligned, multi-material-merged GLB packs for Flutter Scene:
      1. assets/models/navi_accessories.glb  (Helmet crests, Back modules, Mega Buster morph)
      2. assets/models/battle_assets.glb     (Arm weapons, Projectiles, Elemental & Combat VFX)
      3. assets/models/stage_assets.glb      (Studio Pedestal, Arena Deck Frame, Arena Panel)
    Temp objects are cleaned up afterward so the live Blender showroom stays untouched!
    """
    tmp_col = make_collection("_TMP_GAME_GLB_EXPORT")
    created = []

    def make_export_node(out_name, build_fn, extra_rot=None, scale=1.0):
        root = make_empty(f"_root_{out_name}", (0, 0, 0), tmp_col)
        build_fn(root)
        merged = _join_children_to_origin_mesh(root, out_name, tmp_col, extra_rot_euler=extra_rot, scale_factor=scale)
        # Remove temporary build children + root
        def rm_tree(o):
            for ch in list(o.children):
                rm_tree(ch)
            me = o.data if o.type == "MESH" else None
            bpy.data.objects.remove(o, do_unlink=True)
            if me and me.users == 0:
                bpy.data.meshes.remove(me)
        rm_tree(root)
        if merged:
            created.append(merged)
        return merged

    # -------------------------------------------------------------------------
    # PACK 1: navi_accessories.glb (Helmet Crests, Back Modules, Mega Buster!)
    # -------------------------------------------------------------------------
    acc_objs = []
    # Helmet crests centered at Blender head pivot (0, 0, 0) where head center is at z = +0.088!
    for style, out_name in (
        ("blade_crest", "Acc_Helmet_BladeCrest"),
        ("cyber_visor", "Acc_Helmet_CyberVisor"),
        ("valkyrie", "Acc_Helmet_Valkyrie"),
        ("stealth_cowl", "Acc_Helmet_StealthCowl"),
    ):
        acc_objs.append(
            make_export_node(
                out_name,
                lambda r, st=style: attach_helmet_crest(st, r, mats, tmp_col, head_z=0.088),
            )
        )

    # Back modules centered at backModuleNode pivot (facing -Y forward, hanging toward +Y back in Blender!)
    for style, out_name in (
        ("streamlined", "Acc_Back_Streamlined"),
        ("holo_wings", "Acc_Back_HoloWings"),
        ("data_halo", "Acc_Back_DataHalo"),
        ("aegis_mantle", "Acc_Back_AegisMantle"),
    ):
        acc_objs.append(
            make_export_node(
                out_name,
                lambda r, st=style: attach_back_module(
                    st, r, templates, mats, tmp_col, base_z=0.0, back_y=0.0,
                    glow_mat=mats["cyan_aura"], fabric_mat=mats["cape_red"], trim_mat=mats["gold"],
                ),
            )
        )

    # Mega Buster Morph (built directly from existing Weapon_MegaBuster showroom object in its clean local frame!)
    mb_src = bpy.data.objects.get("Weapon_MegaBuster")
    if mb_src:
        m = _join_children_to_origin_mesh(mb_src, "Acc_Weapon_MegaBuster", tmp_col, scale_factor=0.80)
        if m:
            created.append(m)
            acc_objs.append(m)

    _export_glb_pack(acc_objs, os.path.join(MODELS_DIR, "navi_accessories.glb"))

    # -------------------------------------------------------------------------
    # PACK 2: battle_assets.glb (Arm Weapons, Projectiles, Elemental & VFX!)
    # -------------------------------------------------------------------------
    battle_objs = []

    # Direct clean exports from showroom parent empties (local coordinates are ALREADY exact!)
    direct_battle_specs = [
        # Arm weapon overlays (local -Z down forearm, -Y dorsal sight -> matches weaponNode!)
        ("Weapon_Cannon", "Vfx_ArmCannon", None, 1.0),
        ("Weapon_HiCannon", "Vfx_ArmHiCannon", None, 1.0),
        ("Weapon_CyberSword", "Vfx_ArmSword", None, 1.0),
        ("Weapon_LaserEmitter", "Vfx_ArmLaserEmitter", None, 1.0),
        # Projectiles (normalized so directional ones point along +Z in Blender -> +Y in flutter_scene!)
        ("Proj_BusterShot", "Vfx_BusterShot", (0.0, -math.pi / 2, 0.0), 1.0),
        ("Proj_ChargedBuster", "Vfx_ChargedBuster", None, 1.0),
        ("Proj_CannonShell", "Vfx_CannonShell", None, 1.0),
        ("Proj_HiCannonShell", "Vfx_HiCannonShell", None, 1.0),
        ("Proj_AirHocDisc", "Vfx_AirHocDisc", None, 1.0),
        ("Proj_CrackerBomb", "Vfx_CrackerBomb", None, 1.0),
        ("Proj_SlashCrescent", "Vfx_SlashCrescent", None, 1.0),
        ("Proj_NeoLaserBeam", "Vfx_NeoLaserBeam", (0.0, -math.pi / 2, 0.0), 1.0),
        ("Proj_AreaGrabSpear", "Vfx_AreaGrabSpear", None, 1.0),
        # Elemental & Combat VFX (vertical +Z up in Blender -> +Y up in flutter_scene!)
        ("VFX_FireTower", "Vfx_FireTower", None, 1.0),
        ("VFX_AquaWave", "Vfx_AquaWave", None, 1.0),
        ("VFX_LightningBolt", "Vfx_LightningBolt", None, 1.0),
        ("VFX_WoodTornado", "Vfx_WoodTornado", None, 1.0),
        ("VFX_Meteor", "Vfx_Meteor", None, 1.0),
        ("VFX_BarrierDome", "Vfx_BarrierDome", None, 1.0),
        ("VFX_TileImpactFlare", "Vfx_TileImpactFlare", None, 1.0),
    ]
    for src_name, out_name, extra_rot, sc in direct_battle_specs:
        src = bpy.data.objects.get(src_name)
        if src:
            m = _join_children_to_origin_mesh(src, out_name, tmp_col, extra_rot_euler=extra_rot, scale_factor=sc)
            if m:
                created.append(m)
                battle_objs.append(m)

    # Single unit-radius glossy Deletion Bubble (scaled dynamically per bubble in Flutter!)
    def build_unit_bubble(r):
        add_sphere("UnitBubble_Out", (0, 0, 0), 1.0, mats["cyan_aura"], tmp_col, parent=r, segs=16, rings=10)
        add_sphere("UnitBubble_Core", (0, -0.10, 0.10), 0.46, mats["white_hot"], tmp_col, parent=r, segs=12, rings=8)
        add_sphere("UnitBubble_Glint", (-0.30, -0.30, 0.34), 0.20, mats["white_hot"], tmp_col, parent=r, segs=10, rings=6)

    battle_objs.append(make_export_node("Vfx_DeletionBubble", build_unit_bubble))

    _export_glb_pack(battle_objs, os.path.join(MODELS_DIR, "battle_assets.glb"))

    # -------------------------------------------------------------------------
    # PACK 3: stage_assets.glb (Studio Pedestal, Arena Deck Frame, Arena Panel!)
    # -------------------------------------------------------------------------
    stage_objs = []
    ped_src = bpy.data.objects.get("Stage_StudioPedestal")
    if ped_src:
        m = _join_children_to_origin_mesh(ped_src, "Stage_StudioPedestal", tmp_col, scale_factor=1.0)
        if m:
            created.append(m)
            stage_objs.append(m)

    # Single beveled Arena Battle Panel (exact 1.30 x 1.30 x 0.12m tile size matching CyberArenaStage!)
    def build_single_panel(r):
        add_box("ArenaTile_Beveled", (0, 0, 0), (1.30, 1.30, 0.12), mats["panel_blue"], tmp_col, parent=r, bevel=0.022)

    stage_objs.append(make_export_node("Stage_ArenaPanel", build_single_panel))

    # Clean beveled Arena Outer Deck Frame (matching CyberArenaStage 6x3 grid dimensions: 6*1.44 x 3*1.44!)
    def build_arena_frame(r):
        add_box("Deck_Plinth", (0, 0, -0.14), (9.20, 4.90, 0.16), mats["arena_frame"], tmp_col, parent=r, bevel=0.03)
        add_box("Deck_CenterDiv", (0, 0, -0.02), (0.06, 4.46, 0.05), mats["white_hot"], tmp_col, parent=r, bevel=0.008)
        for side, mat_e in ((-1.0, mats["cyan_glow"]), (1.0, mats["crimson"])):
            add_box(f"Deck_RimF_{side}", (side * 2.24, -2.32, -0.02), (4.48, 0.08, 0.06), mat_e, tmp_col, parent=r, bevel=0.008)
            add_box(f"Deck_RimB_{side}", (side * 2.24, 2.32, -0.02), (4.48, 0.08, 0.06), mat_e, tmp_col, parent=r, bevel=0.008)
            add_box(f"Deck_RimS_{side}", (side * 4.50, 0.0, -0.02), (0.08, 4.72, 0.06), mat_e, tmp_col, parent=r, bevel=0.008)

    stage_objs.append(make_export_node("Stage_ArenaDeckFrame", build_arena_frame))

    _export_glb_pack(stage_objs, os.path.join(MODELS_DIR, "stage_assets.glb"))

    # Cleanup all temporary export meshes & collection so showroom stays 100% pristine!
    for o in created:
        me = o.data if o.type == "MESH" else None
        bpy.data.objects.remove(o, do_unlink=True)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    bpy.data.collections.remove(tmp_col)
    bpy.ops.object.select_all(action="DESELECT")


def main():
    reset_scene()
    col_chars = make_collection("01_Characters")
    col_helms = make_collection("02_Helmets_and_Crests")
    col_backs = make_collection("03_Back_Modules")
    col_weaps = make_collection("04_Arm_Weapons")
    col_projs = make_collection("05_Projectiles_and_Ammo")
    col_vfx = make_collection("06_Elemental_and_VFX")
    col_arena = make_collection("07_Arena_and_Stages")
    col_stage = make_collection("08_Showroom_Lights_Labels")
    tmp_col = make_collection("_TMP_TEMPLATES")

    mats = create_palette()
    templates = load_glb_templates(tmp_col)

    build_cat_01_characters(templates, mats, col_chars, col_stage)
    build_cat_02_helmets(templates, mats, col_helms, col_stage)
    build_cat_03_back_modules(templates, mats, col_backs, col_stage)
    build_cat_04_arm_weapons(mats, col_weaps, col_stage)
    build_cat_05_projectiles(mats, col_projs, col_stage)
    build_cat_06_elemental_vfx(mats, col_vfx, col_stage)
    build_cat_07_arena_and_stages(mats, col_arena, col_stage)
    setup_showroom_stage(mats, col_stage)

    # Export all 3 modular game GLB packs directly from this master showroom!
    export_all_game_glbs(templates, mats)

    # Remove temporary template copies
    for obj in list(tmp_col.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(tmp_col)
    bpy.ops.object.select_all(action="DESELECT")

    os.makedirs(os.path.dirname(INVENTORY_BLEND_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=INVENTORY_BLEND_PATH)
    print(f"Built NetNavi Legends 3D Asset Inventory Showroom -> {INVENTORY_BLEND_PATH} ({len(bpy.data.objects)} objects across 8 collections)")


main()
