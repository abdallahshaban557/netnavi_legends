"""NetNavi Legends 3D — Universal Linked-Mesh Instancing Enforcer for Blender.

Converts EVERY repeated component across `blender/netnavi_asset_inventory.blend`
to share canonical **Linked Mesh Data-Blocks** (`obj.data`) with Object-level
material slots (`slot.link = 'OBJECT'`) so:

  - Editing ANY face (`Master_Part_HeadFace`) in Edit Mode (`Tab`) updates
    Aero.EXE, Crimson.EXE, Phantom.EXE, Opponent on Stage, Exploded 14-Limb Rig,
    and ALL 5 Helmet Busts simultaneously!
  - Editing ANY limb/armor piece (`Master_Part_Torso`, `Helmet`, `UpperArm`,
    `Forearm`, `Hand`, `Thigh`, `ShinBoot`, `BackJetpack`) updates EVERY
    character and stand in the entire showroom & battle stage live!
  - Editing ANY Helmet Crest or Back Module on its Row 2 / Row 3 stand updates
    every character wearing it (Row 1 & Battle Stage) live!
  - Editing ANY Arm Cuff updates all 5 arm weapons live!
  - Editing `Component_ArenaPanel` updates all 18 battle stage tiles live!
  - Editing any Studio Pedestal Tick or Halo Crystal updates all copies live!
  - Locks all decorative plinths, rings, and display posts (`hide_select=True`)
    so clicking any model always selects the actual editable asset.
"""

import math
import os
import bpy
import mathutils

PROJECT_ROOT = "/Users/abdallahshaban/dev/github/netnavi_legends"
INV_BLEND = os.path.join(PROJECT_ROOT, "blender", "netnavi_asset_inventory.blend")

PART_DEFS = [
    ("Part_Torso", "Spine", (0.0, 0.0, 0.84)),
    ("Part_HeadFace", "Head", (0.0, 0.0, 1.32)),
    ("Part_Helmet", "Head", (0.0, 0.0, 1.32)),
    ("Part_UpperArm_PosX", "UpperArm.L", (0.160, 0.0, 1.20)),
    ("Part_UpperArm_NegX", "UpperArm.R", (-0.160, 0.0, 1.20)),
    ("Part_Forearm_PosX", "Forearm.L", (0.204, 0.0, 0.99)),
    ("Part_Forearm_NegX", "Forearm.R", (-0.204, 0.0, 0.99)),
    ("Part_Hand_PosX", "Hand.L", (0.216, 0.0, 0.788)),
    ("Part_Hand_NegX", "Hand.R", (-0.216, 0.0, 0.788)),
    ("Part_Thigh_PosX", "Thigh.L", (0.082, 0.0, 0.82)),
    ("Part_Thigh_NegX", "Thigh.R", (-0.082, 0.0, 0.82)),
    ("Part_ShinBoot_PosX", "Shin.L", (0.128, 0.0, 0.47)),
    ("Part_ShinBoot_NegX", "Shin.R", (-0.128, 0.0, 0.47)),
    ("Part_BackJetpack", "Chest", (0.0, 0.09, 1.15)),
]

BONE_DEFAULT_PART = {
    "Spine": "Part_Torso",
    "Pelvis": "Part_Torso",
    "Chest": "Part_BackJetpack",
    "Head": "Part_Helmet",
    "UpperArm.L": "Part_UpperArm_PosX",
    "UpperArm.R": "Part_UpperArm_NegX",
    "Forearm.L": "Part_Forearm_PosX",
    "Forearm.R": "Part_Forearm_NegX",
    "Hand.L": "Part_Hand_PosX",
    "Hand.R": "Part_Hand_NegX",
    "Thigh.L": "Part_Thigh_PosX",
    "Thigh.R": "Part_Thigh_NegX",
    "Shin.L": "Part_ShinBoot_PosX",
    "Shin.R": "Part_ShinBoot_NegX",
    "Foot.L": "Part_ShinBoot_PosX",
    "Foot.R": "Part_ShinBoot_NegX",
}


def _find_mat(prefix: str):
    m = bpy.data.materials.get(prefix)
    if m:
        return m
    for item in bpy.data.materials:
        if item.name.startswith(prefix):
            return item
    return None


def _link_only(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def _parent_to_bone_keep_world(obj, arm_obj, bone_name: str, world_matrix: mathutils.Matrix):
    bone = arm_obj.data.bones[bone_name]
    bone_tail_mat = (
        arm_obj.matrix_world
        @ mathutils.Matrix.Translation(bone.tail_local)
        @ bone.matrix_local.to_3x3().to_4x4()
    )
    obj.parent = arm_obj
    obj.parent_type = "BONE"
    obj.parent_bone = bone_name
    obj.matrix_parent_inverse = bone_tail_mat.inverted()
    obj.matrix_world = world_matrix


def _assign_linked_mesh(obj, master_mesh, mat_overrides=None):
    """Links `obj.data` to `master_mesh` and applies Object-level material overrides
    matching `master_mesh`'s material slot order cleanly!"""
    # Capture existing object materials by slot index if no explicit map provided
    old_mats = [s.material for s in obj.material_slots]
    old_mesh = obj.data
    obj.data = master_mesh

    for i, base_mat in enumerate(master_mesh.materials):
        slot = obj.material_slots[i]
        slot.link = "OBJECT"
        chosen = base_mat
        if mat_overrides is not None and base_mat is not None:
            for prefix, repl in mat_overrides.items():
                if base_mat.name.startswith(prefix) and repl is not None:
                    chosen = repl
                    break
        elif mat_overrides is None and i < len(old_mats) and old_mats[i] is not None:
            chosen = old_mats[i]
        slot.material = chosen

    if old_mesh and old_mesh is not master_mesh and old_mesh.users == 0:
        bpy.data.meshes.remove(old_mesh)


def _bake_14_master_character_meshes(arm_obj):
    """Bakes the 14 canonical `Master_Part_*` meshes at exact anatomical pivots from
    `Aero_Armature`'s current rest-pose meshes (preserving FaceSkin & EyeMaterial UVs!)."""
    prev_loc = arm_obj.location.copy()
    prev_rot = arm_obj.rotation_euler.copy()
    prev_scale = arm_obj.scale.copy()
    prev_pose = arm_obj.data.pose_position

    arm_obj.data.pose_position = "REST"
    arm_obj.location = (0.0, 0.0, 0.0)
    arm_obj.rotation_euler = (0.0, 0.0, 0.0)
    arm_obj.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    # Check if already converted to 14 Master_Part_* meshes
    existing = {}
    for part_name, _, _ in PART_DEFS:
        m = bpy.data.meshes.get(f"Master_{part_name}")
        if m is not None:
            existing[part_name] = m
    if len(existing) == len(PART_DEFS):
        arm_obj.location = prev_loc
        arm_obj.rotation_euler = prev_rot
        arm_obj.scale = prev_scale
        arm_obj.data.pose_position = prev_pose
        bpy.context.view_layer.update()
        return existing

    grouped = {part_name: [] for part_name, _, _ in PART_DEFS}
    for obj in list(arm_obj.children):
        if obj.type != "MESH":
            continue
        pn = obj.get("netnavi_part")
        if pn not in grouped and obj.parent_type == "BONE":
            pn = BONE_DEFAULT_PART.get(obj.parent_bone)
        if pn in grouped:
            grouped[pn].append(obj)

    tmp_col = bpy.data.collections.new("_TMP_MASTER_PARTS")
    bpy.context.scene.collection.children.link(tmp_col)
    deps = bpy.context.evaluated_depsgraph_get()
    master_meshes = {}

    try:
        for part_name, _, pivot_bl in PART_DEFS:
            srcs = grouped.get(part_name, [])
            if not srcs:
                # Fallback to Exploded_Part_* if present
                ex = bpy.data.objects.get(f"Exploded_{part_name}")
                if ex and ex.type == "MESH":
                    m = ex.data.copy()
                    m.name = f"Master_{part_name}"
                    master_meshes[part_name] = m
                continue

            clones = []
            for src in srcs:
                ev = src.evaluated_get(deps)
                me = bpy.data.meshes.new_from_object(ev)
                for i, slot in enumerate(src.material_slots):
                    if i < len(me.materials) and slot.material is not None:
                        me.materials[i] = slot.material
                dup = bpy.data.objects.new(f"_mk_{src.name}", me)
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
            px, py, pz = pivot_bl
            merged.data.transform(mathutils.Matrix.Translation((-px, -py, -pz)))
            me_final = merged.data
            me_final.name = f"Master_{part_name}"
            me_final.use_fake_user = True
            master_meshes[part_name] = me_final
            bpy.data.objects.remove(merged, do_unlink=True)
    finally:
        if tmp_col.name in bpy.data.collections:
            bpy.data.collections.remove(tmp_col)
        arm_obj.location = prev_loc
        arm_obj.rotation_euler = prev_rot
        arm_obj.scale = prev_scale
        arm_obj.data.pose_position = prev_pose
        bpy.context.view_layer.update()

    return master_meshes


def link_all_inventory_meshes():
    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    col_chars = bpy.data.collections["01_Characters"]
    col_arena = bpy.data.collections["07_Arena_and_Stages"]
    arm = bpy.data.objects["Aero_Armature"]

    # 1. Bake/get the 14 canonical Master_Part_* linked mesh data-blocks
    masters = _bake_14_master_character_meshes(arm)

    # 2. Replace Aero_Armature's 57 sub-meshes with 14 clean bone-parented Linked Instances!
    prev_pose = arm.data.pose_position
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    arm_world = arm.matrix_world.copy()

    old_arm_children = [ch for ch in list(arm.children) if ch.type == "MESH"]
    already_14 = (
        len(old_arm_children) == len(PART_DEFS)
        and all(ch.data is masters.get(ch.get("netnavi_part")) for ch in old_arm_children)
    )
    if not already_14:
        for ch in old_arm_children:
            me = ch.data
            bpy.data.objects.remove(ch, do_unlink=True)
            if me and me.users == 0:
                bpy.data.meshes.remove(me)
        for part_name, bone_name, pivot_bl in PART_DEFS:
            me = masters[part_name]
            obj = bpy.data.objects.new(f"Aero_{part_name}", me)
            obj["netnavi_part"] = part_name
            _link_only(obj, col_arena)
            world_m = arm_world @ mathutils.Matrix.Translation(pivot_bl)
            _parent_to_bone_keep_world(obj, arm, bone_name, world_m)
            for i, m in enumerate(me.materials):
                obj.material_slots[i].link = "OBJECT"
                obj.material_slots[i].material = m

    arm.data.pose_position = prev_pose
    bpy.context.view_layer.update()

    # 3. Replace Char_Aero_EXE (Row 1 front plinth) with 14 clean Linked Instances of Master_Part_*!
    aero_static = bpy.data.objects.get("Char_Aero_EXE")
    if aero_static is not None:
        for ch in list(aero_static.children):
            me = ch.data if ch.type == "MESH" else None
            bpy.data.objects.remove(ch, do_unlink=True)
            if me and me.users == 0:
                bpy.data.meshes.remove(me)
        for part_name, _, pivot_bl in PART_DEFS:
            me = masters[part_name]
            obj = bpy.data.objects.new(f"Aero_EXE_{part_name}", me)
            obj.location = pivot_bl
            _link_only(obj, col_chars)
            obj.parent = aero_static
            for i, m in enumerate(me.materials):
                obj.material_slots[i].link = "OBJECT"
                obj.material_slots[i].material = m

    # 4. Re-link ALL other characters, Opponent on Stage, Exploded Rig, Helmet Busts & Back Jetpacks!
    crimson_map = {
        "PrimaryArmor": _find_mat("Inv_CrimsonArmor"),
        "PrimaryDeep": _find_mat("Inv_CrimsonDeep"),
        "SecondaryTrim": _find_mat("Inv_ChromeSilver"),
        "SuitStripe": _find_mat("Inv_GoldTrim"),
        "GlowCore": _find_mat("Inv_GoldGlow"),
    }
    phantom_map = {
        "PrimaryArmor": _find_mat("Inv_VioletArmor"),
        "PrimaryDeep": _find_mat("Inv_VioletDeep"),
        "SecondaryTrim": _find_mat("Inv_ChromeSilver"),
        "SuitStripe": _find_mat("Inv_MintGlow"),
        "GlowCore": _find_mat("Inv_MintGlow"),
    }
    helmet_maps = {
        "aero_fin": {},
        "blade_crest": {
            "PrimaryArmor": _find_mat("Inv_CrimsonArmor"),
            "SecondaryTrim": _find_mat("Inv_ChromeSilver"),
            "SuitStripe": _find_mat("Inv_GoldTrim"),
        },
        "cyber_visor": {
            "PrimaryArmor": _find_mat("Inv_VioletArmor"),
            "SecondaryTrim": _find_mat("Inv_ChromeSilver"),
            "SuitStripe": _find_mat("Inv_MintGlow"),
        },
        "valkyrie": {
            "PrimaryArmor": _find_mat("Inv_CobaltArmor"),
            "SecondaryTrim": _find_mat("Inv_GoldTrim"),
            "SuitStripe": _find_mat("Inv_AquaTrim"),
        },
        "stealth_cowl": {
            "PrimaryArmor": _find_mat("Inv_Gunmetal"),
            "SecondaryTrim": _find_mat("Inv_AquaTrim"),
            "SuitStripe": _find_mat("Inv_CyanGlow"),
        },
    }

    relinked_parts = 0
    for obj in list(bpy.data.objects):
        if obj.type != "MESH" or obj.parent == arm or obj.parent == aero_static:
            continue
        name = obj.name.split(".")[0]
        matched_part = None
        for part_name, _, _ in PART_DEFS:
            if name.endswith(part_name):
                matched_part = part_name
                break
        if matched_part is None:
            if name.endswith("_HeadFace"):
                matched_part = "Part_HeadFace"
            elif name.endswith("_Helmet"):
                matched_part = "Part_Helmet"
            elif name.endswith(("_Jetpack", "_MiniPack")):
                matched_part = "Part_BackJetpack"

        if matched_part and matched_part in masters:
            # Determine exact per-instance material map
            if "Crimson" in name or (obj.parent and "Crimson" in obj.parent.name):
                mmap = crimson_map
            elif "Phantom" in name or (obj.parent and "Phantom" in obj.parent.name):
                mmap = phantom_map
            elif obj.parent and obj.parent.name.startswith("HelmetStyle_"):
                st = obj.parent.name[len("HelmetStyle_"):]
                mmap = helmet_maps.get(st, {})
            else:
                mmap = {}
            _assign_linked_mesh(obj, masters[matched_part], mat_overrides=mmap)
            relinked_parts += 1

    # 5. Link Helmet Crests & Back Modules between Row 2/3 Stands <-> Characters & Battle Opponent!
    #    Canonical master = the Row 2 / Row 3 showcase stand mesh (so editing the stand updates every Navi!)
    def link_by_suffix(master_parent_name: str, follower_parent_names: list[str], child_key_fn):
        mp = bpy.data.objects.get(master_parent_name)
        if not mp:
            return 0
        master_by_key = {}
        for ch in mp.children:
            if ch.type == "MESH":
                k = child_key_fn(ch.name.split(".")[0])
                if k:
                    ch.data.name = f"Master_{k}"
                    master_by_key[k] = ch.data
                    # Ensure master itself uses Object-linked material slots so stand colors stay independent
                    for s in ch.material_slots:
                        mat = s.material
                        s.link = "OBJECT"
                        s.material = mat
        count = 0
        for fp_name in follower_parent_names:
            fp = bpy.data.objects.get(fp_name)
            if not fp:
                continue
            for ch in fp.children:
                if ch.type != "MESH":
                    continue
                k = child_key_fn(ch.name.split(".")[0])
                if k in master_by_key:
                    _assign_linked_mesh(ch, master_by_key[k], mat_overrides=None)
                    count += 1
        return count

    linked_acc = 0
    # Blade Crest: Row 2 stand -> Crimson (Row 1) & Opponent Crimson (Battle Stage)
    linked_acc += link_by_suffix(
        "HelmetStyle_blade_crest",
        ["Char_Crimson_EXE", "Stage_Opponent_Crimson"],
        lambda n: next((t for t in ("Crest_VFin_L", "Crest_VFin_R", "Crest_Gem") if t in n), None),
    )
    # Cyber Visor: Row 2 stand -> Phantom (Row 1)
    linked_acc += link_by_suffix(
        "HelmetStyle_cyber_visor",
        ["Char_Phantom_EXE"],
        lambda n: next((t for t in ("Visor_Ant_L", "Visor_Ant_R", "Visor_ChinMask") if t in n), None),
    )
    # Aegis Mantle Cape: Row 3 stand -> Crimson (Row 1) & Opponent Crimson (Battle Stage)
    linked_acc += link_by_suffix(
        "BackModule_aegis_mantle",
        ["Char_Crimson_EXE", "Stage_Opponent_Crimson"],
        lambda n: "Cape_Collar" if "Cape_Collar" in n else ("Cape" if n.endswith("_Cape") else None),
    )
    # Holo Wings: Row 3 stand -> Phantom (Row 1)
    linked_acc += link_by_suffix(
        "BackModule_holo_wings",
        ["Char_Phantom_EXE"],
        lambda n: next((t for t in ("UpperWing_L", "UpperWing_R", "LowerWing_L", "LowerWing_R") if t in n), None),
    )

    # 6. Link repeated hardware & prop sub-components across weapons, pedestal & VFX!
    def link_group_to_first(objs, master_name: str):
        valid = [o for o in objs if o is not None and o.type == "MESH"]
        if len(valid) < 2:
            return 0
        master_me = valid[0].data
        master_me.name = master_name
        for o in valid:
            _assign_linked_mesh(o, master_me, mat_overrides=None)
        return len(valid)

    # All 5 arm weapon cuffs + cuff trim rings!
    cuffs = [bpy.data.objects.get(n) for n in ("MegaBuster_Cuff", "Weapon_Cannon_Cuff", "Weapon_HiCannon_Cuff", "Sword_Cuff", "Laser_Cuff")]
    cuff_trims = [bpy.data.objects.get(n) for n in ("MegaBuster_CuffTrim", "Weapon_Cannon_CuffTrim", "Weapon_HiCannon_CuffTrim", "Sword_CuffTrim", "Laser_CuffTrim")]
    n_cuffs = link_group_to_first(cuffs, "Master_ArmCuff")
    n_cuff_trims = link_group_to_first(cuff_trims, "Master_ArmCuffTrim")

    # All 16 Studio Pedestal gold rim ticks!
    ped_ticks = [o for o in bpy.data.objects if o.name.startswith("StudioPed_Tick_")]
    n_ticks = link_group_to_first(ped_ticks, "Master_StudioPedestal_Tick")

    # All 4 Data Halo crystals!
    halo_crystals = [o for o in bpy.data.objects if o.name.startswith("BackModule_data_halo_Crystal_")]
    n_crystals = link_group_to_first(halo_crystals, "Master_Halo_Crystal")

    # All 4 AirHoc vanes!
    vanes = [o for o in bpy.data.objects if o.name.startswith("AirHoc_Vane_")]
    n_vanes = link_group_to_first(vanes, "Master_AirHoc_Vane")

    # All 4 CrackerBomb lenses!
    lenses = [o for o in bpy.data.objects if o.name.startswith("Bomb_Lens_")]
    n_lenses = link_group_to_first(lenses, "Master_Bomb_Lens")

    # All 8 WoodTornado leaves!
    leaves = [o for o in bpy.data.objects if o.name.startswith("Tornado_Leaf_")]
    n_leaves = link_group_to_first(leaves, "Master_Tornado_Leaf")

    # 7. Lock decorative showroom plinths, rings, stands & posts so user NEVER misclicks them!
    locked = 0
    for obj in bpy.data.objects:
        base = obj.name.split(".")[0]
        if base.endswith(("_Plinth", "_Ring", "_Post")) or base.startswith(("Stand_", "BackStand_")):
            obj.hide_select = True
            locked += 1

    # Purge orphaned unreferenced meshes cleanly
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)

    # Report verification summary!
    print("=== UNIVERSAL LINKED MESH AUDIT ===")
    for pn in ("Part_HeadFace", "Part_Helmet", "Part_Torso", "Part_ShinBoot_NegX", "Part_BackJetpack"):
        m = masters[pn]
        print(f"  {m.name}: {m.users} linked users")
    pm = bpy.data.meshes.get("ArenaPanel_Master_Mesh")
    if pm:
        print(f"  {pm.name}: {pm.users} linked users")
    print(f"  Re-linked character/bust/jetpack parts: {relinked_parts}")
    print(f"  Re-linked crest/cape/wing accessories: {linked_acc}")
    print(f"  Linked arm cuffs: {n_cuffs}, cuff trims: {n_cuff_trims}, pedestal ticks: {n_ticks}, crystals: {n_crystals}, vanes: {n_vanes}, lenses: {n_lenses}, leaves: {n_leaves}")
    print(f"  Locked decorative plinths/stands: {locked}")

    bpy.ops.wm.save_as_mainfile(filepath=INV_BLEND)
    print(f"Saved fully linked master inventory -> {INV_BLEND}")


link_all_inventory_meshes()
