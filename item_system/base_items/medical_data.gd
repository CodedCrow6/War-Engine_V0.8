## res://player/inventory/medical_data.gd
## ItemData subclass for healing consumables (IFAK and Full Medkit).
class_name MedicalData
extends ItemData

enum HealType { IFAK, FULL_MEDKIT }

@export var heal_type: HealType = HealType.IFAK

## Flat HP restored when this item is used.
@export var heal_amount: float = 40.0

## Seconds the use animation takes before healing applies.
## Tie this into VitalsManager.apply_heal() after the channel completes.
@export var use_time: float = 4.0

## Remaining uses. Each call to consume() decrements this.
@export var charges: int = 1

func _init() -> void:
	item_type = ItemType.MEDICAL

## Returns true if this item still has uses left.
func has_charges() -> bool:
	return charges > 0

## Consume one charge. Call this after VitalsManager confirms the heal applied.
func consume() -> void:
	charges = max(0, charges - 1)
