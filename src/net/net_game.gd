class_name NetGame
extends Node
## Glue between the network layer and this game: creates the second
## gardener when a guest joins, performs the guest's requests on the host
## (validated, one at a time), builds mirrors of dynamic objects on the
## guest and routes messages to the right screen. Single-player never
## touches any of this beyond creating the node.

const L := preload("res://src/world/layout.gd")
const GUEST_SLOT := 1

var main: Node
var session: NetSession
var sync: NetSync


func setup(m: Node) -> void:
	main = m
	name = "NetGame"
	process_mode = Node.PROCESS_MODE_ALWAYS
	sync = NetSync.new()
	sync.main = self
	m.add_child(sync)
	session = NetSession.new()
	m.add_child(session)
	sync.session = session
	session.peer_joined.connect(_on_peer_joined)
	session.peer_left.connect(_on_peer_left)
	session.joined.connect(_on_joined)
	session.join_failed.connect(_on_join_failed)
	session.gave_up.connect(_on_gave_up)


func local_slot() -> int:
	return GUEST_SLOT if Net.is_client() else 0


# --- hosting / leaving ------------------------------------------------------------
func start_hosting() -> bool:
	if Net.is_client():
		return false
	if session.host() != OK:
		main.notify("Could not open the homestead to the network (port %d in use?)." % Net.PORT, 5.0)
		return false
	main.notify("Your homestead is open on the local network. Waiting for a second gardener…", 5.0)
	return true


func stop_hosting() -> void:
	if not Net.is_host():
		return
	for id in session.peers.duplicate():
		_on_peer_left(id)
	session.stop()
	main.notify("Back to a quiet, single-gardener homestead.", 3.0)


## Guest or offline -> reload the scene in the new mode.
static func reload_as(tree: SceneTree, new_mode: Net.Mode, address := "", msg := "") -> void:
	if tree.root.has_node("Main/NetSession"):
		(tree.root.get_node("Main/NetSession") as NetSession).stop()
	Net.mode = new_mode
	Net.join_address = address
	Net.pending_message = msg
	tree.paused = false
	tree.reload_current_scene()


func leave() -> void:
	NetGame.reload_as(get_tree(), Net.Mode.OFFLINE, "", "You left the shared homestead and are back on your own.")


# --- host: the guest's gardener -------------------------------------------------
func _on_peer_joined(peer_id: int) -> void:
	var p := remote_player()
	if p == null:
		p = Player.new()
		p.setup(main.resolver, GUEST_SLOT)
		var at := FallRecovery.safe_spot(Vector3(L.PLAYER_START.x + 1.2, 0, L.PLAYER_START.z + 0.8), main.players)
		p.position = at + Vector3(0, 0.05, 0)
		main.add_child(p)
		p.make_puppet()
		p.egg = main.egg
		main.players.append(p)
		NetSync.reg(p, "p%d" % GUEST_SLOT)
		sync.mark_remote_owned("p%d" % GUEST_SLOT)
		main.fader.focus_nodes.append(p)
	sync.send_full(peer_id)
	main.notify("A second gardener arrived! Everything here is shared now.", 4.0)


func _on_peer_left(_peer_id: int) -> void:
	var p := remote_player()
	if p == null:
		return
	if not p.held.is_empty():
		# whatever they were carrying stays on the homestead
		Pickup.spawn(main.homestead.items_root(), p.held, p.global_position + Vector3(0, 0.4, 0), main.resolver, p.held.get("home", p.global_position))
	main.players.erase(p)
	main.fader.focus_nodes.erase(p)
	p.queue_free()
	main.notify("The other gardener went home. Their visit is safely part of this homestead.", 4.0)


func remote_player() -> Player:
	for p: Player in main.players:
		if p.puppet:
			return p
	return null


# --- guest ---------------------------------------------------------------------
func _on_joined() -> void:
	main.notify("Connected! Waiting for the homestead…", 2.5)


func net_full_received() -> void:
	main.on_net_synced()


func _on_join_failed(reason: String) -> void:
	NetGame.reload_as(get_tree(), Net.Mode.OFFLINE, "", reason + " You're back on your own homestead.")


func _on_gave_up() -> void:
	NetGame.reload_as(get_tree(), Net.Mode.OFFLINE, "", "Lost the connection to the host. You're back on your own homestead.")


# --- NetSync callbacks ------------------------------------------------------------
func net_local_player_state() -> Array:
	var p: Player = main.player
	if p == null or not is_instance_valid(p):
		return []
	return p.net_fast()


func net_remote_player_state(s: Array) -> void:
	if s.size() < 7:
		return
	var slot := int(s[0])
	if Net.is_host() and slot != GUEST_SLOT:
		return
	for p: Player in main.players:
		if p.puppet and p.player_id == slot:
			p.net_fast_apply(s)


func net_toast(text: String, seconds: float, kind: String) -> void:
	if kind == "hint":
		main.hud.hint(text, seconds)
	else:
		main.hud.toast(text, seconds)


## Guest: build a mirror of a dynamic object the host announced.
func net_make(kind: String, info: Dictionary) -> Node:
	match kind:
		"pickup":
			return Pickup.spawn(main.homestead.items_root(), info.get("item", {}), info.get("pos", Vector3.ZERO), main.resolver, info.get("home", Vector3.INF))
		"dropping":
			var d := Dropping.new()
			d.position = info.get("pos", Vector3.ZERO)
			d.rotation.y = float(info.get("rot", 0.0))
			main.homestead.add_child(d)
			d.build(float(info.get("size", 1.0)), bool(info.get("potty", false)))
			return d
	if main.has_method("net_make_extra"):
		return main.net_make_extra(kind, info)
	return null


## Host: perform a guest's request as their gardener. Requests are handled
## strictly one after another, so the same item can't be taken twice.
func net_request(_peer: int, kind: String, args: Array) -> void:
	var p := remote_player()
	if p == null:
		return
	Net.actor = p
	match kind:
		"interact":
			var it := sync.find(str(args[0]) if args.size() > 0 else "") as Interactable
			if it and not p.busy():
				var to := it.global_position - p.global_position
				to.y = 0.0
				var a := it.get_action(p)
				if to.length() <= it.radius + 1.2 and a != "" and not a.begins_with("("):
					p.face_towards(it.global_position)
					it.use(p)
		"drop":
			main.drop_for(p)
		"listen":
			main.pet_or_listen(p)
		"cmd":
			if args.size() > 0:
				main.command_for(p, str(args[0]))
		"recall":
			main.recall_for(p, args[0] if args.size() > 0 else Vector3.FORWARD)
		"fell":
			main.life.on_remote_fall()
		_:
			if main.has_method("net_request_extra"):
				main.net_request_extra(p, kind, args)
	Net.actor = null
