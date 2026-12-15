"""NetNavi Legends 3D — Live Blender 5.3 Bridge Add-on.

Runs a lightweight localhost-only TCP JSON bridge inside your open Blender GUI
so Antigravity and you can sculpt, rig, texture, preview, and export .glb models
live into NetNavi Legends 3D (`assets/models/`).
"""

bl_info = {
    "name": "NetNavi Legends Live Bridge",
    "author": "NetNavi Legends 3D",
    "version": (1, 0, 0),
    "blender": (5, 0, 0),
    "location": "View3D > Sidebar (N) > NetNavi",
    "description": "Live localhost bridge for co-editing 3D models & exporting GLB assets to NetNavi Legends 3D",
    "category": "3D View",
}

import contextlib
import io
import json
import math
import os
import queue
import socket
import threading
import traceback

import bmesh
import bpy
import mathutils

HOST = "127.0.0.1"
PORT = 9876
DEFAULT_PROJECT_ROOT = "/Users/abdallahshaban/dev/github/netnavi_legends"

_server_socket = None
_server_thread = None
_running = False
_request_queue: "queue.Queue[tuple[dict, queue.Queue]]" = queue.Queue()


def _redraw_all_viewports():
    wm = bpy.context.window_manager
    if not wm:
        return
    for window in wm.windows:
        if not window.screen:
            continue
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                area.tag_redraw()


def _find_view3d_override():
    wm = bpy.context.window_manager
    if not wm:
        return None
    for window in wm.windows:
        if not window.screen:
            continue
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                region = next((r for r in area.regions if r.type == "WINDOW"), None)
                if region:
                    return {
                        "window": window,
                        "screen": window.screen,
                        "area": area,
                        "region": region,
                        "space_data": area.spaces.active,
                    }
    return None


def _cmd_ping(_req: dict) -> dict:
    return {
        "ok": True,
        "blender_version": bpy.app.version_string,
        "filepath": bpy.data.filepath,
        "object_count": len(bpy.data.objects),
        "mode": getattr(bpy.context, "mode", "OBJECT"),
        "active_object": bpy.context.active_object.name if bpy.context.active_object else None,
    }


def _cmd_scene_info(_req: dict) -> dict:
    objects = []
    for obj in bpy.data.objects:
        info = {
            "name": obj.name,
            "type": obj.type,
            "visible": obj.visible_get(),
            "location": [round(v, 4) for v in obj.location],
            "rotation_euler": [round(v, 4) for v in obj.rotation_euler],
            "scale": [round(v, 4) for v in obj.scale],
            "dimensions": [round(v, 4) for v in obj.dimensions],
            "parent": obj.parent.name if obj.parent else None,
            "modifiers": [m.name for m in obj.modifiers],
            "materials": [m.name for m in obj.data.materials if m] if hasattr(obj.data, "materials") else [],
        }
        if obj.type == "MESH" and obj.data:
            info["verts"] = len(obj.data.vertices)
            info["polys"] = len(obj.data.polygons)
        elif obj.type == "ARMATURE" and obj.data:
            info["bones"] = [b.name for b in obj.data.bones]
        objects.append(info)

    return {
        "ok": True,
        "scene": bpy.context.scene.name,
        "filepath": bpy.data.filepath,
        "mode": getattr(bpy.context, "mode", "OBJECT"),
        "active_object": bpy.context.active_object.name if bpy.context.active_object else None,
        "selected": [o.name for o in bpy.context.selected_objects],
        "collections": [c.name for c in bpy.data.collections],
        "materials": [m.name for m in bpy.data.materials],
        "objects": objects,
    }


def _cmd_exec_python(req: dict) -> dict:
    code = req.get("code", "")
    stdout_buf = io.StringIO()
    stderr_buf = io.StringIO()
    ns = {
        "bpy": bpy,
        "bmesh": bmesh,
        "mathutils": mathutils,
        "math": math,
        "os": os,
        "result": None,
    }
    try:
        with contextlib.redirect_stdout(stdout_buf), contextlib.redirect_stderr(stderr_buf):
            exec(compile(code, "<netnavi_bridge>", "exec"), ns, ns)
        bpy.context.view_layer.update()
        _redraw_all_viewports()
        return {
            "ok": True,
            "stdout": stdout_buf.getvalue(),
            "stderr": stderr_buf.getvalue(),
            "result": ns.get("result"),
        }
    except Exception as exc:
        return {
            "ok": False,
            "error": str(exc),
            "traceback": traceback.format_exc(),
            "stdout": stdout_buf.getvalue(),
            "stderr": stderr_buf.getvalue(),
        }


def _cmd_viewport_shot(req: dict) -> dict:
    """Capture a PNG preview from the live viewport or a temporary studio camera."""
    out_path = req.get("filepath")
    if not out_path:
        return {"ok": False, "error": "Missing 'filepath'"}
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)

    width = int(req.get("width", 960))
    height = int(req.get("height", 960))
    camera_pos = req.get("camera_pos")  # optional [x, y, z]
    target_pos = req.get("target_pos", [0.0, 0.0, 0.95])
    lens = float(req.get("lens", 55.0))
    use_render = bool(req.get("render", camera_pos is not None))

    scene = bpy.context.scene
    prev_res_x = scene.render.resolution_x
    prev_res_y = scene.render.resolution_y
    prev_res_pct = scene.render.resolution_percentage
    prev_filepath = scene.render.filepath
    prev_format = scene.render.image_settings.file_format
    prev_cam = scene.camera
    prev_engine = scene.render.engine

    temp_cam_obj = None
    temp_cam_data = None
    try:
        scene.render.resolution_x = width
        scene.render.resolution_y = height
        scene.render.resolution_percentage = 100
        scene.render.filepath = out_path
        scene.render.image_settings.file_format = "PNG"

        if use_render:
            scene.render.engine = "BLENDER_EEVEE"
            if camera_pos is not None:
                temp_cam_data = bpy.data.cameras.new("_NetNaviPreviewCam")
                temp_cam_data.lens = lens
                temp_cam_obj = bpy.data.objects.new("_NetNaviPreviewCam", temp_cam_data)
                scene.collection.objects.link(temp_cam_obj)
                cam_v = mathutils.Vector(camera_pos)
                tgt_v = mathutils.Vector(target_pos)
                temp_cam_obj.location = cam_v
                direction = tgt_v - cam_v
                temp_cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
                scene.camera = temp_cam_obj
            bpy.ops.render.render(write_still=True)
        else:
            override = _find_view3d_override()
            if override is None:
                return {"ok": False, "error": "No 3D Viewport area found"}
            with bpy.context.temp_override(**override):
                bpy.ops.render.opengl(write_still=True)

        return {"ok": True, "filepath": out_path}
    except Exception as exc:
        return {"ok": False, "error": str(exc), "traceback": traceback.format_exc()}
    finally:
        scene.camera = prev_cam
        scene.render.engine = prev_engine
        scene.render.resolution_x = prev_res_x
        scene.render.resolution_y = prev_res_y
        scene.render.resolution_percentage = prev_res_pct
        scene.render.filepath = prev_filepath
        scene.render.image_settings.file_format = prev_format
        if temp_cam_obj is not None:
            bpy.data.objects.remove(temp_cam_obj, do_unlink=True)
        if temp_cam_data is not None:
            bpy.data.cameras.remove(temp_cam_data, do_unlink=True)
        _redraw_all_viewports()


def _cmd_export_glb(req: dict) -> dict:
    filepath = req.get("filepath")
    if not filepath:
        name = req.get("name", "netnavi_model")
        if not name.endswith(".glb"):
            name += ".glb"
        filepath = os.path.join(DEFAULT_PROJECT_ROOT, "assets", "models", name)
    os.makedirs(os.path.dirname(os.path.abspath(filepath)), exist_ok=True)

    selected_only = bool(req.get("selected_only", False))
    apply_modifiers = bool(req.get("apply_modifiers", True))
    export_animations = bool(req.get("export_animations", True))

    try:
        bpy.ops.export_scene.gltf(
            filepath=filepath,
            export_format="GLB",
            use_selection=selected_only,
            export_yup=True,
            export_apply=apply_modifiers,
            export_texcoords=True,
            export_normals=True,
            export_tangents=True,
            export_materials="EXPORT",
            export_skins=True,
            export_animations=export_animations,
        )
        size_bytes = os.path.getsize(filepath) if os.path.exists(filepath) else 0
        return {"ok": True, "filepath": filepath, "size_bytes": size_bytes}
    except Exception as exc:
        return {"ok": False, "error": str(exc), "traceback": traceback.format_exc()}


def _cmd_save_blend(req: dict) -> dict:
    filepath = req.get("filepath") or bpy.data.filepath
    if not filepath:
        filepath = os.path.join(DEFAULT_PROJECT_ROOT, "blender", "netnavi_scene.blend")
    os.makedirs(os.path.dirname(os.path.abspath(filepath)), exist_ok=True)
    try:
        bpy.ops.wm.save_as_mainfile(filepath=filepath)
        return {"ok": True, "filepath": filepath}
    except Exception as exc:
        return {"ok": False, "error": str(exc), "traceback": traceback.format_exc()}


_HANDLERS = {
    "ping": _cmd_ping,
    "scene_info": _cmd_scene_info,
    "exec_python": _cmd_exec_python,
    "viewport_shot": _cmd_viewport_shot,
    "export_glb": _cmd_export_glb,
    "save_blend": _cmd_save_blend,
}


def _poll_queue():
    """Drain pending requests on Blender's main thread."""
    if not _running:
        return None
    while True:
        try:
            req, reply_q = _request_queue.get_nowait()
        except queue.Empty:
            break
        cmd = req.get("cmd", "")
        handler = _HANDLERS.get(cmd)
        if handler is None:
            resp = {"ok": False, "error": f"Unknown command: {cmd}"}
        else:
            try:
                resp = handler(req)
            except Exception as exc:
                resp = {"ok": False, "error": str(exc), "traceback": traceback.format_exc()}
        reply_q.put(resp)
    return 0.04


def _handle_client(conn: socket.socket):
    try:
        conn.settimeout(120.0)
        chunks = []
        while True:
            data = conn.recv(65536)
            if not data:
                break
            chunks.append(data)
            if b"\n" in data:
                break
        raw = b"".join(chunks).decode("utf-8", errors="replace").strip()
        if not raw:
            return
        req = json.loads(raw)
        reply_q: "queue.Queue[dict]" = queue.Queue(maxsize=1)
        _request_queue.put((req, reply_q))
        resp = reply_q.get(timeout=115.0)
        payload = (json.dumps(resp, default=str) + "\n").encode("utf-8")
        conn.sendall(payload)
    except Exception as exc:
        try:
            err = (json.dumps({"ok": False, "error": str(exc)}) + "\n").encode("utf-8")
            conn.sendall(err)
        except Exception:
            pass
    finally:
        try:
            conn.close()
        except Exception:
            pass


def _server_loop():
    global _server_socket, _running
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        sock.bind((HOST, PORT))
        sock.listen(8)
        sock.settimeout(0.5)
        _server_socket = sock
    except Exception as exc:
        print(f"[NetNavi Bridge] Failed to bind {HOST}:{PORT}: {exc}")
        _running = False
        return

    print(f"[NetNavi Bridge] Listening live on {HOST}:{PORT}")
    while _running:
        try:
            conn, _addr = sock.accept()
        except socket.timeout:
            continue
        except OSError:
            break
        threading.Thread(target=_handle_client, args=(conn,), daemon=True).start()

    try:
        sock.close()
    except Exception:
        pass
    _server_socket = None


def start_bridge():
    global _running, _server_thread
    if _running:
        return
    _running = True
    _server_thread = threading.Thread(target=_server_loop, daemon=True)
    _server_thread.start()
    if not bpy.app.timers.is_registered(_poll_queue):
        bpy.app.timers.register(_poll_queue, first_interval=0.05, persistent=True)


def stop_bridge():
    global _running, _server_socket
    _running = False
    if _server_socket is not None:
        try:
            _server_socket.close()
        except Exception:
            pass
        _server_socket = None
    if bpy.app.timers.is_registered(_poll_queue):
        bpy.app.timers.unregister(_poll_queue)


class NETNAVI_OT_ToggleBridge(bpy.types.Operator):
    bl_idname = "netnavi.toggle_bridge"
    bl_label = "Toggle Live Bridge"
    bl_description = "Start or stop the live NetNavi Legends localhost bridge"

    def execute(self, context):
        if _running:
            stop_bridge()
            self.report({"INFO"}, "NetNavi Bridge stopped")
        else:
            start_bridge()
            self.report({"INFO"}, f"NetNavi Bridge live on {HOST}:{PORT}")
        return {"FINISHED"}


class NETNAVI_OT_QuickExportGLB(bpy.types.Operator):
    bl_idname = "netnavi.quick_export_glb"
    bl_label = "Export GLB to Flutter"
    bl_description = "Export current model as flutter_scene-ready GLB into assets/models/"

    def execute(self, context):
        name = context.scene.netnavi_export_name.strip() or "netnavi_model"
        res = _cmd_export_glb({"name": name, "selected_only": context.scene.netnavi_export_selected})
        if res.get("ok"):
            kb = res.get("size_bytes", 0) / 1024.0
            self.report({"INFO"}, f"Exported {os.path.basename(res['filepath'])} ({kb:.1f} KB)")
            return {"FINISHED"}
        self.report({"ERROR"}, res.get("error", "Export failed"))
        return {"CANCELLED"}


class NETNAVI_PT_BridgePanel(bpy.types.Panel):
    bl_label = "NetNavi Legends 3D"
    bl_idname = "NETNAVI_PT_bridge_panel"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "NetNavi"

    def draw(self, context):
        layout = self.layout
        box = layout.box()
        if _running:
            box.label(text=f"LIVE  ({HOST}:{PORT})", icon="RADIOBUT_ON")
            box.operator("netnavi.toggle_bridge", text="Stop Bridge", icon="PAUSE")
        else:
            box.label(text="OFFLINE", icon="RADIOBUT_OFF")
            box.operator("netnavi.toggle_bridge", text="Start Bridge", icon="PLAY")

        layout.separator()
        col = layout.column(align=True)
        col.label(text="Flutter GLB Export", icon="EXPORT")
        col.prop(context.scene, "netnavi_export_name", text="Name")
        col.prop(context.scene, "netnavi_export_selected", text="Selected Only")
        col.operator("netnavi.quick_export_glb", icon="MESH_DATA")


_CLASSES = (
    NETNAVI_OT_ToggleBridge,
    NETNAVI_OT_QuickExportGLB,
    NETNAVI_PT_BridgePanel,
)


def register():
    for cls in _CLASSES:
        bpy.utils.register_class(cls)
    bpy.types.Scene.netnavi_export_name = bpy.props.StringProperty(
        name="Export Name",
        default="aero_netnavi",
        description="Output .glb filename under assets/models/",
    )
    bpy.types.Scene.netnavi_export_selected = bpy.props.BoolProperty(
        name="Selected Only",
        default=False,
    )
    start_bridge()


def unregister():
    stop_bridge()
    if hasattr(bpy.types.Scene, "netnavi_export_name"):
        del bpy.types.Scene.netnavi_export_name
    if hasattr(bpy.types.Scene, "netnavi_export_selected"):
        del bpy.types.Scene.netnavi_export_selected
    for cls in reversed(_CLASSES):
        bpy.utils.unregister_class(cls)


if __name__ == "__main__":
    register()
