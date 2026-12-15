class_name BloodBurst
extends GPUParticles3D
## 斬られた所から一度だけ噴き出す血しぶき。出し終えたら消える。

const SCENE := preload("res://scenes/effects/blood_burst.tscn")


## parent の下に出す。direction は噴き出す向き（長さは問わない）
static func spawn(parent: Node, at: Vector3, direction: Vector3, strength := 1.0) -> BloodBurst:
	var burst: BloodBurst = SCENE.instantiate()
	burst.amount = maxi(4, roundi(burst.amount * strength))
	parent.add_child(burst)
	burst.global_position = at
	if direction.length() > 0.001:
		var up := Vector3.UP if absf(direction.normalized().dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
		burst.look_at(at + direction, up)
	burst.emitting = true
	return burst


func _ready() -> void:
	finished.connect(queue_free)
