class_name NetSession
extends Node
## LAN session plumbing on top of Godot's ENet multiplayer peer:
## hosting (max one guest), joining by address, automatic reconnection for
## a guest, and a tiny UDP broadcast beacon so guests can find hosts on
## the local network without typing an address.

signal status_changed(text: String)
signal peer_joined(id: int)
signal peer_left(id: int)
signal joined
signal join_failed(reason: String)
signal gave_up

const BEACON_INTERVAL := 1.0
const RECONNECT_EVERY := 3.0
const RECONNECT_FOR := 90.0

var host_name := "EggHouse"
var status := ""
var peers: Array[int] = []
## Hosts heard on the network: address -> {name, players, seen}.
var found := {}

var _beacon: PacketPeerUDP
var _beacon_t := 0.0
var _listener: PacketPeerUDP
var _reconnecting := false
var _reconnect_t := 0.0
var _reconnect_left := 0.0
var _address := ""
var _ever_connected := false


func _ready() -> void:
	name = "NetSession"
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)
	var hn := OS.get_environment("COMPUTERNAME")
	if hn == "":
		hn = OS.get_environment("HOSTNAME")
	if hn != "":
		host_name = hn


func _exit_tree() -> void:
	stop_listening()
	_stop_beacon()


# --- hosting ------------------------------------------------------------------
func host(port := Net.PORT) -> Error:
	stop()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 1)
	if err != OK:
		_set_status("Could not host (port %d busy?)" % port)
		return err
	multiplayer.multiplayer_peer = peer
	Net.mode = Net.Mode.HOST
	_start_beacon()
	_set_status("Hosting — 1/2")
	return OK


# --- joining ------------------------------------------------------------------
func join(address: String, port := Net.PORT) -> Error:
	_address = address
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		_set_status("Could not reach %s" % address)
		join_failed.emit("Could not reach %s." % address)
		return err
	multiplayer.multiplayer_peer = peer
	Net.mode = Net.Mode.CLIENT
	_set_status("Connecting to %s…" % address)
	return OK


func stop() -> void:
	_reconnecting = false
	_stop_beacon()
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peers.clear()
	Net.mode = Net.Mode.OFFLINE
	_set_status("")


func connected() -> bool:
	if Net.is_host():
		return not peers.is_empty()
	if Net.is_client():
		return multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and not _reconnecting
	return false


# --- callbacks ----------------------------------------------------------------
func _on_peer_connected(id: int) -> void:
	if not Net.is_host():
		return
	if not peers.is_empty():
		# only one guest: politely refuse a third gardener
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	peers.append(id)
	_set_status("Hosting — 2/2")
	peer_joined.emit(id)


func _on_peer_disconnected(id: int) -> void:
	if Net.is_host() and id in peers:
		peers.erase(id)
		_set_status("Hosting — 1/2")
		peer_left.emit(id)


func _on_connected() -> void:
	_reconnecting = false
	_ever_connected = true
	_set_status("Connected to %s" % _address)
	joined.emit()


func _on_failed() -> void:
	if _reconnecting:
		return
	_set_status("Could not connect to %s" % _address)
	join_failed.emit("No EggHouse host answered at %s." % _address)


func _on_server_lost() -> void:
	if not Net.is_client():
		return
	_reconnecting = true
	_reconnect_left = RECONNECT_FOR
	_reconnect_t = 0.5
	_set_status("Reconnecting…")


func _process(delta: float) -> void:
	if _beacon:
		_beacon_t -= delta
		if _beacon_t <= 0.0:
			_beacon_t = BEACON_INTERVAL
			_send_beacon()
	if _listener:
		_poll_listener()
	if _reconnecting:
		_reconnect_left -= delta
		_reconnect_t -= delta
		if _reconnect_left <= 0.0:
			_reconnecting = false
			_set_status("Host lost")
			gave_up.emit()
		elif _reconnect_t <= 0.0:
			_reconnect_t = RECONNECT_EVERY
			var peer := ENetMultiplayerPeer.new()
			if peer.create_client(_address, Net.PORT) == OK:
				multiplayer.multiplayer_peer = peer


func _set_status(t: String) -> void:
	status = t
	status_changed.emit(t)


# --- discovery ----------------------------------------------------------------
func _start_beacon() -> void:
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", Net.DISCOVERY_PORT)
	_beacon_t = 0.0


func _stop_beacon() -> void:
	if _beacon:
		_beacon.close()
	_beacon = null


func _send_beacon() -> void:
	var msg := JSON.stringify({"game": Net.GAME_TAG, "name": host_name, "players": 1 + peers.size(), "port": Net.PORT})
	_beacon.put_packet(msg.to_utf8_buffer())
	# also answer on loopback so a second copy on this computer finds us
	_beacon.set_dest_address("127.0.0.1", Net.DISCOVERY_PORT)
	_beacon.put_packet(msg.to_utf8_buffer())
	_beacon.set_dest_address("255.255.255.255", Net.DISCOVERY_PORT)


func start_listening() -> bool:
	stop_listening()
	_listener = PacketPeerUDP.new()
	if _listener.bind(Net.DISCOVERY_PORT) != OK:
		_listener = null
		return false
	return true


func stop_listening() -> void:
	if _listener:
		_listener.close()
	_listener = null


func _poll_listener() -> void:
	while _listener.get_available_packet_count() > 0:
		var pkt := _listener.get_packet()
		var ip := _listener.get_packet_ip()
		var data: Variant = JSON.parse_string(pkt.get_string_from_utf8())
		if data is Dictionary and (data as Dictionary).get("game", "") == Net.GAME_TAG:
			var d := data as Dictionary
			found[ip] = {"name": str(d.get("name", ip)), "players": int(d.get("players", 1)), "seen": Time.get_ticks_msec()}
	for ip: String in found.keys():
		if Time.get_ticks_msec() - int(found[ip]["seen"]) > 4000:
			found.erase(ip)
