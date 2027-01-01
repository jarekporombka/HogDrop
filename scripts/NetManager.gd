# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name NetManager
extends Node

## Warstwa sieciowa HogDrop obsługująca dwa transporty na tym samym protokole JSON:
## 1) WLAN (Wi-Fi): UDP discovery (42425) + TCP (42426) + heartbeat ping/pong + Rejoin
## 2) Bluetooth (Android): natywny open-source plugin HogDropBluetooth (RFCOMM, bez Google Play Services).

const DISCOVERY_PORT: int = 42425
const GAME_PORT: int = 42426
const BROADCAST_INTERVAL: float = 0.85
const HOST_TIMEOUT_SEC: float = 3.5
const PING_INTERVAL: float = 2.0
const PEER_TIMEOUT_SEC: float = 6.5

enum Role {
	NONE,
	HOST,
	GUEST,
}

enum Transport {
	WLAN,
	BLUETOOTH,
}

signal hosts_discovered(hosts: Array)
signal lobby_updated(players: Array, pool_pigs: int)
signal guest_connected(host_name: String)
signal connection_failed(reason: String)
signal game_started()
signal net_roll_received(player_index: int, face: int)
signal net_pass_received(player_index: int)
signal net_rematch_received()
signal player_connection_paused(player_name: String)
signal player_connection_resumed(player_name: String)
signal peer_disconnected(reason: String)
signal bt_permissions_ready(granted: bool)

var role: Role = Role.NONE
var transport: Transport = Transport.WLAN
var lobby_players: Array = [] # Array[Dictionary]: {"name": String, "is_host": bool}
var lobby_pool: int = 60
var local_player_index: int = 0
var connected_host_name: String = ""

# Android Bluetooth plugin singleton
var _bt: Object = null
var _bt_clients: Dictionary = {} # peer_id (int) -> {"peer_id", "player_index", "name"}
var _bt_devices: Array = [] # Array[Dictionary] found during BT scan

# Host WLAN sockets
var _tcp_server: TCPServer = null
var _udp_broadcast: PacketPeerUDP = null
var _broadcast_timer: float = 0.0
var _ping_timer: float = 0.0
var _host_name: String = "HogDrop"
var _clients: Array[Dictionary] = [] # {"peer", "buf", "player_index", "name", "last_rx"}
var _disconnected_slots: Array[Dictionary] = [] # {"player_index": int, "name": String}
var _match_active: bool = false

# Guest WLAN sockets
var _udp_listener: PacketPeerUDP = null
var _discovered_hosts: Dictionary = {}
var _guest_peer: StreamPeerTCP = null
var _guest_buf: String = ""
var _guest_name: String = "Player"
var _guest_hello_sent: bool = false
var _guest_connecting: bool = false
var _guest_connect_timer: float = 0.0
var _guest_last_rx: float = 0.0


func _ready() -> void:
	if Engine.has_singleton("HogDropBluetooth"):
		_bt = Engine.get_singleton("HogDropBluetooth")
		_bt.connect("permissions_result", _on_bt_permissions_result)
		_bt.connect("bt_device_found", _on_bt_device_found)
		_bt.connect("bt_peer_connected", _on_bt_peer_connected)
		_bt.connect("bt_peer_disconnected", _on_bt_peer_disconnected)
		_bt.connect("bt_connected_to_host", _on_bt_connected_to_host)
		_bt.connect("bt_connection_failed", _on_bt_connection_failed)
		_bt.connect("bt_message_received", _on_bt_message_received)


func _process(delta: float) -> void:
	if transport == Transport.BLUETOOTH:
		return
	match role:
		Role.HOST:
			_process_host(delta)
		Role.GUEST:
			_process_guest(delta)


func is_host() -> bool:
	return role == Role.HOST


func is_guest() -> bool:
	return role == Role.GUEST


func is_active() -> bool:
	return role != Role.NONE


func is_bluetooth_supported() -> bool:
	return _bt != null and bool(_bt.call("isAvailable"))


func has_bluetooth_permissions() -> bool:
	return _bt != null and bool(_bt.call("hasPermissions"))


func request_bluetooth_permissions() -> void:
	if _bt == null:
		bt_permissions_ready.emit(false)
		return
	if bool(_bt.call("hasPermissions")):
		bt_permissions_ready.emit(true)
		return
	_bt.call("requestPermissions")


func bt_request_discoverable() -> void:
	if _bt != null:
		_bt.call("requestDiscoverable")


func has_missing_players() -> bool:
	return not _disconnected_slots.is_empty()


func stop_all() -> void:
	if transport == Transport.BLUETOOTH and _bt != null:
		if role == Role.HOST:
			_bt_broadcast_json({"t": "bye"})
		elif role == Role.GUEST:
			_bt_send_to_host({"t": "bye"})
		_bt.call("stopAll")
	else:
		if role == Role.HOST:
			_broadcast_json({"t": "bye"})
		elif role == Role.GUEST and _guest_peer != null:
			_send_json(_guest_peer, {"t": "bye"})

	role = Role.NONE
	_match_active = false
	_disconnected_slots.clear()
	_bt_clients.clear()
	_bt_devices.clear()

	if _tcp_server != null:
		_tcp_server.stop()
		_tcp_server = null

	if _udp_broadcast != null:
		_udp_broadcast.close()
		_udp_broadcast = null

	for c in _clients:
		var p: StreamPeerTCP = c["peer"]
		if p != null:
			p.disconnect_from_host()
	_clients.clear()

	if _udp_listener != null:
		_udp_listener.close()
		_udp_listener = null

	if _guest_peer != null:
		_guest_peer.disconnect_from_host()
		_guest_peer = null

	_discovered_hosts.clear()
	_guest_buf = ""
	_guest_hello_sent = false
	_guest_connecting = false
	_guest_connect_timer = 0.0
	_ping_timer = 0.0
	lobby_players.clear()
	connected_host_name = ""
	local_player_index = 0
	GameState.is_network_game = false


# =============================================================================
# HOST (WLAN & BLUETOOTH)
# =============================================================================

func start_host(host_display_name: String, pool_pigs: int, use_bluetooth: bool = false) -> bool:
	stop_all()
	transport = Transport.BLUETOOTH if use_bluetooth else Transport.WLAN
	_host_name = host_display_name.strip_edges()
	if _host_name.is_empty():
		_host_name = "Host"
	lobby_pool = pool_pigs
	local_player_index = 0
	connected_host_name = _host_name

	if transport == Transport.BLUETOOTH:
		if not is_bluetooth_supported():
			connection_failed.emit("bt_unavailable")
			return false
		var ok := bool(_bt.call("startHost", _host_name))
		if not ok:
			stop_all()
			return false
		role = Role.HOST
		_match_active = false
		lobby_players = [{"name": _host_name, "is_host": true}]
		lobby_updated.emit(lobby_players.duplicate(true), lobby_pool)
		return true

	# WLAN Host
	_tcp_server = TCPServer.new()
	var err := _tcp_server.listen(GAME_PORT)
	if err != OK:
		stop_all()
		connection_failed.emit("Port %d busy" % GAME_PORT)
		return false

	_open_udp_broadcast()
	role = Role.HOST
	_match_active = false
	_broadcast_timer = 0.0
	_ping_timer = 0.0
	lobby_players = [{"name": _host_name, "is_host": true}]
	lobby_updated.emit(lobby_players.duplicate(true), lobby_pool)
	_send_discovery_beacon()
	return true


func _open_udp_broadcast() -> void:
	if _udp_broadcast != null:
		return
	_udp_broadcast = PacketPeerUDP.new()
	_udp_broadcast.set_broadcast_enabled(true)


func _close_udp_broadcast() -> void:
	if _udp_broadcast != null:
		_udp_broadcast.close()
		_udp_broadcast = null


func host_set_pool(pool_pigs: int) -> void:
	if role != Role.HOST:
		return
	lobby_pool = pool_pigs
	_broadcast_lobby_state()
	lobby_updated.emit(lobby_players.duplicate(true), lobby_pool)


func host_start_game() -> void:
	if role != Role.HOST or lobby_players.size() < 2:
		return
	_match_active = true
	_disconnected_slots.clear()
	if transport == Transport.WLAN:
		_close_udp_broadcast()

	GameState.start_network_match(lobby_players, lobby_pool, 0)
	_broadcast_all_guests({
		"t": "start",
		"players": lobby_players,
		"pool": lobby_pool,
	})
	game_started.emit()


func _process_host(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0

	if (not _match_active or not _disconnected_slots.is_empty()) and _udp_broadcast != null:
		_broadcast_timer += delta
		if _broadcast_timer >= BROADCAST_INTERVAL:
			_broadcast_timer = 0.0
			_send_discovery_beacon()

	_ping_timer += delta
	if _ping_timer >= PING_INTERVAL:
		_ping_timer = 0.0
		_broadcast_json({"t": "ping"})

	if _tcp_server != null and _tcp_server.is_connection_available():
		var incoming := _tcp_server.take_connection()
		if incoming != null:
			var can_accept := (not _match_active and lobby_players.size() < 4) or (_match_active and not _disconnected_slots.is_empty())
			if not can_accept:
				incoming.disconnect_from_host()
			else:
				incoming.set_no_delay(true)
				_clients.append({
					"peer": incoming,
					"buf": "",
					"player_index": -1,
					"name": "",
					"last_rx": now,
				})

	var dropped_clients: Array[Dictionary] = []
	var alive_clients: Array[Dictionary] = []
	for c in _clients:
		var p: StreamPeerTCP = c["peer"]
		p.poll()
		var st := p.get_status()
		var timed_out := (now - float(c.get("last_rx", now))) > PEER_TIMEOUT_SEC
		if st == StreamPeerTCP.STATUS_NONE or st == StreamPeerTCP.STATUS_ERROR or timed_out or bool(c.get("bye", false)):
			if int(c["player_index"]) >= 0:
				dropped_clients.append(c)
			if p != null:
				p.disconnect_from_host()
			continue

		if st == StreamPeerTCP.STATUS_CONNECTED:
			var avail := p.get_available_bytes()
			if avail > 0:
				c["last_rx"] = now
				var chunk := p.get_utf8_string(avail)
				c["buf"] = str(c["buf"]) + chunk
				_consume_host_buffer(c)

		if not bool(c.get("bye", false)):
			alive_clients.append(c)
		elif int(c["player_index"]) >= 0:
			dropped_clients.append(c)
			if p != null:
				p.disconnect_from_host()

	_clients = alive_clients

	if not dropped_clients.is_empty():
		if _match_active:
			for dc in dropped_clients:
				var d_idx := int(dc["player_index"])
				var d_name := str(dc.get("name", "Player"))
				_disconnected_slots.append({"player_index": d_idx, "name": d_name})
				_open_udp_broadcast()
				_send_discovery_beacon()
				_broadcast_json({"t": "player_paused", "name": d_name})
				player_connection_paused.emit(d_name)
		else:
			_rebuild_host_lobby_from_clients()
			_broadcast_lobby_state()
			lobby_updated.emit(lobby_players.duplicate(true), lobby_pool)


func _consume_host_buffer(c: Dictionary) -> void:
	var buf: String = str(c["buf"])
	while true:
		var nl := buf.find("\n")
		if nl < 0:
			break
		var line := buf.substr(0, nl).strip_edges()
		buf = buf.substr(nl + 1)
		if not line.is_empty():
			var parsed = JSON.parse_string(line)
			if parsed is Dictionary:
				_handle_host_message(c, parsed)
	c["buf"] = buf


func _handle_host_message(c: Dictionary, msg: Dictionary) -> void:
	var t := str(msg.get("t", ""))
	match t:
		"ping":
			_send_to_client_dict(c, {"t": "pong"})
		"pong":
			pass
		"bye":
			c["bye"] = true

		"hello":
			var gname := str(msg.get("name", "Guest")).strip_edges()
			if gname.is_empty():
				gname = "Guest"
			if gname.length() > 18:
				gname = gname.substr(0, 18)

			# Powrót rozłączonego gracza do aktywnej partii (REJOIN)
			if _match_active:
				if _disconnected_slots.is_empty():
					_disconnect_client_dict(c)
					return
				var slot_pos := 0
				for i in range(_disconnected_slots.size()):
					if str(_disconnected_slots[i]["name"]).to_lower() == gname.to_lower():
						slot_pos = i
						break
				var slot: Dictionary = _disconnected_slots[slot_pos]
				_disconnected_slots.remove_at(slot_pos)
				var assigned_idx := int(slot["player_index"])
				var orig_name := str(slot["name"])
				c["player_index"] = assigned_idx
				c["name"] = orig_name
				if _disconnected_slots.is_empty() and transport == Transport.WLAN:
					_close_udp_broadcast()

				var snap := GameState.build_network_snapshot()
				snap["t"] = "rejoin_state"
				snap["your_index"] = assigned_idx
				snap["host_name"] = _host_name
				snap["lobby_players"] = lobby_players
				_send_to_client_dict(c, snap)

				if _disconnected_slots.is_empty():
					_broadcast_all_guests({"t": "player_resumed", "name": orig_name})
					player_connection_resumed.emit(orig_name)
				else:
					var next_missing := str(_disconnected_slots[0]["name"])
					_broadcast_all_guests({"t": "player_paused", "name": next_missing})
					player_connection_paused.emit(next_missing)
				GameState.sfx.play_oink()
				return

			if lobby_players.size() >= 4:
				_disconnect_client_dict(c)
				return
			c["name"] = gname
			_rebuild_host_lobby_from_clients()
			var assigned_lobby_idx: int = int(c["player_index"])
			_send_to_client_dict(c, {
				"t": "welcome",
				"your_index": assigned_lobby_idx,
				"host_name": _host_name,
				"players": lobby_players,
				"pool": lobby_pool,
			})
			_broadcast_lobby_state()
			lobby_updated.emit(lobby_players.duplicate(true), lobby_pool)
			GameState.sfx.play_oink()

		"req_roll":
			if not _match_active or GameState.is_game_over() or not _disconnected_slots.is_empty():
				return
			var p_idx: int = int(c["player_index"])
			if p_idx == GameState.current_player_index:
				var face := GameState.roll_random_face()
				_broadcast_all_guests({
					"t": "roll",
					"player": p_idx,
					"face": face,
				})
				net_roll_received.emit(p_idx, face)

		"req_pass":
			if not _match_active or GameState.is_game_over() or not _disconnected_slots.is_empty():
				return
			var p_idx: int = int(c["player_index"])
			if p_idx == GameState.current_player_index and GameState.can_pass_now():
				_broadcast_all_guests({
					"t": "pass",
					"player": p_idx,
				})
				net_pass_received.emit(p_idx)


func _rebuild_host_lobby_from_clients() -> void:
	lobby_players = [{"name": _host_name, "is_host": true}]
	var next_idx := 1
	if transport == Transport.BLUETOOTH:
		var ids := _bt_clients.keys()
		ids.sort()
		for pid in ids:
			var c: Dictionary = _bt_clients[pid]
			var cname := str(c.get("name", ""))
			if not cname.is_empty():
				c["player_index"] = next_idx
				lobby_players.append({"name": cname, "is_host": false})
				next_idx += 1
	else:
		for c in _clients:
			var cname := str(c.get("name", ""))
			if not cname.is_empty():
				c["player_index"] = next_idx
				lobby_players.append({"name": cname, "is_host": false})
				next_idx += 1


func _broadcast_lobby_state() -> void:
	if transport == Transport.BLUETOOTH:
		for pid in _bt_clients.keys():
			var c: Dictionary = _bt_clients[pid]
			if int(c["player_index"]) >= 0:
				_bt_send_to_peer(int(pid), {
					"t": "lobby",
					"your_index": int(c["player_index"]),
					"players": lobby_players,
					"pool": lobby_pool,
				})
	else:
		for c in _clients:
			if int(c["player_index"]) >= 0:
				_send_json(c["peer"], {
					"t": "lobby",
					"your_index": int(c["player_index"]),
					"players": lobby_players,
					"pool": lobby_pool,
				})


func _send_discovery_beacon() -> void:
	if _udp_broadcast == null:
		return
	var payload := JSON.stringify({
		"app": "hogdrop",
		"v": "1.1",
		"host_name": _host_name,
		"port": GAME_PORT,
		"players": lobby_players.size() - _disconnected_slots.size(),
		"max_players": lobby_players.size() if _match_active else 4,
		"pool": lobby_pool,
		"rejoin": _match_active and not _disconnected_slots.is_empty(),
	}).to_utf8_buffer()

	var targets: Array[String] = ["255.255.255.255"]
	for addr in IP.get_local_addresses():
		if addr.find(".") < 0 or addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		var parts := addr.split(".")
		if parts.size() == 4:
			var bcast := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
			if not targets.has(bcast):
				targets.append(bcast)

	for t_ip in targets:
		_udp_broadcast.set_dest_address(t_ip, DISCOVERY_PORT)
		_udp_broadcast.put_packet(payload)


# =============================================================================
# GUEST (WLAN & BLUETOOTH)
# =============================================================================

func start_guest_scan(use_bluetooth: bool = false) -> void:
	stop_all()
	transport = Transport.BLUETOOTH if use_bluetooth else Transport.WLAN
	role = Role.GUEST

	if transport == Transport.BLUETOOTH:
		_bt_devices.clear()
		hosts_discovered.emit([])
		if not is_bluetooth_supported():
			connection_failed.emit("bt_unavailable")
			return
		_bt.call("startScan")
		return

	_udp_listener = PacketPeerUDP.new()
	var err := _udp_listener.bind(DISCOVERY_PORT, "*")
	if err != OK:
		_udp_listener.bind(DISCOVERY_PORT)
	hosts_discovered.emit([])


func guest_connect(ip_or_bt_addr: String, port: int, my_name: String) -> void:
	if role != Role.GUEST:
		return
	_guest_name = my_name.strip_edges()
	if _guest_name.is_empty():
		_guest_name = "Guest"

	if transport == Transport.BLUETOOTH:
		if _bt == null:
			connection_failed.emit("bt_unavailable")
			return
		_bt.call("connectToHost", ip_or_bt_addr)
		return

	if _guest_peer != null:
		_guest_peer.disconnect_from_host()
		_guest_peer = null

	_guest_buf = ""
	_guest_hello_sent = false
	_guest_connecting = true
	_guest_connect_timer = 0.0
	_guest_last_rx = Time.get_ticks_msec() / 1000.0
	_ping_timer = 0.0

	_guest_peer = StreamPeerTCP.new()
	var err := _guest_peer.connect_to_host(ip_or_bt_addr, port)
	if err != OK:
		_guest_connecting = false
		_guest_peer = null
		connection_failed.emit("connect_error")


func _process_guest(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0

	if _udp_listener != null and not _match_active:
		var changed := false
		while _udp_listener.get_available_packet_count() > 0:
			var pkt := _udp_listener.get_packet()
			var sender_ip := _udp_listener.get_packet_ip()
			var parsed = JSON.parse_string(pkt.get_string_from_utf8())
			if parsed is Dictionary and str(parsed.get("app", "")) == "hogdrop":
				var entry := {
					"ip": sender_ip,
					"port": int(parsed.get("port", GAME_PORT)),
					"host_name": str(parsed.get("host_name", "Host")),
					"players": int(parsed.get("players", 1)),
					"max_players": int(parsed.get("max_players", 4)),
					"pool": int(parsed.get("pool", 60)),
					"rejoin": bool(parsed.get("rejoin", false)),
					"last_seen": now,
				}
				var old = _discovered_hosts.get(sender_ip, null)
				if old == null or old["host_name"] != entry["host_name"] or old["players"] != entry["players"] or old["pool"] != entry["pool"] or old.get("rejoin", false) != entry["rejoin"]:
					changed = true
				_discovered_hosts[sender_ip] = entry

		var to_remove: Array[String] = []
		for ip_key in _discovered_hosts.keys():
			if now - float(_discovered_hosts[ip_key]["last_seen"]) > HOST_TIMEOUT_SEC:
				to_remove.append(ip_key)
		for ip_key in to_remove:
			_discovered_hosts.erase(ip_key)
			changed = true

		if changed:
			var list: Array = []
			for ip_key in _discovered_hosts.keys():
				list.append(_discovered_hosts[ip_key])
			hosts_discovered.emit(list)

	if _guest_peer != null:
		_guest_peer.poll()
		var st := _guest_peer.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTING:
			_guest_connect_timer += delta
			if _guest_connect_timer > 6.0:
				_guest_peer.disconnect_from_host()
				_guest_peer = null
				_guest_connecting = false
				connection_failed.emit("timeout")
		elif st == StreamPeerTCP.STATUS_CONNECTED:
			if not _guest_hello_sent:
				_guest_peer.set_no_delay(true)
				_guest_hello_sent = true
				_guest_connecting = false
				_guest_last_rx = now
				_send_json(_guest_peer, {"t": "hello", "name": _guest_name})

			_ping_timer += delta
			if _ping_timer >= PING_INTERVAL:
				_ping_timer = 0.0
				_send_json(_guest_peer, {"t": "ping"})

			var avail := _guest_peer.get_available_bytes()
			if avail > 0:
				_guest_last_rx = now
				_guest_buf += _guest_peer.get_utf8_string(avail)
				_consume_guest_buffer()

			if _guest_peer != null and (now - _guest_last_rx) > PEER_TIMEOUT_SEC:
				_guest_peer.disconnect_from_host()
				_guest_peer = null
				peer_disconnected.emit("host_timeout")
		elif st == StreamPeerTCP.STATUS_NONE or st == StreamPeerTCP.STATUS_ERROR:
			var was_connecting := _guest_connecting
			_guest_peer = null
			_guest_connecting = false
			if was_connecting:
				connection_failed.emit("refused")
			else:
				peer_disconnected.emit("host_left")


func _consume_guest_buffer() -> void:
	while true:
		var nl := _guest_buf.find("\n")
		if nl < 0:
			break
		var line := _guest_buf.substr(0, nl).strip_edges()
		_guest_buf = _guest_buf.substr(nl + 1)
		if not line.is_empty():
			var parsed = JSON.parse_string(line)
			if parsed is Dictionary:
				_handle_guest_message(parsed)


func _handle_guest_message(msg: Dictionary) -> void:
	var t := str(msg.get("t", ""))
	match t:
		"ping":
			if transport == Transport.WLAN:
				_send_json(_guest_peer, {"t": "pong"})
		"pong":
			pass
		"bye":
			if transport == Transport.WLAN and _guest_peer != null:
				_guest_peer.disconnect_from_host()
				_guest_peer = null
			peer_disconnected.emit("host_left")

		"welcome":
			local_player_index = int(msg.get("your_index", 1))
			connected_host_name = str(msg.get("host_name", "Host"))
			lobby_players = msg.get("players", [])
			lobby_pool = int(msg.get("pool", 60))
			if _udp_listener != null:
				_udp_listener.close()
				_udp_listener = null
			guest_connected.emit(connected_host_name)
			lobby_updated.emit(lobby_players.duplicate(true), lobby_pool)

		"lobby":
			if msg.has("your_index"):
				local_player_index = int(msg.get("your_index", local_player_index))
			lobby_players = msg.get("players", lobby_players)
			lobby_pool = int(msg.get("pool", lobby_pool))
			lobby_updated.emit(lobby_players.duplicate(true), lobby_pool)

		"start":
			_match_active = true
			lobby_players = msg.get("players", lobby_players)
			lobby_pool = int(msg.get("pool", lobby_pool))
			GameState.start_network_match(lobby_players, lobby_pool, local_player_index)
			game_started.emit()

		"rejoin_state":
			_match_active = true
			local_player_index = int(msg.get("your_index", 1))
			connected_host_name = str(msg.get("host_name", "Host"))
			lobby_players = msg.get("lobby_players", [])
			lobby_pool = int(msg.get("total_pigs_in_game", 60))
			if _udp_listener != null:
				_udp_listener.close()
				_udp_listener = null
			GameState.load_network_snapshot(msg, local_player_index)
			game_started.emit()

		"player_paused":
			player_connection_paused.emit(str(msg.get("name", "Player")))

		"player_resumed":
			player_connection_resumed.emit(str(msg.get("name", "Player")))

		"roll":
			var p_idx: int = int(msg.get("player", 0))
			var face: int = int(msg.get("face", 1))
			net_roll_received.emit(p_idx, face)

		"pass":
			var p_idx: int = int(msg.get("player", 0))
			net_pass_received.emit(p_idx)

		"rematch":
			GameState.start_network_match(lobby_players, lobby_pool, local_player_index)
			net_rematch_received.emit()


# =============================================================================
# CALLBACKI NATYWNEGO PLUGINA BLUETOOTH (ANDROID)
# =============================================================================

func _on_bt_permissions_result(granted: bool) -> void:
	bt_permissions_ready.emit(granted)


func _on_bt_device_found(address: String, dev_name: String, is_live: bool) -> void:
	if transport != Transport.BLUETOOTH or role != Role.GUEST:
		return
	var entry := {
		"ip": address,
		"port": 0,
		"host_name": dev_name,
		"players": 1,
		"max_players": 4,
		"pool": 60,
		"is_bt": true,
		"is_live": is_live,
	}
	for i in range(_bt_devices.size()):
		if str(_bt_devices[i].get("ip", "")) == address:
			if is_live and not bool(_bt_devices[i].get("is_live", false)):
				_bt_devices.remove_at(i)
				_bt_devices.insert(0, entry)
				hosts_discovered.emit(_bt_devices.duplicate(true))
			return
	if is_live:
		_bt_devices.insert(0, entry)
	else:
		_bt_devices.append(entry)
	if _bt_devices.size() > 9:
		_bt_devices.resize(9)
	hosts_discovered.emit(_bt_devices.duplicate(true))


func _on_bt_peer_connected(peer_id: int, dev_name: String) -> void:
	if transport != Transport.BLUETOOTH or role != Role.HOST:
		return
	_bt_clients[peer_id] = {
		"peer_id": peer_id,
		"player_index": -1,
		"name": dev_name,
	}


func _on_bt_peer_disconnected(peer_id: int) -> void:
	if transport != Transport.BLUETOOTH:
		return
	if role == Role.HOST:
		if _bt_clients.has(peer_id):
			var c: Dictionary = _bt_clients[peer_id]
			_bt_clients.erase(peer_id)
			var d_idx := int(c.get("player_index", -1))
			if d_idx >= 0:
				if _match_active:
					var d_name := str(c.get("name", "Player"))
					_disconnected_slots.append({"player_index": d_idx, "name": d_name})
					_bt_broadcast_json({"t": "player_paused", "name": d_name})
					player_connection_paused.emit(d_name)
				else:
					_rebuild_host_lobby_from_clients()
					_broadcast_lobby_state()
					lobby_updated.emit(lobby_players.duplicate(true), lobby_pool)
	elif role == Role.GUEST:
		peer_disconnected.emit("host_left")


func _on_bt_connected_to_host(_host_dev_name: String) -> void:
	if transport != Transport.BLUETOOTH or role != Role.GUEST:
		return
	_bt_send_to_host({"t": "hello", "name": _guest_name})


func _on_bt_connection_failed(reason: String) -> void:
	if transport != Transport.BLUETOOTH:
		return
	connection_failed.emit(reason)


func _on_bt_message_received(peer_id: int, json_line: String) -> void:
	if transport != Transport.BLUETOOTH:
		return
	var parsed = JSON.parse_string(json_line)
	if not (parsed is Dictionary):
		return
	if role == Role.HOST:
		if _bt_clients.has(peer_id):
			_handle_host_message(_bt_clients[peer_id], parsed)
	elif role == Role.GUEST:
		_handle_guest_message(parsed)


# =============================================================================
# AKCJE ROZGRYWKI (WSPÓLNE DLA HOSTA I GOŚCIA, WLAN I BLUETOOTH)
# =============================================================================

func request_roll() -> void:
	if role == Role.HOST:
		if not _match_active or GameState.is_game_over() or not _disconnected_slots.is_empty():
			return
		if GameState.current_player_index != 0:
			return
		var face := GameState.roll_random_face()
		_broadcast_all_guests({
			"t": "roll",
			"player": 0,
			"face": face,
		})
		net_roll_received.emit(0, face)
	elif role == Role.GUEST:
		_send_to_host_any({"t": "req_roll"})


func request_pass() -> void:
	if role == Role.HOST:
		if not _match_active or GameState.is_game_over() or not _disconnected_slots.is_empty():
			return
		if GameState.current_player_index != 0 or not GameState.can_pass_now():
			return
		_broadcast_all_guests({
			"t": "pass",
			"player": 0,
		})
		net_pass_received.emit(0)
	elif role == Role.GUEST:
		_send_to_host_any({"t": "req_pass"})


func request_rematch() -> void:
	if role != Role.HOST or not _disconnected_slots.is_empty():
		return
	GameState.start_network_match(lobby_players, lobby_pool, 0)
	_broadcast_all_guests({"t": "rematch"})
	net_rematch_received.emit()


# =============================================================================
# POMOCNIKI JSON (WLAN TCP / ANDROID BLUETOOTH)
# =============================================================================

func _send_to_client_dict(c: Dictionary, data: Dictionary) -> void:
	if transport == Transport.BLUETOOTH:
		_bt_send_to_peer(int(c.get("peer_id", -1)), data)
	else:
		_send_json(c.get("peer", null), data)


func _disconnect_client_dict(c: Dictionary) -> void:
	if transport == Transport.WLAN and c.get("peer", null) != null:
		(c["peer"] as StreamPeerTCP).disconnect_from_host()


func _broadcast_all_guests(data: Dictionary) -> void:
	if transport == Transport.BLUETOOTH:
		_bt_broadcast_json(data)
	else:
		_broadcast_json(data)


func _send_to_host_any(data: Dictionary) -> void:
	if transport == Transport.BLUETOOTH:
		_bt_send_to_host(data)
	else:
		_send_json(_guest_peer, data)


func _send_json(peer: StreamPeerTCP, data: Dictionary) -> void:
	if peer == null or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var raw := (JSON.stringify(data) + "\n").to_utf8_buffer()
	peer.put_data(raw)


func _broadcast_json(data: Dictionary) -> void:
	for c in _clients:
		if int(c["player_index"]) >= 0:
			_send_json(c["peer"], data)


func _bt_send_to_peer(peer_id: int, data: Dictionary) -> void:
	if _bt != null and peer_id >= 0:
		_bt.call("sendToPeer", peer_id, JSON.stringify(data))


func _bt_broadcast_json(data: Dictionary) -> void:
	if _bt != null:
		_bt.call("broadcastToGuests", JSON.stringify(data))


func _bt_send_to_host(data: Dictionary) -> void:
	if _bt != null:
		_bt.call("sendToHost", JSON.stringify(data))
