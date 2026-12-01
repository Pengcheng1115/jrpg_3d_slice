extends Node2D
class_name Battle2DVfx

## 2D Hand-Painted JRPG Battle VFX Manager for Morningwind Plan A
## Provides curved crescent slash trails, directional hit sparks, perspective floor magic circles,
## 5 distinct elemental impact bursts (wind/fire/ice/lightning/light), healing motes,
## arcing magic projectiles, and a real-clock Engine.time_scale hitstop watchdog.

const ELEMENT_COLORS := {
	"wind": {"main": Color("#47B89A"), "accent": Color("#F5E28C")},
	"fire": {"main": Color("#E84E27"), "accent": Color("#FFC44D")},
	"ice": {"main": Color("#4AB8F2"), "accent": Color("#E6FAFF")},
	"lightning": {"main": Color("#9B6BFF"), "accent": Color("#FFE85C")},
	"light": {"main": Color("#F5C760"), "accent": Color("#FFFCE6")},
	"dark": {"main": Color("#814EC7"), "accent": Color("#DDB0FF")},
}

var _tex_diamond: Texture2D = null
var _tex_glow_dot: Texture2D = null
var _textures_ready: bool = false

var _hitstop_active: bool = false
var _hitstop_end_usec: int = 0
var _hitstop_token: int = 0
var _rng := RandomNumberGenerator.new()


class _SlashArc2D extends Node2D:
	var color_main: Color = Color("#47B89A")
	var color_core: Color = Color("#FFFBE6")
	var facing_right: bool = false
	var arc_radius: float = 132.0
	var tilt_rad: float = 0.0
	var progress: float = 0.0
	var spark_offsets: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 25

	func _draw() -> void:
		var head := lerpf(-0.12, 1.24, progress)
		var life_alpha := 1.0 - smoothstep(0.68, 1.0, progress)
		if life_alpha <= 0.01:
			return

		var dir_sign := 1.0 if facing_right else -1.0
		var start_a := deg_to_rad(-84.0)
		var end_a := deg_to_rad(84.0)
		var segs := 28

		draw_set_transform(Vector2.ZERO, tilt_rad, Vector2(dir_sign, 1.0))

		# Outer painterly ribbon + inner hot core ribbon (per-segment convex quads -> 0 triangulation errors)
		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		var core_out_pts := PackedVector2Array()
		var core_in_pts := PackedVector2Array()
		var bands := PackedFloat32Array()

		var tail_len := 0.54
		for i in range(segs + 1):
			var t := float(i) / float(segs)
			var dist_behind := head - t
			if dist_behind < -0.02 or dist_behind > tail_len + 0.06:
				continue
			var ang := lerpf(start_a, end_a, t)
			var head_fade := 1.0 - smoothstep(0.0, 0.06, -dist_behind)
			var tail_fade := 1.0 - smoothstep(0.02, tail_len, dist_behind)
			var band := clampf(head_fade * tail_fade, 0.0, 1.0)
			if band <= 0.02:
				continue

			var w := (0.28 + 0.72 * sin(t * PI)) * band
			var r_out := arc_radius
			var r_in := r_out - maxf(3.5, arc_radius * 0.36 * w)
			var r_core_out := r_out - 1.5
			var r_core_in := r_core_out - maxf(2.0, arc_radius * 0.14 * w)
			var dir := Vector2(cos(ang), sin(ang))
			outer_pts.append(dir * r_out)
			inner_pts.append(dir * r_in)
			core_out_pts.append(dir * r_core_out)
			core_in_pts.append(dir * r_core_in)
			bands.append(band)

		if outer_pts.size() >= 2:
			for i in range(outer_pts.size() - 1):
				var b0 := bands[i]
				var b1 := bands[i + 1]
				var quad := PackedVector2Array([outer_pts[i], outer_pts[i + 1], inner_pts[i + 1], inner_pts[i]])
				var cols := PackedColorArray([
					Color(color_main.r, color_main.g, color_main.b, 0.78 * b0 * life_alpha),
					Color(color_main.r, color_main.g, color_main.b, 0.78 * b1 * life_alpha),
					Color(color_main.r, color_main.g, color_main.b, 0.12 * b1 * life_alpha),
					Color(color_main.r, color_main.g, color_main.b, 0.12 * b0 * life_alpha),
				])
				draw_polygon(quad, cols)

				var c_quad := PackedVector2Array([core_out_pts[i], core_out_pts[i + 1], core_in_pts[i + 1], core_in_pts[i]])
				var c_cols := PackedColorArray([
					Color(color_core.r, color_core.g, color_core.b, 0.94 * b0 * life_alpha),
					Color(color_core.r, color_core.g, color_core.b, 0.94 * b1 * life_alpha),
					Color(color_main.r, color_main.g, color_main.b, 0.28 * b1 * life_alpha),
					Color(color_main.r, color_main.g, color_main.b, 0.28 * b0 * life_alpha),
				])
				draw_polygon(c_quad, c_cols)

			# Crisp leading blade edge polyline
			draw_polyline(outer_pts, Color(color_core.r, color_core.g, color_core.b, 0.95 * life_alpha), 3.0, true)

		# Trailing slash tip sparks
		for sp in spark_offsets:
			var sp_t := clampf(head - float(sp["lag"]), 0.0, 1.0)
			if sp_t <= 0.05 or sp_t >= 0.98:
				continue
			var sp_ang := lerpf(start_a, end_a, sp_t)
			var sp_r := arc_radius + float(sp["rad_off"]) * (0.4 + 0.6 * progress)
			var pos := Vector2(cos(sp_ang), sin(sp_ang)) * sp_r
			var s_sz := float(sp["size"]) * (1.0 - progress * 0.55)
			if s_sz < 1.5:
				continue
			var sp_col := Color(color_core.r, color_core.g, color_core.b, 0.90 * life_alpha)
			var d_pts := PackedVector2Array([
				pos + Vector2(0.0, -s_sz),
				pos + Vector2(s_sz * 0.55, 0.0),
				pos + Vector2(0.0, s_sz),
				pos + Vector2(-s_sz * 0.55, 0.0),
			])
			draw_colored_polygon(d_pts, sp_col)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class _HitSparks2D extends Node2D:
	var color_main: Color = Color("#FFD166")
	var color_core: Color = Color("#FFFBE8")
	var is_heavy: bool = false
	var progress: float = 0.0
	var rays: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 26

	func _draw() -> void:
		var alpha := 1.0 - smoothstep(0.45, 1.0, progress)
		if alpha <= 0.01:
			return

		# 1. Expanding elliptical shockwave ring
		var max_r := 142.0 if is_heavy else 92.0
		var ring_r := lerpf(16.0, max_r, 1.0 - pow(1.0 - progress, 2.4))
		var ring_w := lerpf(7.5 if is_heavy else 5.0, 1.2, progress)
		var ring_alpha := (1.0 - smoothstep(0.15, 0.88, progress)) * 0.88
		if ring_alpha > 0.01:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.72))
			draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(color_main.r, color_main.g, color_main.b, ring_alpha), ring_w, true)
			draw_arc(Vector2.ZERO, ring_r * 0.92, 0.0, TAU, 32, Color(color_core.r, color_core.g, color_core.b, ring_alpha * 0.8), maxf(1.2, ring_w * 0.45), true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 2. Central 8-point starburst flash during first 45% of lifetime
		if progress < 0.45:
			var flash_t := progress / 0.45
			var flash_a := (1.0 - flash_t) * 0.96
			var star_r := (58.0 if is_heavy else 38.0) * (0.65 + 0.55 * sin(flash_t * PI * 0.5))
			for i in range(4):
				var ang := float(i) * PI * 0.25 + 0.2
				var dir := Vector2(cos(ang), sin(ang))
				var perp := Vector2(-dir.y, dir.x) * (5.5 if i % 2 == 0 else 3.5) * (1.0 - flash_t * 0.6)
				var len_r := star_r if i % 2 == 0 else star_r * 0.68
				if len_r < 2.0 or perp.length() < 0.4:
					continue
				var pts := PackedVector2Array([-perp, dir * len_r, perp, -dir * len_r])
				draw_colored_polygon(pts, Color(color_core.r, color_core.g, color_core.b, flash_a))
			draw_circle(Vector2.ZERO, (18.0 if is_heavy else 12.0) * (1.0 - flash_t * 0.7), Color(color_core.r, color_core.g, color_core.b, flash_a))

		# 3. Directional streaked diamond sparks
		for r_data in rays:
			var ang: float = float(r_data["ang"])
			var spd: float = float(r_data["spd"])
			var sz: float = float(r_data["sz"])
			var dist := spd * (1.0 - pow(1.0 - progress, 1.9))
			var tail_dist := maxf(0.0, dist - lerpf(24.0, 8.0, progress))
			if dist - tail_dist < 1.5:
				continue
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x) * sz * (1.0 - progress * 0.65)
			if perp.length() < 0.4:
				continue
			var p_tip := dir * dist
			var p_tail := dir * tail_dist
			var p_mid := p_tail.lerp(p_tip, 0.35)
			var spark_pts := PackedVector2Array([p_tail, p_mid + perp, p_tip, p_mid - perp])
			var col := color_core.lerp(color_main, clampf(progress * 1.15, 0.0, 1.0))
			col.a = alpha * 0.95
			draw_colored_polygon(spark_pts, col)


class _MagicCircle2D extends Node2D:
	var color_main: Color = Color("#47B89A")
	var color_accent: Color = Color("#F5E28C")
	var circle_radius: float = 112.0
	var y_squash: float = 0.36
	var progress: float = 0.0
	var spin_speed: float = 1.25

	func _ready() -> void:
		z_index = -1

	func _draw() -> void:
		var appear := smoothstep(0.0, 0.18, progress)
		var vanish := 1.0 - smoothstep(0.75, 1.0, progress)
		var env := appear * vanish
		if env <= 0.01:
			return

		var expand_s := lerpf(0.35, 1.0, smoothstep(0.0, 0.22, progress))
		var r_base := circle_radius * expand_s
		var spin := progress * PI * spin_speed

		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, y_squash))

		# Soft glowing floor disc
		draw_circle(Vector2.ZERO, r_base * 0.92, Color(color_main.r, color_main.g, color_main.b, 0.16 * env))

		# Outer astrolabe double rim
		draw_arc(Vector2.ZERO, r_base * 0.94, 0.0, TAU, 48, Color(color_main.r, color_main.g, color_main.b, 0.90 * env), 3.4, true)
		draw_arc(Vector2.ZERO, r_base * 0.83, 0.0, TAU, 44, Color(color_main.r, color_main.g, color_main.b, 0.72 * env), 2.0, true)

		# 24 compass degree notches between outer & mid rim
		for i in range(24):
			var a := float(i) * TAU / 24.0 + spin * 0.65
			var d := Vector2(cos(a), sin(a))
			draw_line(d * (r_base * 0.84), d * (r_base * 0.93), Color(color_accent.r, color_accent.g, color_accent.b, 0.82 * env), 2.0, true)

		# 12-petal Morningwind wind-vane filigree band
		var petal_pts := PackedVector2Array()
		for i in range(49):
			var t := float(i) / 48.0
			var a := t * TAU + spin * 0.65
			var pr := r_base * (0.71 + 0.075 * cos(float(i) / 48.0 * TAU * 12.0))
			petal_pts.append(Vector2(cos(a), sin(a)) * pr)
		draw_polyline(petal_pts, Color(color_main.r, color_main.g, color_main.b, 0.80 * env), 2.2, true)

		# Counter-rotating octagram diamond frames
		var sq_r := r_base * 0.57
		for sign_idx in range(2):
			var sq_rot := spin * 0.55 if sign_idx == 0 else (-spin * 0.55 + PI * 0.25)
			var sq_pts := PackedVector2Array()
			for k in range(5):
				var ka := sq_rot + float(k % 4) * PI * 0.5
				sq_pts.append(Vector2(cos(ka), sin(ka)) * sq_r)
			draw_polyline(sq_pts, Color(color_accent.r, color_accent.g, color_accent.b, 0.92 * env), 2.6, true)

		# Inner circle + 8-point compass rose
		draw_arc(Vector2.ZERO, r_base * 0.42, 0.0, TAU, 36, Color(color_main.r, color_main.g, color_main.b, 0.82 * env), 2.2, true)
		for i in range(8):
			var ra := float(i) * PI * 0.25 - spin * 1.1
			var r_dir := Vector2(cos(ra), sin(ra))
			var r_perp := Vector2(-r_dir.y, r_dir.x) * (r_base * 0.05)
			var tip_len := r_base * (0.40 if i % 2 == 0 else 0.27)
			var star_tri := PackedVector2Array([-r_perp, r_dir * tip_len, r_perp])
			draw_colored_polygon(star_tri, Color(color_accent.r, color_accent.g, color_accent.b, 0.72 * env))

		draw_arc(Vector2.ZERO, r_base * 0.14, 0.0, TAU, 24, Color(color_accent.r, color_accent.g, color_accent.b, 0.95 * env), 2.4, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class _ElementalBurst2D extends Node2D:
	var mode: String = "wind"
	var color_main: Color = Color("#47B89A")
	var color_accent: Color = Color("#F5E28C")
	var progress: float = 0.0
	var seeds: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 24

	func _draw() -> void:
		var fade_in := smoothstep(0.0, 0.14, progress)
		var fade_out := 1.0 - smoothstep(0.62, 1.0, progress)
		var env := fade_in * fade_out
		if env <= 0.01:
			return

		match mode:
			"wind":
				_draw_wind(env)
			"fire":
				_draw_fire(env)
			"ice":
				_draw_ice(env)
			"lightning":
				_draw_lightning(env)
			_:
				_draw_light(env)

	func _draw_wind(env: float) -> void:
		# Rising emerald-gold vortex ribbons & 3 orbiting crescent wind blades
		for ring_i in range(4):
			var phase := fmod(progress * 1.6 + float(ring_i) * 0.24, 1.0)
			var y_pos := -phase * 220.0
			var rx := lerpf(34.0, 128.0, phase)
			var ry := rx * 0.32
			var ring_a := (1.0 - phase) * env * 0.85
			draw_set_transform(Vector2(0.0, y_pos), sin(progress * 10.0 + float(ring_i)) * 0.16, Vector2(1.0, ry / maxf(rx, 1.0)))
			draw_arc(Vector2.ZERO, rx, 0.2, PI * 1.65, 28, Color(color_main.r, color_main.g, color_main.b, ring_a), 5.0, true)
			draw_arc(Vector2.ZERO, rx * 0.84, 1.2, PI * 2.1, 24, Color(color_accent.r, color_accent.g, color_accent.b, ring_a * 0.9), 2.8, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		for b_i in range(3):
			var ang := float(b_i) * TAU / 3.0 + progress * 9.5
			var bx := cos(ang) * lerpf(42.0, 108.0, progress)
			var by := -30.0 - progress * 175.0 + sin(ang) * 24.0
			var blade_pts := PackedVector2Array()
			for s in range(9):
				var st := float(s) / 8.0
				var sa := (st - 0.5) * 1.35 + ang
				var sr := 36.0
				blade_pts.append(Vector2(bx, by) + Vector2(cos(sa), sin(sa) * 0.45) * sr)
			draw_polyline(blade_pts, Color(color_accent.r, color_accent.g, color_accent.b, 0.92 * env), 4.5, true)

	func _draw_fire(env: float) -> void:
		# Scorch ground ring
		var sc_r := lerpf(28.0, 145.0, smoothstep(0.0, 0.55, progress))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.36))
		draw_arc(Vector2.ZERO, sc_r, 0.0, TAU, 36, Color(color_main.r, color_main.g, color_main.b, 0.86 * env), 6.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Roaring crimson-amber flame tongues
		for f_data in seeds:
			var fx: float = float(f_data["x"]) * (0.65 + 0.35 * progress)
			var fh: float = float(f_data["h"]) * sin(clampf(progress * 1.15, 0.0, 1.0) * PI * 0.72)
			var fw: float = float(f_data["w"]) * (1.0 - progress * 0.45)
			if fh < 6.0 or fw < 2.0:
				continue
			var sway: float = sin(progress * 16.0 + float(f_data["phase"])) * 14.0
			var outer := PackedVector2Array([
				Vector2(fx - fw, 6.0),
				Vector2(fx - fw * 0.55 + sway * 0.4, -fh * 0.55),
				Vector2(fx + sway, -fh),
				Vector2(fx + fw * 0.55 + sway * 0.4, -fh * 0.55),
				Vector2(fx + fw, 6.0),
			])
			draw_colored_polygon(outer, Color(color_main.r, color_main.g, color_main.b, 0.85 * env))
			var inner := PackedVector2Array([
				Vector2(fx - fw * 0.48, 4.0),
				Vector2(fx - fw * 0.25 + sway * 0.35, -fh * 0.44),
				Vector2(fx + sway * 0.75, -fh * 0.74),
				Vector2(fx + fw * 0.25 + sway * 0.35, -fh * 0.44),
				Vector2(fx + fw * 0.48, 4.0),
			])
			draw_colored_polygon(inner, Color(color_accent.r, color_accent.g, color_accent.b, 0.94 * env))

	func _draw_ice(env: float) -> void:
		var frost_r := lerpf(32.0, 138.0, smoothstep(0.0, 0.42, progress))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, frost_r * 0.85, Color(color_main.r, color_main.g, color_main.b, 0.24 * env))
		draw_arc(Vector2.ZERO, frost_r, 0.0, TAU, 36, Color(color_accent.r, color_accent.g, color_accent.b, 0.88 * env), 4.5, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var grow := clampf(progress / 0.22, 0.0, 1.0)
		var grow_ease := 1.0 - pow(1.0 - grow, 2.5)
		for s_data in seeds:
			var sx: float = float(s_data["x"])
			var sy: float = float(s_data["y"])
			var sh: float = float(s_data["h"]) * grow_ease
			var sw: float = float(s_data["w"])
			if sh < 4.0 or sw < 1.5:
				continue
			var tilt: float = float(s_data["tilt"])
			var tip := Vector2(sx + sin(tilt) * sh, sy - cos(tilt) * sh)
			var mid := Vector2(sx, sy).lerp(tip, 0.62)
			var perp := Vector2(cos(tilt), sin(tilt)) * sw
			var crystal := PackedVector2Array([
				Vector2(sx, sy) - perp * 0.65,
				mid - perp,
				tip,
				mid + perp,
				Vector2(sx, sy) + perp * 0.65,
			])
			draw_colored_polygon(crystal, Color(color_main.r, color_main.g, color_main.b, 0.82 * env))
			var glint := PackedVector2Array([Vector2(sx, sy), mid - perp * 0.25, tip, mid + perp * 0.5])
			draw_colored_polygon(glint, Color(color_accent.r, color_accent.g, color_accent.b, 0.66 * env))
			draw_polyline(crystal, Color(color_accent.r, color_accent.g, color_accent.b, 0.92 * env), 2.0, true)

	func _draw_lightning(env: float) -> void:
		var flicker := 0.72 + 0.28 * sin(progress * 48.0)
		var a_eff := env * flicker

		# Electric ground ring
		var arc_r := lerpf(24.0, 148.0, smoothstep(0.0, 0.35, progress))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.36))
		draw_arc(Vector2.ZERO, arc_r, 0.0, TAU, 32, Color(color_accent.r, color_accent.g, color_accent.b, 0.90 * a_eff), 5.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		for bolt_data in seeds:
			var pts: PackedVector2Array = bolt_data["pts"]
			var w: float = float(bolt_data["w"])
			draw_polyline(pts, Color(color_main.r, color_main.g, color_main.b, 0.84 * a_eff), w * 2.2, true)
			draw_polyline(pts, Color(color_accent.r, color_accent.g, color_accent.b, 0.98 * a_eff), w, true)
			draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.92 * a_eff), maxf(1.8, w * 0.42), true)

	func _draw_light(env: float) -> void:
		# Translucent golden radiant sunbeam column
		var beam_w := lerpf(36.0, 126.0, smoothstep(0.0, 0.32, progress))
		var beam_h := 460.0
		var col_outer := Color(color_main.r, color_main.g, color_main.b, 0.32 * env)
		var col_edge := Color(color_main.r, color_main.g, color_main.b, 0.0)
		var col_core := Color(color_accent.r, color_accent.g, color_accent.b, 0.44 * env)

		var beam_poly := PackedVector2Array([
			Vector2(-beam_w, 12.0),
			Vector2(-beam_w * 0.72, -beam_h),
			Vector2(beam_w * 0.72, -beam_h),
			Vector2(beam_w, 12.0),
		])
		var beam_cols := PackedColorArray([col_edge, col_edge, col_edge, col_edge])
		draw_polygon(beam_poly, beam_cols)

		var inner_poly := PackedVector2Array([
			Vector2(-beam_w * 0.55, 12.0),
			Vector2(-beam_w * 0.42, -beam_h),
			Vector2(beam_w * 0.42, -beam_h),
			Vector2(beam_w * 0.55, 12.0),
		])
		draw_polygon(inner_poly, PackedColorArray([col_outer, col_core, col_core, col_outer]))

		# Upper 8-point starburst halo above head
		var halo_center := Vector2(0.0, -210.0)
		var rot := progress * 2.4
		var star_s := lerpf(16.0, 68.0, smoothstep(0.0, 0.30, progress))
		for i in range(4):
			var ang := float(i) * PI * 0.25 + rot
			var d := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-d.y, d.x) * 6.5
			var l := star_s if i % 2 == 0 else star_s * 0.65
			draw_colored_polygon(PackedVector2Array([halo_center - perp, halo_center + d * l, halo_center + perp, halo_center - d * l]), Color(color_accent.r, color_accent.g, color_accent.b, 0.85 * env))


class _HealRipple2D extends Node2D:
	var color_ring: Color = Color("#56E390")
	var progress: float = 0.0
	var max_r: float = 78.0
	var rise_px: float = 82.0

	func _ready() -> void:
		z_index = 22

	func _draw() -> void:
		var a := (1.0 - smoothstep(0.35, 1.0, progress)) * 0.88
		if a <= 0.01:
			return
		var r := lerpf(24.0, max_r, smoothstep(0.0, 0.85, progress))
		var y_off := -rise_px * progress
		draw_set_transform(Vector2(0.0, y_off), 0.0, Vector2(1.0, 0.36))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(color_ring.r, color_ring.g, color_ring.b, a), 4.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class _MagicOrb2D extends Node2D:
	var color_main: Color = Color("#F5C760")
	var color_accent: Color = Color("#FFFCE6")
	var pulse: float = 1.0

	func _ready() -> void:
		z_index = 27

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 24.0 * pulse, Color(color_main.r, color_main.g, color_main.b, 0.36))
		draw_circle(Vector2.ZERO, 14.0 * pulse, Color(color_main.r, color_main.g, color_main.b, 0.84))
		draw_circle(Vector2.ZERO, 7.5 * pulse, Color(color_accent.r, color_accent.g, color_accent.b, 0.98))


func _ready() -> void:
	_rng.randomize()
	_ensure_textures()


func _exit_tree() -> void:
	if _hitstop_active:
		_hitstop_active = false
		Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if _hitstop_active and Time.get_ticks_usec() >= _hitstop_end_usec:
		_restore_hitstop_now()


func _ensure_textures() -> void:
	if _textures_ready:
		return
	_textures_ready = true

	var d_sz := 20
	var d_img := Image.create(d_sz, d_sz, false, Image.FORMAT_RGBA8)
	var d_c := float(d_sz - 1) * 0.5
	for y in range(d_sz):
		for x in range(d_sz):
			var dx := absf(float(x) - d_c) / d_c
			var dy := absf(float(y) - d_c) / d_c
			var dist := dx + dy
			var a := clampf(1.0 - smoothstep(0.35, 1.0, dist), 0.0, 1.0)
			var core := clampf(1.0 - dist * 1.4, 0.0, 1.0)
			d_img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * (0.55 + 0.45 * core)))
	_tex_diamond = ImageTexture.create_from_image(d_img)

	var g_sz := 24
	var g_img := Image.create(g_sz, g_sz, false, Image.FORMAT_RGBA8)
	var g_c := Vector2(float(g_sz - 1) * 0.5, float(g_sz - 1) * 0.5)
	for y in range(g_sz):
		for x in range(g_sz):
			var d := Vector2(x, y).distance_to(g_c) / (float(g_sz) * 0.5)
			var a := clampf(1.0 - smoothstep(0.15, 1.0, d), 0.0, 1.0)
			g_img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_tex_glow_dot = ImageTexture.create_from_image(g_img)


func _normalize_element(tag: String) -> String:
	var t := tag.strip_edges().to_lower()
	if t == "earth":
		return "fire"
	if ELEMENT_COLORS.has(t):
		return t
	return "wind"


func trigger_hitstop(duration_sec: float = 0.06, min_time_scale: float = 0.05) -> void:
	if not is_inside_tree():
		return
	if not _hitstop_active and Engine.time_scale < 0.20:
		return

	var dur := clampf(duration_sec, 0.02, 0.14)
	var scl := clampf(min_time_scale, 0.02, 0.25)
	var now_usec := Time.get_ticks_usec()
	var end_usec := now_usec + int(round(dur * 1_000_000.0))

	_hitstop_active = true
	_hitstop_end_usec = maxi(_hitstop_end_usec, end_usec)
	_hitstop_token += 1
	var my_token := _hitstop_token
	Engine.time_scale = scl

	get_tree().create_timer(dur, true, false, true).timeout.connect(func():
		if is_instance_valid(self) and _hitstop_active and _hitstop_token == my_token:
			_restore_hitstop_now()
	)


func _restore_hitstop_now() -> void:
	if not _hitstop_active:
		return
	_hitstop_active = false
	_hitstop_end_usec = 0
	Engine.time_scale = 1.0


func spawn_slash_trail(origin_pos: Vector2, facing_right: bool, color: Color, tilt_deg: float = -24.0, radius: float = 132.0, duration: float = 0.24) -> void:
	var arc := _SlashArc2D.new()
	arc.position = origin_pos
	arc.facing_right = facing_right
	arc.color_main = color
	arc.color_core = color.lerp(Color("#FFFBE6"), 0.78)
	arc.tilt_rad = deg_to_rad(tilt_deg)
	arc.arc_radius = maxf(64.0, radius)
	for i in range(5):
		arc.spark_offsets.append({
			"lag": float(i) * 0.075 + _rng.randf_range(0.01, 0.04),
			"rad_off": _rng.randf_range(-16.0, 28.0),
			"size": _rng.randf_range(5.0, 10.5),
		})
	add_child(arc)

	var dur := maxf(0.10, duration)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(t: float):
		if is_instance_valid(arc):
			arc.progress = t
			arc.queue_redraw()
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func():
		if is_instance_valid(arc):
			arc.queue_free()
	)


func spawn_hit_sparks(hit_pos: Vector2, color: Color, is_heavy: bool = false, dir_x: float = -1.0) -> void:
	_ensure_textures()
	var sparks := _HitSparks2D.new()
	sparks.position = hit_pos
	sparks.color_main = color
	sparks.color_core = color.lerp(Color("#FFFBE8"), 0.70)
	sparks.is_heavy = is_heavy

	var count := 16 if is_heavy else 11
	var base_ang := 0.0 if dir_x >= 0.0 else PI
	for i in range(count):
		var spread := _rng.randf_range(-1.45, 1.45) if i < count - 3 else _rng.randf_range(-PI, PI)
		sparks.rays.append({
			"ang": base_ang + spread,
			"spd": _rng.randf_range(75.0, 195.0 if is_heavy else 135.0),
			"sz": _rng.randf_range(3.2, 6.8 if is_heavy else 4.8),
		})
	add_child(sparks)

	var dur := 0.30 if is_heavy else 0.24
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(t: float):
		if is_instance_valid(sparks):
			sparks.progress = t
			sparks.queue_redraw()
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func():
		if is_instance_valid(sparks):
			sparks.queue_free()
	)

	var p := _create_cpu_burst(
		14 if is_heavy else 9,
		0.34,
		color.lerp(Color.WHITE, 0.25),
		Vector2(dir_x, -0.35).normalized(),
		135.0,
		140.0,
		320.0 if is_heavy else 240.0,
		Vector2(0.0, 420.0),
		0.55,
		1.05,
		true
	)
	p.position = hit_pos
	add_child(p)
	p.emitting = true
	_auto_free_after(p, 0.55)


func spawn_magic_circle(foot_pos: Vector2, element_tag: String, duration: float = 1.05, radius: float = 112.0) -> void:
	_ensure_textures()
	var elem := _normalize_element(element_tag)
	var pal: Dictionary = ELEMENT_COLORS.get(elem, ELEMENT_COLORS["wind"])
	var main_col: Color = pal["main"]
	var accent_col: Color = pal["accent"]

	var circle := _MagicCircle2D.new()
	circle.position = foot_pos + Vector2(0.0, 4.0)
	circle.color_main = main_col
	circle.color_accent = accent_col
	circle.circle_radius = maxf(64.0, radius)
	add_child(circle)

	var dur := maxf(0.28, duration)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(circle):
			circle.progress = t
			circle.queue_redraw()
	, 0.0, 1.0, dur)
	tw.finished.connect(func():
		if is_instance_valid(circle):
			circle.queue_free()
	)

	var motes := _create_cpu_burst(
		14,
		clampf(dur * 0.85, 0.45, 1.05),
		accent_col,
		Vector2(0.0, -1.0),
		24.0,
		65.0,
		140.0,
		Vector2(0.0, -35.0),
		0.45,
		0.95,
		true
	)
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(radius * 0.72, 12.0)
	motes.explosiveness = 0.25
	motes.position = foot_pos + Vector2(0.0, -4.0)
	add_child(motes)
	motes.emitting = true
	_auto_free_after(motes, dur + 0.45)


func spawn_elemental_hit(element_tag: String, foot_pos: Vector2) -> void:
	_ensure_textures()
	var elem := _normalize_element(element_tag)
	var pal: Dictionary = ELEMENT_COLORS.get(elem, ELEMENT_COLORS["wind"])
	var burst := _ElementalBurst2D.new()
	burst.mode = elem
	burst.position = foot_pos
	burst.color_main = pal["main"]
	burst.color_accent = pal["accent"]

	var dur := 0.62
	match elem:
		"fire":
			dur = 0.62
			for i in range(6):
				burst.seeds.append({
					"x": lerpf(-58.0, 58.0, float(i) / 5.0) + _rng.randf_range(-8.0, 8.0),
					"h": _rng.randf_range(135.0, 215.0),
					"w": _rng.randf_range(24.0, 38.0),
					"phase": _rng.randf_range(0.0, TAU),
				})
			var embers := _create_cpu_burst(20, 0.68, pal["accent"], Vector2(0.0, -1.0), 42.0, 120.0, 280.0, Vector2(0.0, -80.0), 0.45, 0.95, true)
			embers.position = foot_pos + Vector2(0.0, -36.0)
			add_child(embers)
			embers.emitting = true
			_auto_free_after(embers, 0.95)
		"ice":
			dur = 0.68
			for i in range(7):
				var frac := float(i) / 6.0
				burst.seeds.append({
					"x": lerpf(-72.0, 72.0, frac),
					"y": _rng.randf_range(-10.0, 12.0),
					"h": _rng.randf_range(115.0, 185.0) if i != 3 else 210.0,
					"w": _rng.randf_range(14.0, 22.0),
					"tilt": lerpf(-0.42, 0.42, frac),
				})
			var shards := _create_cpu_burst(16, 0.56, pal["accent"], Vector2(0.0, -1.0), 75.0, 110.0, 240.0, Vector2(0.0, 320.0), 0.45, 0.92, true)
			shards.position = foot_pos + Vector2(0.0, -60.0)
			add_child(shards)
			shards.emitting = true
			_auto_free_after(shards, 0.85)
		"lightning":
			dur = 0.44
			var trunk := PackedVector2Array()
			var segs := 8
			for i in range(segs + 1):
				var t := float(i) / float(segs)
				var y_pt := lerpf(-440.0, -12.0, t)
				var jx := 0.0 if (i == 0 or i == segs) else _rng.randf_range(-34.0, 34.0)
				trunk.append(Vector2(jx + (1.0 - t) * 26.0, y_pt))
			burst.seeds.append({"pts": trunk, "w": 6.5})
			for b_i in range(2):
				var start_pt := trunk[2 + b_i * 2]
				var fork := PackedVector2Array([start_pt])
				var side_s := -1.0 if b_i == 0 else 1.0
				for k in range(1, 4):
					var ft := float(k) / 3.0
					fork.append(start_pt + Vector2(side_s * ft * 78.0 + _rng.randf_range(-14.0, 14.0), ft * 125.0))
				burst.seeds.append({"pts": fork, "w": 3.4})
			var l_sparks := _create_cpu_burst(18, 0.38, pal["accent"], Vector2(0.0, -0.5), 140.0, 160.0, 340.0, Vector2(0.0, 260.0), 0.45, 0.90, true)
			l_sparks.position = foot_pos + Vector2(0.0, -70.0)
			add_child(l_sparks)
			l_sparks.emitting = true
			_auto_free_after(l_sparks, 0.70)
		"light":
			dur = 0.68
			var l_motes := _create_cpu_burst(18, 0.72, pal["accent"], Vector2(0.0, -1.0), 32.0, 80.0, 190.0, Vector2(0.0, -60.0), 0.45, 0.95, true)
			l_motes.position = foot_pos + Vector2(0.0, -40.0)
			add_child(l_motes)
			l_motes.emitting = true
			_auto_free_after(l_motes, 0.95)
		_:
			dur = 0.58
			var w_leaves := _create_cpu_burst(18, 0.58, pal["main"], Vector2(0.0, -1.0), 42.0, 110.0, 240.0, Vector2(0.0, -55.0), 0.50, 1.0, true)
			w_leaves.position = foot_pos + Vector2(0.0, -45.0)
			add_child(w_leaves)
			w_leaves.emitting = true
			_auto_free_after(w_leaves, 0.85)

	add_child(burst)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(burst):
			burst.progress = t
			burst.queue_redraw()
	, 0.0, 1.0, dur)
	tw.finished.connect(func():
		if is_instance_valid(burst):
			burst.queue_free()
	)


func spawn_heal_motes(foot_pos: Vector2) -> void:
	_ensure_textures()
	var emerald := _create_cpu_burst(18, 0.88, Color("#56E390"), Vector2(0.0, -1.0), 18.0, 75.0, 155.0, Vector2(0.0, -45.0), 0.50, 1.05, false)
	emerald.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emerald.emission_rect_extents = Vector2(56.0, 14.0)
	emerald.explosiveness = 0.25
	emerald.position = foot_pos + Vector2(0.0, -16.0)
	add_child(emerald)
	emerald.emitting = true
	_auto_free_after(emerald, 1.15)

	var gold := _create_cpu_burst(10, 0.82, Color("#FFE47A"), Vector2(0.0, -1.0), 22.0, 85.0, 170.0, Vector2(0.0, -50.0), 0.42, 0.86, true)
	gold.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	gold.emission_rect_extents = Vector2(48.0, 12.0)
	gold.explosiveness = 0.30
	gold.position = foot_pos + Vector2(0.0, -24.0)
	add_child(gold)
	gold.emitting = true
	_auto_free_after(gold, 1.10)

	for idx in range(2):
		var rip := _HealRipple2D.new()
		rip.position = foot_pos
		rip.color_ring = Color("#56E390") if idx == 0 else Color("#FFE47A")
		rip.max_r = 76.0 + float(idx) * 18.0
		rip.rise_px = 68.0 + float(idx) * 28.0
		add_child(rip)

		var rtw := create_tween()
		if idx == 1:
			rtw.tween_interval(0.14)
		rtw.tween_method(func(t: float):
			if is_instance_valid(rip):
				rip.progress = t
				rip.queue_redraw()
		, 0.0, 1.0, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rtw.finished.connect(func():
			if is_instance_valid(rip):
				rip.queue_free()
		)


func launch_magic_projectile(from_pos: Vector2, to_pos: Vector2, main_col: Color, accent_col: Color, duration_sec: float = 0.25) -> void:
	_ensure_textures()
	var holder := Node2D.new()
	holder.name = "MagicProjectile2D"
	holder.position = from_pos
	holder.z_index = 27
	add_child(holder)

	var orb := _MagicOrb2D.new()
	orb.color_main = main_col
	orb.color_accent = accent_col
	holder.add_child(orb)

	var trail := CPUParticles2D.new()
	trail.amount = 14
	trail.lifetime = 0.22
	trail.explosiveness = 0.0
	trail.texture = _tex_glow_dot
	trail.direction = (from_pos - to_pos).normalized()
	trail.spread = 22.0
	trail.initial_velocity_min = 45.0
	trail.initial_velocity_max = 110.0
	trail.gravity = Vector2.ZERO
	trail.scale_amount_min = 0.35
	trail.scale_amount_max = 0.72
	trail.color = accent_col
	holder.add_child(trail)

	var mid := from_pos.lerp(to_pos, 0.5) + Vector2(0.0, -56.0)
	var dur := maxf(0.12, duration_sec)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(holder):
			return
		var a := from_pos.lerp(mid, t)
		var b := mid.lerp(to_pos, t)
		holder.position = a.lerp(b, t)
		if is_instance_valid(orb):
			orb.pulse = 1.0 + 0.16 * sin(t * 26.0)
			orb.queue_redraw()
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished

	if is_instance_valid(holder):
		trail.emitting = false
		if is_instance_valid(orb):
			orb.visible = false
		_auto_free_after(holder, 0.28)


func _create_cpu_burst(
	amount: int,
	lifetime: float,
	col: Color,
	dir: Vector2,
	spread_deg: float,
	vel_min: float,
	vel_max: float,
	gravity_v: Vector2,
	scl_min: float,
	scl_max: float,
	use_diamond: bool
) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.local_coords = true
	p.explosiveness = 0.92
	p.z_index = 26
	p.amount = amount
	p.lifetime = lifetime
	p.direction = dir
	p.spread = spread_deg
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.gravity = gravity_v
	p.scale_amount_min = scl_min
	p.scale_amount_max = scl_max
	p.color = col
	p.texture = _tex_diamond if use_diamond else _tex_glow_dot
	return p


func _auto_free_after(node: Node, sec: float) -> void:
	if not is_inside_tree():
		if is_instance_valid(node):
			node.queue_free()
		return
	get_tree().create_timer(sec, true, false, true).timeout.connect(func():
		if is_instance_valid(node):
			node.queue_free()
	)
