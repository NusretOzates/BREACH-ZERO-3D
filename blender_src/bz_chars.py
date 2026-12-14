import math
import bpy
import bz_helpers as H


def key_clip(clip_name, joints, keyframes_dict, active_clip="idle"):
    """Pushes synchronized NLA tracks for all joints. Only `active_clip` stays unmuted in Blender viewport."""
    is_muted = (clip_name != active_clip)
    for jname, frames in keyframes_dict.items():
        if jname not in joints:
            continue
        obj = joints[jname]
        obj.animation_data_create()
        act = bpy.data.actions.new(f"{obj.name}_{clip_name}")
        obj.animation_data.action = act
        base_loc = tuple(obj.location)
        for item in frames:
            f = item[0]
            loc = item[1]
            rot_deg = item[2]
            scl = item[3] if len(item) > 3 else None
            if loc is not None:
                obj.location = (base_loc[0] + loc[0], base_loc[1] + loc[1], base_loc[2] + loc[2])
                obj.keyframe_insert(data_path="location", frame=f)
            if rot_deg is not None:
                obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
                obj.keyframe_insert(data_path="rotation_euler", frame=f)
            if scl is not None:
                obj.scale = scl
                obj.keyframe_insert(data_path="scale", frame=f)
        obj.location = base_loc
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        H.push_action_to_nla(obj, clip_name, linear=False, mute=is_muted)


def build_sculpted_humanoid(root_name, armor_mat, dark_mat, metal_mat, glow_mat, blade_mat, scale_mult=1.0, style="hero"):
    """
    Sculpts a detailed, anatomically proportioned stylized sci-fi cyber-armored warrior facing +X, feet at Z=0.
    Uses multi-ring lofted anatomy, curved layered armor plates, recessed glowing visor/reactor, and crisp silhouette.
    """
    root = H.make_empty(root_name)
    s = scale_mult
    bulky = 1.24 if style == "elite" else (0.96 if style == "jetpack" else 1.0)

    # ==========================================================================
    # 1. PELVIS & TACTICAL BELT (Z = 0.94 * s)
    # ==========================================================================
    pelvis = H.make_empty("Pelvis", loc=(0, 0, 0.94 * s), parent=root)
    pelvis_rings = [
        H.ring_ellipse(-0.10 * s, 0.11 * s * bulky, 0.14 * s * bulky, 12, cx=0.01 * s),
        H.ring_ellipse(-0.02 * s, 0.14 * s * bulky, 0.21 * s * bulky, 12, cx=0.01 * s, front_sharpen=0.02 * s),
        H.ring_ellipse(0.08 * s,  0.145 * s * bulky, 0.22 * s * bulky, 12, cx=0.0, front_sharpen=0.02 * s),
        H.ring_ellipse(0.14 * s,  0.13 * s * bulky, 0.19 * s * bulky, 12, cx=0.0),
    ]
    H.add_loft("PelvisUndersuit", pelvis_rings, dark_mat, parent=pelvis, smooth=True)
    # Sculpted codpiece / front belt guard + glowing buckle
    H.add_curved_plate("Codpiece", 0.05 * s, 0.16 * s * bulky, 0.20 * s, 0.045 * s, armor_mat, loc=(0.13 * s * bulky, 0, 0.0), parent=pelvis)
    H.add_box("BeltBuckle", (0.04 * s, 0.11 * s, 0.065 * s), glow_mat, loc=(0.155 * s * bulky, 0, 0.09 * s), parent=pelvis, bevel=0.01 * s)
    # Angled armored hip tassets (left & right)
    for side, sy in (("R", -1.0), ("L", 1.0)):
        H.add_curved_plate(
            f"HipTasset_{side}", 0.04 * s, 0.22 * s, 0.24 * s, 0.03 * s, armor_mat,
            loc=(0.01 * s, sy * 0.21 * s * bulky, -0.02 * s),
            rot=(sy * -0.18, 0.0, sy * -math.radians(90)),
            parent=pelvis, bevel=0.008 * s
        )
        # Tactical side pouch
        H.add_box(f"BeltPouch_{side}", (0.11 * s, 0.07 * s, 0.10 * s), metal_mat, loc=(-0.05 * s, sy * 0.22 * s * bulky, 0.09 * s), parent=pelvis, bevel=0.012 * s)

    # ==========================================================================
    # 2. ANATOMICAL V-TAPERED TORSO & LAYERED CUIRASS
    # ==========================================================================
    torso = H.make_empty("Torso", loc=(0, 0, 0.14 * s), parent=pelvis)
    torso_rings = [
        H.ring_ellipse(0.00 * s, 0.125 * s * bulky, 0.175 * s * bulky, 14, cx=0.0),
        H.ring_ellipse(0.11 * s, 0.145 * s * bulky, 0.205 * s * bulky, 14, cx=0.01 * s),
        H.ring_ellipse(0.24 * s, 0.185 * s * bulky, 0.275 * s * bulky, 14, cx=0.025 * s, front_sharpen=0.035 * s, back_flat=0.12),
        H.ring_ellipse(0.38 * s, 0.205 * s * bulky, 0.310 * s * bulky, 14, cx=0.02 * s, front_sharpen=0.03 * s, back_flat=0.14),
        H.ring_ellipse(0.47 * s, 0.165 * s * bulky, 0.265 * s * bulky, 14, cx=0.0, back_flat=0.10),
        H.ring_ellipse(0.53 * s, 0.105 * s,         0.125 * s,         14, cx=0.0),
    ]
    H.add_loft("TorsoCore", torso_rings, dark_mat, parent=torso, smooth=True)

    # Layered left/right sculpted pectoral breastplates
    for side, sy in (("R", -1.0), ("L", 1.0)):
        H.add_curved_plate(
            f"PecPlate_{side}", 0.055 * s, 0.23 * s * bulky, 0.24 * s, 0.045 * s, armor_mat,
            loc=(0.185 * s * bulky, sy * 0.125 * s * bulky, 0.33 * s),
            rot=(0.0, -0.14, sy * -0.26),
            parent=torso, bevel=0.012 * s
        )
        # Clavicle strap armor over shoulder
        H.add_box(
            f"CollarStrap_{side}", (0.18 * s, 0.09 * s, 0.055 * s), metal_mat,
            loc=(0.01 * s, sy * 0.16 * s * bulky, 0.48 * s),
            rot=(sy * -0.22, 0.24, 0.0), parent=torso, bevel=0.01 * s
        )

    # Segmented ab armor plates (3 crisp tiers)
    for idx, az in enumerate((0.06, 0.13, 0.20)):
        w_ab = (0.19 + idx * 0.025) * s * bulky
        H.add_curved_plate(f"AbPlate_{idx}", 0.038 * s, w_ab, 0.055 * s, 0.028 * s, armor_mat, loc=((0.145 + idx * 0.014) * s * bulky, 0, az * s), parent=torso, bevel=0.006 * s)

    # Recessed glowing chest reactor core + metallic bezel
    H.add_cylinder("ReactorBezel", 0.085 * s, 0.072 * s, 0.05 * s, 8, metal_mat, loc=(0.205 * s * bulky, 0, 0.33 * s), rot=(0, math.radians(90), 0), parent=torso, smooth=False)
    H.add_cylinder("ReactorGlow", 0.058 * s, 0.052 * s, 0.06 * s, 8, glow_mat, loc=(0.215 * s * bulky, 0, 0.33 * s), rot=(0, math.radians(90), 0), parent=torso, smooth=False)

    # High armored collar gorget
    collar_rings = [
        H.ring_ellipse(0.47 * s, 0.145 * s, 0.165 * s, 12, cx=-0.01 * s),
        H.ring_ellipse(0.55 * s, 0.135 * s, 0.155 * s, 12, cx=-0.02 * s),
    ]
    H.add_loft("CollarGorget", collar_rings, metal_mat, parent=torso, smooth=False)

    # Sculpted rear dorsal pack / thruster unit
    pack_rings = [
        H.ring_ellipse(0.14 * s, 0.08 * s, 0.13 * s, 10, cx=-0.18 * s * bulky),
        H.ring_ellipse(0.24 * s, 0.11 * s, 0.18 * s, 10, cx=-0.21 * s * bulky),
        H.ring_ellipse(0.42 * s, 0.10 * s, 0.17 * s, 10, cx=-0.20 * s * bulky),
        H.ring_ellipse(0.47 * s, 0.07 * s, 0.12 * s, 10, cx=-0.16 * s * bulky),
    ]
    H.add_loft("DorsalPack", pack_rings, armor_mat, parent=torso, smooth=False)
    for side, sy in (("R", -1.0), ("L", 1.0)):
        H.add_cylinder(f"PackVent_{side}", 0.042 * s, 0.032 * s, 0.12 * s, 10, metal_mat, loc=(-0.25 * s * bulky, sy * 0.09 * s, 0.18 * s), rot=(0, 0.35, 0), parent=torso)
        H.add_cylinder(f"PackGlow_{side}", 0.028 * s, 0.012 * s, 0.08 * s, 8, glow_mat, loc=(-0.28 * s * bulky, sy * 0.09 * s, 0.12 * s), rot=(0, 0.35, 0), parent=torso)

    # Style-specific Elite / Jetpack torso upgrades!
    if style == "elite":
        # Massive double-tiered horned knight-mech shoulder bastion + layered armored battle cape!
        for side, sy in (("R", -1.0), ("L", 1.0)):
            H.add_curved_plate(
                f"EliteGuard_{side}", 0.07 * s, 0.36 * s, 0.34 * s, 0.08 * s, armor_mat,
                loc=(0.0, sy * 0.40 * s, 0.46 * s),
                rot=(sy * -0.45, 0.0, sy * -math.radians(90)), parent=torso, bevel=0.015 * s
            )
            H.add_cylinder(f"ShoulderSpike_{side}", 0.055 * s, 0.008 * s, 0.34 * s, 8, metal_mat, loc=(0.0, sy * 0.50 * s, 0.64 * s), rot=(sy * -0.55, 0.0, 0), parent=torso)
        # Segmented flowing battle cape (3 cascading angled panels)
        for ci, (cz, cx, rot_y, cw) in enumerate([(0.34, -0.30, 0.24, 0.48), (0.04, -0.40, 0.34, 0.56), (-0.28, -0.52, 0.42, 0.64)]):
            H.add_curved_plate(f"BattleCape_{ci}", 0.035 * s, cw * s, 0.36 * s, -0.05 * s, armor_mat, loc=(cx * s, 0, cz * s), rot=(0, rot_y, 0), parent=torso, bevel=0.008 * s)

    if style == "jetpack":
        # Swept twin turbine wings + glowing thruster pods!
        for side, sy in (("R", -1.0), ("L", 1.0)):
            H.add_lathe(
                f"JetTurbine_{side}",
                [(0.06 * s, -0.26 * s), (0.105 * s, -0.18 * s), (0.115 * s, 0.14 * s), (0.085 * s, 0.26 * s), (0.04 * s, 0.30 * s)],
                12, metal_mat, loc=(-0.31 * s, sy * 0.18 * s, 0.28 * s), rot=(0, 0.28, 0), parent=torso
            )
            H.add_cylinder(f"JetNozzleGlow_{side}", 0.075 * s, 0.015 * s, 0.42 * s, 10, glow_mat, loc=(-0.40 * s, sy * 0.18 * s, -0.10 * s), rot=(0, 0.28, 0), parent=torso)
            wpts = [(0.0, 0.0), (-0.18 * s, sy * 0.62 * s), (-0.34 * s, sy * 0.54 * s), (-0.16 * s, sy * 0.05 * s)]
            if sy < 0:
                wpts = list(reversed(wpts))
            H.add_extruded_poly(f"JetAeroWing_{side}", wpts, 0.045 * s, armor_mat, loc=(-0.22 * s, sy * 0.16 * s, 0.36 * s), rot=(sy * 0.18, 0.22, 0), parent=torso, bevel=0.008 * s)

    # ==========================================================================
    # 3. SCULPTED AERODYNAMIC SCI-FI HELMET
    # ==========================================================================
    head = H.make_empty("Head", loc=(0.02 * s, 0, 0.54 * s), parent=torso)
    # Neck cylinder
    H.add_cylinder("Neck", 0.075 * s, 0.082 * s, 0.12 * s, 10, dark_mat, loc=(-0.01 * s, 0, 0.04 * s), parent=head)
    # 7-ring sculpted helmet shell (narrow chin -> flared cheek -> wide brow -> swept crown)
    helm_rings = [
        H.ring_ellipse(0.06 * s, 0.115 * s, 0.095 * s, 14, cx=0.035 * s, front_sharpen=0.04 * s),
        H.ring_ellipse(0.11 * s, 0.155 * s, 0.130 * s, 14, cx=0.025 * s, front_sharpen=0.045 * s),
        H.ring_ellipse(0.17 * s, 0.172 * s, 0.152 * s, 14, cx=0.010 * s, front_sharpen=0.035 * s),
        H.ring_ellipse(0.24 * s, 0.182 * s, 0.160 * s, 14, cx=0.005 * s, front_sharpen=0.030 * s),
        H.ring_ellipse(0.31 * s, 0.168 * s, 0.145 * s, 14, cx=-0.010 * s, front_sharpen=0.02 * s),
        H.ring_ellipse(0.36 * s, 0.115 * s, 0.100 * s, 14, cx=-0.020 * s),
        H.ring_ellipse(0.39 * s, 0.045 * s, 0.040 * s, 14, cx=-0.025 * s),
    ]
    H.add_loft("HelmetShell", helm_rings, armor_mat, parent=head, smooth=True)
    # Curved wrap-around glowing tactical visor!
    H.add_curved_plate("PanoramicVisor", 0.045 * s, 0.25 * s, 0.105 * s, 0.075 * s, glow_mat, loc=(0.145 * s, 0, 0.205 * s), rot=(0, -0.08, 0), parent=head, bevel=0.008 * s)
    # Sculpted brow shield above visor + jaw guard below
    H.add_curved_plate("BrowGuard", 0.042 * s, 0.26 * s, 0.052 * s, 0.070 * s, metal_mat, loc=(0.155 * s, 0, 0.275 * s), rot=(0, 0.18, 0), parent=head, bevel=0.006 * s)
    H.add_curved_plate("JawGuard", 0.045 * s, 0.20 * s, 0.075 * s, 0.055 * s, dark_mat, loc=(0.145 * s, 0, 0.115 * s), rot=(0, -0.22, 0), parent=head, bevel=0.008 * s)
    # Ear comms pods + dorsal crest fin
    for side, sy in (("R", -1.0), ("L", 1.0)):
        H.add_cylinder(f"EarPod_{side}", 0.058 * s, 0.045 * s, 0.05 * s, 10, metal_mat, loc=(-0.01 * s, sy * 0.155 * s, 0.20 * s), rot=(math.radians(90), 0, 0), parent=head)
    H.add_extruded_poly("HelmetCrest", [(-0.14 * s, 0.0), (0.14 * s, 0.0), (0.08 * s, 0.085 * s), (-0.17 * s, 0.065 * s)], 0.036 * s, metal_mat, loc=(0.0, 0, 0.345 * s), rot=(math.radians(90), 0, 0), parent=head, bevel=0.006 * s)

    if style == "elite":
        # Sweeping curved horned war-crest!
        for side, sy in (("R", -1.0), ("L", 1.0)):
            H.add_lathe(
                f"CrownHorn_{side}",
                [(0.048 * s, 0.0), (0.040 * s, 0.12 * s), (0.025 * s, 0.24 * s), (0.006 * s, 0.36 * s)],
                8, metal_mat, loc=(0.05 * s, sy * 0.13 * s, 0.31 * s), rot=(sy * -0.58, 0.28, 0), parent=head
            )

    # ==========================================================================
    # 4. ARTICULATED ARMS, CURVED PAULDRONS & GAUNTLETS
    # ==========================================================================
    arm_y = (0.37 if style == "elite" else 0.30) * s
    arm_r = H.make_empty("ArmR", loc=(0.0, -arm_y, 0.41 * s), parent=torso)
    arm_l = H.make_empty("ArmL", loc=(0.0, arm_y, 0.41 * s), parent=torso)

    for arm, tag, sy in ((arm_r, "R", -1.0), (arm_l, "L", 1.0)):
        # Sculpted curved shoulder pauldron
        H.add_curved_plate(
            f"Pauldron_{tag}", 0.055 * s, 0.24 * s * bulky, 0.23 * s, 0.065 * s, armor_mat,
            loc=(0.0, sy * 0.07 * s, 0.02 * s),
            rot=(sy * -0.24, 0.0, sy * -math.radians(90)), parent=arm, bevel=0.012 * s
        )
        H.add_box(f"PauldronGlow_{tag}", (0.14 * s, 0.025 * s, 0.035 * s), glow_mat, loc=(0.0, sy * 0.14 * s, 0.06 * s), parent=arm, bevel=0.005 * s)
        # Tapered upper arm (bicep)
        bicep_rings = [
            H.ring_ellipse(0.00 * s,  0.075 * s * bulky, 0.072 * s * bulky, 10),
            H.ring_ellipse(-0.12 * s, 0.088 * s * bulky, 0.082 * s * bulky, 10),
            H.ring_ellipse(-0.26 * s, 0.068 * s * bulky, 0.065 * s * bulky, 10),
        ]
        H.add_loft(f"UpperArm_{tag}", bicep_rings, dark_mat, parent=arm, smooth=True)
        # Angular elbow pad
        H.add_octahedron(f"ElbowGuard_{tag}", 0.075 * s * bulky, metal_mat, loc=(-0.03 * s, sy * 0.01 * s, -0.27 * s), scale=(1.1, 0.85, 1.25), parent=arm)
        # Flared angled forearm gauntlet (bent slightly forward for natural combat stance!)
        gaunt_rings = [
            H.ring_ellipse(-0.27 * s, 0.072 * s * bulky, 0.068 * s * bulky, 10, cx=0.01 * s),
            H.ring_ellipse(-0.40 * s, 0.095 * s * bulky, 0.085 * s * bulky, 10, cx=0.06 * s, front_sharpen=0.02 * s),
            H.ring_ellipse(-0.54 * s, 0.070 * s * bulky, 0.065 * s * bulky, 10, cx=0.11 * s),
        ]
        H.add_loft(f"ForearmGauntlet_{tag}", gaunt_rings, armor_mat, parent=arm, smooth=False)
        # Armored gloved fist
        H.add_sphere(f"Hand_{tag}", 0.072 * s * bulky, 10, 8, dark_mat, loc=(0.13 * s, 0, -0.57 * s), scale=(1.15, 0.92, 1.05), parent=arm)

    # ==========================================================================
    # 5. HIGH-DETAIL SCI-FI WEAPON ATTACHED TO RIGHT HAND
    # ==========================================================================
    weapon = H.make_empty("Weapon", loc=(0.15 * s, 0.0, -0.57 * s), parent=arm_r)
    if style == "hero":
        # Cyber Plasma Katana: ribbed grip, winged emitter guard, dark spine fuller, glowing razor energy blade!
        H.add_lathe("KatanaGrip", [(0.028 * s, -0.22 * s), (0.034 * s, -0.18 * s), (0.030 * s, 0.0), (0.036 * s, 0.14 * s)], 10, dark_mat, rot=(0, math.radians(90), 0), parent=weapon)
        H.add_extruded_poly("KatanaGuard", [(0.12 * s, -0.11 * s), (0.24 * s, -0.05 * s), (0.24 * s, 0.05 * s), (0.12 * s, 0.11 * s), (0.09 * s, 0.0)], 0.055 * s, metal_mat, rot=(math.radians(90), 0, 0), parent=weapon, bevel=0.008 * s)
        # Dark metallic katana spine
        H.add_extruded_poly("KatanaSpine", [(0.20 * s, 0.015 * s), (1.18 * s, 0.035 * s), (1.36 * s, 0.062 * s), (1.20 * s, 0.068 * s), (0.20 * s, 0.052 * s)], 0.034 * s, dark_mat, rot=(math.radians(90), 0, 0), parent=weapon, bevel=0.004 * s)
        # Razor glowing plasma cutting edge!
        H.add_extruded_poly("PlasmaEdge", [(0.21 * s, -0.025 * s), (1.24 * s, -0.005 * s), (1.48 * s, 0.058 * s), (1.18 * s, 0.038 * s), (0.21 * s, 0.018 * s)], 0.022 * s, blade_mat, rot=(math.radians(90), 0, 0), parent=weapon, bevel=0.003 * s)
    elif style == "trooper":
        # Tactical Vibro-Plasma Sabre
        H.add_lathe("SabreGrip", [(0.032 * s, -0.18 * s), (0.034 * s, 0.14 * s)], 10, dark_mat, rot=(0, math.radians(90), 0), parent=weapon)
        H.add_box("SabreGuard", (0.09 * s, 0.10 * s, 0.22 * s), metal_mat, loc=(0.16 * s, 0, 0.02 * s), parent=weapon, bevel=0.012 * s)
        H.add_extruded_poly("SabreSpine", [(0.19 * s, 0.02 * s), (1.02 * s, 0.02 * s), (1.14 * s, 0.06 * s), (0.19 * s, 0.07 * s)], 0.036 * s, dark_mat, rot=(math.radians(90), 0, 0), parent=weapon, bevel=0.005 * s)
        H.add_extruded_poly("SabreEdge", [(0.19 * s, -0.045 * s), (1.06 * s, -0.02 * s), (1.24 * s, 0.055 * s), (1.02 * s, 0.025 * s), (0.19 * s, 0.025 * s)], 0.022 * s, blade_mat, rot=(math.radians(90), 0, 0), parent=weapon, bevel=0.004 * s)
    elif style == "elite":
        # Massive Ornate Double-Crescent Plasma Halberd!
        H.add_lathe("HalberdShaft", [(0.045 * s, -0.58 * s), (0.036 * s, -0.46 * s), (0.036 * s, 1.05 * s), (0.052 * s, 1.18 * s), (0.012 * s, 1.56 * s)], 10, metal_mat, rot=(0, math.radians(90), 0), parent=weapon)
        H.add_box("HalberdHousing", (0.36 * s, 0.11 * s, 0.22 * s), dark_mat, loc=(1.04 * s, 0, 0), parent=weapon, bevel=0.02 * s)
        for sgn in (1.0, -1.0):
            pts = [(0.86 * s, sgn * 0.08 * s), (1.24 * s, sgn * 0.10 * s), (1.42 * s, sgn * 0.36 * s), (1.16 * s, sgn * 0.54 * s), (0.76 * s, sgn * 0.38 * s)]
            if sgn < 0:
                pts = list(reversed(pts))
            H.add_extruded_poly(f"HalberdBlade_{sgn}", pts, 0.034 * s, blade_mat, rot=(math.radians(90), 0, 0), parent=weapon, bevel=0.006 * s)
    elif style == "jetpack":
        # Sculpted Sci-Fi Plasma Carbine Rifle
        H.add_extruded_poly("CarbineBody", [(-0.18 * s, -0.06 * s), (0.68 * s, -0.05 * s), (0.76 * s, 0.05 * s), (0.52 * s, 0.14 * s), (-0.14 * s, 0.11 * s)], 0.10 * s, dark_mat, rot=(math.radians(90), 0, 0), parent=weapon, bevel=0.012 * s)
        H.add_cylinder("CarbineBarrel", 0.038 * s, 0.028 * s, 0.44 * s, 10, metal_mat, loc=(0.82 * s, 0, 0.06 * s), rot=(0, math.radians(90), 0), parent=weapon)
        H.add_box("CarbineRailGlow", (0.58 * s, 0.045 * s, 0.035 * s), blade_mat, loc=(0.40 * s, 0, 0.11 * s), parent=weapon, bevel=0.005 * s)

    # ==========================================================================
    # 6. SCULPTED LEGS, KNEE GUARDS, FLARED GREAVES & COMBAT BOOTS (to Z = 0!)
    # ==========================================================================
    leg_r = H.make_empty("LegR", loc=(0, -0.135 * s * bulky, 0.0), parent=pelvis)
    leg_l = H.make_empty("LegL", loc=(0, 0.135 * s * bulky, 0.0), parent=pelvis)

    for leg, tag, sy in ((leg_r, "R", -1.0), (leg_l, "L", 1.0)):
        # Sculpted anatomical thigh + outer cuisse plate
        thigh_rings = [
            H.ring_ellipse(-0.02 * s, 0.108 * s * bulky, 0.098 * s * bulky, 12, cx=0.0),
            H.ring_ellipse(-0.20 * s, 0.112 * s * bulky, 0.102 * s * bulky, 12, cx=0.01 * s, front_sharpen=0.02 * s),
            H.ring_ellipse(-0.42 * s, 0.084 * s * bulky, 0.078 * s * bulky, 12, cx=0.0),
        ]
        H.add_loft(f"Thigh_{tag}", thigh_rings, dark_mat, parent=leg, smooth=True)
        H.add_curved_plate(f"ThighPlate_{tag}", 0.038 * s, 0.16 * s * bulky, 0.28 * s, 0.04 * s, armor_mat, loc=(0.095 * s * bulky, sy * 0.02 * s, -0.21 * s), parent=leg, bevel=0.008 * s)

        # Hexagonal knee pad
        H.add_curved_plate(f"KneeGuard_{tag}", 0.045 * s, 0.14 * s * bulky, 0.14 * s, 0.045 * s, metal_mat, loc=(0.095 * s * bulky, 0, -0.44 * s), parent=leg, bevel=0.01 * s)

        # Flared angular cyber-greave (calf armor)
        greave_rings = [
            H.ring_ellipse(-0.45 * s, 0.082 * s * bulky, 0.078 * s * bulky, 12, cx=0.0),
            H.ring_ellipse(-0.62 * s, 0.112 * s * bulky, 0.102 * s * bulky, 12, cx=-0.015 * s, front_sharpen=0.035 * s),
            H.ring_ellipse(-0.80 * s, 0.076 * s * bulky, 0.074 * s * bulky, 12, cx=0.0),
        ]
        H.add_loft(f"Greave_{tag}", greave_rings, armor_mat, parent=leg, smooth=False)

        # Contoured sci-fi combat boot (sole sits precisely at Z = -0.94*s -> world Z = 0!)
        boot_rings = [
            H.ring_ellipse(-0.81 * s, 0.088 * s * bulky, 0.080 * s * bulky, 12, cx=0.02 * s),
            H.ring_ellipse(-0.88 * s, 0.155 * s * bulky, 0.095 * s * bulky, 12, cx=0.065 * s, front_sharpen=0.04 * s),
            H.ring_ellipse(-0.94 * s, 0.165 * s * bulky, 0.098 * s * bulky, 12, cx=0.065 * s, front_sharpen=0.03 * s),
        ]
        H.add_loft(f"Boot_{tag}", boot_rings, metal_mat, parent=leg, smooth=False)

    return root, {
        "Pelvis": pelvis, "Torso": torso, "Head": head,
        "ArmR": arm_r, "ArmL": arm_l, "Weapon": weapon,
        "LegR": leg_r, "LegL": leg_l,
    }
