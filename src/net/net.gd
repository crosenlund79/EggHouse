class_name Net
extends RefCounted
## Network role of this game instance. Offline (single-player) and Host
## simulate the world; a Client only mirrors the host's state and sends
## requests. Gameplay scripts ask `Net.simulates()` before changing shared
## state, so single-player needs no network code at all.

enum Mode { OFFLINE, HOST, CLIENT }

const PORT := 47810
const DISCOVERY_PORT := 47811
const GAME_TAG := "EggHouse-M3"

static var mode := Mode.OFFLINE
## Address to connect to after the scene reloads in client mode.
static var join_address := ""
## The gardener whose request is being handled right now (routes feedback
## to the right screen). null = world event, shown to everyone.
static var actor: Node = null
## A message to show after the scene reloads (e.g. "lost the host").
static var pending_message := ""
## A command-line --join was already acted on (avoid a reload loop).
static var cli_join_done := false


static func is_client() -> bool:
	return mode == Mode.CLIENT


static func is_host() -> bool:
	return mode == Mode.HOST


static func online() -> bool:
	return mode != Mode.OFFLINE


## True where shared state may be changed (offline or host).
static func simulates() -> bool:
	return mode != Mode.CLIENT


## Round floats so unchanged state compares equal and packets stay small.
static func q(v: float, step := 0.01) -> float:
	return snappedf(v, step)
