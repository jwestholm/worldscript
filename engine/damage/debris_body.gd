extends RigidBody3D
## En kropp i rörelse (ADR 0007): en bit av något som gått sönder, eller ett helt föremål
## som knuffats, lossnat eller tappat sitt stöd. Märker när den slår i något och säger
## till breakables (som avgör om den går sönder igen) och när den har lagt sig.

var owner_b: Node = null      # engine/damage/breakables.gd
var info: Dictionary = {}     # {entity, piece (soppa), material, depth, ...}
var age := 0.0
var _prev_v := Vector3.ZERO
var _cool := 0.0


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = true
	sleeping_state_changed.connect(_on_sleep)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var v := state.linear_velocity
	if state.get_contact_count() > 0 and _cool <= 0.0:
		var dv := (_prev_v - v).length()
		if dv > 0.7:
			var at := state.get_contact_collider_position(0)
			var other := state.get_contact_collider_object(0)
			_cool = 0.1
			if owner_b != null:
				owner_b.call_deferred("landed", self, dv, at, other.get_instance_id() if other != null else 0)
	_prev_v = v


func _physics_process(delta: float) -> void:
	_cool -= delta
	age += delta
	# saker som aldrig riktigt somnar (gungar i en hylla) får lägga sig efter en stund
	if age > 14.0 and not sleeping and linear_velocity.length() < 0.15 and info.get("joint") == null:
		sleeping = true


func _on_sleep() -> void:
	if sleeping and owner_b != null:
		owner_b.call_deferred("settled", self)
