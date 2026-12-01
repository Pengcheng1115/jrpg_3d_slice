"""Builders for all 6 stylized 3.5-head humanoid characters + weapon sockets.

Characters built:
- char_aren (1.54m)
- char_lina (1.48m)
- char_baron (1.62m)
- npc_morris (1.51m)
- npc_mia (1.49m)
- enemy_goblin (1.45m, 3.4-head)
"""

import math
import bmesh
import bpy
from mathutils import Vector, Euler

from palette_and_textures import (
    SLOT_SKIN,
    SLOT_HAIR,
    SLOT_PRIMARY,
    SLOT_SECONDARY,
    SLOT_LEATHER,
    SLOT_GOLD,
    SLOT_STEEL,
    SLOT_WOOD,
    SLOT_ACCENT,
    SLOT_INK,
    SLOT_EXTRA,
    CHAR_TEXTURE_SPECS,
    generate_character_texture,
    create_toon_base_material,
)
from mesh_utils import (
    add_uv_sphere_deformed,
    add_stylized_head,
    add_loft_tube,
    add_tapered_strand,
    add_hair_cap,
    add_skirt_or_cape_shell,
    add_rounded_box,
    add_cylinder_part,
    add_boot,
    add_stylized_hand,
    unwrap_and_finalize_mesh,
)
from humanoid_rig_anim import (
    create_humanoid_rig,
    assign_humanoid_weights,
    build_humanoid_animations,
)


# ---------------------------------------------------------------------------
# Shared Body Base Builder (limbs + boots + hands + torso core)
# ---------------------------------------------------------------------------
def _add_torso_core(bm, chest_rx=0.145, chest_ry=0.105, waist_rx=0.118, waist_ry=0.092,
                    hips_rx=0.132, hips_ry=0.102, belly_out=0.0,
                    slot_torso=SLOT_PRIMARY, slot_skin=SLOT_SKIN):
    """Build smooth continuous torso + neck tube anchored in canonical 1.0x coords."""
    rings = [
        (Vector((0.0, 0.0, 0.60)), hips_rx * 0.85, hips_ry * 0.85),
        (Vector((0.0, belly_out * 0.4, 0.67)), hips_rx, hips_ry),
        (Vector((0.0, belly_out, 0.77)), waist_rx + belly_out * 0.35, waist_ry + belly_out * 0.45),
        (Vector((0.0, belly_out * 0.4, 0.90)), (waist_rx + chest_rx) * 0.5, (waist_ry + chest_ry) * 0.5),
        (Vector((0.0, 0.0, 1.01)), chest_rx, chest_ry),
        (Vector((0.0, 0.0, 1.085)), chest_rx * 0.65, chest_ry * 0.72),
    ]
    _, torso_faces = add_loft_tube(bm, rings, sides=16, cap_start=True, cap_end=True, slot_id=slot_torso)

    # Neck column rising cleanly into head
    neck_rings = [
        (Vector((0.0, 0.005, 1.06)), 0.056, 0.056),
        (Vector((0.0, 0.008, 1.12)), 0.050, 0.050),
        (Vector((0.0, 0.010, 1.19)), 0.048, 0.048),
    ]
    add_loft_tube(bm, neck_rings, sides=12, cap_start=True, cap_end=True, slot_id=slot_skin)
    return torso_faces


def _add_arms_and_hands(bm, sleeve_slot=SLOT_PRIMARY, cuff_slot=SLOT_LEATHER,
                        skin_slot=SLOT_SKIN, has_sleeve=True, has_bracer=True,
                        arm_radius=0.042):
    """Build left and right A-pose arms anchored cleanly inside torso shoulders."""
    for sx in (-1.0, 1.0):
        sh_in = Vector((sx * 0.105, 0.0, 1.025))
        sh = Vector((sx * 0.145, 0.0, 1.025))
        el = Vector((sx * 0.300, 0.015, 0.890))
        wr = Vector((sx * 0.430, 0.050, 0.740))
        hand_dir = Vector((sx * 0.070, 0.020, -0.070)).normalized()

        # Rounded shoulder socket cap so arm joins torso cleanly without air gaps
        cap_slot = sleeve_slot if has_sleeve else skin_slot
        add_uv_sphere_deformed(
            bm,
            center=(sx * 0.132, 0.0, 1.018),
            radii=(arm_radius * 1.28, arm_radius * 1.18, arm_radius * 1.22),
            segs=10,
            rings=8,
            slot_id=cap_slot,
        )

        # Upper arm sleeve or bare bicep
        mid_ua = sh.lerp(el, 0.56)
        if has_sleeve:
            sl_rings = [
                (sh_in, arm_radius * 1.28, arm_radius * 1.28),
                (sh.lerp(el, 0.28), arm_radius * 1.48, arm_radius * 1.48),
                (sh.lerp(el, 0.52), arm_radius * 1.36, arm_radius * 1.36),
            ]
            add_loft_tube(bm, sl_rings, sides=12, cap_start=True, cap_end=True, slot_id=sleeve_slot)

        # Arm core anchored inside shoulder socket through elbow to wrist
        arm_rings = [
            (sh_in, arm_radius * 1.05, arm_radius * 1.05),
            (sh.lerp(el, 0.18), arm_radius * 0.96, arm_radius * 0.96),
            (mid_ua, arm_radius * 0.94, arm_radius * 0.94),
            (el, arm_radius * 0.90, arm_radius * 0.90),
            (el.lerp(wr, 0.45), arm_radius * 0.84, arm_radius * 0.84),
            (wr, arm_radius * 0.74, arm_radius * 0.74),
        ]
        add_loft_tube(bm, arm_rings, sides=12, cap_start=True, cap_end=True, slot_id=skin_slot)

        # Forearm bracer / gauntlet cuff kept cleanly on LowerArm before wrist crease
        if has_bracer:
            b0 = el.lerp(wr, 0.22)
            b1 = el.lerp(wr, 0.76)
            br_rings = [
                (b0, arm_radius * 1.14, arm_radius * 1.14),
                (b0.lerp(b1, 0.5), arm_radius * 1.08, arm_radius * 1.08),
                (b1, arm_radius * 1.02, arm_radius * 1.02),
            ]
            add_loft_tube(bm, br_rings, sides=12, cap_start=True, cap_end=True, slot_id=cuff_slot)

        # Stylized 1.15x rounded fist hand
        add_stylized_hand(bm, wr, hand_dir, sx, scale=1.15, slot_skin=skin_slot)


def _add_legs_and_boots(bm, skin_slot=SLOT_SKIN, boot_slot=SLOT_LEATHER,
                        ink_slot=SLOT_INK, boot_h=0.27, leg_r=0.056, bare_feet=False):
    """Build left & right thighs/knees and chunky 1.15x boots resting at Z=0.0."""
    for sx in (-1.0, 1.0):
        hip = Vector((sx * 0.095, 0.0, 0.62))
        knee = Vector((sx * 0.095, 0.018, 0.34))
        ank = Vector((sx * 0.095, -0.008, 0.085))
        leg_rings = [
            (hip, leg_r * 1.15, leg_r * 1.15),
            (hip.lerp(knee, 0.5), leg_r * 1.02, leg_r * 1.02),
            (knee, leg_r * 0.92, leg_r * 0.92),
            (knee.lerp(ank, 0.45), leg_r * 0.86, leg_r * 0.86),
            (ank, leg_r * 0.78, leg_r * 0.78),
        ]
        add_loft_tube(bm, leg_rings, sides=12, cap_start=True, cap_end=True, slot_id=skin_slot)

        if not bare_feet:
            add_boot(bm, sx, (sx * 0.095, -0.008, 0.085), foot_len=0.195, boot_h=boot_h,
                     slot_leather=boot_slot, slot_ink=ink_slot)
        else:
            # Goblin wrapped leather sandals/feet resting at Z=0
            add_boot(bm, sx, (sx * 0.095, -0.008, 0.085), foot_len=0.185, boot_h=0.16,
                     slot_leather=boot_slot, slot_ink=ink_slot)


def _add_belt(bm, z_center=0.75, rx=0.132, ry=0.104, height=0.055,
              belt_slot=SLOT_LEATHER, buckle_slot=SLOT_GOLD, dangle_strap=True):
    """Add 3D waist belt + front gold buckle + optional dangling strap."""
    rings = [
        (z_center - height * 0.5, rx, ry, 0.0, 0.0, 2.0 * math.pi),
        (z_center + height * 0.5, rx * 0.98, ry * 0.98, 0.0, 0.0, 2.0 * math.pi),
    ]
    faces = add_skirt_or_cape_shell(bm, rings, thickness=0.014, sides=16, slot_id=belt_slot)
    # Buckle on front
    add_rounded_box(bm, (0.0, ry + 0.004, z_center), (0.052, 0.020, height * 1.12),
                    bevel_width=0.006, bevel_segs=2, slot_id=buckle_slot)
    if dangle_strap:
        # Slanted belt tail hanging right-front like concept_01
        pts = [
            Vector((0.035, ry + 0.002, z_center - 0.01)),
            Vector((0.068, ry + 0.012, z_center - 0.075)),
            Vector((0.090, ry + 0.018, z_center - 0.135)),
        ]
        add_tapered_strand(bm, pts, [(0.022, 0.008), (0.020, 0.007), (0.012, 0.005)],
                           sides=6, slot_id=belt_slot, cross_shape="ellipse")
    return faces


# ---------------------------------------------------------------------------
# Specific Character Parts & Weapons
# ---------------------------------------------------------------------------
def _build_aren_mesh(bm):
    rigid_head_verts = set()
    skirt_verts = set()
    cloak_verts = set()

    # Head + Ears
    v_before = set(bm.verts[:])
    add_stylized_head(bm, center=(0.0, 0.01, 1.325), radii=(0.158, 0.154, 0.172),
                      face_slot_skin=SLOT_SKIN, ear_type="human")
    # Hair cap + spiky amber tufts (concept_01)
    add_hair_cap(bm, center=(0.0, -0.004, 1.340), radii=(0.174, 0.170, 0.184),
                 front_cut_y=0.070, front_cut_z=1.355, slot_id=SLOT_HAIR)

    # Front spiky bangs framing forehead without covering eyes
    bang_specs = [
        ([(-0.02, 0.12, 1.47), (-0.01, 0.170, 1.41), (0.00, 0.174, 1.355)], [(0.036, 0.020), (0.026, 0.015), (0.006, 0.005)]),
        ([(0.04, 0.12, 1.47), (0.065, 0.162, 1.41), (0.080, 0.160, 1.358)], [(0.034, 0.018), (0.024, 0.014), (0.006, 0.005)]),
        ([(-0.07, 0.11, 1.46), (-0.095, 0.152, 1.40), (-0.112, 0.142, 1.352)], [(0.034, 0.018), (0.024, 0.014), (0.006, 0.005)]),
        ([(0.10, 0.07, 1.44), (0.145, 0.095, 1.37), (0.160, 0.092, 1.295)], [(0.032, 0.018), (0.024, 0.014), (0.006, 0.005)]),
        ([(-0.11, 0.07, 1.44), (-0.152, 0.095, 1.37), (-0.164, 0.092, 1.295)], [(0.032, 0.018), (0.024, 0.014), (0.006, 0.005)]),
    ]
    # Crown & back spiky tufts
    crown_specs = [
        ([(0.0, 0.02, 1.49), (0.02, -0.02, 1.535), (0.03, -0.06, 1.540)], [(0.055, 0.036), (0.038, 0.024), (0.008, 0.006)]),
        ([(-0.07, 0.0, 1.47), (-0.12, -0.05, 1.505), (-0.15, -0.08, 1.515)], [(0.046, 0.028), (0.030, 0.020), (0.008, 0.006)]),
        ([(0.07, 0.0, 1.47), (0.12, -0.05, 1.505), (0.15, -0.08, 1.515)], [(0.046, 0.028), (0.030, 0.020), (0.008, 0.006)]),
        ([(0.0, -0.10, 1.38), (0.0, -0.185, 1.34), (0.0, -0.205, 1.27)], [(0.058, 0.030), (0.038, 0.020), (0.008, 0.005)]),
        ([(-0.08, -0.09, 1.36), (-0.125, -0.165, 1.31), (-0.145, -0.185, 1.24)], [(0.046, 0.024), (0.030, 0.018), (0.008, 0.005)]),
        ([(0.08, -0.09, 1.36), (0.125, -0.165, 1.31), (0.145, -0.185, 1.24)], [(0.046, 0.024), (0.030, 0.018), (0.008, 0.005)]),
        ([(-0.11, -0.04, 1.29), (-0.16, -0.09, 1.24), (-0.17, -0.11, 1.18)], [(0.036, 0.020), (0.022, 0.014), (0.006, 0.005)]),
        ([(0.11, -0.04, 1.29), (0.16, -0.09, 1.24), (0.17, -0.11, 1.18)], [(0.036, 0.020), (0.022, 0.014), (0.006, 0.005)]),
    ]
    for pts, rads in bang_specs + crown_specs:
        add_tapered_strand(bm, pts, rads, sides=6, slot_id=SLOT_HAIR)

    rigid_head_verts.update(set(bm.verts[:]) - v_before)

    # Torso, arms, legs
    _add_torso_core(bm, chest_rx=0.142, chest_ry=0.102, waist_rx=0.116, waist_ry=0.090,
                    hips_rx=0.132, hips_ry=0.100, slot_torso=SLOT_PRIMARY, slot_skin=SLOT_SKIN)
    _add_arms_and_hands(bm, sleeve_slot=SLOT_PRIMARY, cuff_slot=SLOT_LEATHER,
                        skin_slot=SLOT_SKIN, has_sleeve=True, has_bracer=True)
    _add_legs_and_boots(bm, skin_slot=SLOT_SKIN, boot_slot=SLOT_LEATHER, ink_slot=SLOT_INK, boot_h=0.27)

    # Flared cream tunic skirt (z = 0.49 .. 0.76)
    v_before = set(bm.verts[:])
    tunic_rings = [
        (0.49, 0.195, 0.148, 0.0, 0.0, 2.0 * math.pi),
        (0.62, 0.162, 0.125, 0.0, 0.0, 2.0 * math.pi),
        (0.75, 0.126, 0.098, 0.0, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, tunic_rings, thickness=0.014, sides=16, slot_id=SLOT_PRIMARY)
    _add_belt(bm, z_center=0.75, rx=0.130, ry=0.102, height=0.052,
              belt_slot=SLOT_LEATHER, buckle_slot=SLOT_GOLD, dangle_strap=True)
    skirt_verts.update(set(bm.verts[:]) - v_before)

    # Cobalt Blue shoulder short cloak (#2E5EAA) + folded collar + round gold clasp
    v_before = set(bm.verts[:])
    # Arc from front-right (65 deg) around back (270 deg) to front-left (115 deg)
    # Wait: in (cos, sin), +Y (front) is pi/2 (90 deg)!
    # Open V at front is centered at +pi/2, so arc runs from pi*0.58 around back to pi*2.42!
    cape_rings = [
        (0.72, 0.255, 0.195, -0.025, math.pi * 0.62, math.pi * 2.38),
        (0.88, 0.240, 0.168, -0.015, math.pi * 0.56, math.pi * 2.44),
        (1.01, 0.215, 0.145, -0.005, math.pi * 0.54, math.pi * 2.46),
        (1.09, 0.130, 0.102, 0.000, math.pi * 0.52, math.pi * 2.48),
    ]
    add_skirt_or_cape_shell(bm, cape_rings, thickness=0.015, sides=16, slot_id=SLOT_SECONDARY)
    # Folded cape collar wrap around neck
    collar_rings = [
        (1.07, 0.115, 0.098, 0.0, math.pi * 0.52, math.pi * 2.48),
        (1.13, 0.102, 0.090, 0.0, math.pi * 0.55, math.pi * 2.45),
    ]
    add_skirt_or_cape_shell(bm, collar_rings, thickness=0.018, sides=14, slot_id=SLOT_SECONDARY)
    # Gold clasp medallion on chest front
    add_uv_sphere_deformed(bm, center=(0.0, 0.106, 1.045), radii=(0.036, 0.018, 0.036),
                           segs=12, rings=8, slot_id=SLOT_GOLD)
    cloak_verts.update(set(bm.verts[:]) - v_before)

    return rigid_head_verts, skirt_verts, cloak_verts


def _build_aren_sword(bm):
    """Build forged iron shortsword centered at hand grip WeaponSocket_R (0.46, 0.06, 0.71)."""
    gx, gy, gz = 0.465, 0.062, 0.705
    rot = Euler((math.radians(-42.0), math.radians(6.0), math.radians(-8.0)), "XYZ")

    def xform(pt):
        return Vector((gx, gy, gz)) + (rot.to_matrix() @ Vector(pt))

    # Oak grip & gold pommel
    add_cylinder_part(bm, xform((0, 0, -0.10)), xform((0, 0, 0.05)), 0.019, 0.021, segs=10, slot_id=SLOT_LEATHER)
    add_uv_sphere_deformed(bm, xform((0, 0, -0.115)), (0.026, 0.026, 0.024), segs=10, rings=8, slot_id=SLOT_GOLD)
    # Gold crossguard
    add_rounded_box(bm, xform((0, 0, 0.065)), (0.14, 0.034, 0.030), bevel_width=0.007,
                    bevel_segs=2, rot_euler=rot, slot_id=SLOT_GOLD)
    # Forged steel tapered blade
    blade_pts = [
        (xform((0, 0, 0.080)), 0.038, 0.013, xform((0, 0, 1.0)) - Vector((gx, gy, gz))),
        (xform((0, 0, 0.360)), 0.034, 0.011, xform((0, 0, 1.0)) - Vector((gx, gy, gz))),
        (xform((0, 0, 0.510)), 0.024, 0.008, xform((0, 0, 1.0)) - Vector((gx, gy, gz))),
        (xform((0, 0, 0.575)), 0.003, 0.002, xform((0, 0, 1.0)) - Vector((gx, gy, gz))),
    ]
    add_loft_tube(bm, blade_pts, sides=6, cap_start=True, cap_end=True, slot_id=SLOT_STEEL, cross_shape="diamond")


def _build_lina_mesh(bm):
    rigid_head_verts = set()
    skirt_verts = set()
    cloak_verts = set()

    v_before = set(bm.verts[:])
    add_stylized_head(bm, center=(0.0, 0.01, 1.325), radii=(0.154, 0.150, 0.170),
                      jaw_taper=0.18, face_slot_skin=SLOT_SKIN, ear_type="human")
    add_hair_cap(bm, center=(0.0, -0.004, 1.338), radii=(0.168, 0.164, 0.178),
                 front_cut_y=0.068, front_cut_z=1.36, slot_id=SLOT_HAIR)

    # Parted golden front bangs framing face cleanly without covering eyes
    for sx in (-1.0, 1.0):
        add_tapered_strand(bm,
                           [(sx * 0.02, 0.132, 1.475), (sx * 0.075, 0.152, 1.415), (sx * 0.118, 0.132, 1.358)],
                           [(0.032, 0.015), (0.025, 0.013), (0.008, 0.005)],
                           sides=6, slot_id=SLOT_HAIR)
        add_tapered_strand(bm,
                           [(sx * 0.095, 0.095, 1.43), (sx * 0.142, 0.108, 1.34), (sx * 0.142, 0.105, 1.24)],
                           [(0.026, 0.014), (0.020, 0.012), (0.007, 0.005)],
                           sides=6, slot_id=SLOT_HAIR)
        # Signature front twin braids draping over chest (concept_03)
        braid_pts = [
            (sx * 0.132, 0.01, 1.25),
            (sx * 0.138, 0.068, 1.14),
            (sx * 0.125, 0.108, 1.00),
            (sx * 0.116, 0.116, 0.87),
            (sx * 0.112, 0.120, 0.81),
        ]
        braid_r = [(0.024, 0.022), (0.026, 0.024), (0.024, 0.022), (0.018, 0.016), (0.006, 0.006)]
        add_tapered_strand(bm, braid_pts, braid_r, sides=8, slot_id=SLOT_HAIR, cross_shape="ellipse")
        # Crimson ribbon tie on braid
        add_uv_sphere_deformed(bm, (sx * 0.118, 0.114, 0.90), (0.024, 0.024, 0.014),
                               segs=10, rings=6, slot_id=SLOT_SECONDARY)

    # White mage hood with madder crimson trim framing head openly (concept_03)
    hood_rings = [
        (1.13, 0.182, 0.172, -0.028, math.pi * 0.74, math.pi * 2.26),
        (1.28, 0.205, 0.192, -0.032, math.pi * 0.72, math.pi * 2.28),
        (1.44, 0.198, 0.188, -0.026, math.pi * 0.72, math.pi * 2.28),
        (1.53, 0.125, 0.120, -0.020, math.pi * 0.75, math.pi * 2.25),
    ]
    add_skirt_or_cape_shell(bm, hood_rings, thickness=0.016, sides=14, slot_id=SLOT_PRIMARY,
                            trim_bottom_slot=SLOT_SECONDARY)
    # Hood top crown cap
    add_uv_sphere_deformed(bm, (0.0, -0.030, 1.490), (0.148, 0.145, 0.062), segs=12, rings=8, slot_id=SLOT_PRIMARY)

    rigid_head_verts.update(set(bm.verts[:]) - v_before)

    # Torso, arms with crimson cuffs, and lower boots
    _add_torso_core(bm, chest_rx=0.128, chest_ry=0.094, waist_rx=0.104, waist_ry=0.082,
                    hips_rx=0.122, hips_ry=0.095, slot_torso=SLOT_PRIMARY, slot_skin=SLOT_SKIN)
    _add_arms_and_hands(bm, sleeve_slot=SLOT_PRIMARY, cuff_slot=SLOT_SECONDARY,
                        skin_slot=SLOT_SKIN, has_sleeve=True, has_bracer=True, arm_radius=0.038)
    _add_legs_and_boots(bm, skin_slot=SLOT_SKIN, boot_slot=SLOT_LEATHER, ink_slot=SLOT_INK, boot_h=0.22)

    # Long flared mage robe skirt (warm cream white with crimson hem & front crimson center panel)
    v_before = set(bm.verts[:])
    robe_rings = [
        (0.18, 0.255, 0.215, 0.0, 0.0, 2.0 * math.pi),
        (0.36, 0.215, 0.180, 0.0, 0.0, 2.0 * math.pi),
        (0.56, 0.170, 0.142, 0.0, 0.0, 2.0 * math.pi),
        (0.76, 0.116, 0.092, 0.0, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, robe_rings, thickness=0.015, sides=18,
                            slot_id=SLOT_PRIMARY, trim_bottom_slot=SLOT_SECONDARY)
    # Front crimson dress panel overlay (concept_03)
    panel_rings = [
        (0.19, 0.262, 0.222, 0.0, math.pi * 0.38, math.pi * 0.62),
        (0.45, 0.200, 0.168, 0.0, math.pi * 0.40, math.pi * 0.60),
        (0.76, 0.122, 0.098, 0.0, math.pi * 0.40, math.pi * 0.60),
    ]
    add_skirt_or_cape_shell(bm, panel_rings, thickness=0.010, sides=6, slot_id=SLOT_SECONDARY)
    skirt_verts.update(set(bm.verts[:]) - v_before)

    # Shoulder cloak mantle with crimson trim & gold bow clasp
    v_before = set(bm.verts[:])
    mantle_rings = [
        (0.68, 0.245, 0.185, -0.02, math.pi * 0.64, math.pi * 2.36),
        (0.90, 0.220, 0.155, -0.01, math.pi * 0.58, math.pi * 2.42),
        (1.08, 0.135, 0.105, 0.0, math.pi * 0.54, math.pi * 2.46),
    ]
    add_skirt_or_cape_shell(bm, mantle_rings, thickness=0.014, sides=14,
                            slot_id=SLOT_PRIMARY, trim_bottom_slot=SLOT_SECONDARY)
    add_uv_sphere_deformed(bm, (0.0, 0.098, 1.035), (0.032, 0.016, 0.028), segs=10, rings=6, slot_id=SLOT_GOLD)
    cloak_verts.update(set(bm.verts[:]) - v_before)

    return rigid_head_verts, skirt_verts, cloak_verts


def _build_lina_staff(bm):
    """Build Star-Crest Oak Mage Staff held in right hand."""
    gx, gy, gz = 0.465, 0.062, 0.705
    rot = Euler((math.radians(-30.0), math.radians(8.0), math.radians(-5.0)), "XYZ")

    def xform(pt):
        return Vector((gx, gy, gz)) + (rot.to_matrix() @ Vector(pt))

    # Tapered oak staff shaft
    add_cylinder_part(bm, xform((0, 0, -0.45)), xform((0, 0, 0.64)), 0.018, 0.022, segs=10, slot_id=SLOT_WOOD)
    # Gold collar rings
    add_uv_sphere_deformed(bm, xform((0, 0, 0.64)), (0.030, 0.030, 0.024), segs=10, rings=8, slot_id=SLOT_GOLD)
    add_uv_sphere_deformed(bm, xform((0, 0, -0.45)), (0.022, 0.022, 0.020), segs=8, rings=6, slot_id=SLOT_GOLD)

    # 5-pointed star finial at top of staff
    sc = (0.0, 0.0, 0.755)
    add_uv_sphere_deformed(bm, xform(sc), (0.042, 0.028, 0.042), segs=10, rings=8, slot_id=SLOT_GOLD)
    for k in range(5):
        ang = math.radians(90.0 + k * 72.0)
        tip = (sc[0] + math.cos(ang) * 0.115, sc[1], sc[2] + math.sin(ang) * 0.115)
        mid = (sc[0] + math.cos(ang) * 0.045, sc[1], sc[2] + math.sin(ang) * 0.045)
        add_tapered_strand(bm, [xform(mid), xform(tip)], [(0.022, 0.016), (0.004, 0.004)],
                           sides=6, slot_id=SLOT_GOLD, cross_shape="diamond")


def _build_baron_mesh(bm):
    rigid_head_verts = set()
    skirt_verts = set()
    cloak_verts = set()

    v_before = set(bm.verts[:])
    add_stylized_head(bm, center=(0.0, 0.01, 1.325), radii=(0.162, 0.156, 0.170),
                      jaw_taper=0.10, cheek_puff=0.06, face_slot_skin=SLOT_SKIN, ear_type="human")
    add_hair_cap(bm, center=(0.0, -0.006, 1.338), radii=(0.174, 0.170, 0.180),
                 front_cut_y=0.072, front_cut_z=1.375, slot_id=SLOT_HAIR)

    # Swept-up spiky dark brown warrior hair (concept_03)
    for sx_off, z_off, y_off in [(-0.07, 0.0, 0.08), (-0.025, 0.02, 0.09), (0.025, 0.02, 0.09), (0.07, 0.0, 0.08)]:
        pts = [(sx_off, y_off, 1.44), (sx_off * 1.15, y_off - 0.03, 1.525 + z_off), (sx_off * 1.3, y_off - 0.07, 1.575 + z_off)]
        add_tapered_strand(bm, pts, [(0.042, 0.028), (0.028, 0.020), (0.007, 0.006)], sides=6, slot_id=SLOT_HAIR)
    for sx in (-1.0, 1.0):
        add_tapered_strand(bm, [(sx * 0.11, 0.02, 1.43), (sx * 0.165, -0.03, 1.46), (sx * 0.185, -0.06, 1.48)],
                           [(0.038, 0.026), (0.024, 0.018), (0.006, 0.005)], sides=6, slot_id=SLOT_HAIR)
        add_tapered_strand(bm, [(sx * 0.08, -0.10, 1.38), (sx * 0.12, -0.17, 1.34), (sx * 0.13, -0.19, 1.28)],
                           [(0.044, 0.026), (0.028, 0.018), (0.008, 0.005)], sides=6, slot_id=SLOT_HAIR)
    rigid_head_verts.update(set(bm.verts[:]) - v_before)

    # Broader sturdy torso + forged steel chestplate shell
    _add_torso_core(bm, chest_rx=0.162, chest_ry=0.118, waist_rx=0.132, waist_ry=0.102,
                    hips_rx=0.145, hips_ry=0.112, slot_torso=SLOT_PRIMARY, slot_skin=SLOT_SKIN)
    # Sculpted steel chestplate breastplate + collar rim
    plate_rings = [
        (0.77, 0.142, 0.110, 0.005, 0.0, 2.0 * math.pi),
        (0.93, 0.168, 0.126, 0.008, 0.0, 2.0 * math.pi),
        (1.04, 0.174, 0.128, 0.005, 0.0, 2.0 * math.pi),
        (1.09, 0.110, 0.095, 0.002, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, plate_rings, thickness=0.015, sides=16, slot_id=SLOT_STEEL)

    _add_arms_and_hands(bm, sleeve_slot=SLOT_STEEL, cuff_slot=SLOT_STEEL,
                        skin_slot=SLOT_SKIN, has_sleeve=True, has_bracer=True, arm_radius=0.046)
    _add_legs_and_boots(bm, skin_slot=SLOT_SKIN, boot_slot=SLOT_LEATHER, ink_slot=SLOT_INK, boot_h=0.28, leg_r=0.062)

    # Layered curved steel shoulder pauldrons (concept_03)
    v_before = set(bm.verts[:])
    for sx in (-1.0, 1.0):
        add_uv_sphere_deformed(bm, (sx * 0.185, 0.005, 1.045), (0.092, 0.098, 0.068),
                               segs=12, rings=8, slot_id=SLOT_STEEL)
        add_uv_sphere_deformed(bm, (sx * 0.220, 0.005, 0.995), (0.078, 0.082, 0.048),
                               segs=12, rings=8, slot_id=SLOT_STEEL)
    cloak_verts.update(set(bm.verts[:]) - v_before)

    # Forest green battle skirt (#468244) + oak belt & gold buckle
    v_before = set(bm.verts[:])
    kilt_rings = [
        (0.44, 0.220, 0.165, 0.0, 0.0, 2.0 * math.pi),
        (0.59, 0.182, 0.140, 0.0, 0.0, 2.0 * math.pi),
        (0.75, 0.145, 0.114, 0.0, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, kilt_rings, thickness=0.016, sides=16, slot_id=SLOT_SECONDARY)
    _add_belt(bm, z_center=0.76, rx=0.150, ry=0.118, height=0.058,
              belt_slot=SLOT_LEATHER, buckle_slot=SLOT_GOLD, dangle_strap=False)
    skirt_verts.update(set(bm.verts[:]) - v_before)

    return rigid_head_verts, skirt_verts, cloak_verts


def _build_baron_hammer(bm):
    """One-handed forged steel warhammer at WeaponSocket_R."""
    gx, gy, gz = 0.465, 0.062, 0.705
    rot = Euler((math.radians(-38.0), math.radians(6.0), math.radians(-8.0)), "XYZ")

    def xform(pt):
        return Vector((gx, gy, gz)) + (rot.to_matrix() @ Vector(pt))

    add_cylinder_part(bm, xform((0, 0, -0.10)), xform((0, 0, 0.40)), 0.020, 0.022, segs=10, slot_id=SLOT_LEATHER)
    add_uv_sphere_deformed(bm, xform((0, 0, -0.11)), (0.026, 0.026, 0.024), segs=8, rings=6, slot_id=SLOT_GOLD)
    # Beveled steel hammer head
    add_rounded_box(bm, xform((0, 0, 0.41)), (0.115, 0.21, 0.115), bevel_width=0.016,
                    bevel_segs=2, rot_euler=rot, slot_id=SLOT_STEEL)
    add_rounded_box(bm, xform((0, 0, 0.41)), (0.122, 0.06, 0.122), bevel_width=0.008,
                    bevel_segs=2, rot_euler=rot, slot_id=SLOT_GOLD)


def _build_baron_shield(bm):
    """Round wooden shield with steel rim & boss at ShieldSocket_L."""
    sx, sy, sz = -0.495, 0.055, 0.745
    # Faced outward toward -X
    rot = Euler((0.0, math.radians(90.0), 0.0), "XYZ")
    r_outer = 0.235
    r_inner = 0.195
    rings = [
        (Vector((sx - 0.018, sy, sz)), 0.02, 0.02, Vector((-1, 0, 0))),
        (Vector((sx - 0.012, sy, sz)), r_inner, r_inner, Vector((-1, 0, 0))),
        (Vector((sx + 0.012, sy, sz)), r_inner, r_inner, Vector((-1, 0, 0))),
    ]
    add_loft_tube(bm, rings, sides=18, cap_start=True, cap_end=True, slot_id=SLOT_WOOD)
    # Forged steel outer rim ring
    rim_rings = [
        (Vector((sx - 0.016, sy, sz)), r_outer, r_outer, Vector((-1, 0, 0))),
        (Vector((sx + 0.014, sy, sz)), r_outer, r_outer, Vector((-1, 0, 0))),
    ]
    add_loft_tube(bm, rim_rings, sides=18, cap_start=True, cap_end=True, slot_id=SLOT_STEEL)
    # Central steel boss dome facing -X
    add_uv_sphere_deformed(bm, (sx - 0.024, sy, sz), (0.032, 0.062, 0.062), segs=12, rings=8, slot_id=SLOT_STEEL)


def _build_morris_mesh(bm):
    rigid_head_verts = set()
    skirt_verts = set()
    cloak_verts = set()

    v_before = set(bm.verts[:])
    add_stylized_head(bm, center=(0.0, 0.01, 1.325), radii=(0.158, 0.156, 0.168),
                      jaw_taper=0.08, cheek_puff=0.11, face_slot_skin=SLOT_SKIN, ear_type="human")
    # Silver-white hair crown around sides & back (balding top forehead like friendly mayor!)
    hair_crown = [
        (1.26, 0.168, 0.160, -0.025, math.pi * 0.85, math.pi * 2.15),
        (1.37, 0.175, 0.168, -0.025, math.pi * 0.82, math.pi * 2.18),
        (1.45, 0.145, 0.142, -0.025, math.pi * 0.85, math.pi * 2.15),
    ]
    add_skirt_or_cape_shell(bm, hair_crown, thickness=0.026, sides=14, slot_id=SLOT_HAIR)

    # Fluffy 3D white mustache & full rounded beard below mouth/jaw (concept_02)
    for sx in (-1.0, 1.0):
        add_tapered_strand(bm,
                           [(0.0, 0.148, 1.225), (sx * 0.044, 0.144, 1.216), (sx * 0.088, 0.122, 1.198)],
                           [(0.020, 0.016), (0.022, 0.016), (0.008, 0.008)],
                           sides=8, slot_id=SLOT_HAIR, cross_shape="ellipse")
    # Rounded beard mass under chin onto upper chest
    add_uv_sphere_deformed(bm, (0.0, 0.072, 1.135), (0.098, 0.076, 0.088), segs=14, rings=10, slot_id=SLOT_HAIR)
    add_uv_sphere_deformed(bm, (0.0, 0.092, 1.065), (0.074, 0.060, 0.068), segs=12, rings=8, slot_id=SLOT_HAIR)
    rigid_head_verts.update(set(bm.verts[:]) - v_before)

    # Cozy fuller mayor body: cream long shirt + olive green vest (#8AA357)
    _add_torso_core(bm, chest_rx=0.155, chest_ry=0.115, waist_rx=0.148, waist_ry=0.122,
                    hips_rx=0.156, hips_ry=0.124, belly_out=0.028,
                    slot_torso=SLOT_PRIMARY, slot_skin=SLOT_SKIN)
    # Olive-green wool vest over torso (cleanly outside shirt radius, open at front V)
    vest_rings = [
        (0.68, 0.178, 0.144, 0.016, math.pi * 0.56, math.pi * 2.44),
        (0.84, 0.180, 0.150, 0.022, math.pi * 0.55, math.pi * 2.45),
        (1.01, 0.174, 0.132, 0.005, math.pi * 0.56, math.pi * 2.44),
        (1.08, 0.118, 0.100, 0.0, math.pi * 0.58, math.pi * 2.42),
    ]
    add_skirt_or_cape_shell(bm, vest_rings, thickness=0.015, sides=16, slot_id=SLOT_SECONDARY)
    # Brass vest buttons
    for bz in (0.76, 0.85, 0.94):
        add_uv_sphere_deformed(bm, (0.0, 0.158, bz), (0.012, 0.010, 0.012), segs=8, rings=6, slot_id=SLOT_GOLD)

    _add_arms_and_hands(bm, sleeve_slot=SLOT_PRIMARY, cuff_slot=SLOT_LEATHER,
                        skin_slot=SLOT_SKIN, has_sleeve=True, has_bracer=False, arm_radius=0.044)
    _add_legs_and_boots(bm, skin_slot=SLOT_LEATHER, boot_slot=SLOT_LEATHER, ink_slot=SLOT_INK, boot_h=0.25)

    # Cream long tunic coat skirt
    v_before = set(bm.verts[:])
    coat_rings = [
        (0.42, 0.215, 0.168, 0.005, 0.0, 2.0 * math.pi),
        (0.58, 0.182, 0.145, 0.010, 0.0, 2.0 * math.pi),
        (0.70, 0.158, 0.126, 0.014, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, coat_rings, thickness=0.014, sides=16, slot_id=SLOT_PRIMARY)
    _add_belt(bm, z_center=0.71, rx=0.162, ry=0.132, height=0.046,
              belt_slot=SLOT_LEATHER, buckle_slot=SLOT_GOLD, dangle_strap=False)
    skirt_verts.update(set(bm.verts[:]) - v_before)

    return rigid_head_verts, skirt_verts, cloak_verts


def _build_morris_cane(bm):
    """Curved oak walking cane held in right hand."""
    gx, gy, gz = 0.465, 0.062, 0.705
    add_cylinder_part(bm, (gx, gy, 0.02), (gx, gy, gz + 0.05), 0.016, 0.018, segs=10, slot_id=SLOT_LEATHER)
    add_uv_sphere_deformed(bm, (gx, gy, 0.015), (0.018, 0.018, 0.015), segs=8, rings=6, slot_id=SLOT_GOLD)
    # Crook handle arc
    pts = [
        (gx, gy, gz + 0.05),
        (gx, gy + 0.015, gz + 0.095),
        (gx, gy + 0.055, gz + 0.105),
        (gx, gy + 0.085, gz + 0.075),
    ]
    add_tapered_strand(bm, pts, [(0.018, 0.018), (0.018, 0.018), (0.017, 0.017), (0.014, 0.014)],
                       sides=8, slot_id=SLOT_LEATHER, cross_shape="ellipse")


def _build_mia_mesh(bm):
    rigid_head_verts = set()
    skirt_verts = set()
    cloak_verts = set()

    v_before = set(bm.verts[:])
    add_stylized_head(bm, center=(0.0, 0.01, 1.325), radii=(0.154, 0.150, 0.168),
                      jaw_taper=0.18, face_slot_skin=SLOT_SKIN, ear_type="human")
    add_hair_cap(bm, center=(0.0, -0.004, 1.338), radii=(0.168, 0.164, 0.178),
                 front_cut_y=0.068, front_cut_z=1.358, slot_id=SLOT_HAIR)

    # Sweet front bangs + bouncy orange-brown twin-tails (concept_02)
    for sx in (-1.0, 1.0):
        add_tapered_strand(bm,
                           [(sx * 0.02, 0.135, 1.46), (sx * 0.05, 0.158, 1.40), (sx * 0.075, 0.155, 1.35)],
                           [(0.032, 0.016), (0.024, 0.014), (0.006, 0.004)], sides=6, slot_id=SLOT_HAIR)
        # Hair ribbon tie
        add_uv_sphere_deformed(bm, (sx * 0.165, -0.01, 1.37), (0.026, 0.026, 0.026),
                               segs=10, rings=6, slot_id=SLOT_ACCENT)
        # Flared twin-tail curving outward and down
        tail_pts = [
            (sx * 0.165, -0.01, 1.37),
            (sx * 0.225, -0.025, 1.31),
            (sx * 0.245, -0.030, 1.18),
            (sx * 0.225, -0.020, 1.07),
        ]
        tail_r = [(0.028, 0.026), (0.052, 0.044), (0.046, 0.038), (0.012, 0.010)]
        add_tapered_strand(bm, tail_pts, tail_r, sides=8, slot_id=SLOT_HAIR, cross_shape="ellipse")

    rigid_head_verts.update(set(bm.verts[:]) - v_before)

    # Cream blouse upper body + puff sleeves
    _add_torso_core(bm, chest_rx=0.128, chest_ry=0.094, waist_rx=0.104, waist_ry=0.082,
                    hips_rx=0.124, hips_ry=0.095, slot_torso=SLOT_ACCENT, slot_skin=SLOT_SKIN)
    _add_arms_and_hands(bm, sleeve_slot=SLOT_ACCENT, cuff_slot=SLOT_LEATHER,
                        skin_slot=SLOT_SKIN, has_sleeve=True, has_bracer=False, arm_radius=0.038)
    _add_legs_and_boots(bm, skin_slot=SLOT_SKIN, boot_slot=SLOT_LEATHER, ink_slot=SLOT_INK, boot_h=0.22)

    # Apricot yellow apron bib & shoulder straps on chest
    add_rounded_box(bm, (0.0, 0.094, 0.89), (0.145, 0.024, 0.175), bevel_width=0.008, slot_id=SLOT_SECONDARY)
    for sx in (-1.0, 1.0):
        add_tapered_strand(bm,
                           [(sx * 0.062, 0.092, 0.96), (sx * 0.072, 0.04, 1.055), (sx * 0.068, -0.075, 0.96)],
                           [(0.018, 0.008), (0.018, 0.008), (0.018, 0.008)], sides=6, slot_id=SLOT_SECONDARY)

    # Light blue flared skirt (z=0.31..0.77) + apricot apron front skirt & back bow
    v_before = set(bm.verts[:])
    blue_skirt = [
        (0.31, 0.245, 0.195, 0.0, 0.0, 2.0 * math.pi),
        (0.52, 0.195, 0.155, 0.0, 0.0, 2.0 * math.pi),
        (0.76, 0.118, 0.092, 0.0, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, blue_skirt, thickness=0.014, sides=18, slot_id=SLOT_PRIMARY)

    # Apricot front apron overlay (covering front ~150 deg arc centered on +Y = pi/2)
    apron_skirt = [
        (0.37, 0.244, 0.196, 0.0, math.pi * 0.10, math.pi * 0.90),
        (0.55, 0.198, 0.160, 0.0, math.pi * 0.08, math.pi * 0.92),
        (0.77, 0.125, 0.098, 0.0, math.pi * 0.06, math.pi * 0.94),
    ]
    add_skirt_or_cape_shell(bm, apron_skirt, thickness=0.010, sides=10, slot_id=SLOT_SECONDARY)
    # Waistband & back apron bow
    _add_belt(bm, z_center=0.77, rx=0.124, ry=0.098, height=0.042,
              belt_slot=SLOT_SECONDARY, buckle_slot=SLOT_ACCENT, dangle_strap=False)
    add_uv_sphere_deformed(bm, (0.0, -0.105, 0.77), (0.052, 0.025, 0.036), segs=10, rings=6, slot_id=SLOT_SECONDARY)
    skirt_verts.update(set(bm.verts[:]) - v_before)

    return rigid_head_verts, skirt_verts, cloak_verts


def _build_goblin_mesh(bm):
    rigid_head_verts = set()
    skirt_verts = set()
    cloak_verts = set()

    v_before = set(bm.verts[:])
    # Slightly larger head & 3.4-head squat proportions
    add_stylized_head(bm, center=(0.0, 0.018, 1.320), radii=(0.166, 0.160, 0.172),
                      jaw_taper=0.16, cheek_puff=0.10, face_slot_skin=SLOT_SKIN, ear_type="goblin")
    # Compact hooked goblin nose on front below eye level
    add_tapered_strand(bm, [(0.0, 0.155, 1.275), (0.0, 0.184, 1.265), (0.0, 0.192, 1.248)],
                       [(0.018, 0.016), (0.014, 0.012), (0.006, 0.006)], sides=8, slot_id=SLOT_SKIN)

    # Madder Crimson knotted headscarf bandana (#C93B4B, concept_03)
    add_hair_cap(bm, center=(0.0, -0.002, 1.345), radii=(0.176, 0.172, 0.180),
                 front_cut_y=0.085, front_cut_z=1.368, slot_id=SLOT_SECONDARY)
    # Thick headband rim across brow
    band_rings = [
        (1.365, 0.175, 0.168, 0.012, 0.0, 2.0 * math.pi),
        (1.425, 0.174, 0.168, 0.010, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, band_rings, thickness=0.016, sides=16, slot_id=SLOT_SECONDARY)
    # Tied bandana knot + 2 trailing crimson tails behind head
    add_uv_sphere_deformed(bm, (0.0, -0.175, 1.385), (0.036, 0.030, 0.030), segs=10, rings=6, slot_id=SLOT_SECONDARY)
    for sx in (-1.0, 1.0):
        add_tapered_strand(bm,
                           [(0.0, -0.175, 1.385), (sx * 0.055, -0.235, 1.345), (sx * 0.095, -0.275, 1.290)],
                           [(0.022, 0.012), (0.028, 0.010), (0.010, 0.005)],
                           sides=6, slot_id=SLOT_SECONDARY)
    rigid_head_verts.update(set(bm.verts[:]) - v_before)

    # Lean green torso & limbs
    _add_torso_core(bm, chest_rx=0.136, chest_ry=0.098, waist_rx=0.112, waist_ry=0.086,
                    hips_rx=0.128, hips_ry=0.096, slot_torso=SLOT_SKIN, slot_skin=SLOT_SKIN)
    _add_arms_and_hands(bm, sleeve_slot=SLOT_SKIN, cuff_slot=SLOT_LEATHER,
                        skin_slot=SLOT_SKIN, has_sleeve=False, has_bracer=True, arm_radius=0.039)
    _add_legs_and_boots(bm, skin_slot=SLOT_SKIN, boot_slot=SLOT_LEATHER, ink_slot=SLOT_INK,
                        boot_h=0.17, leg_r=0.052, bare_feet=True)

    # Tattered Madder Crimson loincloth skirt (#C93B4B) + dark oak belt
    v_before = set(bm.verts[:])
    loin_rings = [
        (0.46, 0.185, 0.145, 0.0, 0.0, 2.0 * math.pi),
        (0.61, 0.155, 0.122, 0.0, 0.0, 2.0 * math.pi),
        (0.75, 0.125, 0.098, 0.0, 0.0, 2.0 * math.pi),
    ]
    add_skirt_or_cape_shell(bm, loin_rings, thickness=0.014, sides=14, slot_id=SLOT_SECONDARY)
    _add_belt(bm, z_center=0.75, rx=0.132, ry=0.102, height=0.050,
              belt_slot=SLOT_LEATHER, buckle_slot=SLOT_GOLD, dangle_strap=True)
    skirt_verts.update(set(bm.verts[:]) - v_before)

    return rigid_head_verts, skirt_verts, cloak_verts


def _build_goblin_club(bm):
    """Knobby crude wooden club held in right hand."""
    gx, gy, gz = 0.465, 0.062, 0.705
    rot = Euler((math.radians(-40.0), math.radians(8.0), math.radians(-8.0)), "XYZ")

    def xform(pt):
        return Vector((gx, gy, gz)) + (rot.to_matrix() @ Vector(pt))

    tvec = xform((0, 0, 1.0)) - Vector((gx, gy, gz))
    club_rings = [
        (xform((0, 0, -0.09)), 0.020, 0.020, tvec),
        (xform((0, 0, 0.08)), 0.024, 0.024, tvec),
        (xform((0, 0, 0.28)), 0.044, 0.044, tvec),
        (xform((0, 0, 0.46)), 0.062, 0.062, tvec),
        (xform((0, 0, 0.56)), 0.046, 0.046, tvec),
    ]
    add_loft_tube(bm, club_rings, sides=10, cap_start=True, cap_end=True, slot_id=SLOT_WOOD)
    # Dark wood knot studs
    for ang, zz in [(0.3, 0.42), (2.2, 0.48), (4.1, 0.38), (5.5, 0.46)]:
        lx = math.cos(ang) * 0.056
        ly = math.sin(ang) * 0.056
        add_uv_sphere_deformed(bm, xform((lx, ly, zz)), (0.016, 0.016, 0.016), segs=6, rings=5, slot_id=SLOT_LEATHER)


# ---------------------------------------------------------------------------
# Character Build Dispatch Table & GLB Exporter
# ---------------------------------------------------------------------------
HUMANOID_BUILDERS = {
    "char_aren": {
        "height": 1.54,
        "body_fn": _build_aren_mesh,
        "weapon_r_fn": _build_aren_sword,
        "shield_l_fn": None,
        "face_z": 1.32,
        "face_scale_uv": 1.0526,
    },
    "char_lina": {
        "height": 1.48,
        "body_fn": _build_lina_mesh,
        "weapon_r_fn": _build_lina_staff,
        "shield_l_fn": None,
        "face_z": 1.32,
        "face_scale_uv": 1.0526,
    },
    "char_baron": {
        "height": 1.62,
        "body_fn": _build_baron_mesh,
        "weapon_r_fn": _build_baron_hammer,
        "shield_l_fn": _build_baron_shield,
        "face_z": 1.32,
        "face_scale_uv": 1.0526,
    },
    "npc_morris": {
        "height": 1.51,
        "body_fn": _build_morris_mesh,
        "weapon_r_fn": _build_morris_cane,
        "shield_l_fn": None,
        "face_z": 1.32,
        "face_scale_uv": 1.0526,
    },
    "npc_mia": {
        "height": 1.49,
        "body_fn": _build_mia_mesh,
        "weapon_r_fn": None,
        "shield_l_fn": None,
        "face_z": 1.32,
        "face_scale_uv": 1.0526,
    },
    "enemy_goblin": {
        "height": 1.45,
        "body_fn": _build_goblin_mesh,
        "weapon_r_fn": _build_goblin_club,
        "shield_l_fn": None,
        "face_z": 1.315,
        "face_scale_uv": 1.020,
    },
}


def export_humanoid_anim_library(glb_path):
    """Export standalone shared 24-bone Armature + 7 Animation Clips as humanoid_anim_library.glb."""
    bpy.ops.wm.read_factory_settings(use_empty=True)

    char_root = bpy.data.objects.new("CharRoot", None)
    bpy.context.scene.collection.objects.link(char_root)

    arm_obj = create_humanoid_rig("HumanoidRig", scale_factor=1.0, parent_root=char_root)
    build_humanoid_animations(arm_obj)

    bpy.ops.object.select_all(action="DESELECT")
    char_root.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        use_selection=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_slide_to_zero=True,
        export_def_bones=False,
        export_optimize_animation_size=True,
        export_rest_position_armature=True,
    )


def build_and_export_humanoid(char_id, glb_path, tex_dir):
    """Build complete rigged, textured, animated humanoid character and export to .glb."""
    cfg = HUMANOID_BUILDERS[char_id]
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Generate 1024x1024 PNG texture + unified toon material
    img, png_path = generate_character_texture(char_id, CHAR_TEXTURE_SPECS[char_id], tex_dir)
    mat = create_toon_base_material(f"mat_{char_id}", img)

    # Create wrapper CharRoot (scale=1) -> HumanoidRig (scale=s) -> Mesh/Weapons
    char_root = bpy.data.objects.new("CharRoot", None)
    bpy.context.scene.collection.objects.link(char_root)

    # Build character body mesh in canonical 1.00x height (~1.54m) then measure exact Z bounds
    bm_body = bmesh.new()
    rigid_head_verts, skirt_verts, cloak_verts = cfg["body_fn"](bm_body)

    body_mesh = bpy.data.meshes.new(f"{char_id}_Body")
    body_obj = bpy.data.objects.new(f"{char_id}_Body", body_mesh)
    bpy.context.scene.collection.objects.link(body_obj)

    unwrap_and_finalize_mesh(
        body_obj,
        bm_body,
        mat,
        face_z_center=cfg["face_z"],
        face_scale_uv=cfg["face_scale_uv"],
    )

    # Compute exact canonical height (excluding tall weapons/staves above hair crown if any)
    min_z = min(v.co.z for v in body_mesh.vertices)
    max_z = max(v.co.z for v in body_mesh.vertices)
    # Shift soles cleanly to Z=0.0 before binding
    if abs(min_z) > 1e-5:
        for v in body_mesh.vertices:
            v.co.z -= min_z
        body_mesh.update()
        max_z -= min_z

    scale_factor = cfg["height"] / max(max_z, 0.5)

    # Build canonical 1.00x skeleton scaled uniformly via HumanoidRig
    arm_obj = create_humanoid_rig("HumanoidRig", scale_factor=scale_factor, parent_root=char_root)

    # Spatial masks post-weld: head vertices above Z=1.145, cloak/skirt zones
    head_mask = {v.index for v in body_mesh.vertices if v.co.z >= 1.145}
    skirt_mask = set()
    cloak_mask = set()
    if char_id == "char_lina":
        # Lina's long skirt & braids: keep braids rigid? Braids rest on chest (y > 0.08, z in [0.78..1.15])
        skirt_mask = {v.index for v in body_mesh.vertices if 0.16 <= v.co.z <= 0.77 and (v.co.x ** 2 + v.co.y ** 2) > 0.011}
        cloak_mask = {v.index for v in body_mesh.vertices if 0.68 <= v.co.z <= 1.12 and v.co.y < 0.06 and abs(v.co.x) > 0.08}
    elif char_id in ("char_aren", "char_baron", "npc_morris", "npc_mia", "enemy_goblin"):
        skirt_mask = {v.index for v in body_mesh.vertices if 0.30 <= v.co.z <= 0.77 and abs(v.co.x) > 0.05 and (v.co.x ** 2 + v.co.y ** 2) > 0.013}
        if char_id == "char_aren":
            cloak_mask = {v.index for v in body_mesh.vertices if 0.72 <= v.co.z <= 1.13 and v.co.y < 0.07 and abs(v.co.x) > 0.05}

    assign_humanoid_weights(
        body_obj,
        arm_obj,
        rigid_head_verts=head_mask,
        skirt_verts=skirt_mask,
        cloak_verts=cloak_mask,
    )

    created_objs = [char_root, arm_obj, body_obj]

    # Build optional Weapon_R (weighted 100% to WeaponSocket_R)
    if cfg["weapon_r_fn"] is not None:
        bm_wep = bmesh.new()
        cfg["weapon_r_fn"](bm_wep)
        wep_mesh = bpy.data.meshes.new(f"{char_id}_Weapon_R")
        wep_obj = bpy.data.objects.new("Weapon_R", wep_mesh)
        bpy.context.scene.collection.objects.link(wep_obj)
        unwrap_and_finalize_mesh(wep_obj, bm_wep, mat)
        if abs(min_z) > 1e-5:
            for v in wep_mesh.vertices:
                v.co.z -= min_z
            wep_mesh.update()
        assign_humanoid_weights(wep_obj, arm_obj, weapon_socket="WeaponSocket_R")
        created_objs.append(wep_obj)

    # Build optional Shield_L (weighted 100% to ShieldSocket_L)
    if cfg["shield_l_fn"] is not None:
        bm_sh = bmesh.new()
        cfg["shield_l_fn"](bm_sh)
        sh_mesh = bpy.data.meshes.new(f"{char_id}_Shield_L")
        sh_obj = bpy.data.objects.new("Shield_L", sh_mesh)
        bpy.context.scene.collection.objects.link(sh_obj)
        unwrap_and_finalize_mesh(sh_obj, bm_sh, mat)
        if abs(min_z) > 1e-5:
            for v in sh_mesh.vertices:
                v.co.z -= min_z
            sh_mesh.update()
        assign_humanoid_weights(sh_obj, arm_obj, weapon_socket="ShieldSocket_L")
        created_objs.append(sh_obj)

    # Bake all 7 animations onto HumanoidRig
    build_humanoid_animations(arm_obj)

    # Export GLB
    bpy.ops.object.select_all(action="DESELECT")
    for o in created_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=True,
        export_skins=True,
        export_def_bones=False,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_slide_to_zero=True,
        export_optimize_animation_size=True,
        export_rest_position_armature=True,
    )

    total_tris = sum(len(o.data.loop_triangles) for o in created_objs if o.type == "MESH")
    # Update loop_triangles count accurately via bmesh/calc_loop_triangles
    total_tris = 0
    for o in created_objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            total_tris += len(o.data.loop_triangles)

    return {
        "char_id": char_id,
        "glb_path": glb_path,
        "tex_path": png_path,
        "tris": total_tris,
        "scale_factor": round(scale_factor, 4),
        "target_height": cfg["height"],
    }
