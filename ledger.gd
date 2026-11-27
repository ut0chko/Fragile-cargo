extends RefCounted

const Catalog = preload("res://catalog.gd")
const SLOT = "user://workshop-slot.json"

static func new_game() -> Dictionary:
	return {"day": 1, "balance": 150, "debt": 0, "owned": {}, "parcels": 0, "days": 0,
		"items": 0, "earned": 0, "damaged": 0, "claims": 0, "stage": "start", "gross": 0, "timestamp": "",
		"completed": [], "failed": [], "claim_order": ""}

static func credit(state: Dictionary, amount: int) -> void:
	var repayment := mini(int(state.debt), amount)
	state.debt = int(state.debt) - repayment
	state.balance = int(state.balance) + amount - repayment

static func charge(state: Dictionary, amount: int) -> void:
	var cash := mini(int(state.balance), amount)
	state.balance = int(state.balance) - cash
	state.debt = int(state.debt) + amount - cash

static func read(path: String = SLOT) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		return {}
	var defaults := new_game()
	for key in defaults:
		if not data.has(key):
			if key not in ["completed", "failed", "claim_order"]:
				return {}
			data[key] = defaults[key]
		match typeof(defaults[key]):
			TYPE_INT:
				if typeof(data[key]) not in [TYPE_INT, TYPE_FLOAT] or data[key] < 0 or int(data[key]) != data[key]:
					return {}
			TYPE_STRING:
				if not data[key] is String:
					return {}
			TYPE_DICTIONARY:
				if not data[key] is Dictionary:
					return {}
			TYPE_ARRAY:
				if not data[key] is Array:
					return {}
	if int(data.day) < 1 or int(data.day) > Catalog.DAYS.size() or data.stage not in ["start", "closed", "claim"]:
		return {}
	var day_index := int(data.day) - 1
	var valid_orders: Array = Catalog.DAYS[day_index].map(func(entry): return entry[0])
	var quota: int = Catalog.QUOTAS[day_index]
	# Old settled days only closed after reaching the quota of successful orders.
	if data.stage == "closed" and data.completed.is_empty() and data.failed.is_empty():
		data.completed = valid_orders.slice(0, quota)
	var processed: Array = data.completed + data.failed
	if processed.size() > quota or (data.stage != "closed" and processed.size() >= quota):
		return {}
	var distinct := {}
	for title in processed:
		if (title not in valid_orders and title != "") or distinct.has(title):
			return {}
		distinct[title] = true
	if not data.claim_order.is_empty() and (data.claim_order not in valid_orders or distinct.has(data.claim_order)):
		return {}
	if data.stage == "claim":
		if not data.get("pending") is Array or data.pending.is_empty() or not data.get("reason") is String:
			return {}
		for key in data.pending:
			if not Catalog.GOODS.has(key):
				return {}
	for key in data.owned:
		var count: Variant = data.owned[key]
		if not Catalog.SHOP.has(key) or typeof(count) not in [TYPE_INT, TYPE_FLOAT] or count < 0 or int(count) != count:
			return {}
	return data

static func write(state: Dictionary, path: String = SLOT) -> bool:
	var snapshot := state.duplicate(true)
	snapshot.timestamp = Time.get_datetime_string_from_system(false, true)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(snapshot))
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)) == OK
