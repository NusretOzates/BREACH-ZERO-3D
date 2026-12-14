import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

PROJECT_ROOT = r"c:\Users\mnusr\OneDrive\Belgeler\Projects\FirstShooterGame\breach_zero_3d"
BLEND_ROOT = os.path.join(PROJECT_ROOT, "blender_src")
GLB_ROOT = os.path.join(PROJECT_ROOT, "assets", "models")


def reset_scene(frame_end=60, fps=30):
    # Remove all scene objects safely WITHOUT calling read_factory_settings (which disables live addons!)
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    for lgt in list(bpy.data.lights):
        bpy.data.lights.remove(lgt)
    for cam in list(bpy.data.cameras):
        bpy.data.cameras.remove(cam)
    for arm in list(bpy.data.armatures):
        bpy.data.armatures.remove(arm)

    scene.render.fps = fps
    scene.frame_start = 1
    scene.frame_end = frame_end
    scene.frame_set(1)

    # Dark sci-fi world
    world = scene.world
    if world is None:
        world = bpy.data.worlds.new("BZWorld")
        scene.world = world
    world.use_nodes = True
    bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs[0].default_value = (0.015, 0.024, 0.048, 1.0)
        bg.inputs[1].default_value = 0.7

    # Preview studio lights (not exported to GLB)
    key_data = bpy.data.lights.new("PreviewKey", type="SUN")
    key_data.energy = 2.8
    key_obj = bpy.data.objects.new("PreviewKey", key_data)
    key_obj.rotation_euler = (math.radians(52), math.radians(-18), math.radians(38))
    scene.collection.objects.link(key_obj)

    rim_data = bpy.data.lights.new("PreviewRim", type="SUN")
    rim_data.energy = 1.4
    rim_data.color = (0.45, 0.85, 1.0)
    rim_obj = bpy.data.objects.new("PreviewRim", rim_data)
    rim_obj.rotation_euler = (math.radians(-40), math.radians(25), math.radians(-135))
    scene.collection.objects.link(rim_obj)

    ensure_material_preview()


def ensure_material_preview():
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            for space in area.spaces:
                if space.type == "VIEW_3D":
                    space.shading.type = "MATERIAL"
                    space.shading.use_scene_lights = False
                    space.shading.use_scene_world = False
                    space.shading.studiolight_intensity = 1.25
                    space.shading.studiolight_background_alpha = 0.0
                    space.overlay.show_floor = True


def frame_viewport(target_objs=None, view_pitch_deg=26.0, view_yaw_deg=35.0, dist_mult=2.4):
    """Smoothly frames the user's live 3D viewport on the current asset so they can watch clearly."""
    ensure_material_preview()
    if target_objs is None:
        target_objs = [o for o in bpy.context.scene.objects if o.type in ("MESH", "ARMATURE")]
    if not target_objs:
        return

    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for obj in target_objs:
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)

    center = (mins + maxs) * 0.5
    radius = max((maxs - mins).length * 0.5, 0.8)

    rot = Euler((math.radians(90.0 - view_pitch_deg), 0.0, math.radians(view_yaw_deg)), "XYZ").to_quaternion()
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            for space in area.spaces:
                if space.type == "VIEW_3D" and space.region_3d:
                    r3d = space.region_3d
                    r3d.view_perspective = "PERSP"
                    r3d.view_location = center
                    r3d.view_rotation = rot
                    r3d.view_distance = radius * dist_mult
            area.tag_redraw()


def make_mat(name, color, metallic=0.55, roughness=0.32, emission=None, emission_strength=0.0, micro_bump=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (*emission, 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    if micro_bump > 0.0:
        # Subtle procedural cast-metal surface grain in Blender Material Preview (zero texture file bloat!)
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 38.0
        noise.inputs["Detail"].default_value = 4.0
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = micro_bump
        bump.inputs["Distance"].default_value = 0.02
        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    mat.diffuse_color = (*color, 1.0)
    return mat


def link_obj(obj, parent=None):
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def make_empty(name, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    emp = bpy.data.objects.new(name, None)
    emp.location = loc
    emp.rotation_euler = rot
    return link_obj(emp, parent)


def create_mesh_obj(name, bm, mat=None, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), parent=None, bevel_width=0.0, smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_width > 0.0 and len(bm.edges) > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_width, segments=1, affect="EDGES", clamp_overlap=True)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    obj.scale = scale
    if mat is not None:
        obj.data.materials.append(mat)
    return link_obj(obj, parent)


def add_box(name, size, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bevel=0.02):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    return create_mesh_obj(name, bm, mat, loc, rot, parent=parent, bevel_width=bevel)


def add_cylinder(name, r1, r2, depth, segs, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    return create_mesh_obj(name, bm, mat, loc, rot, parent=parent, smooth=smooth)


def add_sphere(name, radius, segs, rings, mat, loc=(0, 0, 0), scale=(1, 1, 1), parent=None, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    return create_mesh_obj(name, bm, mat, loc, scale=scale, parent=parent, smooth=smooth)


def add_octahedron(name, radius, mat, loc=(0, 0, 0), scale=(1, 1, 1), parent=None):
    bm = bmesh.new()
    v_top = bm.verts.new((0, 0, radius))
    v_bot = bm.verts.new((0, 0, -radius))
    ring = [
        bm.verts.new((radius, 0, 0)),
        bm.verts.new((0, radius, 0)),
        bm.verts.new((-radius, 0, 0)),
        bm.verts.new((0, -radius, 0)),
    ]
    for i in range(4):
        bm.faces.new((v_top, ring[i], ring[(i + 1) % 4]))
        bm.faces.new((v_bot, ring[(i + 1) % 4], ring[i]))
    return create_mesh_obj(name, bm, mat, loc, scale=scale, parent=parent, smooth=False)


def add_torus(name, major_r, minor_r, major_segs, minor_segs, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, smooth=True):
    bm = bmesh.new()
    rings = []
    for i in range(major_segs):
        theta = 2.0 * math.pi * i / major_segs
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(minor_segs):
            phi = 2.0 * math.pi * j / minor_segs
            cp, sp = math.cos(phi), math.sin(phi)
            r = major_r + minor_r * cp
            ring.append(bm.verts.new((r * ct, r * st, minor_r * sp)))
        rings.append(ring)
    for i in range(major_segs):
        ni = (i + 1) % major_segs
        for j in range(minor_segs):
            nj = (j + 1) % minor_segs
            bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
    return create_mesh_obj(name, bm, mat, loc, rot, parent=parent, smooth=smooth)


def add_extruded_poly(name, pts_2d, thickness, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bevel=0.015):
    """Creates a symmetric prism along Z from a 2D XY polygon."""
    bm = bmesh.new()
    half_t = thickness * 0.5
    bot = [bm.verts.new((x, y, -half_t)) for x, y in pts_2d]
    top = [bm.verts.new((x, y, half_t)) for x, y in pts_2d]
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    n = len(pts_2d)
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((bot[i], bot[ni], top[ni], top[i]))
    return create_mesh_obj(name, bm, mat, loc, rot, parent=parent, bevel_width=bevel)


def add_loft(name, rings_3d, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), parent=None, cap=True, smooth=True, bevel=0.0):
    """Lofts a sequence of 3D closed rings (each ring has equal vertex count N) into a clean sculpted quad mesh."""
    bm = bmesh.new()
    v_rings = []
    for ring in rings_3d:
        v_rings.append([bm.verts.new(pt) for pt in ring])
    n = len(v_rings[0])
    for r_i in range(len(v_rings) - 1):
        r0 = v_rings[r_i]
        r1 = v_rings[r_i + 1]
        for j in range(n):
            nj = (j + 1) % n
            bm.faces.new((r0[j], r0[nj], r1[nj], r1[j]))
    if cap and len(v_rings) >= 2:
        bm.faces.new(list(reversed(v_rings[0])))
        bm.faces.new(v_rings[-1])
    return create_mesh_obj(name, bm, mat, loc, rot, scale=scale, parent=parent, bevel_width=bevel, smooth=smooth)


def ring_ellipse(z, rx, ry, segs=12, cx=0.0, cy=0.0, front_sharpen=0.0, back_flat=0.0):
    """Generates a contoured horizontal cross-section ring at height z (facing +X)."""
    pts = []
    for i in range(segs):
        a = math.tau * i / segs
        ca, sa = math.cos(a), math.sin(a)
        x = ca * rx
        y = sa * ry
        if ca > 0.0 and front_sharpen != 0.0:
            x += (ca ** 2) * front_sharpen
            y *= (1.0 - 0.18 * front_sharpen * ca)
        if ca < 0.0 and back_flat > 0.0:
            x = max(x, -rx * (1.0 - back_flat))
        pts.append((cx + x, cy + y, z))
    return pts


def add_lathe(name, profile_rz, segs, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), parent=None, smooth=True):
    """Revolves a list of (radius, z) points around the local Z axis."""
    rings = []
    for r, z in profile_rz:
        rr = max(r, 0.001)
        rings.append([(math.cos(math.tau * i / segs) * rr, math.sin(math.tau * i / segs) * rr, z) for i in range(segs)])
    return add_loft(name, rings, mat, loc=loc, rot=rot, scale=scale, parent=parent, cap=True, smooth=smooth)


def add_curved_plate(name, w_x, w_y, h_z, curve_x, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bevel=0.012):
    """Creates a contoured, curved armored shell plate (for pauldrons, chest plates, greaves)."""
    bm = bmesh.new()
    # 3-segment curved horizontal profile, extruded vertically with slight top/bottom taper
    xs = [-0.5, -0.25, 0.0, 0.25, 0.5]
    def make_row(z_frac, taper):
        z = z_frac * h_z
        pts = []
        for xf in xs:
            arch = (1.0 - 4.0 * xf * xf) * curve_x
            pts.append((arch, xf * w_y * taper, z))
        # back thickness
        for xf in reversed(xs):
            arch = (1.0 - 4.0 * xf * xf) * curve_x - w_x
            pts.append((arch, xf * w_y * taper * 0.92, z))
        return [bm.verts.new(p) for p in pts]
    r_bot = make_row(-0.5, 0.88)
    r_mid = make_row(0.0, 1.05)
    r_top = make_row(0.5, 0.90)
    n = len(r_bot)
    for r0, r1 in ((r_bot, r_mid), (r_mid, r_top)):
        for i in range(n):
            ni = (i + 1) % n
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(list(reversed(r_bot)))
    bm.faces.new(r_top)
    return create_mesh_obj(name, bm, mat, loc, rot, parent=parent, bevel_width=bevel, smooth=False)


def set_linear_fcurves(action):
    if action is None:
        return
    if hasattr(action, "layers"):
        for layer in action.layers:
            for strip in layer.strips:
                if hasattr(strip, "channelbags"):
                    for cb in strip.channelbags:
                        for fc in cb.fcurves:
                            for kp in fc.keyframe_points:
                                kp.interpolation = "LINEAR"
    elif hasattr(action, "fcurves"):
        for fc in action.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "LINEAR"


def push_action_to_nla(obj, track_name, linear=False, mute=False):
    if obj.animation_data is None or obj.animation_data.action is None:
        return
    act = obj.animation_data.action
    act.name = f"{obj.name}_{track_name}"
    if linear:
        set_linear_fcurves(act)
    track = obj.animation_data.nla_tracks.new()
    track.name = track_name
    track.mute = mute
    start = int(act.frame_range[0])
    strip = track.strips.new(track_name, start, act)
    strip.name = track_name
    obj.animation_data.action = None


def add_spin_nla(obj, track_name="idle", axis=2, frames=60, direction=1.0, base_rot=(0.0, 0.0, 0.0)):
    obj.animation_data_create()
    act = bpy.data.actions.new(f"{obj.name}_{track_name}")
    obj.animation_data.action = act
    rot = list(base_rot)
    obj.rotation_euler = tuple(rot)
    obj.keyframe_insert(data_path="rotation_euler", frame=1)
    rot[axis] += direction * math.tau
    obj.rotation_euler = tuple(rot)
    obj.keyframe_insert(data_path="rotation_euler", frame=frames + 1)
    push_action_to_nla(obj, track_name, linear=True)


def add_pulse_scale_nla(obj, track_name="idle", min_s=(0.9, 0.9, 0.9), max_s=(1.15, 1.15, 1.15), frames=30):
    obj.animation_data_create()
    act = bpy.data.actions.new(f"{obj.name}_{track_name}")
    obj.animation_data.action = act
    mid = frames // 2 + 1
    obj.scale = min_s
    obj.keyframe_insert(data_path="scale", frame=1)
    obj.scale = max_s
    obj.keyframe_insert(data_path="scale", frame=mid)
    obj.scale = min_s
    obj.keyframe_insert(data_path="scale", frame=frames + 1)
    push_action_to_nla(obj, track_name, linear=False)


def add_bob_nla(obj, track_name="idle", base_loc=(0, 0, 0), amp_z=0.12, tilt_y=0.05, frames=60):
    obj.animation_data_create()
    act = bpy.data.actions.new(f"{obj.name}_{track_name}")
    obj.animation_data.action = act
    bx, by, bz = base_loc
    for f, sz, ty in [
        (1, 0.0, 0.0),
        (frames // 4 + 1, amp_z, tilt_y),
        (frames // 2 + 1, 0.0, 0.0),
        ((3 * frames) // 4 + 1, -amp_z, -tilt_y),
        (frames + 1, 0.0, 0.0),
    ]:
        obj.location = (bx, by, bz + sz)
        obj.rotation_euler = (0.0, ty, 0.0)
        obj.keyframe_insert(data_path="location", frame=f)
        obj.keyframe_insert(data_path="rotation_euler", frame=f)
    push_action_to_nla(obj, track_name, linear=False)


def _join_static_meshes_by_parent():
    """Merges non-animated child MESH objects sharing the same parent into one multi-material mesh.
    Dramatically reduces draw calls & GLB size for mobile/WebGL while keeping all animations intact!"""
    groups = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH" or obj.name.startswith("Preview"):
            continue
        # Skip animated objects or objects that have children
        has_anim = (obj.animation_data is not None and (obj.animation_data.action is not None or len(obj.animation_data.nla_tracks) > 0))
        if has_anim or len(obj.children) > 0:
            continue
        p = obj.parent
        groups.setdefault(p, []).append(obj)

    for parent, objs in groups.items():
        if len(objs) <= 1:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        try:
            bpy.ops.object.join()
        except Exception:
            pass


def save_and_export(category, name, root_obj=None, optimize_static=True):
    """Saves editable .blend in blender_src/<category>/ and exports mobile-optimized .glb in assets/models/<category>/."""
    blend_path = os.path.join(BLEND_ROOT, category, f"{name}.blend")
    glb_path = os.path.join(GLB_ROOT, category, f"{name}.glb")
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    frame_viewport()
    bpy.context.scene.frame_set(1)

    # 1. Save full editable .blend BEFORE merging static parts
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)

    # 2. Merge static sibling meshes for ultra-fast mobile/WebGL draw calls & compact GLB
    if optimize_static:
        _join_static_meshes_by_parent()

    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.context.scene.objects:
        if obj.name.startswith("Preview"):
            continue
        obj.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_draco_mesh_compression_enable=False,
        export_yup=True,
        export_apply=False,
        export_optimize_animation_size=True,
    )
    size_kb = os.path.getsize(glb_path) / 1024.0
    mesh_count = sum(1 for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.startswith("Preview"))
    tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.startswith("Preview"))
    print(f"Exported {category}/{name}.glb ({size_kb:.1f} KB, {mesh_count} meshes, ~{tris} faces)")
    return glb_path
