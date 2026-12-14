import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler, Matrix

BLEND_DIR = r"c:\Users\mnusr\OneDrive\Belgeler\Projects\FirstShooterGame\breach_zero_3d\blender_src\ships"
GLB_DIR   = r"c:\Users\mnusr\OneDrive\Belgeler\Projects\FirstShooterGame\breach_zero_3d\assets\models\ships"


def init_ship_scene(root_name):
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    for blk in (bpy.data.meshes, bpy.data.materials, bpy.data.actions, bpy.data.lights, bpy.data.cameras):
        for item in list(blk):
            blk.remove(item)

    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = 120
    scene.frame_set(1)

    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError:
        pass
    try:
        scene.view_settings.view_transform = "Standard"
    except Exception:
        pass
    try:
        scene.view_settings.look = "Medium High Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = -0.15

    col_ship = bpy.data.collections.new(root_name)
    scene.collection.children.link(col_ship)
    col_studio = bpy.data.collections.new("Studio_Rig")
    scene.collection.children.link(col_studio)

    root = bpy.data.objects.new(root_name, None)
    col_ship.objects.link(root)

    # Rich dark-space camera backdrop + controlled high-contrast metallic reflection dome (zero white blowout!)
    world = scene.world or bpy.data.worlds.new("ShipWorld")
    scene.world = world
    world.use_nodes = True
    wn, wl = world.node_tree.nodes, world.node_tree.links
    wn.clear()
    w_out = wn.new("ShaderNodeOutputWorld")
    lp = wn.new("ShaderNodeLightPath")
    mix_bg = wn.new("ShaderNodeMixShader")
    wl.new(lp.outputs["Is Camera Ray"], mix_bg.inputs["Fac"])
    wl.new(mix_bg.outputs["Shader"], w_out.inputs["Surface"])

    bg_refl = wn.new("ShaderNodeBackground")
    bg_refl.inputs["Strength"].default_value = 0.36
    tc_w = wn.new("ShaderNodeTexCoord")
    sep_w = wn.new("ShaderNodeSeparateXYZ")
    wl.new(tc_w.outputs["Generated"], sep_w.inputs["Vector"])
    ramp = wn.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.0
    cr.elements[0].color = (0.012, 0.020, 0.048, 1.0)
    cr.elements[1].position = 0.45
    cr.elements[1].color = (0.045, 0.075, 0.135, 1.0)
    e2 = cr.elements.new(0.58)
    e2.color = (0.28, 0.42, 0.62, 1.0)
    e3 = cr.elements.new(0.72)
    e3.color = (0.035, 0.055, 0.095, 1.0)
    e4 = cr.elements.new(0.90)
    e4.color = (0.38, 0.46, 0.58, 1.0)
    wl.new(sep_w.outputs["Z"], ramp.inputs["Fac"])
    wl.new(ramp.outputs["Color"], bg_refl.inputs["Color"])

    bg_cam = wn.new("ShaderNodeBackground")
    bg_cam.inputs["Color"].default_value = (0.007, 0.012, 0.026, 1.0)
    bg_cam.inputs["Strength"].default_value = 1.0

    wl.new(bg_refl.outputs["Background"], mix_bg.inputs[1])
    wl.new(bg_cam.outputs["Background"], mix_bg.inputs[2])

    mats = create_fleet_materials()
    return col_ship, col_studio, root, mats


def _make_aerospace_metal(name, col_a, col_b, metallic=0.72, r_min=0.32, r_max=0.54, bump_coarse=0.16, bump_fine=0.11, scale=18.0, coat=0.0):
    """Multi-scale weathered stealth aerospace titanium/gunmetal PBR shader: macro patina + micro Voronoi pitting + brushed flight-axis grain + deep AO cavity grime!"""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.42
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.42
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nodes.new("ShaderNodeTexCoord")

    # Coarse forged metallic patina & carbon-soot variation
    noise_coarse = nodes.new("ShaderNodeTexNoise")
    noise_coarse.inputs["Scale"].default_value = scale
    noise_coarse.inputs["Detail"].default_value = 8.0
    noise_coarse.inputs["Roughness"].default_value = 0.72
    links.new(tc.outputs["Object"], noise_coarse.inputs["Vector"])

    # Stretched anisotropic brushed-metal streaks along flight axis (+Y)
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (16.0, 2.0, 16.0)
    links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    noise_brush = nodes.new("ShaderNodeTexNoise")
    noise_brush.inputs["Scale"].default_value = 14.0
    noise_brush.inputs["Detail"].default_value = 6.0
    noise_brush.inputs["Roughness"].default_value = 0.62
    links.new(mapping.outputs["Vector"], noise_brush.inputs["Vector"])

    # Fine Voronoi armor micro-grain / machined speckle
    vor = nodes.new("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = scale * 2.4
    links.new(tc.outputs["Object"], vor.inputs["Vector"])

    # Mix coarse + brushed + micro-speckle for rich non-uniform weathering
    mix_f1 = nodes.new("ShaderNodeMix")
    mix_f1.data_type = "FLOAT"
    mix_f1.inputs["Factor"].default_value = 0.40
    links.new(noise_coarse.outputs["Fac"], mix_f1.inputs["A"])
    links.new(noise_brush.outputs["Fac"], mix_f1.inputs["B"])

    mix_f = nodes.new("ShaderNodeMix")
    mix_f.data_type = "FLOAT"
    mix_f.inputs["Factor"].default_value = 0.18
    links.new(mix_f1.outputs["Result"], mix_f.inputs["A"])
    links.new(vor.outputs["Distance"], mix_f.inputs["B"])

    mix_c = nodes.new("ShaderNodeMix")
    mix_c.data_type = "RGBA"
    mix_c.inputs["A"].default_value = (*col_a, 1.0)
    mix_c.inputs["B"].default_value = (*col_b, 1.0)
    links.new(mix_f.outputs["Result"], mix_c.inputs["Factor"])

    # Deep Ambient Occlusion cavity grime (makes panel seams, vents, pipes & rivets POP!)
    ao = nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 0.52
    links.new(mix_c.outputs["Result"], ao.inputs["Color"])

    mix_ao = nodes.new("ShaderNodeMix")
    mix_ao.data_type = "RGBA"
    mix_ao.blend_type = "MULTIPLY"
    mix_ao.inputs["Factor"].default_value = 0.86
    links.new(mix_c.outputs["Result"], mix_ao.inputs["A"])
    links.new(ao.outputs["AO"], mix_ao.inputs["B"])
    links.new(mix_ao.outputs["Result"], bsdf.inputs["Base Color"])

    # Roughness variation (matte weathered stealth paint vs satin-brushed alloy wear — never white glare!)
    mr = nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0.22
    mr.inputs["From Max"].default_value = 0.78
    mr.inputs["To Min"].default_value = r_min
    mr.inputs["To Max"].default_value = r_max
    links.new(mix_f.outputs["Result"], mr.inputs["Value"])
    links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

    # Two-stage chained Bump (forged cast micro-pitting + brushed aerospace streaks!)
    bump1 = nodes.new("ShaderNodeBump")
    bump1.inputs["Strength"].default_value = bump_coarse
    bump1.inputs["Distance"].default_value = 0.024
    links.new(noise_coarse.outputs["Fac"], bump1.inputs["Height"])

    bump2 = nodes.new("ShaderNodeBump")
    bump2.inputs["Strength"].default_value = bump_fine
    bump2.inputs["Distance"].default_value = 0.012
    links.new(noise_brush.outputs["Fac"], bump2.inputs["Height"])
    links.new(bump1.outputs["Normal"], bump2.inputs["Normal"])
    links.new(bump2.outputs["Normal"], bsdf.inputs["Normal"])

    mat.diffuse_color = (*col_a, 1.0)
    return mat


def _make_plasma_mat(name, col_dark, col_mid, col_hot, strength=3.0, scale=7.0):
    """Turbulent glowing sci-fi plasma/energy glass shader (depth & texture, never flat plastic!)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = 0.12
    bsdf.inputs["Roughness"].default_value = 0.10
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.45
        bsdf.inputs["Coat Roughness"].default_value = 0.06
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Distortion"].default_value = 1.1
    links.new(tc.outputs["Object"], noise.inputs["Vector"])

    ramp = nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.20
    cr.elements[0].color = (*col_dark, 1.0)
    cr.elements[1].position = 0.80
    cr.elements[1].color = (*col_hot, 1.0)
    em = cr.elements.new(0.52)
    em.color = (*col_mid, 1.0)
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])

    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    if "Emission Color" in bsdf.inputs:
        links.new(ramp.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = strength
    mat.diffuse_color = (*col_mid, 1.0)
    return mat


def create_fleet_materials():
    """High-craft weathered military stealth titanium-slate, dark armored gunmetal, machined steel, bronze accents & turbulent cyan plasma!"""
    return {
        # Primary outer stealth titanium-slate armor (rich dark satin gunmetal-blue, zero glare blowout!)
        "hull":     _make_aerospace_metal("Mat_AeroTitanium", (0.032, 0.052, 0.088), (0.078, 0.114, 0.172), metallic=0.68, r_min=0.34, r_max=0.56, bump_coarse=0.17, bump_fine=0.12, scale=15.0, coat=0.0),
        # Stepped contrast machined alloy plates (for layered hull panels, spine ribs, cowlings)
        "hull_hi":  _make_aerospace_metal("Mat_AlloyPlate",   (0.062, 0.092, 0.142), (0.126, 0.172, 0.242), metallic=0.74, r_min=0.28, r_max=0.48, bump_coarse=0.13, bump_fine=0.10, scale=21.0, coat=0.0),
        # Deep matte armored gunmetal substructure (chassis, intakes, vents, weapon mounts, panel seams)
        "dark":     _make_aerospace_metal("Mat_DarkChassis",  (0.014, 0.019, 0.030), (0.038, 0.048, 0.072), metallic=0.80, r_min=0.34, r_max=0.56, bump_coarse=0.18, bump_fine=0.09, scale=24.0, coat=0.0),
        # Machined brushed chrome-steel (gun barrels, rivets, canopy frames, thruster rings, clamps)
        "steel":    _make_aerospace_metal("Mat_MachinedSteel",(0.125, 0.158, 0.205), (0.245, 0.295, 0.365), metallic=0.90, r_min=0.20, r_max=0.36, bump_coarse=0.08, bump_fine=0.09, scale=32.0, coat=0.05),
        # Armored titanium-bronze accent (subtle aerospace hydraulic pistons & barrel collars!)
        "brass":    _make_aerospace_metal("Mat_AeroAccent",   (0.155, 0.105, 0.058), (0.285, 0.198, 0.108), metallic=0.86, r_min=0.22, r_max=0.38, bump_coarse=0.09, bump_fine=0.07, scale=28.0, coat=0.04),
        # Corrugated dark rubberized armored hose
        "hose":     _make_aerospace_metal("Mat_ArmoredHose",  (0.016, 0.022, 0.032), (0.042, 0.054, 0.072), metallic=0.48, r_min=0.38, r_max=0.58, bump_coarse=0.14, bump_fine=0.06, scale=30.0, coat=0.0),
        # Deep holographic crystal cockpit glass
        "canopy":   _make_plasma_mat("Mat_CanopyGlass", (0.00, 0.20, 0.40), (0.02, 0.72, 0.96), (0.28, 0.98, 1.00), strength=2.2, scale=6.0),
        # Recessed electric cyan plasma veins & energy edges
        "cyan":     _make_plasma_mat("Mat_PlasmaCyan",  (0.00, 0.26, 0.54), (0.02, 0.80, 1.00), (0.35, 0.98, 1.00), strength=2.7, scale=8.0),
        # High-energy cyan-white reactor/muzzle core
        "core":     _make_plasma_mat("Mat_ReactorCore", (0.02, 0.48, 0.85), (0.14, 0.92, 1.00), (0.72, 1.00, 1.00), strength=3.9, scale=10.0),
        # Violet-indigo magnetic railgun coils (Tier 5 — vivid electric violet without white clipping!)
        "coil":     _make_plasma_mat("Mat_RailCoil",    (0.16, 0.05, 0.62), (0.44, 0.24, 1.00), (0.64, 0.50, 1.00), strength=2.0, scale=12.0),
        # Subtle amber tactical navigation LED
        "led":      _make_plasma_mat("Mat_NavLED",      (0.65, 0.18, 0.01), (1.00, 0.45, 0.04), (1.00, 0.82, 0.25), strength=3.2, scale=10.0),
    }


def mirror_pts(pts, sgn):
    out = [(x * sgn, y) for x, y in pts]
    return list(reversed(out)) if sgn < 0 else out


def make_plate(col, root, name, pts_2d, z_bot, z_top, mat, top_inset=0.025, bevel=0.022, parent=None, loc=(0, 0, 0), rot=(0, 0, 0)):
    bm = bmesh.new()
    cx = sum(p[0] for p in pts_2d) / len(pts_2d)
    cy = sum(p[1] for p in pts_2d) / len(pts_2d)
    v_bot = [bm.verts.new((x, y, z_bot)) for x, y in pts_2d]
    v_top = []
    for x, y in pts_2d:
        dx, dy = x - cx, y - cy
        l = math.hypot(dx, dy)
        s = max(0.32, (l - top_inset) / l) if l > 1e-4 else 1.0
        v_top.append(bm.verts.new((cx + dx * s, cy + dy * s, z_top)))
    bm.faces.new(list(reversed(v_bot)))
    bm.faces.new(v_top)
    n = len(pts_2d)
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((v_bot[i], v_bot[ni], v_top[ni], v_top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(name, m)
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(mat)
    col.objects.link(o)
    o.parent = parent if parent else root
    return o


def add_box(col, root, name, size, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bevel=0.014):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(name, m)
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(mat)
    col.objects.link(o)
    o.parent = parent if parent else root
    return o


def add_cyl(col, root, name, r1, r2, depth, segs, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    if smooth:
        m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    o = bpy.data.objects.new(name, m)
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(mat)
    col.objects.link(o)
    o.parent = parent if parent else root
    return o


def add_sphere(col, root, name, radius, segs, rings, mat, loc=(0, 0, 0), scale=(1, 1, 1), parent=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    o = bpy.data.objects.new(name, m)
    o.location = loc
    o.scale = scale
    o.data.materials.append(mat)
    col.objects.link(o)
    o.parent = parent if parent else root
    return o


def add_torus(col, root, name, maj_r, min_r, maj_s, min_s, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    bm = bmesh.new()
    rings = []
    for i in range(maj_s):
        th = math.tau * i / maj_s
        ct, st = math.cos(th), math.sin(th)
        ring = []
        for j in range(min_s):
            ph = math.tau * j / min_s
            r = maj_r + min_r * math.cos(ph)
            ring.append(bm.verts.new((r * ct, r * st, min_r * math.sin(ph))))
        rings.append(ring)
    for i in range(maj_s):
        ni = (i + 1) % maj_s
        for j in range(min_s):
            nj = (j + 1) % min_s
            bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    o = bpy.data.objects.new(name, m)
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(mat)
    col.objects.link(o)
    o.parent = parent if parent else root
    return o


def add_corrugated_pipe(col, root, name, p0, p1, radius, rings, mat, arch_z=0.05, parent=None):
    """Ribbed aerospace coolant/power conduit bridging hull & engine nacelles."""
    v0, v1 = Vector(p0), Vector(p1)
    bm = bmesh.new()
    segs = 8
    steps = rings * 2
    v_rings = []
    for i in range(steps + 1):
        t = i / float(steps)
        pos = v0.lerp(v1, t)
        pos.z += math.sin(t * math.pi) * arch_z
        t2 = min(1.0, t + 0.02)
        p_next = v0.lerp(v1, t2)
        p_next.z += math.sin(t2 * math.pi) * arch_z
        tang = (p_next - pos)
        tang = tang.normalized() if tang.length > 1e-5 else (v1 - v0).normalized()
        up = Vector((0, 0, 1)) if abs(tang.dot(Vector((0, 0, 1)))) < 0.92 else Vector((1, 0, 0))
        rt = tang.cross(up).normalized()
        up2 = rt.cross(tang).normalized()
        r = radius * (1.16 if i % 2 == 1 else 0.86)
        v_rings.append([bm.verts.new(pos + (rt * math.cos(math.tau * j / segs) + up2 * math.sin(math.tau * j / segs)) * r) for j in range(segs)])
    for i in range(len(v_rings) - 1):
        r0, r1 = v_rings[i], v_rings[i + 1]
        for j in range(segs):
            nj = (j + 1) % segs
            bm.faces.new((r0[j], r0[nj], r1[nj], r1[j]))
    bm.faces.new(list(reversed(v_rings[0])))
    bm.faces.new(v_rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    o = bpy.data.objects.new(name, m)
    o.data.materials.append(mat)
    col.objects.link(o)
    o.parent = parent if parent else root
    return o


def add_louver_vent(col, root, name, width, length, height, slats, mat_frame, mat_slat, mat_under=None, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    """Recessed machined radiator housing with angled louver cooling blades (Sentinel-grade mechanical detail!)."""
    grp = bpy.data.objects.new(name, None)
    grp.location = loc
    grp.rotation_euler = rot
    col.objects.link(grp)
    grp.parent = parent if parent else root
    wt = min(width, length) * 0.13
    add_box(col, root, f"{name}_Well", (width, length, height * 0.45), mat_under if mat_under else mat_frame, loc=(0, 0, -height * 0.25), parent=grp, bevel=0.006)
    add_box(col, root, f"{name}_WL", (wt, length, height), mat_frame, loc=(-width * 0.5 + wt * 0.5, 0, 0), parent=grp, bevel=0.006)
    add_box(col, root, f"{name}_WR", (wt, length, height), mat_frame, loc=(width * 0.5 - wt * 0.5, 0, 0), parent=grp, bevel=0.006)
    add_box(col, root, f"{name}_WF", (width, wt, height), mat_frame, loc=(0, length * 0.5 - wt * 0.5, 0), parent=grp, bevel=0.006)
    add_box(col, root, f"{name}_WB", (width, wt, height), mat_frame, loc=(0, -length * 0.5 + wt * 0.5, 0), parent=grp, bevel=0.006)
    iw, il = width - wt * 2.1, length - wt * 2.1
    step = il / max(slats, 1)
    for i in range(slats):
        sy = -il * 0.5 + (i + 0.5) * step
        add_box(col, root, f"{name}_Slat_{i}", (iw, step * 0.44, height * 0.72), mat_slat, loc=(0, sy, height * 0.08), rot=(0.26, 0, 0), parent=grp, bevel=0.004)
    return grp


def add_rivet_row(col, root, name, p0, p1, count, mat, radius=0.022, parent=None):
    """Row of crisp machined aerospace fasteners/rivets in ONE single lightweight mesh!"""
    bm = bmesh.new()
    v0, v1 = Vector(p0), Vector(p1)
    for i in range(count):
        t = i / float(max(count - 1, 1))
        p = v0.lerp(v1, t)
        mat_t = Matrix.Translation(p)
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=radius, radius2=radius * 0.75, depth=radius * 0.75, matrix=mat_t)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m = bpy.data.meshes.new(name)
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new(name, m)
    o.data.materials.append(mat)
    col.objects.link(o)
    o.parent = parent if parent else root
    return o


def add_armor_hatch(col, root, mats, name, width, length, loc, rot=(0, 0, 0), parent=None, with_led=False):
    """Recessed maintenance hatch with dark bezel seam, raised beveled lid, twin steel latches & corner micro-bolts."""
    grp = bpy.data.objects.new(name, None)
    grp.location = loc
    grp.rotation_euler = rot
    col.objects.link(grp)
    grp.parent = parent if parent else root
    add_box(col, root, f"{name}_Bezel", (width + 0.05, length + 0.05, 0.045), mats["dark"], loc=(0, 0, 0), parent=grp, bevel=0.008)
    add_box(col, root, f"{name}_Lid", (width - 0.02, length - 0.02, 0.052), mats["hull_hi"], loc=(0, 0, 0.015), parent=grp, bevel=0.009)
    add_box(col, root, f"{name}_LatchF", (width * 0.34, 0.04, 0.028), mats["steel"], loc=(0, length * 0.30, 0.044), parent=grp, bevel=0.004)
    add_box(col, root, f"{name}_LatchR", (width * 0.34, 0.04, 0.028), mats["steel"], loc=(0, -length * 0.30, 0.044), parent=grp, bevel=0.004)
    if with_led:
        add_box(col, root, f"{name}_LED", (0.04, 0.05, 0.024), mats["led"], loc=(width * 0.30, -length * 0.25, 0.045), parent=grp, bevel=0.003)
    return grp


def add_rcs_pod(col, root, mats, name, loc, sgn=1, parent=None):
    """Compact aerospace RCS micro-thruster maneuvering block with recessed bronze-rimmed ports."""
    grp = bpy.data.objects.new(name, None)
    grp.location = loc
    col.objects.link(grp)
    grp.parent = parent if parent else root
    add_box(col, root, f"{name}_Body", (0.14, 0.22, 0.09), mats["dark"], loc=(0, 0, 0), parent=grp, bevel=0.012)
    add_cyl(col, root, f"{name}_Port1", 0.024, 0.018, 0.04, 8, mats["brass"], loc=(0, 0.05, 0.042), parent=grp)
    add_cyl(col, root, f"{name}_Port2", 0.024, 0.018, 0.04, 8, mats["brass"], loc=(0, -0.05, 0.042), parent=grp)
    add_cyl(col, root, f"{name}_PortSide", 0.026, 0.018, 0.04, 8, mats["steel"], loc=(0.068 * sgn, 0, 0), rot=(0, math.radians(90 * sgn), 0), parent=grp)
    return grp


def add_recessed_plasma_strip(col, root, name, p0, p1, width, z_top, mat_frame, mat_glow, parent=None):
    """Dark beveled gunmetal armor channel holding a razor-crisp recessed glowing cyan plasma strip!"""
    v0, v1 = Vector((p0[0], p0[1], 0)), Vector((p1[0], p1[1], 0))
    dv = v1 - v0
    length = dv.length
    mid = (v0 + v1) * 0.5
    yaw = math.atan2(dv.y, dv.x) - math.pi * 0.5
    add_box(col, root, f"{name}_Channel", (width * 1.65, length + 0.04, 0.09), mat_frame, loc=(mid.x, mid.y, z_top - 0.02), rot=(0, 0, yaw), parent=parent, bevel=0.012)
    return add_box(col, root, f"{name}_Plasma", (width * 0.85, length, 0.06), mat_glow, loc=(mid.x, mid.y, z_top + 0.025), rot=(0, 0, yaw), parent=parent, bevel=0.008)


def add_twin_pane_cockpit(col, root, mats, y_center=0.18, z_base=0.34, scale_y=1.0):
    """High-detail twin-pane armored starfighter canopy with coaming, side rails, flush roll-bar & rear avionics hump!"""
    make_plate(col, root, "CockpitCoaming", [
        (0.0, y_center + 0.94 * scale_y), (0.36, y_center + 0.38 * scale_y),
        (0.38, y_center - 0.54 * scale_y), (0.26, y_center - 0.84 * scale_y),
        (-0.26, y_center - 0.84 * scale_y), (-0.38, y_center - 0.54 * scale_y),
        (-0.36, y_center + 0.38 * scale_y),
    ], z_base - 0.08, z_base + 0.09, mats["dark"], top_inset=0.03, bevel=0.022)
    # Machined steel side canopy rails
    for side, sgn in (("R", 1.0), ("L", -1.0)):
        add_box(col, root, f"CanopyRail_{side}", (0.055, 1.32 * scale_y, 0.08), mats["steel"], loc=(sgn * 0.27, y_center - 0.06 * scale_y, z_base + 0.10), bevel=0.01)

    add_sphere(col, root, "Canopy_FrontGlass", 0.24, 18, 12, mats["canopy"],
               loc=(0, y_center + 0.20 * scale_y, z_base + 0.06),
               scale=(0.92, 2.02 * scale_y, 0.58))
    # Sleek flush armored arch separating front & rear glass
    add_box(col, root, "Canopy_RollBar", (0.48, 0.12 * scale_y, 0.16), mats["steel"],
            loc=(0, y_center - 0.28 * scale_y, z_base + 0.11), bevel=0.018)
    add_box(col, root, "Canopy_SpineArch", (0.06, 0.42 * scale_y, 0.10), mats["dark"],
            loc=(0, y_center + 0.62 * scale_y, z_base + 0.11), rot=(0.24, 0, 0), bevel=0.01)
    add_sphere(col, root, "Canopy_RearGlass", 0.19, 14, 10, mats["canopy"],
               loc=(0, y_center - 0.52 * scale_y, z_base + 0.05),
               scale=(0.90, 0.90 * scale_y, 0.52))


def add_hollow_arc_reactor(col, root, mats, y_pos=-1.18, z_base=0.38):
    """True HOLLOW octagonal armored dorsal Arc-Reactor crater with spinning internal cyan gimbal rings (Tier 6!)"""
    bm = bmesh.new()
    segs = 8
    zb, zt = z_base - 0.06, z_base + 0.14
    rob, rot_r = 0.46, 0.42
    rib, rit = 0.30, 0.27
    ob, ot, ib, it = [], [], [], []
    for i in range(segs):
        a = math.tau * i / segs + math.pi / 8.0
        ca, sa = math.cos(a), math.sin(a)
        ob.append(bm.verts.new((ca * rob, y_pos + sa * rob, zb)))
        ot.append(bm.verts.new((ca * rot_r, y_pos + sa * rot_r, zt)))
        ib.append(bm.verts.new((ca * rib, y_pos + sa * rib, zb)))
        it.append(bm.verts.new((ca * rit, y_pos + sa * rit, zt)))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((ob[i], ob[ni], ot[ni], ot[i]))
        bm.faces.new((it[i], it[ni], ib[ni], ib[i]))
        bm.faces.new((ot[i], ot[ni], it[ni], it[i]))
        bm.faces.new((ib[i], ib[ni], ob[ni], ob[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.014, segments=2, affect="EDGES", clamp_overlap=True)
    m = bpy.data.meshes.new("ArcReactor_Ring")
    bm.to_mesh(m)
    bm.free()
    o_ring = bpy.data.objects.new("ArcReactor_Ring", m)
    o_ring.data.materials.append(mats["dark"])
    col.objects.link(o_ring)
    o_ring.parent = root

    # 4 armored containment bracket clamps with glowing cyan strips around the reactor!
    for i in range(4):
        a = i * math.pi * 0.5 + math.pi * 0.25
        ca, sa = math.cos(a), math.sin(a)
        add_box(col, root, f"ReactorClamp_{i}", (0.14, 0.18, 0.12), mats["steel"], loc=(ca * 0.42, y_pos + sa * 0.42, z_base + 0.12), rot=(0, 0, a), bevel=0.012)
        add_box(col, root, f"ReactorBracketGlow_{i}", (0.05, 0.12, 0.04), mats["cyan"], loc=(ca * 0.48, y_pos + sa * 0.48, z_base + 0.17), rot=(0, 0, a), bevel=0.006)

    # Recessed glowing core + spinning internal containment gimbal!
    add_cyl(col, root, "ArcReactor_PitBase", 0.30, 0.30, 0.06, 16, mats["cyan"], loc=(0, y_pos, z_base - 0.02))
    core_sphere = add_sphere(col, root, "ArcReactor_Core", 0.22, 16, 12, mats["core"], loc=(0, y_pos, z_base + 0.07), scale=(1.0, 1.0, 0.65))
    gimbal = add_torus(col, root, "ArcReactor_Gimbal", 0.24, 0.018, 20, 8, mats["steel"], loc=(0, y_pos, z_base + 0.11), rot=(0.32, 0.22, 0.0))
    return core_sphere, gimbal


def add_ribbed_engine_nacelle(col, root, mats, side, sgn, x_pos, y_start, y_end, width=0.58, height=0.44, z_mid=0.06, with_vent_slats=True):
    """High-detail aerospace engine nacelle: intake vanes, bolted cowling plates, corrugated coolant pipe, cooling louver & ribbed thruster!"""
    ym = (y_start + y_end) * 0.5
    yl = abs(y_start - y_end)
    add_box(col, root, f"EnginePod_{side}", (width, yl, height), mats["hull"], loc=(sgn * x_pos, ym, z_mid), bevel=0.032)
    # Stepped machined upper cowling + access hatch + rivet row!
    add_box(col, root, f"EngineCowl_{side}", (width * 0.78, yl * 0.72, height * 0.22), mats["hull_hi"], loc=(sgn * x_pos, ym - 0.06, z_mid + height * 0.50), bevel=0.018)
    add_box(col, root, f"EngineHatch_{side}", (width * 0.50, yl * 0.30, 0.05), mats["steel"], loc=(sgn * x_pos, ym - yl * 0.18, z_mid + height * 0.61), bevel=0.008)
    add_rivet_row(col, root, f"EngineRivets_{side}", (sgn * (x_pos - width * 0.28), y_start - 0.28, z_mid + height * 0.62), (sgn * (x_pos - width * 0.28), y_end + 0.22, z_mid + height * 0.62), 6, mats["steel"], 0.018)

    # Deep recessed front intake scoop with 4 angled steel compressor vanes!
    add_box(col, root, f"IntakeScoop_{side}", (width * 0.88, 0.26, height * 0.88), mats["dark"], loc=(sgn * x_pos, y_start + 0.06, z_mid), bevel=0.02)
    add_box(col, root, f"IntakeLip_{side}", (width * 0.94, 0.07, height * 0.94), mats["steel"], loc=(sgn * x_pos, y_start + 0.18, z_mid), bevel=0.012)
    for ii in range(4):
        add_box(col, root, f"IntakeBlade_{side}_{ii}", (width * 0.76, 0.08, 0.028), mats["steel"], loc=(sgn * x_pos, y_start + 0.14, z_mid - 0.11 + ii * 0.075), rot=(0.25, 0, 0), bevel=0.005)

    # Corrugated armored coolant conduit + louvered cooling vent between spine & nacelle!
    if with_vent_slats:
        vx = sgn * (x_pos - width * 0.5 - 0.15)
        add_louver_vent(col, root, f"EngineVent_{side}", 0.26, yl * 0.48, 0.12, 6, mats["dark"], mats["steel"], mats["dark"], loc=(vx, ym - 0.18, z_mid + height * 0.32))
        add_corrugated_pipe(col, root, f"CoolantPipe_{side}", (sgn * (x_pos - width * 0.42), y_start - 0.32, z_mid + 0.14), (vx - sgn * 0.08, ym + 0.28, z_mid + 0.18), 0.045, 7, mats["hose"], arch_z=0.04)

    # Multi-stepped ribbed titanium rear thruster nozzle (-Y) with brass heat collar & glowing cyan chamber!
    rad = min(width, height) * 0.46
    t_grp = bpy.data.objects.new(f"Thruster_{side}", None)
    t_grp.location = (sgn * x_pos, y_end, z_mid)
    col.objects.link(t_grp)
    t_grp.parent = root
    add_cyl(col, root, f"ThrCollar_{side}",  rad * 1.10, rad * 1.04, 0.16, 16, mats["brass"], loc=(0, -0.06, 0), rot=(math.radians(90), 0, 0), parent=t_grp, smooth=False)
    add_cyl(col, root, f"ThrNozzleA_{side}", rad * 1.04, rad * 0.94, 0.26, 16, mats["dark"],  loc=(0, -0.24, 0), rot=(math.radians(90), 0, 0), parent=t_grp, smooth=False)
    add_cyl(col, root, f"ThrNozzleB_{side}", rad * 0.92, rad * 0.78, 0.22, 16, mats["steel"], loc=(0, -0.44, 0), rot=(math.radians(90), 0, 0), parent=t_grp, smooth=False)
    for ri in range(8):
        a = math.tau * ri / 8.0
        add_box(col, root, f"ThrRib_{side}_{ri}", (rad * 0.14, 0.42, rad * 0.20), mats["hull_hi"], loc=(math.cos(a) * rad * 0.94, -0.28, math.sin(a) * rad * 0.94), rot=(0, a, 0), parent=t_grp, bevel=0.008)
    add_cyl(col, root, f"ThrInnerDark_{side}", rad * 0.72, rad * 0.62, 0.12, 14, mats["dark"], loc=(0, -0.50, 0), rot=(math.radians(90), 0, 0), parent=t_grp)
    glow = add_cyl(col, root, f"ThrGlow_{side}", rad * 0.58, rad * 0.44, 0.10, 14, mats["core"], loc=(0, -0.54, 0), rot=(math.radians(90), 0, 0), parent=t_grp)
    return t_grp, glow


def add_dorsal_tail_fin(col, root, mats, side, sgn, x_pos, y_base, z_base, span_x=0.92, len_y=1.22, tilt_deg=26.0):
    """Armored canted tail stabilizer fin with recessed dark leading edge channel & razor cyan plasma trim!"""
    fin_piv = bpy.data.objects.new(f"TailFinPiv_{side}", None)
    fin_piv.location = (sgn * x_pos, y_base, z_base)
    fin_piv.rotation_euler = (0.0, sgn * math.radians(-tilt_deg), 0.0)
    col.objects.link(fin_piv)
    fin_piv.parent = root
    fpts = mirror_pts([(0.0, len_y * 0.56), (span_x, -len_y * 0.30), (span_x * 0.88, -len_y * 0.58), (0.0, -len_y * 0.44)], sgn)
    make_plate(col, root, f"TailFinBody_{side}", fpts, -0.045, 0.055, mats["hull"], top_inset=0.018, bevel=0.014, parent=fin_piv)
    # Recessed inner plate detail on fin
    ipts = mirror_pts([(0.12, len_y * 0.24), (span_x * 0.72, -len_y * 0.26), (span_x * 0.64, -len_y * 0.46), (0.12, -len_y * 0.34)], sgn)
    make_plate(col, root, f"TailFinPanel_{side}", ipts, 0.045, 0.075, mats["hull_hi"], top_inset=0.012, bevel=0.01, parent=fin_piv)
    # Crisp thin recessed cyan leading edge (NOT bulky!)
    add_recessed_plasma_strip(col, root, f"TailFinEdge_{side}", (sgn * 0.05, len_y * 0.52), (sgn * (span_x - 0.02), -len_y * 0.28), 0.048, 0.05, mats["dark"], mats["cyan"], parent=fin_piv)
    add_box(col, root, f"TailFinTip_{side}", (0.055, len_y * 0.24, 0.075), mats["cyan"], loc=(sgn * (span_x - 0.04), -len_y * 0.44, 0.01), rot=(0, 0, sgn * 0.38), parent=fin_piv, bevel=0.008)
    return fin_piv


def add_heavy_wing_cannon(col, root, mats, name, loc, length=1.22, radius=0.088):
    """High-detail precision aerospace laser cannon: louvered cooling jacket, brass recoil collar, machined barrel & muzzle brake!"""
    piv = bpy.data.objects.new(name, None)
    piv.location = loc
    col.objects.link(piv)
    piv.parent = root
    add_box(col, root, f"{name}_Breech", (radius * 3.5, length * 0.48, radius * 2.9), mats["dark"], parent=piv, bevel=0.016)
    add_box(col, root, f"{name}_TopGuard", (radius * 2.4, length * 0.38, radius * 0.7), mats["hull_hi"], loc=(0, -length * 0.02, radius * 1.45), parent=piv, bevel=0.008)
    for si in range(4):
        add_box(col, root, f"{name}_Vent_{si}", (radius * 3.7, 0.04, radius * 1.8), mats["steel"], loc=(0, -length * 0.16 + si * 0.10, 0.0), parent=piv, bevel=0.005)
    add_cyl(col, root, f"{name}_Barrel", radius, radius * 0.84, length * 0.74, 14, mats["steel"], loc=(0, length * 0.54, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    add_cyl(col, root, f"{name}_BrassCollar", radius * 1.34, radius * 1.28, 0.11, 14, mats["brass"], loc=(0, length * 0.42, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    add_cyl(col, root, f"{name}_Ring2", radius * 1.24, radius * 1.20, 0.08, 14, mats["dark"], loc=(0, length * 0.68, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    add_cyl(col, root, f"{name}_Muzzle", radius * 1.28, radius * 1.12, 0.20, 14, mats["dark"], loc=(0, length * 0.92, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    add_box(col, root, f"{name}_MuzzleLED", (0.04, 0.06, 0.04), mats["cyan"], loc=(0, length * 0.90, radius * 1.22), parent=piv, bevel=0.005)
    add_cyl(col, root, f"{name}_Bore", radius * 0.52, radius * 0.44, 0.06, 10, mats["core"], loc=(0, length * 1.02, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    return piv


def add_plasma_lance(col, root, mats, name, loc, blade_len=1.08, pod_len=0.88):
    """High-detail wingtip/nose pulse-laser rail cannon: armored emitter pod, twin containment rails, focusing rings & forward-tapered plasma barrel!"""
    piv = bpy.data.objects.new(name, None)
    piv.location = loc
    col.objects.link(piv)
    piv.parent = root
    bar_len = blade_len * 0.78
    # Armored emitter housing pod
    add_box(col, root, f"{name}_Pod", (0.22, pod_len, 0.20), mats["dark"], loc=(0, -pod_len * 0.26, 0), parent=piv, bevel=0.02)
    add_box(col, root, f"{name}_Plate", (0.18, pod_len * 0.62, 0.06), mats["hull_hi"], loc=(0, -pod_len * 0.28, 0.11), parent=piv, bevel=0.008)
    add_box(col, root, f"{name}_GlowSlot", (0.08, pod_len * 0.36, 0.04), mats["cyan"], loc=(0, -pod_len * 0.28, 0.14), parent=piv, bevel=0.005)
    # Properly forward-tapered (-90° X so r1=rear base, r2=front tip!) brass capacitor collar & steel emitter shroud
    add_cyl(col, root, f"{name}_Collar",  0.092, 0.082, 0.12, 12, mats["brass"], loc=(0, pod_len * 0.26, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    add_cyl(col, root, f"{name}_Emitter", 0.080, 0.060, 0.22, 12, mats["steel"], loc=(0, pod_len * 0.40, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    # Twin upper & lower dark gunmetal containment rail forks framing the glowing accelerator core!
    rail_len = bar_len * 0.72
    y_start = pod_len * 0.48
    add_box(col, root, f"{name}_RailTop", (0.046, rail_len, 0.030), mats["dark"], loc=(0, y_start + rail_len * 0.5,  0.056), parent=piv, bevel=0.006)
    add_box(col, root, f"{name}_RailBot", (0.046, rail_len, 0.030), mats["dark"], loc=(0, y_start + rail_len * 0.5, -0.056), parent=piv, bevel=0.006)
    # 3 machined magnetic focusing rings along the accelerator barrel
    for ri, frac in enumerate([0.24, 0.52, 0.78]):
        ry = y_start + bar_len * frac
        rmat = mats["brass"] if ri == 1 else mats["steel"]
        rr = 0.066 - ri * 0.007
        add_cyl(col, root, f"{name}_FocusRing_{ri}", rr, rr * 0.92, 0.048, 12, rmat, loc=(0, ry, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    # Forward-tapered glowing cyan energy accelerator rod + sharp emitter tip!
    lance = add_cyl(col, root, f"{name}_Beam", 0.046, 0.014, bar_len, 12, mats["core"], loc=(0, y_start + bar_len * 0.5, 0), rot=(math.radians(-90), 0, 0), parent=piv)
    return piv, lance


def setup_studio_and_animate(col_ship, col_studio, root, glow_objs, recoil_objs, spin_objs=None, extra_lights=None):
    def add_area(name, loc, target, energy, color, sx, sy=None):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.color = color
        ld.shape = "RECTANGLE" if sy else "SQUARE"
        ld.size = sx
        if sy: ld.size_y = sy
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        col_studio.objects.link(lo)

    def add_pt(name, loc, energy, color, radius=0.26):
        ld = bpy.data.lights.new(name, type="POINT")
        ld.energy = energy
        ld.color = color
        ld.shadow_soft_size = radius
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        col_studio.objects.link(lo)

    # Balanced dramatic raking battleship lighting (zero white specular clipping — crisp bevels & brushed titanium grain!)
    add_area("Key_Light",    (6.8, 4.6, 5.4),   (0, 0.2, 0.15), 420, (1.00, 0.95, 0.88), 5.6, 4.0)
    add_area("Rim_Steel",    (-7.2, -5.6, 3.2), (0, 0.0, 0.15), 540, (0.32, 0.76, 1.00), 6.0, 3.4)
    add_area("Rim_Front",    (-5.2, 6.8, 2.8),  (0, 1.0, 0.15), 260, (0.58, 0.82, 1.00), 4.8, 2.6)
    add_area("Fill_Belly",   (1.5, -1.5, -5.8), (0, 0.0, -0.2), 240, (0.35, 0.62, 1.00), 6.5)

    add_pt("Cockpit_Glow",   (0.0, 0.28, 1.05),   58, (0.08, 0.86, 1.00), 0.34)
    add_pt("Engine_Glow",    (0.0, -3.10, 0.32), 145, (0.08, 0.82, 1.00), 0.34)
    if extra_lights:
        for lname, lloc, lenergy, lcol in extra_lights:
            add_pt(lname, lloc, lenergy, lcol, 0.28)

    def push_nla(obj, name="idle"):
        if not obj or not obj.animation_data or not obj.animation_data.action:
            return
        act = obj.animation_data.action
        act.name = f"{obj.name}_{name}"
        tr = obj.animation_data.nla_tracks.new()
        tr.name = name
        tr.strips.new(name, 1, act)
        obj.animation_data.action = None

    # Smooth banking starfighter hover
    root.animation_data_create()
    root.animation_data.action = bpy.data.actions.new("Ship_Hover")
    for f, dz, roll in [(1, 0.0, 0.0), (31, 0.10, 0.042), (61, 0.0, 0.0), (91, -0.10, -0.042), (121, 0.0, 0.0)]:
        root.location = (0, 0, dz)
        root.rotation_euler = (0, roll, 0)
        root.keyframe_insert("location", frame=f)
        root.keyframe_insert("rotation_euler", frame=f)
    root.location = (0, 0, 0)
    root.rotation_euler = (0, 0, 0)
    push_nla(root, "idle")

    for g in glow_objs:
        if not g: continue
        bs = tuple(g.scale)
        g.animation_data_create()
        g.animation_data.action = bpy.data.actions.new(f"Pulse_{g.name}")
        for f in range(1, 122, 15):
            m = 1.08 if ((f // 15) % 2 == 1) else 0.94
            g.scale = (bs[0] * m, bs[1] * m, bs[2] * (1.0 + (m - 1.0) * 1.25))
            g.keyframe_insert("scale", frame=f)
        g.scale = bs
        push_nla(g, "idle")

    for idx, c in enumerate(recoil_objs):
        if not c: continue
        bx, by, bz = tuple(c.location)
        c.animation_data_create()
        c.animation_data.action = bpy.data.actions.new(f"Recoil_{c.name}")
        off = (idx * 24) % 90
        for f, dy in [(1, 0.0), (8 + off, 0.0), (12 + off, -0.15), (22 + off, 0.0), (121, 0.0)]:
            c.location = (bx, by + dy, bz)
            c.keyframe_insert("location", frame=min(f, 121))
        c.location = (bx, by, bz)
        push_nla(c, "idle")

    if spin_objs:
        for so in spin_objs:
            if not so: continue
            br = tuple(so.rotation_euler)
            so.animation_data_create()
            so.animation_data.action = bpy.data.actions.new(f"Spin_{so.name}")
            so.rotation_euler = br
            so.keyframe_insert("rotation_euler", frame=1)
            so.rotation_euler = (br[0], br[1], br[2] + math.tau)
            so.keyframe_insert("rotation_euler", frame=121)
            so.rotation_euler = br
            push_nla(so, "idle")


def save_export_and_frame(col_ship, filename_base, dist=8.8):
    os.makedirs(BLEND_DIR, exist_ok=True)
    os.makedirs(GLB_DIR, exist_ok=True)
    blend_path = os.path.join(BLEND_DIR, f"{filename_base}.blend")
    glb_path   = os.path.join(GLB_DIR, f"{filename_base}.glb")

    bpy.context.scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)

    bpy.ops.object.select_all(action="DESELECT")
    for o in col_ship.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=glb_path, use_selection=True, export_animations=True,
        export_animation_mode="NLA_TRACKS", export_draco_mesh_compression_enable=False,
        export_yup=True, export_optimize_animation_size=True
    )
    bpy.ops.object.select_all(action="DESELECT")

    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            for space in area.spaces:
                if space.type == "VIEW_3D":
                    space.shading.type = "RENDERED"
                    space.shading.use_scene_lights_render = True
                    space.shading.use_scene_world_render = True
                    space.overlay.show_extras = False
                    space.overlay.show_relationship_lines = False
                    if space.region_3d:
                        space.region_3d.view_perspective = "PERSP"
                        space.region_3d.view_location = Vector((0.0, 0.25, 0.15))
                        space.region_3d.view_rotation = Euler((math.radians(46), 0, math.radians(-38)), "XYZ").to_quaternion()
                        space.region_3d.view_distance = dist
            area.tag_redraw()

    kb = os.path.getsize(glb_path) / 1024.0
    print(f"AAA Exported {filename_base}: {len(col_ship.objects)} objs, {kb:.1f} KB")
