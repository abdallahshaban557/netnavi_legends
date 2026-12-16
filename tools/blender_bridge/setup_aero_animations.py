"""NetNavi Legends 3D — Rig Parenting & 9 Starter Blender NLA Actions for Aero.EXE.

Upgrades `blender/aero_netnavi.blend` into a live, animator-ready character rig:
  1. Aligns `Aero_Armature` bone heads to exact anatomical joint pivots.
  2. Parents every body/armor/helmet/head mesh directly to its bone (`parent_type='BONE'`)
     with zero visual shift so Pose Mode moves Aero.EXE smoothly right inside Blender!
  3. Tags each mesh with `netnavi_part` so non-destructive exports preserve all 14 `Part_*` groups.
  4. Authors 9 expressive Battle Network NLA Actions directly in Blender's Action/NLA Editor:
       - Idle          (loop, 72f @ 30fps)  Confident hero breathing stance
       - CombatStance  (loop, 42f @ 30fps)  Athletic Battle Network guard pose
       - MoveDash      (loop, 18f @ 30fps)  Aerodynamic cyber-grid dash lean
       - BusterAim     (loop, 24f @ 30fps)  Iconic straight-arm Mega Buster aim
       - BusterRecoil  (once, 11f @ 30fps)  Snappy cannon/buster kickback + settle
       - SwordSlash    (once, 15f @ 30fps)  Diagonal anime Cyber Sword windup -> slash -> follow-through
       - HitRecoil     (once, 12f @ 30fps)  Sharp damage stagger & recovery
       - Victory       (loop, 54f @ 30fps)  Heroic fist-pump celebration
       - Defeat        (once, 30f @ 30fps)  Calm stagger & droop into KO deletion

Run headlessly:
  /Applications/Blender.app/Contents/MacOS/Blender --background \
    blender/aero_netnavi.blend --python tools/blender_bridge/setup_aero_animations.py
"""

import math
import os
import bpy
import mathutils

PROJECT_ROOT = "/Users/abdallahshaban/dev/github/netnavi_legends"
BLEND_PATH = os.path.join(PROJECT_ROOT, "blender", "aero_netnavi.blend")

# Exact bone -> Part_* mapping and anatomical pivots (Blender world space)
PART_BONE_MAP = {
    "Part_Torso": ("Spine", (0.0, 0.0, 0.84)),
    "Part_HeadFace": ("Head", (0.0, 0.0, 1.32)),
    "Part_Helmet": ("Head", (0.0, 0.0, 1.32)),
    "Part_UpperArm_PosX": ("UpperArm.L", (0.160, 0.0, 1.20)),
    "Part_UpperArm_NegX": ("UpperArm.R", (-0.160, 0.0, 1.20)),
    "Part_Forearm_PosX": ("Forearm.L", (0.204, 0.0, 0.99)),
    "Part_Forearm_NegX": ("Forearm.R", (-0.204, 0.0, 0.99)),
    "Part_Hand_PosX": ("Hand.L", (0.216, 0.0, 0.788)),
    "Part_Hand_NegX": ("Hand.R", (-0.216, 0.0, 0.788)),
    "Part_Thigh_PosX": ("Thigh.L", (0.082, 0.0, 0.82)),
    "Part_Thigh_NegX": ("Thigh.R", (-0.082, 0.0, 0.82)),
    "Part_ShinBoot_PosX": ("Shin.L", (0.128, 0.0, 0.47)),
    "Part_ShinBoot_NegX": ("Shin.R", (-0.128, 0.0, 0.47)),
    "Part_BackJetpack": ("Chest", (0.0, 0.09, 1.15)),
}


def _classify_editable_mesh(obj) -> str | None:
    """Maps every editable mesh in `aero_netnavi.blend` to its canonical `Part_*` group."""
    if obj.type != "MESH":
        return None
    if obj.get("netnavi_part") in PART_BONE_MAP:
        return obj["netnavi_part"]

    col_names = {c.name for c in obj.users_collection}
    if "07_Studio_Lights" in col_names:
        return None

    name = obj.name.split(".")[0]
    if name.startswith("Studio_") or name.startswith("Pedestal_"):
        return None

    if "02_Head_Face" in col_names:
        return "Part_HeadFace"
    if "03_Helmet" in col_names:
        return "Part_Helmet"
    if "05_Back_Jetpack" in col_names:
        return "Part_BackJetpack"

    is_l = "_L" in name or name.endswith("L")
    is_r = "_R" in name or name.endswith("R")

    if "01_Body_Suit" in col_names:
        if "Thigh" in name:
            return "Part_Thigh_PosX" if is_l else "Part_Thigh_NegX"
        return "Part_Torso"

    if "04_Armor_Gauntlets_Boots" in col_names:
        if "UpperArm" in name or "Shoulder" in name or "Pauldron" in name:
            return "Part_UpperArm_PosX" if is_l else "Part_UpperArm_NegX"
        if "Hand" in name or "Fist" in name or "Thumb" in name or "Finger" in name or "Palm" in name:
            return "Part_Hand_PosX" if is_l else "Part_Hand_NegX"
        if "Forearm" in name or "Gauntlet" in name or "Cuff" in name or "Wrist" in name or "ArmPanel" in name:
            return "Part_Forearm_PosX" if is_l else "Part_Forearm_NegX"
        if "Boot" in name or "Shin" in name or "Foot" in name or "Sole" in name or "Toe" in name or "LegPanel" in name:
            return "Part_ShinBoot_PosX" if is_l else "Part_ShinBoot_NegX"
        # Fallback by world Z and X
        co = obj.matrix_world.translation
        pos_x = co.x >= 0.0
        if co.z < 0.52:
            return "Part_ShinBoot_PosX" if pos_x else "Part_ShinBoot_NegX"
        if co.z < 0.84 and abs(co.x) > 0.17:
            return "Part_Hand_PosX" if pos_x else "Part_Hand_NegX"
        if co.z < 1.05 and abs(co.x) > 0.15:
            return "Part_Forearm_PosX" if pos_x else "Part_Forearm_NegX"
        return "Part_UpperArm_PosX" if pos_x else "Part_UpperArm_NegX"

    return None


def rebuild_exact_armature():
    """Creates or updates `Aero_Armature` with bone heads locked to exact anatomical pivots
    and clean roll=0 local axes so Pose Mode rotations are intuitive and symmetrical."""
    col_rig = bpy.data.collections.get("06_Rig_Armature")
    if col_rig is None:
        col_rig = bpy.data.collections.new("06_Rig_Armature")
        bpy.context.scene.collection.children.link(col_rig)

    # Clear existing armature objects if present (preserve meshes first by unparenting cleanly)
    for obj in list(bpy.data.objects):
        if obj.parent and obj.parent.type == "ARMATURE":
            mw = obj.matrix_world.copy()
            obj.parent = None
            obj.matrix_world = mw

    old_arm = bpy.data.objects.get("Aero_Armature")
    if old_arm:
        ad = old_arm.data
        bpy.data.objects.remove(old_arm, do_unlink=True)
        if ad and ad.users == 0:
            bpy.data.armatures.remove(ad)

    arm_data = bpy.data.armatures.new("Aero_Armature")
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new("Aero_Armature", arm_data)
    col_rig.objects.link(arm_obj)
    arm_obj.location = (0.0, 0.0, 0.0)
    arm_obj.rotation_euler = (0.0, 0.0, 0.0)
    arm_obj.scale = (1.0, 1.0, 1.0)
    arm_obj.show_in_front = False

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent=None, connect=False):
        b = eb.new(name)
        b.head = head
        b.tail = tail
        b.roll = 0.0
        if parent:
            b.parent = parent
            b.use_connect = connect
        return b

    root = add_bone("Root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.20))
    pelvis = add_bone("Pelvis", (0.0, 0.0, 0.84), (0.0, 0.0, 0.96), root, False)
    # Spine starts right at Pelvis pivot (0.84) so Part_Torso tilts cleanly at the hips
    spine = add_bone("Spine", (0.0, 0.0, 0.84), (0.0, 0.0, 1.12), pelvis, False)
    chest = add_bone("Chest", (0.0, 0.0, 1.12), (0.0, 0.0, 1.26), spine, True)
    neck = add_bone("Neck", (0.0, 0.0, 1.26), (0.0, 0.0, 1.32), chest, True)
    add_bone("Head", (0.0, 0.0, 1.32), (0.0, 0.0, 1.64), neck, True)

    for side, suf in ((1.0, "L"), (-1.0, "R")):
        # Shoulder connects Chest -> UpperArm pivot (exact ±0.160, 0, 1.20)
        sh = add_bone(f"Shoulder.{suf}", (side * 0.05, 0.0, 1.21), (side * 0.160, 0.0, 1.20), chest, False)
        # Downward arm chain with exact elbow (0.99) & wrist (0.788) pivots, pure vertical roll=0
        ua = add_bone(f"UpperArm.{suf}", (side * 0.160, 0.0, 1.20), (side * 0.204, 0.0, 0.99), sh, True)
        fa = add_bone(f"Forearm.{suf}", (side * 0.204, 0.0, 0.99), (side * 0.216, 0.0, 0.788), ua, True)
        add_bone(f"Hand.{suf}", (side * 0.216, 0.0, 0.788), (side * 0.216, 0.0, 0.69), fa, True)

        # Downward leg chain with exact hip (0.82) & knee (0.47) pivots
        th = add_bone(f"Thigh.{suf}", (side * 0.082, 0.0, 0.82), (side * 0.128, 0.0, 0.47), pelvis, False)
        shn = add_bone(f"Shin.{suf}", (side * 0.128, 0.0, 0.47), (side * 0.130, 0.0, 0.09), th, True)
        add_bone(f"Foot.{suf}", (side * 0.130, 0.0, 0.09), (side * 0.130, -0.14, 0.02), shn, True)

    bpy.ops.object.mode_set(mode="OBJECT")

    # Set clean XYZ Euler mode on every pose bone so artists can edit curves easily in Blender!
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"

    return arm_obj


def parent_meshes_to_armature(arm_obj):
    """Parents every editable Aero.EXE mesh cleanly to its bone (`parent_type='BONE'`)
    preserving its exact world rest-pose transform with zero visual drift."""
    bpy.context.view_layer.update()
    count = 0
    for obj in list(bpy.data.objects):
        part_name = _classify_editable_mesh(obj)
        if not part_name:
            continue
        bone_name, _ = PART_BONE_MAP[part_name]
        obj["netnavi_part"] = part_name

        mw = obj.matrix_world.copy()
        bone = arm_obj.data.bones[bone_name]
        # In Blender, parent_type='BONE' parents relative to bone TAIL in armature space
        bone_tail_mat = arm_obj.matrix_world @ mathutils.Matrix.Translation(bone.tail_local) @ bone.matrix_local.to_3x3().to_4x4()
        obj.parent = arm_obj
        obj.parent_type = "BONE"
        obj.parent_bone = bone_name
        obj.matrix_parent_inverse = bone_tail_mat.inverted()
        obj.matrix_world = mw
        count += 1
    bpy.context.view_layer.update()
    print(f"Parented {count} editable meshes to Aero_Armature bones.")


def _deg(x=0.0, y=0.0, z=0.0):
    return (math.radians(x), math.radians(y), math.radians(z))


def _clear_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def _author_action(arm_obj, name: str, end_frame: int, keyframes: dict, loop_cyclic: bool = False):
    """Creates a clean Blender Action at 30fps and pushes it to a named NLA track.

    `keyframes` maps `frame_int -> {bone_name: {"rot": (rx,ry,rz), "loc": (lx,ly,lz)}}`.
    """
    # Remove any older action with the same name so re-runs stay clean
    old = bpy.data.actions.get(name)
    if old is not None:
        bpy.data.actions.remove(old)

    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    if not arm_obj.animation_data:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = act

    # Gather all animated bones in this clip so every keyframe resets cleanly
    used_bones = set()
    for pose_dict in keyframes.values():
        used_bones.update(pose_dict.keys())

    for frame in sorted(keyframes.keys()):
        _clear_pose(arm_obj)
        pose_dict = keyframes[frame]
        for bname in used_bones:
            pb = arm_obj.pose.bones.get(bname)
            if pb is None:
                continue
            spec = pose_dict.get(bname, {})
            if "rot" in spec:
                pb.rotation_euler = spec["rot"]
            if "loc" in spec:
                pb.location = spec["loc"]
            pb.keyframe_insert(data_path="rotation_euler", frame=frame)
            if any("loc" in keyframes[f].get(bname, {}) for f in keyframes):
                pb.keyframe_insert(data_path="location", frame=frame)

    # Smooth Bezier interpolation on all F-curves (handles both legacy & Blender 5 slotted actions)
    fcurves = []
    if hasattr(act, "layers") and act.layers:
        for layer in act.layers:
            for strip in layer.strips:
                if hasattr(strip, "channelbags"):
                    for bag in strip.channelbags:
                        fcurves.extend(bag.fcurves)
    elif hasattr(act, "fcurves"):
        fcurves.extend(act.fcurves)

    for fc in fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"

    act.frame_range = (1, end_frame)

    # Push onto a dedicated NLA track so glTF exports ALL actions cleanly!
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name=name, start=1, action=act)
    strip.action_frame_start = 1.0
    strip.action_frame_end = float(end_frame)
    strip.frame_end = float(end_frame)
    # Mute NLA tracks in the viewport so rest pose stays clean until user solos one
    track.mute = True
    return act


def build_starter_actions(arm_obj):
    """Builds 9 expressive Battle Network NLA Actions on `Aero_Armature` (30 fps).

    Bone local axes quick reference (verified with roll=0):
      - UP bones (Pelvis, Spine, Chest, Neck, Head):
          +X = pitch forward/down,  +Y = yaw left,  +Z = roll right
          Pelvis loc.y = UP/DOWN (world +Z!), loc.z = FORWARD (-Y world)
      - DOWN bones (UpperArm, Forearm, Hand, Thigh, Shin):
          -X = swing FORWARD (-Y world), +X = swing BACKWARD (+Y world)
          Left side (+X):  -Z = abduct outward left,  +Z = adduct inward
          Right side (-X): +Z = abduct outward right, -Z = adduct inward
    """
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = 72

    if arm_obj.animation_data:
        for tr in list(arm_obj.animation_data.nla_tracks):
            arm_obj.animation_data.nla_tracks.remove(tr)
        arm_obj.animation_data.action = None

    # -------------------------------------------------------------------------
    # 1. IDLE (72 frames = 2.4s loop) — Confident anime hero breathing stance
    # -------------------------------------------------------------------------
    idle_a = {
        "Pelvis": {"loc": (0.0, 0.0, 0.0), "rot": _deg(0, -6, 0)},
        "Spine": {"rot": _deg(2, 4, 0)},
        "Chest": {"rot": _deg(-2, 4, 0)},
        "Head": {"rot": _deg(-1, -4, 1)},
        "UpperArm.R": {"rot": _deg(-10, -8, 9)},
        "Forearm.R": {"rot": _deg(-24, 0, -4)},
        "UpperArm.L": {"rot": _deg(-6, 8, -9)},
        "Forearm.L": {"rot": _deg(-20, 0, 4)},
        "Thigh.R": {"rot": _deg(-5, -4, 4)},
        "Shin.R": {"rot": _deg(6, 0, 0)},
        "Thigh.L": {"rot": _deg(3, 4, -4)},
        "Shin.L": {"rot": _deg(4, 0, 0)},
    }
    idle_b = {
        "Pelvis": {"loc": (0.0, 0.016, 0.0), "rot": _deg(0, -3, 0)},
        "Spine": {"rot": _deg(-1, 2, 0)},
        "Chest": {"rot": _deg(-4, 2, 0)},
        "Head": {"rot": _deg(1, 3, -1)},
        "UpperArm.R": {"rot": _deg(-14, -6, 12)},
        "Forearm.R": {"rot": _deg(-30, 0, -5)},
        "UpperArm.L": {"rot": _deg(-10, 6, -12)},
        "Forearm.L": {"rot": _deg(-26, 0, 5)},
        "Thigh.R": {"rot": _deg(-3, -4, 4)},
        "Shin.R": {"rot": _deg(4, 0, 0)},
        "Thigh.L": {"rot": _deg(2, 4, -4)},
        "Shin.L": {"rot": _deg(2, 0, 0)},
    }
    _author_action(arm_obj, "Idle", 72, {1: idle_a, 37: idle_b, 72: idle_a}, loop_cyclic=True)

    # -------------------------------------------------------------------------
    # 2. COMBAT STANCE (42 frames = 1.4s loop) — Ready battle guard
    # -------------------------------------------------------------------------
    cbt_a = {
        "Pelvis": {"loc": (0.0, -0.042, 0.0), "rot": _deg(4, -14, 0)},
        "Spine": {"rot": _deg(10, 8, 0)},
        "Chest": {"rot": _deg(4, 8, 0)},
        "Head": {"rot": _deg(-12, -10, 0)},
        "UpperArm.R": {"rot": _deg(-34, -14, 14)},
        "Forearm.R": {"rot": _deg(-46, 0, -10)},
        "UpperArm.L": {"rot": _deg(-24, 18, -16)},
        "Forearm.L": {"rot": _deg(-64, 12, 16)},
        "Thigh.R": {"rot": _deg(-18, -8, 7)},
        "Shin.R": {"rot": _deg(24, 0, 0)},
        "Thigh.L": {"rot": _deg(10, 10, -7)},
        "Shin.L": {"rot": _deg(18, 0, 0)},
    }
    cbt_b = {
        "Pelvis": {"loc": (0.0, -0.018, 0.0), "rot": _deg(2, -11, 0)},
        "Spine": {"rot": _deg(7, 6, 0)},
        "Chest": {"rot": _deg(2, 6, 0)},
        "Head": {"rot": _deg(-9, -8, 0)},
        "UpperArm.R": {"rot": _deg(-40, -12, 16)},
        "Forearm.R": {"rot": _deg(-52, 0, -10)},
        "UpperArm.L": {"rot": _deg(-28, 16, -18)},
        "Forearm.L": {"rot": _deg(-70, 12, 18)},
        "Thigh.R": {"rot": _deg(-14, -8, 7)},
        "Shin.R": {"rot": _deg(18, 0, 0)},
        "Thigh.L": {"rot": _deg(8, 10, -7)},
        "Shin.L": {"rot": _deg(13, 0, 0)},
    }
    _author_action(arm_obj, "CombatStance", 42, {1: cbt_a, 22: cbt_b, 42: cbt_a}, loop_cyclic=True)

    # -------------------------------------------------------------------------
    # 3. MOVE DASH (18 frames = 0.6s loop) — Cyber-grid dash lean
    # -------------------------------------------------------------------------
    dash_a = {
        "Pelvis": {"loc": (0.0, -0.065, 0.04), "rot": _deg(14, -6, 0)},
        "Spine": {"rot": _deg(18, 4, 0)},
        "Chest": {"rot": _deg(6, 4, 0)},
        "Head": {"rot": _deg(-26, -4, 0)},
        "UpperArm.R": {"rot": _deg(28, -10, 18)},
        "Forearm.R": {"rot": _deg(-36, 0, -6)},
        "UpperArm.L": {"rot": _deg(24, 10, -18)},
        "Forearm.L": {"rot": _deg(-32, 0, 6)},
        "Thigh.R": {"rot": _deg(-34, -4, 5)},
        "Shin.R": {"rot": _deg(46, 0, 0)},
        "Thigh.L": {"rot": _deg(20, 4, -5)},
        "Shin.L": {"rot": _deg(32, 0, 0)},
    }
    dash_b = {
        "Pelvis": {"loc": (0.0, -0.035, 0.05), "rot": _deg(12, 6, 0)},
        "Spine": {"rot": _deg(16, -4, 0)},
        "Chest": {"rot": _deg(5, -4, 0)},
        "Head": {"rot": _deg(-24, 4, 0)},
        "UpperArm.R": {"rot": _deg(22, -10, 20)},
        "Forearm.R": {"rot": _deg(-30, 0, -6)},
        "UpperArm.L": {"rot": _deg(30, 10, -20)},
        "Forearm.L": {"rot": _deg(-38, 0, 6)},
        "Thigh.R": {"rot": _deg(18, -4, 5)},
        "Shin.R": {"rot": _deg(30, 0, 0)},
        "Thigh.L": {"rot": _deg(-32, 4, -5)},
        "Shin.L": {"rot": _deg(44, 0, 0)},
    }
    _author_action(arm_obj, "MoveDash", 18, {1: dash_a, 10: dash_b, 18: dash_a}, loop_cyclic=True)

    # -------------------------------------------------------------------------
    # 4. BUSTER AIM (24 frames = 0.8s loop) — Iconic dead-straight horizontal Mega Buster aim!
    # -------------------------------------------------------------------------
    aim_a = {
        "Pelvis": {"loc": (0.0, -0.018, 0.0), "rot": _deg(0, 12, 0)},
        "Spine": {"rot": _deg(2, 8, 0)},
        "Chest": {"rot": _deg(0, 6, 0)},
        "Head": {"rot": _deg(-2, -26, 0)},
        # Solved exact (+1.000, 0.000, 0.000) dead-straight horizontal aim down the lane!
        "UpperArm.R": {"rot": _deg(-95.4, 37.5, -14.3)},
        "Forearm.R": {"rot": _deg(0.5, -8.5, 8.3)},
        "Hand.R": {"rot": _deg(0.0, -3.4, 3.4)},
        "UpperArm.L": {"rot": _deg(16, 10, -24)},
        "Forearm.L": {"rot": _deg(-56, 8, 12)},
        # Athletic planted stance: both boots flat & grounded on the battle tile!
        "Thigh.R": {"rot": _deg(-14, -6, 6)},
        "Shin.R": {"rot": _deg(16, 0, 0)},
        "Thigh.L": {"rot": _deg(1, 6, -6)},
        "Shin.L": {"rot": _deg(4, 0, 0)},
    }
    aim_b = {
        "Pelvis": {"loc": (0.0, -0.010, 0.0), "rot": _deg(0, 12, 0)},
        "Spine": {"rot": _deg(1, 8, 0)},
        "Chest": {"rot": _deg(0, 6, 0)},
        "Head": {"rot": _deg(-1, -26, 0)},
        "UpperArm.R": {"rot": _deg(-90, 0, -26)},
        "Forearm.R": {"rot": _deg(0, 0, 0)},
        "Hand.R": {"rot": _deg(0, 0, 0)},
        "UpperArm.L": {"rot": _deg(14, 10, -26)},
        "Forearm.L": {"rot": _deg(-60, 8, 12)},
        "Thigh.R": {"rot": _deg(-12, -6, 6)},
        "Shin.R": {"rot": _deg(14, 0, 0)},
        "Thigh.L": {"rot": _deg(1, 6, -6)},
        "Shin.L": {"rot": _deg(3, 0, 0)},
    }
    _author_action(arm_obj, "BusterAim", 24, {1: aim_a, 13: aim_b, 24: aim_a}, loop_cyclic=True)

    # -------------------------------------------------------------------------
    # 5. BUSTER RECOIL (11 frames = 0.36s one-shot) — Straight horizontal kickback, feet planted!
    # -------------------------------------------------------------------------
    recoil_kick = {
        "Pelvis": {"loc": (0.0, -0.022, 0.0), "rot": _deg(0, 15, 0)},
        "Spine": {"rot": _deg(-2, 11, 0)},
        "Chest": {"rot": _deg(-2, 8, 0)},
        "Head": {"rot": _deg(4, -32, 0)},
        # Solved exact (+0.998, 0.000, +0.070) crisp straight horizontal recoil snap!
        "Shoulder.R": {"rot": _deg(0, -10, 0)},
        "UpperArm.R": {"rot": _deg(-106.0, 45.9, -19.3)},
        "Forearm.R": {"rot": _deg(0.5, -8.5, 8.3)},
        "Hand.R": {"rot": _deg(0.0, -3.4, 3.4)},
        "UpperArm.L": {"rot": _deg(24, 12, -28)},
        "Forearm.L": {"rot": _deg(-64, 10, 14)},
        # Both legs stay rock-solid & flat on the tile (zero back-leg kick!)
        "Thigh.R": {"rot": _deg(-14, -6, 6)},
        "Shin.R": {"rot": _deg(16, 0, 0)},
        "Thigh.L": {"rot": _deg(1, 6, -6)},
        "Shin.L": {"rot": _deg(4, 0, 0)},
    }
    _author_action(arm_obj, "BusterRecoil", 11, {1: aim_a, 3: recoil_kick, 11: aim_a}, loop_cyclic=False)

    # -------------------------------------------------------------------------
    # 6. SWORD SLASH (15 frames = 0.50s one-shot) — Dramatic anime Cyber Sword slash
    # -------------------------------------------------------------------------
    sw_windup = {
        "Pelvis": {"loc": (0.0, -0.045, -0.03), "rot": _deg(5, -28, 0)},
        "Spine": {"rot": _deg(6, -16, 0)},
        "Chest": {"rot": _deg(3, -12, 0)},
        "Head": {"rot": _deg(-8, 44, 0)},
        # High wide over-the-shoulder windup (outward -Z so blade clears helmet!)
        "UpperArm.R": {"rot": _deg(-132, -10, -28)},
        "Forearm.R": {"rot": _deg(-34, 0, -6)},
        "UpperArm.L": {"rot": _deg(-26, 16, -24)},
        "Forearm.L": {"rot": _deg(-54, 0, 14)},
        "Thigh.R": {"rot": _deg(-20, -10, 8)},
        "Shin.R": {"rot": _deg(26, 0, 0)},
        "Thigh.L": {"rot": _deg(12, 10, -8)},
        "Shin.L": {"rot": _deg(20, 0, 0)},
    }
    sw_impact = {
        "Pelvis": {"loc": (0.0, -0.055, 0.085), "rot": _deg(12, 24, 0)},
        "Spine": {"rot": _deg(14, 16, 0)},
        "Chest": {"rot": _deg(6, 12, 0)},
        "Head": {"rot": _deg(-16, -40, 0)},
        # Dramatic extended diagonal slash forward-across!
        "UpperArm.R": {"rot": _deg(-82, 12, -12)},
        "Forearm.R": {"rot": _deg(-8, 0, 0)},
        "UpperArm.L": {"rot": _deg(32, -14, -30)},
        "Forearm.L": {"rot": _deg(-48, 0, 12)},
        "Thigh.R": {"rot": _deg(-24, -6, 8)},
        "Shin.R": {"rot": _deg(30, 0, 0)},
        "Thigh.L": {"rot": _deg(18, 8, -8)},
        "Shin.L": {"rot": _deg(22, 0, 0)},
    }
    sw_follow = {
        "Pelvis": {"loc": (0.0, -0.042, 0.055), "rot": _deg(8, 32, 0)},
        "Spine": {"rot": _deg(10, 20, 0)},
        "Chest": {"rot": _deg(4, 14, 0)},
        "Head": {"rot": _deg(-12, -48, 0)},
        "UpperArm.R": {"rot": _deg(-42, 16, 22)},
        "Forearm.R": {"rot": _deg(-16, 0, 0)},
        "UpperArm.L": {"rot": _deg(38, -16, -28)},
        "Forearm.L": {"rot": _deg(-52, 0, 12)},
        "Thigh.R": {"rot": _deg(-20, -6, 7)},
        "Shin.R": {"rot": _deg(24, 0, 0)},
        "Thigh.L": {"rot": _deg(14, 8, -7)},
        "Shin.L": {"rot": _deg(18, 0, 0)},
    }
    _author_action(
        arm_obj, "SwordSlash", 15,
        {1: cbt_a, 4: sw_windup, 8: sw_impact, 11: sw_follow, 15: cbt_a},
        loop_cyclic=False,
    )

    # -------------------------------------------------------------------------
    # 7. HIT RECOIL (12 frames = 0.40s one-shot) — Crisp damage flinch
    # -------------------------------------------------------------------------
    hit_peak = {
        "Pelvis": {"loc": (0.0, -0.025, -0.075), "rot": _deg(-10, -8, -4)},
        "Spine": {"rot": _deg(-16, -6, 0)},
        "Chest": {"rot": _deg(-12, -6, 0)},
        "Head": {"rot": _deg(-18, 10, 6)},
        "UpperArm.R": {"rot": _deg(-24, -18, 34)},
        "Forearm.R": {"rot": _deg(-56, 0, -14)},
        "UpperArm.L": {"rot": _deg(-28, 18, -34)},
        "Forearm.L": {"rot": _deg(-62, 0, 14)},
        "Thigh.R": {"rot": _deg(8, -4, 6)},
        "Shin.R": {"rot": _deg(12, 0, 0)},
        "Thigh.L": {"rot": _deg(-6, 4, -6)},
        "Shin.L": {"rot": _deg(16, 0, 0)},
    }
    _author_action(arm_obj, "HitRecoil", 12, {1: cbt_a, 4: hit_peak, 12: cbt_a}, loop_cyclic=False)

    # -------------------------------------------------------------------------
    # 8. VICTORY (54 frames = 1.8s loop) — Triumphant Battle Network fist pump!
    # -------------------------------------------------------------------------
    vic_a = {
        "Pelvis": {"loc": (0.0, 0.0, 0.0), "rot": _deg(0, -12, 0)},
        "Spine": {"rot": _deg(-4, 8, 0)},
        "Chest": {"rot": _deg(-4, 6, 0)},
        "Head": {"rot": _deg(-6, -2, 3)},
        # Raised skyward OUTWARD to character's right (clear of helmet!)
        "UpperArm.R": {"rot": _deg(-132, 0, -34)},
        "Forearm.R": {"rot": _deg(-36, 0, 6)},
        "UpperArm.L": {"rot": _deg(12, 12, -26)},
        "Forearm.L": {"rot": _deg(-62, 14, 24)},
        "Thigh.R": {"rot": _deg(-6, -6, 6)},
        "Shin.R": {"rot": _deg(6, 0, 0)},
        "Thigh.L": {"rot": _deg(4, 6, -6)},
        "Shin.L": {"rot": _deg(4, 0, 0)},
    }
    vic_b = {
        "Pelvis": {"loc": (0.0, 0.045, 0.0), "rot": _deg(-2, -10, 0)},
        "Spine": {"rot": _deg(-7, 6, 0)},
        "Chest": {"rot": _deg(-6, 6, 0)},
        "Head": {"rot": _deg(-10, 0, -2)},
        "UpperArm.R": {"rot": _deg(-148, 0, -28)},
        "Forearm.R": {"rot": _deg(-20, 0, 4)},
        "UpperArm.L": {"rot": _deg(16, 12, -30)},
        "Forearm.L": {"rot": _deg(-68, 14, 24)},
        "Thigh.R": {"rot": _deg(-8, -6, 6)},
        "Shin.R": {"rot": _deg(8, 0, 0)},
        "Thigh.L": {"rot": _deg(6, 6, -6)},
        "Shin.L": {"rot": _deg(6, 0, 0)},
    }
    _author_action(arm_obj, "Victory", 54, {1: vic_a, 18: vic_b, 36: vic_a, 54: vic_a}, loop_cyclic=True)

    # -------------------------------------------------------------------------
    # 9. DEFEAT (30 frames = 1.0s one-shot) — Calm stagger & droop into KO
    # -------------------------------------------------------------------------
    def_mid = {
        "Pelvis": {"loc": (0.0, -0.055, -0.03), "rot": _deg(6, -6, 2)},
        "Spine": {"rot": _deg(10, 0, 0)},
        "Chest": {"rot": _deg(10, 0, 0)},
        "Head": {"rot": _deg(16, 4, 4)},
        "UpperArm.R": {"rot": _deg(10, -8, 16)},
        "Forearm.R": {"rot": _deg(-24, 0, -4)},
        "UpperArm.L": {"rot": _deg(10, 8, -16)},
        "Forearm.L": {"rot": _deg(-24, 0, 4)},
        "Thigh.R": {"rot": _deg(-14, -4, 6)},
        "Shin.R": {"rot": _deg(22, 0, 0)},
        "Thigh.L": {"rot": _deg(-10, 4, -6)},
        "Shin.L": {"rot": _deg(20, 0, 0)},
    }
    def_end = {
        "Pelvis": {"loc": (0.0, -0.085, -0.04), "rot": _deg(10, -4, 3)},
        "Spine": {"rot": _deg(16, 0, 0)},
        "Chest": {"rot": _deg(14, 0, 0)},
        "Head": {"rot": _deg(26, 6, 5)},
        "UpperArm.R": {"rot": _deg(16, -6, 18)},
        "Forearm.R": {"rot": _deg(-18, 0, -2)},
        "UpperArm.L": {"rot": _deg(16, 6, -18)},
        "Forearm.L": {"rot": _deg(-18, 0, 2)},
        "Thigh.R": {"rot": _deg(-18, -4, 6)},
        "Shin.R": {"rot": _deg(28, 0, 0)},
        "Thigh.L": {"rot": _deg(-14, 4, -6)},
        "Shin.L": {"rot": _deg(26, 0, 0)},
    }
    _author_action(arm_obj, "Defeat", 30, {1: cbt_a, 14: def_mid, 30: def_end}, loop_cyclic=False)

    # Leave Pose Mode clean at rest pose & unhide armature subtly in Outliner (visible when selected)
    arm_obj.animation_data.action = None
    _clear_pose(arm_obj)
    scene.frame_set(1)
    print(f"Authored {len(arm_obj.animation_data.nla_tracks)} NLA Actions on Aero_Armature.")


def run():
    arm_obj = rebuild_exact_armature()
    parent_meshes_to_armature(arm_obj)
    build_starter_actions(arm_obj)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print(f"Saved rigged + animated master character -> {BLEND_PATH}")


if __name__ == "__main__":
    run()
