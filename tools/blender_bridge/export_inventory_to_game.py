"""NetNavi Legends 3D — Non-Destructive Blender Inventory -> Game GLB Exporter.

Reads whatever is currently in `blender/netnavi_asset_inventory.blend` (including
any manual edits or brand-new models you sculpted/added in Blender!) and exports
pivot-aligned, multi-material-merged GLB packs straight into `assets/models/`:

  - assets/models/navi_accessories.glb  (02_Helmets_and_Crests, 03_Back_Modules, Mega Buster)
  - assets/models/battle_assets.glb     (04_Arm_Weapons, 05_Projectiles_and_Ammo, 06_Elemental_and_VFX)
  - assets/models/stage_assets.glb      (07_Arena_and_Stages)
  - assets/models/<custom_char>.glb     (Any NEW custom `Char_*` added to 01_Characters)

NEVER overwrites or rebuilds `blender/netnavi_asset_inventory.blend`.

Usage:
  1. Against your live open Blender window (via bridge):
     python3 tools/blender_bridge/blender_ctl.py exec-file tools/blender_bridge/export_inventory_to_game.py

  2. Headless from the saved .blend file:
     /Applications/Blender.app/Contents/MacOS/Blender --background \
       blender/netnavi_asset_inventory.blend \
       --python tools/blender_bridge/export_inventory_to_game.py
"""

import math
import os
import re
import bpy
import mathutils

PROJECT_ROOT = "/Users/abdallahshaban/dev/github/netnavi_legends"
MODELS_DIR = os.path.join(PROJECT_ROOT, "assets", "models")

# Showroom display helpers that should never be exported as game assets
_IGNORE_SUFFIXES = ("_Plinth", "_Ring", "_Post")
_IGNORE_PREFIXES = ("Stand_", "BackStand_", "Label_", "Showroom_", "Floor_")


def _clean_identifier(name: str) -> str:
    """Strips Blender numeric copy suffixes (.001) and normalizes to Pascal/underscore."""
    base = name.split(".")[0]
    cleaned = re.sub(r"[^A-Za-z0-9_]+", "_", base).strip("_")
    return cleaned or "CustomAsset"


def _is_showroom_helper(obj) -> bool:
    name = obj.name.split(".")[0]
    if obj.type not in ("EMPTY", "MESH"):
        return True
    if name.endswith(_IGNORE_SUFFIXES) or name.startswith(_IGNORE_PREFIXES):
        return True
    return False


def _top_level_objects_in_collection(col_name: str):
    """Returns top-level objects (parent is None or parent outside collection) in `col_name`."""
    col = bpy.data.collections.get(col_name)
    if col is None:
        return []
    col_objs = set(col.objects)
    roots = []
    for obj in col.objects:
        if obj.parent is None or obj.parent not in col_objs:
            if not _is_showroom_helper(obj):
                roots.append(obj)
    return sorted(roots, key=lambda o: o.name)


def _join_object_to_origin_mesh(
    root_obj,
    out_name: str,
    tmp_col,
    extra_rot_euler=None,
    scale_vec=(1.0, 1.0, 1.0),
    offset_vec=(0.0, 0.0, 0.0),
    skip_predicate=None,
):
    """Duplicates all meshes in `root_obj` (including `root_obj` itself if MESH),
    bakes them into `root_obj`'s local origin frame, merges into ONE multi-material
    mesh named `out_name`, and leaves the original showroom objects untouched."""
    deps = bpy.context.evaluated_depsgraph_get()
    inv_root = root_obj.matrix_world.inverted()

    rot_m = (
        mathutils.Euler(extra_rot_euler, "XYZ").to_matrix().to_4x4()
        if extra_rot_euler
        else mathutils.Matrix.Identity(4)
    )
    sc_m = mathutils.Matrix.Diagonal((scale_vec[0], scale_vec[1], scale_vec[2], 1.0))
    tr_m = mathutils.Matrix.Translation(offset_vec)
    xf_post = tr_m @ sc_m @ rot_m

    meshes = []

    def gather(obj):
        if obj.type == "MESH":
            if skip_predicate is None or not skip_predicate(obj):
                meshes.append(obj)
        for ch in obj.children:
            gather(ch)

    gather(root_obj)
    if not meshes:
        return None

    clones = []
    for src in meshes:
        ev = src.evaluated_get(deps)
        me = bpy.data.meshes.new_from_object(ev)
        dup = bpy.data.objects.new(f"_exp_{src.name}", me)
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
    merged["_export_name"] = out_name
    merged.data.name = f"{out_name}_Mesh"
    merged.location = (0.0, 0.0, 0.0)
    merged.rotation_euler = (0.0, 0.0, 0.0)
    merged.scale = (1.0, 1.0, 1.0)
    return merged


def _export_glb_pack(objs, glb_path: str):
    valid = [o for o in objs if o is not None]
    if not valid:
        print(f"[SKIP] No objects to export for {glb_path}")
        return
    # Avoid Blender `.001` collision suffixes in exported glTF node names when
    # a showroom object happens to share the same base name (e.g. Stage_StudioPedestal).
    temporarily_renamed = []
    try:
        for o in valid:
            desired = o.get("_export_name", o.name)
            if o.name != desired:
                existing = bpy.data.objects.get(desired)
                if existing is not None and existing is not o:
                    existing.name = f"__tmp_orig_{desired}"
                    temporarily_renamed.append((existing, desired))
                o.name = desired

        bpy.ops.object.select_all(action="DESELECT")
        for o in valid:
            o.select_set(True)
        bpy.context.view_layer.objects.active = valid[0]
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
        size_kb = os.path.getsize(glb_path) / 1024.0
        names = ", ".join(o.name for o in valid)
        print(f"[EXPORTED] {os.path.basename(glb_path)} ({size_kb:.1f} KB, {len(valid)} assets): {names}")
    finally:
        for o in valid:
            if o.name.startswith(("Stage_", "Acc_", "Vfx_", "Part_")):
                o.name = f"__exp_done_{o.name}"
        for existing, orig_name in temporarily_renamed:
            existing.name = orig_name


def _build_unit_deletion_bubble_from_scene(tmp_col):
    """Builds a unit-radius `Vfx_DeletionBubble` using existing showroom materials
    (`Inv_CyanAura` / `Inv_WhiteHot`) so user material edits carry over."""
    aura_mat = bpy.data.materials.get("Inv_CyanAura")
    hot_mat = bpy.data.materials.get("Inv_WhiteHot")

    root = bpy.data.objects.new("_root_unit_bubble", None)
    tmp_col.objects.link(root)

    def add_sp(name, loc, radius, mat, segs, rings):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
        o = bpy.context.active_object
        o.name = name
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
        o.data.update()
        if mat:
            o.data.materials.clear()
            o.data.materials.append(mat)
        for c in list(o.users_collection):
            c.objects.unlink(o)
        tmp_col.objects.link(o)
        o.parent = root
        return o

    add_sp("UnitBubble_Out", (0.0, 0.0, 0.0), 1.0, aura_mat, 16, 10)
    add_sp("UnitBubble_Core", (0.0, -0.10, 0.10), 0.46, hot_mat, 12, 8)
    add_sp("UnitBubble_Glint", (-0.30, -0.30, 0.34), 0.20, hot_mat, 10, 6)

    merged = _join_object_to_origin_mesh(root, "Vfx_DeletionBubble", tmp_col)
    for ch in list(root.children):
        me = ch.data if ch.type == "MESH" else None
        bpy.data.objects.remove(ch, do_unlink=True)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    bpy.data.objects.remove(root, do_unlink=True)
    return merged


def export_inventory_to_game():
    # Ensure Object Mode without disturbing user scene permanently
    prev_active = bpy.context.view_layer.objects.active
    prev_selected = list(bpy.context.selected_objects)
    if prev_active and prev_active.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    tmp_col = bpy.data.collections.new("_TMP_LIVE_INVENTORY_EXPORT")
    bpy.context.scene.collection.children.link(tmp_col)
    created = []

    def track(obj):
        if obj is not None:
            created.append(obj)
        return obj

    try:
        # =====================================================================
        # PACK 1: assets/models/navi_accessories.glb
        # =====================================================================
        acc_objs = []

        # 02_Helmets_and_Crests
        known_helmets = {
            "HelmetStyle_blade_crest": "Acc_Helmet_BladeCrest",
            "HelmetStyle_cyber_visor": "Acc_Helmet_CyberVisor",
            "HelmetStyle_valkyrie": "Acc_Helmet_Valkyrie",
            "HelmetStyle_stealth_cowl": "Acc_Helmet_StealthCowl",
        }
        skip_bust_parts = lambda o: o.name.split(".")[0].endswith(("_HeadFace", "_Helmet"))

        for obj in _top_level_objects_in_collection("02_Helmets_and_Crests"):
            base = obj.name.split(".")[0]
            if base == "HelmetStyle_aero_fin":
                continue  # Base helmet already lives in aero_netnavi.glb
            if base in known_helmets:
                out_name = known_helmets[base]
            elif base.startswith("Acc_"):
                out_name = base
            else:
                out_name = f"Acc_Helmet_{_clean_identifier(base)}"
            m = track(_join_object_to_origin_mesh(obj, out_name, tmp_col, skip_predicate=skip_bust_parts))
            if m:
                acc_objs.append(m)

        # 03_Back_Modules
        known_backs = {
            "BackModule_streamlined": "Acc_Back_Streamlined",
            "BackModule_holo_wings": "Acc_Back_HoloWings",
            "BackModule_data_halo": "Acc_Back_DataHalo",
            "BackModule_aegis_mantle": "Acc_Back_AegisMantle",
        }
        for obj in _top_level_objects_in_collection("03_Back_Modules"):
            base = obj.name.split(".")[0]
            if base == "BackModule_jet_thrusters":
                continue  # Base jetpack lives in aero_netnavi.glb (Part_BackJetpack)
            if base in known_backs:
                out_name = known_backs[base]
            elif base.startswith("Acc_"):
                out_name = base
            else:
                out_name = f"Acc_Back_{_clean_identifier(base)}"
            m = track(_join_object_to_origin_mesh(obj, out_name, tmp_col))
            if m:
                acc_objs.append(m)

        # Mega Buster (and any custom `Acc_*` weapon) from 04_Arm_Weapons
        mb_obj = bpy.data.objects.get("Weapon_MegaBuster")
        if mb_obj:
            m = track(_join_object_to_origin_mesh(mb_obj, "Acc_Weapon_MegaBuster", tmp_col, scale_vec=(0.80, 0.80, 0.80)))
            if m:
                acc_objs.append(m)

        for obj in _top_level_objects_in_collection("04_Arm_Weapons"):
            base = obj.name.split(".")[0]
            if base.startswith("Acc_") and base != "Acc_Weapon_MegaBuster":
                m = track(_join_object_to_origin_mesh(obj, base, tmp_col))
                if m:
                    acc_objs.append(m)

        _export_glb_pack(acc_objs, os.path.join(MODELS_DIR, "navi_accessories.glb"))

        # =====================================================================
        # PACK 2: assets/models/battle_assets.glb
        # =====================================================================
        battle_objs = []

        # 04_Arm_Weapons -> Vfx_Arm*
        known_arm_weapons = {
            "Weapon_Cannon": "Vfx_ArmCannon",
            "Weapon_HiCannon": "Vfx_ArmHiCannon",
            "Weapon_CyberSword": "Vfx_ArmSword",
            "Weapon_LaserEmitter": "Vfx_ArmLaserEmitter",
        }
        for obj in _top_level_objects_in_collection("04_Arm_Weapons"):
            base = obj.name.split(".")[0]
            if base == "Weapon_MegaBuster" or base.startswith("Acc_"):
                continue
            if base in known_arm_weapons:
                out_name = known_arm_weapons[base]
            elif base.startswith("Vfx_"):
                out_name = base
            else:
                out_name = f"Vfx_Arm_{_clean_identifier(base)}"
            m = track(_join_object_to_origin_mesh(obj, out_name, tmp_col))
            if m:
                battle_objs.append(m)

        # 05_Projectiles_and_Ammo -> Vfx_*
        known_projectiles = {
            "Proj_BusterShot": ("Vfx_BusterShot", (0.0, -math.pi / 2, 0.0)),
            "Proj_ChargedBuster": ("Vfx_ChargedBuster", None),
            "Proj_CannonShell": ("Vfx_CannonShell", None),
            "Proj_HiCannonShell": ("Vfx_HiCannonShell", None),
            "Proj_AirHocDisc": ("Vfx_AirHocDisc", None),
            "Proj_CrackerBomb": ("Vfx_CrackerBomb", None),
            "Proj_SlashCrescent": ("Vfx_SlashCrescent", None),
            "Proj_NeoLaserBeam": ("Vfx_NeoLaserBeam", (0.0, -math.pi / 2, 0.0)),
            "Proj_AreaGrabSpear": ("Vfx_AreaGrabSpear", None),
        }
        for obj in _top_level_objects_in_collection("05_Projectiles_and_Ammo"):
            base = obj.name.split(".")[0]
            if base in known_projectiles:
                out_name, extra_rot = known_projectiles[base]
            elif base.startswith("Vfx_"):
                out_name, extra_rot = base, None
            else:
                out_name, extra_rot = f"Vfx_{_clean_identifier(base)}", None
            m = track(_join_object_to_origin_mesh(obj, out_name, tmp_col, extra_rot_euler=extra_rot))
            if m:
                battle_objs.append(m)

        # 06_Elemental_and_VFX -> Vfx_*
        known_vfx = {
            "VFX_FireTower": "Vfx_FireTower",
            "VFX_AquaWave": "Vfx_AquaWave",
            "VFX_LightningBolt": "Vfx_LightningBolt",
            "VFX_WoodTornado": "Vfx_WoodTornado",
            "VFX_Meteor": "Vfx_Meteor",
            "VFX_BarrierDome": "Vfx_BarrierDome",
            "VFX_TileImpactFlare": "Vfx_TileImpactFlare",
        }
        has_explicit_unit_bubble = False
        for obj in _top_level_objects_in_collection("06_Elemental_and_VFX"):
            base = obj.name.split(".")[0]
            if base == "VFX_DeletionBubbles":
                continue  # Multi-bubble cluster is for showroom display; single unit bubble exported below
            if base == "Vfx_DeletionBubble":
                has_explicit_unit_bubble = True
                out_name = "Vfx_DeletionBubble"
            elif base in known_vfx:
                out_name = known_vfx[base]
            elif base.startswith("Vfx_"):
                out_name = base
            else:
                out_name = f"Vfx_{_clean_identifier(base)}"
            m = track(_join_object_to_origin_mesh(obj, out_name, tmp_col))
            if m:
                battle_objs.append(m)

        if not has_explicit_unit_bubble:
            m = track(_build_unit_deletion_bubble_from_scene(tmp_col))
            if m:
                battle_objs.append(m)

        _export_glb_pack(battle_objs, os.path.join(MODELS_DIR, "battle_assets.glb"))

        # =====================================================================
        # PACK 3: assets/models/stage_assets.glb
        # =====================================================================
        stage_objs = []
        exported_stage_names = set()

        for obj in _top_level_objects_in_collection("07_Arena_and_Stages"):
            base = obj.name.split(".")[0]
            if base == "Stage_CyberArenaGrid":
                continue  # Handled cleanly below as Stage_ArenaDeckFrame + Stage_ArenaPanel
            out_name = base if base.startswith("Stage_") else f"Stage_{_clean_identifier(base)}"
            m = track(_join_object_to_origin_mesh(obj, out_name, tmp_col))
            if m:
                stage_objs.append(m)
                exported_stage_names.add(out_name)

        arena_grid = bpy.data.objects.get("Stage_CyberArenaGrid")
        if arena_grid is not None:
            # Derive Stage_ArenaPanel from Panel_0_0_Blue if not explicitly overridden
            if "Stage_ArenaPanel" not in exported_stage_names:
                panel_src = bpy.data.objects.get("Panel_0_0_Blue")
                if panel_src is not None:
                    # Showroom panel is 0.96x0.96x0.07; live CyberArenaStage tile is 1.30x1.30x0.12
                    m = track(
                        _join_object_to_origin_mesh(
                            panel_src,
                            "Stage_ArenaPanel",
                            tmp_col,
                            scale_vec=(1.30 / 0.96, 1.30 / 0.96, 0.12 / 0.07),
                        )
                    )
                    if m:
                        stage_objs.append(m)
                        exported_stage_names.add("Stage_ArenaPanel")

            # Derive Stage_ArenaDeckFrame from non-panel children of Stage_CyberArenaGrid
            if "Stage_ArenaDeckFrame" not in exported_stage_names:
                skip_panels = lambda o: o.name.split(".")[0].startswith("Panel_")
                # Scale showroom 6.50x3.35x0.12 deck to live CyberArenaStage 9.20x4.90x0.16
                m = track(
                    _join_object_to_origin_mesh(
                        arena_grid,
                        "Stage_ArenaDeckFrame",
                        tmp_col,
                        scale_vec=(9.20 / 6.50, 4.90 / 3.35, 0.16 / 0.12),
                        offset_vec=(0.0, 0.0, -0.22),
                        skip_predicate=skip_panels,
                    )
                )
                if m:
                    stage_objs.append(m)
                    exported_stage_names.add("Stage_ArenaDeckFrame")

        _export_glb_pack(stage_objs, os.path.join(MODELS_DIR, "stage_assets.glb"))

        # =====================================================================
        # BONUS: Custom New Characters added to 01_Characters
        # =====================================================================
        builtin_chars = {"Char_Aero_EXE", "Char_Crimson_EXE", "Char_Phantom_EXE", "Exploded_14_Limb_Rig"}
        for obj in _top_level_objects_in_collection("01_Characters"):
            base = obj.name.split(".")[0]
            if base in builtin_chars:
                continue
            slug = _clean_identifier(base).lower()
            out_glb = os.path.join(MODELS_DIR, f"{slug}.glb")
            # Export children preserving Part_* hierarchy if modular, else single merged mesh
            part_children = [ch for ch in obj.children if ch.type == "MESH" and ch.name.split(".")[0].startswith("Part_")]
            if part_children:
                char_parts = []
                for ch in part_children:
                    part_name = ch.name.split(".")[0]
                    # Preserve limb's local offset relative to character root
                    m = track(_join_object_to_origin_mesh(ch, part_name, tmp_col))
                    if m:
                        m.location = obj.matrix_world.inverted() @ ch.matrix_world.translation
                        char_parts.append(m)
                _export_glb_pack(char_parts, out_glb)
            else:
                m = track(_join_object_to_origin_mesh(obj, _clean_identifier(base), tmp_col))
                if m:
                    _export_glb_pack([m], out_glb)

    finally:
        # Clean up ALL temporary export objects/meshes so the user's .blend is 100% untouched!
        for o in created:
            me = o.data if o and o.type == "MESH" else None
            if o and o.name in bpy.data.objects:
                bpy.data.objects.remove(o, do_unlink=True)
            if me and me.users == 0:
                bpy.data.meshes.remove(me)
        if tmp_col.name in bpy.data.collections:
            bpy.data.collections.remove(tmp_col)

        bpy.ops.object.select_all(action="DESELECT")
        for o in prev_selected:
            if o and o.name in bpy.data.objects:
                o.select_set(True)
        if prev_active and prev_active.name in bpy.data.objects:
            bpy.context.view_layer.objects.active = prev_active

    print("Sync complete! Run/hot-restart Flutter to load the updated Blender models.")


export_inventory_to_game()
