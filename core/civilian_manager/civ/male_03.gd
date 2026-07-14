extends CivilianCharacterAI

signal damage_taken(damage_amount: float)

@onready var dialogue_label: Label3D = $DialogueLabel

func take_damage(damage_amount: float) -> void:
	if health - damage_amount >= 0:
		die()
	else:
		health -= damage_amount
		damage_taken.emit(damage_amount)
	update_health_label()

func update_health_label() -> void:
	if dialogue_label:
		dialogue_label.text = str(health)
		
func die() -> void:
	queue_free()
