"""NetNavi Legends 3D — Non-Destructive Rigged Character + NLA Animation Exporter.

Reads whatever is currently in `blender/aero_netnavi.blend` (including ANY custom
keyframes, poses, or brand-new NLA Actions you authored in Blender!) and exports
the clean, 14-limb bone-parented rigged GLB with all NLA animations straight to:

  assets/models/aero_netnavi.glb

Also embeds 4 exact world-aligned Attachment Sockets parented to the live bones:
  - Socket_Helmet  -> bone `Head`      (for Acc_Helmet_* crests & visors)
  - Socket_Back    -> bone `Chest`     (for Acc_Back_* wings, halo, cape)
  - Socket_WeaponR -> bone `Forearm.R` (for Mega Buster, Cannon, Sword, Laser, Muzzle VFX)
  - Socket_HandR   -> bone `Hand.R`    (for hand-mounted effects)

NEVER overwrites or modifies `blender/aero_netnavi.blend`!

Usage:
  1. Against your live open Blender window (with aero_netnavi.blend open):
     python3 tools/blender_bridge/blender_ctl.py exec-file tools/blender_bridge/export_aero_rig_to_game.py

  2. Headless from the saved .blend file:
     /Applications/Blender.app/Contents/MacOS/Blender --background \
       blender/aero_netnavi.blend \
       --python tools/blender_bridge/export_aero_rig_to_game.py
"""

import os
import bpy
import mathutils

PROJECT_ROOT = "/Users/abdallahshaban/dev/github/netnavi_legends"
OUT_GLB_PATH = os.path.join(PROJECT_ROOT, "assets", "models", "aero_netnavi.glb")

# Exact bone -> (Part_name, pivot_world_blender)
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

# World-aligned (identity rotation) attachment sockets parented to animated bones!
SOCKET_DEFS = [
    ("Socket_Helmet", "Head", (0.0, 0.0, 1.32)),
    ("Socket_Back", "Chest", (0.0, 0.09, 1.15)),
    ("Socket_WeaponR", "Forearm.R", (-0.204, 0.0, 0.99)),
    ("Socket_HandR", "Hand.R", (-0.216, 0.0, 0.788)),
]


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


def export_aero_rig_to_game():
    arm_obj = bpy.data.objects.get("Aero_Armature")
    if arm_obj is None or arm_obj.type != "ARMATURE":
        raise RuntimeError("Aero_Armature not found in current .blend file!")

    prev_active = bpy.context.view_layer.objects.active
    prev_selected = list(bpy.context.selected_objects)
    prev_mode = prev_active.mode if prev_active else "OBJECT"
    prev_pose_pos = arm_obj.data.pose_position
    prev_hidden = arm_obj.hide_get()
    prev_hide_vp = arm_obj.hide_viewport

    if prev_active and prev_active.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    # Temporarily switch armature to REST pose so merged meshes bake cleanly at exact bind pivots!
    arm_obj.data.pose_position = "REST"
    arm_obj.hide_viewport = False
    arm_obj.hide_set(False)
    bpy.context.view_layer.update()

    # Gather editable source meshes by Part_* group
    grouped = {part_name: [] for part_name, _, _ in PART_DEFS}
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        col_names = {c.name for c in obj.users_collection}
        if "07_Studio_Lights" in col_names:
            continue
        if obj.name.startswith(("Studio_", "Pedestal_", "_exp_")):
            continue
        part_name = obj.get("netnavi_part")
        if part_name not in grouped and obj.parent == arm_obj and obj.parent_type == "BONE":
            part_name = BONE_DEFAULT_PART.get(obj.parent_bone)
        if part_name in grouped:
            grouped[part_name].append(obj)

    tmp_col = bpy.data.collections.new("_TMP_AERO_RIG_EXPORT")
    bpy.context.scene.collection.children.link(tmp_col)
    created_objs = []
    deps = bpy.context.evaluated_depsgraph_get()

    # Track NLA mute states so we can unmute all tracks during export and restore afterward
    nla_prev_mute = []
    if arm_obj.animation_data:
        for tr in arm_obj.animation_data.nla_tracks:
            nla_prev_mute.append((tr, tr.mute))

    try:
        # 1. Build 14 clean merged, pivot-aligned Part_* meshes parented to Aero_Armature bones
        for part_name, bone_name, pivot_bl in PART_DEFS:
            srcs = grouped.get(part_name, [])
            if not srcs:
                print(f"[WARN] No source meshes found for {part_name}")
                continue
            clones = []
            for src in srcs:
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

            px, py, pz = pivot_bl
            merged.data.transform(mathutils.Matrix.Translation((-px, -py, -pz)))
            world_mat = mathutils.Matrix.Translation((px, py, pz))
            _parent_to_bone_keep_world(merged, arm_obj, bone_name, world_mat)
            created_objs.append(merged)

        # 2. Build 4 exact world-aligned Socket_* empties parented to animated bones
        for sock_name, bone_name, pivot_bl in SOCKET_DEFS:
            sock = bpy.data.objects.new(sock_name, None)
            sock.empty_display_type = "PLAIN_AXES"
            sock.empty_display_size = 0.05
            tmp_col.objects.link(sock)
            _parent_to_bone_keep_world(sock, arm_obj, bone_name, mathutils.Matrix.Translation(pivot_bl))
            created_objs.append(sock)

        # 3. Switch armature to POSE mode & unmute all NLA tracks so glTF exports EVERY Action!
        arm_obj.data.pose_position = "POSE"
        for tr, _ in nla_prev_mute:
            tr.mute = False
        bpy.context.view_layer.update()

        bpy.ops.object.select_all(action="DESELECT")
        arm_obj.select_set(True)
        for o in created_objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = arm_obj

        os.makedirs(os.path.dirname(OUT_GLB_PATH), exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=OUT_GLB_PATH,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=False,  # Keep bone parenting & animations intact (meshes already evaluated!)
            export_materials="EXPORT",
            export_texcoords=True,
            export_normals=True,
            export_animations=True,
            export_animation_mode="NLA_TRACKS",
            export_nla_strips=True,
            export_nla_strips_merged_animation_name="Animation",
            export_optimize_animation_size=True,
            export_force_sampling=True,
            export_frame_step=1,
            export_rest_position_armature=True,
        )

        size_kb = os.path.getsize(OUT_GLB_PATH) / 1024.0
        track_names = [tr.name for tr, _ in nla_prev_mute]
        print(
            f"[EXPORTED] {os.path.basename(OUT_GLB_PATH)} ({size_kb:.1f} KB, "
            f"{len(created_objs)} rigged nodes, {len(track_names)} animations: {', '.join(track_names)})"
        )

    finally:
        # Restore NLA tracks, pose position, visibility, and delete ALL temp objects!
        for tr, was_muted in nla_prev_mute:
            tr.mute = was_muted
        arm_obj.data.pose_position = prev_pose_pos
        arm_obj.hide_viewport = prev_hide_vp
        arm_obj.hide_set(prev_hidden)

        for o in created_objs:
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
            if prev_mode != "OBJECT":
                try:
                    bpy.ops.object.mode_set(mode=prev_mode)
                except Exception:
                    pass
        bpy.context.view_layer.update()


export_aero_rig_to_game()
