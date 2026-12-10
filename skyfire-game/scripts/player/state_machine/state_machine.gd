class_name StateMachine
extends Node

@export var initial_state: State

var current_state: State
var states: Dictionary = {}

func _ready() -> void:
	# Wait until owner character finishes its _ready setup before entering initial state
	await owner.ready

	for child in get_children():
		if child is State:
			states[StringName(child.name.to_lower())] = child
			child.transitioned.connect(_on_state_transitioned)

	if initial_state != null:
		current_state = initial_state
		current_state.enter()

func handle_input(event: InputEvent) -> void:
	if current_state != null:
		current_state.handle_input(event)

func update(delta: float) -> void:
	if current_state != null:
		current_state.update(delta)

func physics_update(delta: float) -> void:
	if current_state != null:
		current_state.physics_update(delta)

func force_state(target_state_name: StringName, data: Dictionary = {}) -> void:
	var key := StringName(String(target_state_name).to_lower())
	var next_state: State = states.get(key)
	if next_state == null or next_state == current_state:
		return

	if current_state != null:
		current_state.exit()
	current_state = next_state
	current_state.enter(data)

func _on_state_transitioned(from_state: State, to_state_name: StringName, data: Dictionary) -> void:
	if from_state != current_state:
		return
	force_state(to_state_name, data)
