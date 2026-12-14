import math
import bpy
import bmesh
from mathutils import Vector
import bz_helpers as H


def add_radiator_vent(name, width, length, height, slats, mat_frame, mat_slat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    """Recessed armored radiator housing with slatted cooling louver fins."""
    grp = H.make_empty(name, loc=loc, rot=rot, parent=parent)
    wall_t = min(width, length) * 0.12
    # 4 frame walls + dark backing
    H.add_box(f"{name}_Base", (width, length, height * 0.45), mat_frame, loc=(0, 0, -height * 0.25), parent=grp, bevel=0.008)
    H.add_box(f"{name}_L", (wall_t, length, height), mat_frame, loc=(-width * 0.5 + wall_t * 0.5, 0, 0), parent=grp, bevel=0.008)
    H.add_box(f"{name}_R", (wall_t, length, height), mat_frame, loc=(width * 0.5 - wall_t * 0.5, 0, 0), parent=grp, bevel=0.008)
    H.add_box(f"{name}_F", (width, wall_t, height), mat_frame, loc=(0, length * 0.5 - wall_t * 0.5, 0), parent=grp, bevel=0.008)
    H.add_box(f"{name}_B", (width, wall_t, height), mat_frame, loc=(0, -length * 0.5 + wall_t * 0.5, 0), parent=grp, bevel=0.008)
    # Slatted cooling fins inside
    inner_w = width - wall_t * 2.2
    inner_l = length - wall_t * 2.2
    step = inner_l / max(slats, 1)
    slat_t = step * 0.42
    for i in range(slats):
        sy = -inner_l * 0.5 + (i + 0.5) * step
        H.add_box(f"{name}_Slat_{i}", (inner_w, slat_t, height * 0.72), mat_slat, loc=(0, sy, height * 0.08), rot=(0.24, 0, 0), parent=grp, bevel=0.005)
    return grp


def add_corrugated_hose(name, p0, p1, radius, rings, mat, arch_z=0.08, parent=None):
    """Creates a segmented ribbed/corrugated armored power cable connecting two hull points in ONE clean mesh!"""
    v0 = Vector(p0)
    v1 = Vector(p1)
    bm = bmesh.new()
    segs = 8
    v_rings = []
    steps = rings * 2
    for i in range(steps + 1):
        t = i / float(steps)
        pos = v0.lerp(v1, t)
        pos.z += math.sin(t * math.pi) * arch_z
        # Tangent
        t2 = min(1.0, t + 0.02)
        p_next = v0.lerp(v1, t2)
        p_next.z += math.sin(t2 * math.pi) * arch_z
        tang = (p_next - pos)
        if tang.length < 1e-5:
            tang = (v1 - v0).normalized()
        else:
            tang.normalize()
        up = Vector((0, 0, 1))
        if abs(tang.dot(up)) > 0.95:
            up = Vector((1, 0, 0))
        right = tang.cross(up).normalized()
        up2 = right.cross(tang).normalized()
        # Alternating corrugated ridge radius!
        r = radius * (1.18 if (i % 2 == 1) else 0.84)
        ring = []
        for j in range(segs):
            a = math.tau * j / segs
            pt = pos + (right * math.cos(a) + up2 * math.sin(a)) * r
            ring.append(bm.verts.new(pt))
        v_rings.append(ring)

    for i in range(len(v_rings) - 1):
        r0, r1 = v_rings[i], v_rings[i + 1]
        for j in range(segs):
            nj = (j + 1) % segs
            bm.faces.new((r0[j], r0[nj], r1[nj], r1[j]))
    bm.faces.new(list(reversed(v_rings[0])))
    bm.faces.new(v_rings[-1])
    return H.create_mesh_obj(name, bm, mat, parent=parent, smooth=True)


def add_domed_turret(name, radius, mat_well, mat_dome, mat_barrel, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, anim_sweep=0.0, frames=60):
    """Recessed circular armored turret well + domed gunmetal turret + twin flanged cannons (optionally animated!)."""
    well_grp = H.make_empty(name, loc=loc, rot=rot, parent=parent)
    # Recessed armored turret collar (open horse-shoe / ring well)
    H.add_torus(f"{name}_WellRing", radius * 1.12, radius * 0.20, 18, 8, mat_well, loc=(0, 0, radius * 0.14), parent=well_grp, smooth=False)
    H.add_cylinder(f"{name}_Floor", radius * 1.08, radius * 1.08, radius * 0.18, 16, mat_barrel, loc=(0, 0, 0), parent=well_grp)

    # Rotating turret dome pivot
    piv = H.make_empty(f"{name}_Pivot", loc=(0, 0, radius * 0.12), parent=well_grp)
    H.add_sphere(f"{name}_Dome", radius * 0.78, 14, 10, mat_dome, loc=(0, -radius * 0.08, radius * 0.16), scale=(1.0, 1.12, 0.76), parent=piv)
    H.add_box(f"{name}_Mantlet", (radius * 0.92, radius * 0.42, radius * 0.34), mat_well, loc=(0, radius * 0.48, radius * 0.24), parent=piv, bevel=radius * 0.05)

    # Twin flanged gun barrels with muzzle brakes (+Y forward)
    for sgn in (-1.0, 1.0):
        bx = sgn * radius * 0.30
        H.add_cylinder(f"{name}_Barrel_{sgn}", radius * 0.11, radius * 0.09, radius * 1.45, 10, mat_barrel, loc=(bx, radius * 1.15, radius * 0.24), rot=(math.radians(90), 0, 0), parent=piv)
        H.add_cylinder(f"{name}_Muzzle_{sgn}", radius * 0.145, radius * 0.135, radius * 0.26, 10, mat_dome, loc=(bx, radius * 1.84, radius * 0.24), rot=(math.radians(90), 0, 0), parent=piv)
        H.add_cylinder(f"{name}_Collar_{sgn}", radius * 0.14, radius * 0.14, radius * 0.18, 10, mat_dome, loc=(bx, radius * 0.85, radius * 0.24), rot=(math.radians(90), 0, 0), parent=piv)

    if anim_sweep > 0.0:
        piv.animation_data_create()
        act = bpy.data.actions.new(f"{name}_Scan")
        piv.animation_data.action = act
        for f, ang in [(1, 0.0), (frames // 4 + 1, anim_sweep), (frames // 2 + 1, 0.0), ((3 * frames) // 4 + 1, -anim_sweep), (frames + 1, 0.0)]:
            piv.rotation_euler = (0, 0, ang)
            piv.keyframe_insert("rotation_euler", frame=f)
        H.push_action_to_nla(piv, "idle")
    return well_grp, piv


def add_ribbed_thruster(name, radius, length, mat_casing, mat_ring, mat_glow, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, with_flame=True):
    """Multi-tiered ribbed exhaust thruster with glowing inner plasma chamber + animated exhaust cone (points -Y)."""
    grp = H.make_empty(name, loc=loc, rot=rot, parent=parent)
    # Stepped nozzle body along -Y (lathe revolves around Z, rotated +90 X maps +Z -> -Y)
    prof = [
        (radius * 0.85, 0.0),
        (radius * 1.06, length * 0.18),
        (radius * 1.02, length * 0.45),
        (radius * 0.90, length * 0.65),
        (radius * 0.96, length * 0.78),
        (radius * 0.82, length * 1.00),
    ]
    H.add_lathe(f"{name}_Nozzle", prof, 14, mat_casing, rot=(math.radians(90), 0, 0), parent=grp, smooth=False)
    # Outer structural cooling ribs around nozzle
    for i in range(6):
        a = math.tau * i / 6.0
        H.add_box(f"{name}_Rib_{i}", (radius * 0.16, length * 0.65, radius * 0.22), mat_ring, loc=(math.cos(a) * radius * 0.96, -length * 0.48, math.sin(a) * radius * 0.96), rot=(0, a, 0), parent=grp, bevel=0.008)
    # Recessed glowing plasma inner throat
    H.add_cylinder(f"{name}_ThroatGlow", radius * 0.68, radius * 0.56, length * 0.18, 12, mat_glow, loc=(0, -length * 0.95, 0), rot=(math.radians(90), 0, 0), parent=grp)
    if with_flame:
        fl = H.add_cylinder(f"{name}_Flame", radius * 0.62, radius * 0.04, length * 1.15, 10, mat_glow, loc=(0, -length * 1.55, 0), rot=(math.radians(90), 0, 0), parent=grp)
        H.add_pulse_scale_nla(fl, "idle", (0.88, 0.88, 0.74), (1.14, 1.14, 1.38), frames=20)
    return grp


def add_reactor_core(name, radius, mat_collar, mat_dark, mat_glow, loc=(0, 0, 0), parent=None):
    """Bolted octagonal reactor containment ring with 8 heavy armor lugs and glowing domed energy core!"""
    grp = H.make_empty(name, loc=loc, parent=parent)
    H.add_torus(f"{name}_Ring", radius * 1.10, radius * 0.22, 16, 8, mat_collar, loc=(0, 0, radius * 0.08), parent=grp, smooth=False)
    H.add_cylinder(f"{name}_Well", radius * 1.02, radius * 0.92, radius * 0.28, 16, mat_dark, loc=(0, 0, 0), parent=grp)
    # 8 bolted containment clamps around rim
    for i in range(8):
        a = math.tau * i / 8.0
        H.add_box(f"{name}_Clamp_{i}", (radius * 0.34, radius * 0.24, radius * 0.24), mat_collar, loc=(math.cos(a) * radius * 1.12, math.sin(a) * radius * 1.12, radius * 0.16), rot=(0, 0, a), parent=grp, bevel=radius * 0.03)
    dome = H.add_sphere(f"{name}_CoreDome", radius * 0.84, 16, 10, mat_glow, loc=(0, 0, radius * 0.04), scale=(1.0, 1.0, 0.56), parent=grp)
    H.add_pulse_scale_nla(dome, "idle", (0.94, 0.94, 0.52), (1.06, 1.06, 0.66), frames=30)
    return grp


def add_crystal_spire(name, radius, length, mat_crystal, mat_socket=None, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    """Sharp faceted hexagonal sci-fi crystal spire (points +Y)."""
    rings = [
        [(math.cos(math.tau * i / 6) * radius * 0.65, 0.0, math.sin(math.tau * i / 6) * radius * 0.65) for i in range(6)],
        [(math.cos(math.tau * i / 6) * radius, length * 0.25, math.sin(math.tau * i / 6) * radius) for i in range(6)],
        [(math.cos(math.tau * i / 6) * radius * 0.88, length * 0.72, math.sin(math.tau * i / 6) * radius * 0.88) for i in range(6)],
        [(math.cos(math.tau * i / 6) * 0.004, length, math.sin(math.tau * i / 6) * 0.004) for i in range(6)],
    ]
    c = H.add_loft(name, rings, mat_crystal, loc=loc, rot=rot, parent=parent, smooth=False)
    if mat_socket is not None:
        H.add_cylinder(f"{name}_Socket", radius * 1.15, radius * 0.95, length * 0.26, 6, mat_socket, loc=(0, length * 0.08, 0), rot=(math.radians(90), 0, 0), parent=c, smooth=False)
    return c
