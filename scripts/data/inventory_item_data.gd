class_name InventoryItemData
extends RefCounted

# Typed definition for an inventory item stack or clothing piece.
# Ownership: created from ItemRegistry or save snapshots; quantity clamped to non-negative.

var item_id: String = ""
var display_name: String = ""
var category: String = ""
var quantity: int = 0
var weight_kg: float = 0.0
var condition: float = 100.0
var metadata: Dictionary = {}


static func from_dict(id_val: String, d: Dictionary) -> InventoryItemData:
	var item := InventoryItemData.new()
	item.item_id = id_val
	item.display_name = String(d.get("name", id_val))
	item.category = String(d.get("category", "misc"))
	item.quantity = maxi(0, int(d.get("qty", 0)))
	item.weight_kg = maxf(0.0, float(d.get("weight", 0.0)))
	item.condition = clampf(float(d.get("condition", 100.0)), 0.0, 100.0)
	item.metadata = (d.get("meta", {}) as Dictionary).duplicate(true)
	return item


func to_dict() -> Dictionary:
	return {
		"id": item_id,
		"name": display_name,
		"category": category,
		"qty": quantity,
		"weight": weight_kg,
		"condition": condition,
		"meta": metadata.duplicate(true),
	}


func total_weight_kg() -> float:
	return weight_kg * float(quantity)


func is_valid() -> bool:
	return item_id != "" and quantity >= 0 and is_finite(weight_kg) and is_finite(condition)
