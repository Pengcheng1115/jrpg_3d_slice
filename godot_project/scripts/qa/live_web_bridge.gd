extends Node
class_name LiveWebBridge
## Lightweight opt-in WebSocket live video + Master-bus audio + input bridge for browser preview.

const TARGET_STREAM_W := 1280
const TARGET_STREAM_H := 720
const FRAME_INTERVAL_SEC := 0.045 # ~22 FPS smooth JPG stream
const JPG_QUALITY := 0.82
const MAX_OUTBOUND_BUFFER := 2 * 1024 * 1024
const AUDIO_MIN_FRAMES := 960

const KEY_CODE_MAP: Dictionary = {
	"KeyW": [KEY_W, 119],
	"KeyA": [KEY_A, 97],
	"KeyS": [KEY_S, 115],
	"KeyD": [KEY_D, 100],
	"KeyE": [KEY_E, 101],
	"KeyM": [KEY_M, 109],
	"KeyV": [KEY_V, 118],
	"ArrowUp": [KEY_UP, 0],
	"ArrowDown": [KEY_DOWN, 0],
	"ArrowLeft": [KEY_LEFT, 0],
	"ArrowRight": [KEY_RIGHT, 0],
	"Space": [KEY_SPACE, 32],
	"Enter": [KEY_ENTER, 0],
	"NumpadEnter": [KEY_KP_ENTER, 0],
	"Tab": [KEY_TAB, 0],
	"Escape": [KEY_ESCAPE, 0],
	"ShiftLeft": [KEY_SHIFT, 0],
	"ShiftRight": [KEY_SHIFT, 0],
	"Digit1": [KEY_1, 49],
	"Digit2": [KEY_2, 50],
	"Digit3": [KEY_3, 51],
	"Digit4": [KEY_4, 52],
	"Digit5": [KEY_5, 53],
	"Digit6": [KEY_6, 54],
	"Digit7": [KEY_7, 55],
	"Digit8": [KEY_8, 56],
	"Digit9": [KEY_9, 57],
	"F6": [KEY_F6, 0],
}

var _port: int = 0
var _server: TCPServer = null
var _clients: Array[Dictionary] = []
var _audio_cap: AudioEffectCapture = null
var _target_sample_rate: int = 24000
var _video_accum: float = 0.0
var _held_keys: Dictionary = {}
var _mouse_mask: int = 0
var _logged_geometry: bool = false


func setup(port: int) -> void:
	_port = port
	_server = TCPServer.new()
	var err := _server.listen(_port, "127.0.0.1")
	if err != OK:
		push_error("[LiveWebBridge] Failed to listen on 127.0.0.1:%d (err=%d)" % [_port, err])
		return

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60

	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		_audio_cap = AudioEffectCapture.new()
		_audio_cap.buffer_length = 0.5
		AudioServer.add_bus_effect(bus_idx, _audio_cap, AudioServer.get_bus_effect_count(bus_idx))
	var mix_rate := int(round(AudioServer.get_mix_rate()))
	_target_sample_rate = maxi(8000, mix_rate / 2)

	print("[LiveWebBridge] Listening on ws://127.0.0.1:%d | mix_rate=%d -> stream_rate=%d" % [_port, mix_rate, _target_sample_rate])


func _process(delta: float) -> void:
	if _server == null or not _server.is_listening():
		return

	while _server.is_connection_available():
		var tcp := _server.take_connection()
		if tcp != null:
			tcp.set_no_delay(true)
			var ws := WebSocketPeer.new()
			ws.outbound_buffer_size = 8 * 1024 * 1024
			ws.inbound_buffer_size = 256 * 1024
			var accept_err := ws.accept_stream(tcp)
			if accept_err == OK:
				_clients.append({"ws": ws, "tcp": tcp})
				print("[LiveWebBridge] Client connecting (total=%d)" % _clients.size())
			else:
				push_warning("[LiveWebBridge] accept_stream failed err=%d" % accept_err)

	var open_peers: Array[WebSocketPeer] = []
	for i in range(_clients.size() - 1, -1, -1):
		var ws: WebSocketPeer = _clients[i]["ws"]
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			open_peers.append(ws)
			while ws.get_available_packet_count() > 0:
				var raw := ws.get_packet()
				if ws.was_string_packet():
					_handle_text_message(raw.get_string_from_utf8())
		elif st == WebSocketPeer.STATE_CLOSED:
			_clients.remove_at(i)
			if _clients.is_empty():
				_release_all_held_inputs()
			print("[LiveWebBridge] Client disconnected (remaining=%d)" % _clients.size())

	if open_peers.is_empty():
		if _audio_cap != null:
			_audio_cap.clear_buffer()
		return

	_pump_audio(open_peers)

	_video_accum += delta
	if _video_accum >= FRAME_INTERVAL_SEC:
		_video_accum = fmod(_video_accum, FRAME_INTERVAL_SEC)
		_pump_video(open_peers)


func _pump_audio(open_peers: Array[WebSocketPeer]) -> void:
	if _audio_cap == null:
		return
	var avail := _audio_cap.get_frames_available()
	while avail >= AUDIO_MIN_FRAMES:
		var to_read := mini(avail, 4096)
		to_read -= to_read % 2
		if to_read < 2:
			break
		var frames := _audio_cap.get_buffer(to_read)
		var out_count := frames.size() / 2
		if out_count <= 0:
			break
		var pkt := PackedByteArray()
		pkt.resize(5 + out_count * 4)
		pkt.encode_u8(0, 2)
		pkt.encode_u32(1, _target_sample_rate)
		for idx in range(out_count):
			var f0 := frames[idx * 2]
			var f1 := frames[idx * 2 + 1]
			var l := clampf(0.5 * (f0.x + f1.x), -1.0, 1.0)
			var r := clampf(0.5 * (f0.y + f1.y), -1.0, 1.0)
			pkt.encode_s16(5 + idx * 4, int(roundf(l * 32767.0)))
			pkt.encode_s16(5 + idx * 4 + 2, int(roundf(r * 32767.0)))
		for ws in open_peers:
			if ws.get_current_outbound_buffered_amount() < MAX_OUTBOUND_BUFFER:
				ws.send(pkt, WebSocketPeer.WRITE_MODE_BINARY)
		avail = _audio_cap.get_frames_available()


func _pump_video(open_peers: Array[WebSocketPeer]) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var tex := vp.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	if not _logged_geometry:
		_logged_geometry = true
		var win := get_window()
		print("[LiveWebBridge] Viewport size=%s win_size=%s img_size=%dx%d" % [
			str(vp.get_visible_rect().size),
			str(win.size if win != null else Vector2i.ZERO),
			img.get_width(),
			img.get_height(),
		])
	if img.get_width() != TARGET_STREAM_W or img.get_height() != TARGET_STREAM_H:
		img.resize(TARGET_STREAM_W, TARGET_STREAM_H, Image.INTERPOLATE_BILINEAR)
	var jpg := img.save_jpg_to_buffer(JPG_QUALITY)
	if jpg.is_empty():
		return
	var pkt := PackedByteArray([1])
	pkt.append_array(jpg)
	for ws in open_peers:
		if ws.get_current_outbound_buffered_amount() < MAX_OUTBOUND_BUFFER:
			ws.send(pkt, WebSocketPeer.WRITE_MODE_BINARY)


func _map_norm_to_input_pos(nx: float, ny: float) -> Vector2:
	var win := get_window()
	if win != null and win.size.x > 0 and win.size.y > 0:
		return Vector2(clampf(nx, 0.0, 1.0) * float(win.size.x), clampf(ny, 0.0, 1.0) * float(win.size.y))
	var vp := get_viewport()
	var vsz := vp.get_visible_rect().size if vp != null else Vector2(1920.0, 1080.0)
	return Vector2(clampf(nx, 0.0, 1.0) * vsz.x, clampf(ny, 0.0, 1.0) * vsz.y)


func _handle_text_message(text: String) -> void:
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var t := str(msg.get("t", ""))

	if t == "mouse_move":
		var pos := _map_norm_to_input_pos(float(msg.get("nx", 0.5)), float(msg.get("ny", 0.5)))
		var ev := InputEventMouseMotion.new()
		ev.position = pos
		ev.global_position = pos
		ev.button_mask = _mouse_mask
		Input.parse_input_event(ev)

	elif t == "mouse_btn":
		var pos := _map_norm_to_input_pos(float(msg.get("nx", 0.5)), float(msg.get("ny", 0.5)))
		var mv := InputEventMouseMotion.new()
		mv.position = pos
		mv.global_position = pos
		mv.button_mask = _mouse_mask
		Input.parse_input_event(mv)

		var btn := int(msg.get("btn", 1))
		var down := bool(msg.get("down", false))
		var gbtn := MOUSE_BUTTON_LEFT
		var bmask := MOUSE_BUTTON_MASK_LEFT
		if btn == 2:
			gbtn = MOUSE_BUTTON_RIGHT
			bmask = MOUSE_BUTTON_MASK_RIGHT
		elif btn == 3:
			gbtn = MOUSE_BUTTON_MIDDLE
			bmask = MOUSE_BUTTON_MASK_MIDDLE

		if down:
			_mouse_mask |= bmask
		else:
			_mouse_mask &= ~bmask

		var ev := InputEventMouseButton.new()
		ev.button_index = gbtn
		ev.pressed = down
		ev.button_mask = _mouse_mask
		ev.position = pos
		ev.global_position = pos
		Input.parse_input_event(ev)

	elif t == "wheel":
		var pos := _map_norm_to_input_pos(float(msg.get("nx", 0.5)), float(msg.get("ny", 0.5)))
		var dy := float(msg.get("dy", 0.0))
		var gbtn := MOUSE_BUTTON_WHEEL_DOWN if dy > 0.0 else MOUSE_BUTTON_WHEEL_UP
		for down in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = gbtn
			ev.pressed = down
			ev.position = pos
			ev.global_position = pos
			Input.parse_input_event(ev)

	elif t == "key":
		var code := str(msg.get("code", ""))
		var down := bool(msg.get("down", false))
		_inject_key_code(code, down)

	elif t == "blur":
		_release_all_held_inputs()

	elif t == "reset":
		_release_all_held_inputs()
		GameState.reset_campaign_state()
		get_tree().change_scene_to_file(GameState.TOWN_SCENE_PATH)


func _inject_key_code(code: String, down: bool) -> void:
	if not KEY_CODE_MAP.has(code):
		return
	if down and bool(_held_keys.get(code, false)):
		return
	if not down and not bool(_held_keys.get(code, false)):
		return

	var pair: Array = KEY_CODE_MAP[code]
	var k: Key = int(pair[0]) as Key
	var uni := int(pair[1])

	if down:
		_held_keys[code] = true
	else:
		_held_keys.erase(code)

	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.unicode = uni if down else 0
	ev.pressed = down
	ev.echo = false
	Input.parse_input_event(ev)

	if (code == "ShiftLeft" or code == "ShiftRight") and InputMap.has_action("sprint"):
		if down:
			Input.action_press("sprint")
		elif not bool(_held_keys.get("ShiftLeft", false)) and not bool(_held_keys.get("ShiftRight", false)):
			Input.action_release("sprint")


func _release_all_held_inputs() -> void:
	for code in _held_keys.keys().duplicate():
		_inject_key_code(str(code), false)
	_held_keys.clear()
	if InputMap.has_action("sprint") and Input.is_action_pressed("sprint"):
		Input.action_release("sprint")
	if _mouse_mask != 0:
		for pair in [[MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MASK_LEFT], [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MASK_RIGHT]]:
			if (_mouse_mask & int(pair[1])) != 0:
				var ev := InputEventMouseButton.new()
				ev.button_index = int(pair[0]) as MouseButton
				ev.pressed = false
				ev.button_mask = 0
				Input.parse_input_event(ev)
		_mouse_mask = 0
