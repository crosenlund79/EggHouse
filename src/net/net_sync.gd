class_name NetSync
extends Node
## Host-authoritative replication for one small diorama and two gardeners.
##
## * Every shared object is registered under a stable id. Static objects
##   (stations, plots, interactables) get ids in construction order, which
##   is identical on host and guest because the world is built
##   deterministically. Dynamic objects (dropped items, droppings, shop
##   eggs) get host-assigned ids and are spawned/despawned by message.
## * Transforms stream unreliably at ~20 Hz, only for objects that moved.
## * Slow state (`net_state()` -> Dictionary) is polled at ~5 Hz and sent
##   reliably only when it changed; the guest applies it via `net_apply()`.
## * One-off effects (sounds, emotes, toasts) are echoed with `fx()`.
## * The guest never changes shared state: it sends requests (`request()`)
##   that the host validates and performs in arrival order, so two
##   gardeners can never take the same item or double a resource.

const FAST_HZ := 20.0
const SLOW_HZ := 5.0

static var instance: NetSync

var main: Node
var session: NetSession

var _nodes := {}            # id -> Node
var _xform_ids: Array[String] = []
var _stateful: Array[String] = []
var _last_xform := {}       # id -> Transform3D last sent
var _last_state := {}       # id -> Dictionary last sent
var _targets := {}          # guest: id -> Transform3D target
var _dynamic := {}          # host: id -> [kind, info]
var _remote_owned := {}     # ids streamed by the guest, not the host
var _fast_t := 0.0
var _slow_t := 0.0
var _dyn_seq := 0
var _static_seq := 0
var _static_open := true


func _init() -> void:
	name = "NetSync"
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if instance == self:
		instance = null


# --- registry -----------------------------------------------------------------
static func reg(node: Node, id: String, stream_transform := false) -> void:
	if instance:
		instance.register(node, id, stream_transform)


## Next id for a statically built object (same order on every machine).
static func static_id(prefix: String) -> String:
	if instance == null or not instance._static_open:
		return ""
	instance._static_seq += 1
	return "%s%d" % [prefix, instance._static_seq]


func close_static() -> void:
	_static_open = false


func register(node: Node, id: String, stream_transform := false) -> void:
	if id == "":
		return
	_nodes[id] = node
	_last_xform.erase(id)
	_last_state.erase(id)
	node.set_meta("net_id", id)
	if stream_transform and not (id in _xform_ids):
		_xform_ids.append(id)
	if node.has_method("net_state") and not (id in _stateful):
		_stateful.append(id)
	if not node.tree_exiting.is_connected(_on_node_exiting):
		node.tree_exiting.connect(_on_node_exiting.bind(node, id))


func _on_node_exiting(node: Node, id: String) -> void:
	# deferred: a reparented node (creature into the balloon) comes straight back
	_check_gone.call_deferred(node, id)


func _check_gone(node: Variant, id: String) -> void:
	if is_instance_valid(node) and (node as Node).is_inside_tree():
		return
	if _nodes.has(id) and is_instance_valid(_nodes[id]) and _nodes[id] != node:
		return
	_nodes.erase(id)
	_xform_ids.erase(id)
	_stateful.erase(id)
	_last_xform.erase(id)
	_last_state.erase(id)
	_targets.erase(id)
	if _dynamic.has(id):
		_dynamic.erase(id)
		if _peer_ready():
			_rx_despawn.rpc(id)


static func id_of(node: Node) -> String:
	if node == null:
		return ""
	if node.has_meta("net_id"):
		return str(node.get_meta("net_id"))
	# dynamic objects own one "Interactable" child: id = owner/child
	var p := node.get_parent()
	if p and p.has_meta("net_id"):
		return "%s/%s" % [p.get_meta("net_id"), node.name]
	return ""


func find(id: String) -> Node:
	if _nodes.has(id):
		var n: Node = _nodes[id]
		return n if is_instance_valid(n) else null
	var slash := id.find("/")
	if slash > 0:
		var owner_node := find(id.substr(0, slash))
		if owner_node:
			return owner_node.get_node_or_null(NodePath(id.substr(slash + 1)))
	return null


## Host: a dynamic object appeared (dropped item, dropping, shop egg ...).
static func spawned(node: Node, kind: String, info: Dictionary) -> void:
	if instance == null or Net.is_client():
		return
	var s := instance
	s._dyn_seq += 1
	var id := "d%d" % s._dyn_seq
	s.register(node, id, node is Node3D)
	s._dynamic[id] = [kind, info]
	if s._peer_ready():
		s._rx_spawn.rpc(id, kind, info)


# --- echo helpers -------------------------------------------------------------
## Host: repeat a cosmetic call (sound, emote, animation) on the guest.
static func fx(node: Node, method: String, args: Array = []) -> void:
	if instance == null or not Net.is_host() or not instance._peer_ready():
		return
	var id := id_of(node)
	if id != "":
		instance._rx_fx.rpc(id, method, args)


## Host: show a line on the guest's screen.
static func toast_remote(text: String, seconds: float, kind := "toast") -> void:
	if instance and Net.is_host() and instance._peer_ready():
		instance._rx_toast.rpc(text, seconds, kind)


## Guest: ask the host to do something on our behalf.
static func request(kind: String, args: Array = []) -> void:
	if instance and Net.is_client() and instance.session and instance.session.connected():
		instance._rq.rpc_id(1, kind, args)


func _peer_ready() -> bool:
	return Net.is_host() and session != null and not session.peers.is_empty()


func mark_remote_owned(id: String) -> void:
	_remote_owned[id] = true


# --- frame loop ---------------------------------------------------------------
func _process(delta: float) -> void:
	if Net.is_client():
		_interpolate(delta)
	if not Net.online():
		return
	_fast_t -= delta
	if _fast_t <= 0.0:
		_fast_t = 1.0 / FAST_HZ
		if main and main.has_method("net_local_player_state"):
			var ps: Array = main.net_local_player_state()
			if not ps.is_empty():
				if Net.is_host() and _peer_ready():
					_rx_player.rpc(ps)
				elif Net.is_client() and session and session.connected():
					_rx_player.rpc_id(1, ps)
		if _peer_ready():
			_send_fast()
	if not _peer_ready():
		return
	_slow_t -= delta
	if _slow_t <= 0.0:
		_slow_t = 1.0 / SLOW_HZ
		_send_slow()


func _send_fast() -> void:
	var pack := []
	for id in _xform_ids:
		if _remote_owned.has(id):
			continue
		var n := _nodes.get(id) as Node3D
		if n == null or not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var t := n.global_transform
		var last: Variant = _last_xform.get(id)
		if last != null:
			var lt: Transform3D = last
			if lt.origin.distance_squared_to(t.origin) < 0.000025 and lt.basis.is_equal_approx(t.basis):
				continue
		_last_xform[id] = t
		pack.append(id)
		pack.append(t.origin)
		pack.append(t.basis.get_rotation_quaternion())
		pack.append(t.basis.get_scale().x)
	if not pack.is_empty():
		_rx_fast.rpc(pack)


func _collect_state(force: bool) -> Dictionary:
	var changes := {}
	for id in _stateful:
		var n: Node = _nodes.get(id)
		if n == null or not is_instance_valid(n):
			continue
		var s: Dictionary = n.call("net_state")
		if force or _last_state.get(id) != s:
			_last_state[id] = s
			changes[id] = s
	return changes


func _send_slow() -> void:
	var changes := _collect_state(false)
	if not changes.is_empty():
		_rx_state.rpc(changes)


## Host: everything a (re)joining guest needs to mirror the world.
func send_full(peer_id: int) -> void:
	var xf := {}
	for id in _xform_ids:
		var n := _nodes.get(id) as Node3D
		if n and is_instance_valid(n) and n.is_inside_tree() and not _remote_owned.has(id):
			xf[id] = [n.global_transform.origin, n.global_transform.basis.get_rotation_quaternion(), n.global_transform.basis.get_scale().x]
			_last_xform[id] = n.global_transform
	_rx_full.rpc_id(peer_id, _dynamic.duplicate(true), _collect_state(true), xf)


# --- guest side ---------------------------------------------------------------
func _interpolate(delta: float) -> void:
	var k := clampf(delta * 14.0, 0.0, 1.0)
	for id: String in _targets.keys():
		var n := _nodes.get(id) as Node3D
		if n == null or not is_instance_valid(n):
			_targets.erase(id)
			continue
		var t: Transform3D = _targets[id]
		var cur := n.global_transform
		if cur.origin.distance_to(t.origin) > 4.0:
			n.global_transform = t
		else:
			n.global_transform = cur.interpolate_with(t, k)


func _set_target(id: String, origin: Vector3, rot: Quaternion, sc: float, snap: bool) -> void:
	var n := _nodes.get(id) as Node3D
	if n == null or not is_instance_valid(n):
		return
	var t := Transform3D(Basis(rot).scaled(Vector3.ONE * sc), origin)
	_targets[id] = t
	if snap:
		n.global_transform = t


func make_puppet(n: Node) -> void:
	if n is RigidBody3D:
		var rb := n as RigidBody3D
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rb.freeze = true
	if n.has_method("net_puppet"):
		n.call("net_puppet")


## Guest: turn statically built shared objects into mirrors of the host's.
func puppet_all_static() -> void:
	for id: String in _nodes:
		var n: Node = _nodes[id]
		if is_instance_valid(n) and not _remote_owned.has(id):
			make_puppet(n)


func _spawn_local(id: String, kind: String, info: Dictionary) -> void:
	if _nodes.has(id) and is_instance_valid(_nodes[id]):
		return
	if main == null or not main.has_method("net_make"):
		return
	var n: Node = main.net_make(kind, info)
	if n == null:
		return
	register(n, id, n is Node3D)
	make_puppet(n)


# --- RPCs ---------------------------------------------------------------------
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rx_fast(pack: Array) -> void:
	var i := 0
	while i + 3 < pack.size():
		_set_target(str(pack[i]), pack[i + 1], pack[i + 2], float(pack[i + 3]), false)
		i += 4


@rpc("authority", "call_remote", "reliable")
func _rx_state(changes: Dictionary) -> void:
	for id: String in changes:
		var n := find(id)
		if n and n.has_method("net_apply"):
			n.call("net_apply", changes[id])


@rpc("authority", "call_remote", "reliable")
func _rx_spawn(id: String, kind: String, info: Dictionary) -> void:
	_spawn_local(id, kind, info)


@rpc("authority", "call_remote", "reliable")
func _rx_despawn(id: String) -> void:
	var n := find(id)
	if n:
		_nodes.erase(id)
		_targets.erase(id)
		n.queue_free()


@rpc("authority", "call_remote", "reliable")
func _rx_full(dyn: Dictionary, states: Dictionary, xf: Dictionary) -> void:
	# drop dynamic objects the host no longer has
	for id: String in _nodes.keys():
		if id.begins_with("d") and id.substr(1).is_valid_int() and not dyn.has(id):
			var n: Node = _nodes[id]
			_nodes.erase(id)
			_targets.erase(id)
			if is_instance_valid(n):
				n.queue_free()
	# lifecycle state first: it creates the egg / creature the rest refers to
	var order: Array = states.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return a == "life" and b != "life")
	for id: String in order:
		var n := find(id)
		if n and n.has_method("net_apply"):
			n.call("net_apply", states[id])
	for id: String in dyn:
		var e: Array = dyn[id]
		_spawn_local(id, str(e[0]), e[1])
	for id: String in xf:
		var v: Array = xf[id]
		_set_target(id, v[0], v[1], float(v[2]), true)
	if main and main.has_method("net_full_received"):
		main.net_full_received()


@rpc("authority", "call_remote", "reliable")
func _rx_fx(id: String, method: String, args: Array) -> void:
	var n := find(id)
	if n and n.has_method(method):
		n.callv(method, args)


@rpc("authority", "call_remote", "reliable")
func _rx_toast(text: String, seconds: float, kind: String) -> void:
	if main and main.has_method("net_toast"):
		main.net_toast(text, seconds, kind)


@rpc("any_peer", "call_remote", "reliable")
func _rq(kind: String, args: Array) -> void:
	if not Net.is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if main and main.has_method("net_request"):
		main.net_request(sender, kind, args)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _rx_player(state: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if Net.is_client() and sender != 1:
		return
	if main and main.has_method("net_remote_player_state"):
		main.net_remote_player_state(state)
