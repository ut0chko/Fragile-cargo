extends Control

const Catalog = preload("res://catalog.gd")
const Ledger = preload("res://ledger.gd")
const Workspace3D = preload("res://workspace_3d.gd")
const INK = Color("352a25")
const BELT = Rect2(956, 105, 206, 584)
const CUT_SHEET = Rect2(435, 270, 410, 245)
var save_path := Ledger.SLOT
var state: Dictionary = {}
var order: Array = []
var pieces: Array[Dictionary] = []
var held: Dictionary = {}
var selected: Dictionary = {}
var held_start := Rect2()
var held_rotation := false
var grab_offset := Vector2.ZERO
var time_left := 0.0
var phase := "menu"
var notice := ""
var shipment := Rect2()
var paper_cut := false
var overlay: Control
var dialog: VBoxContainer
var hud: Label
var order_text: Label
var status_text: Label
var phone_button: Button
var rotate_button: Button
var phone: PanelContainer
var phone_open := false
var phone_tween: Tween
var receipt_tween: Tween
var phone_content: VBoxContainer
var active_app := "orders"
var current_window := ""
var claims: Array = []
var claim_reason := ""
var claim_selection: Dictionary = {}
var cuts: Array[float] = []
var cut_start := Vector2.INF
var cut_hint: Label
var music: AudioStreamPlayer
var effects: AudioStreamPlayer
var music_volume := 0.38
var sound_volume := 0.55
var save_warning := ""
var world_view: SubViewport
var workbench: Node3D

func _ready() -> void:
	world_view = SubViewport.new()
	world_view.size = Vector2i(1280, 800)
	world_view.own_world_3d = true
	world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_view.msaa_3d = Viewport.MSAA_2X
	add_child(world_view)
	workbench = Workspace3D.new()
	world_view.add_child(workbench)
	build_interface()
	start_audio()
	menu()

func style(color: Color, padding: int = 12) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.set_corner_radius_all(12)
	result.content_margin_left = padding
	result.content_margin_right = padding
	result.content_margin_top = 8
	result.content_margin_bottom = 8
	return result

func label(parent: Node, copy: String, font_size: int = 17) -> Label:
	var node := Label.new()
	node.text = copy
	node.add_theme_color_override("font_color", INK)
	node.add_theme_font_size_override("font_size", font_size)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(node)
	return node

func action(parent: Node, copy: String, handler: Callable, enabled := true) -> Button:
	var node := Button.new()
	node.text = copy
	node.disabled = not enabled
	node.custom_minimum_size.y = 36
	node.add_theme_font_size_override("font_size", 16)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		node.add_theme_color_override(key, INK)
	node.add_theme_color_override("font_disabled_color", Color("7b6d62"))
	node.add_theme_stylebox_override("normal", style(Color("d6e3cd")))
	node.add_theme_stylebox_override("hover", style(Color("e5efdc")))
	node.add_theme_stylebox_override("pressed", style(Color("aac5a8")))
	node.add_theme_stylebox_override("disabled", style(Color("e6d7c3")))
	node.pressed.connect(handler)
	parent.add_child(node)
	return node

func place(node: Control, pos: Vector2, dimensions: Vector2) -> void:
	node.position = pos
	node.size = dimensions

func build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	hud = label(ui, "", 23)
	place(hud, Vector2(34, 24), Vector2(1010, 42))
	action(ui, "Настройки  ⚙", settings).position = Vector2(1100, 19)
	order_text = label(ui, "", 15)
	place(order_text, Vector2(37, 112), Vector2(239, 190))
	status_text = label(ui, "", 16)
	place(status_text, Vector2(35, 713), Vector2(780, 68))
	rotate_button = action(ui, "Повернуть  R", rotate_item)
	rotate_button.position = Vector2(727, 571)
	phone = PanelContainer.new()
	phone.add_theme_stylebox_override("panel", style(Color("f6e9d4"), 16))
	place(phone, Vector2(828, 752), Vector2(418, 630))
	ui.add_child(phone)
	var phone_stack := VBoxContainer.new()
	phone.add_child(phone_stack)
	phone_button = action(phone_stack, "Телефон  ·  Tab  ↑", toggle_phone)
	var apps := HBoxContainer.new()
	phone_stack.add_child(apps)
	for key in ["orders", "stats", "shop"]:
		action(apps, {"orders": "Заказы", "stats": "Статистика", "shop": "Магазин"}[key], show_app.bind(key))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	phone_stack.add_child(scroll)
	phone_content = VBoxContainer.new()
	phone_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(phone_content)
	overlay = Control.new()
	place(overlay, Vector2.ZERO, Vector2(1280, 800))
	ui.add_child(overlay)

func clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func hide_window() -> void:
	if is_instance_valid(receipt_tween):
		receipt_tween.kill()
	current_window = ""
	overlay.hide()

func window(title: String, body: String, id: String, receipt := false) -> void:
	cancel_drag()
	if is_instance_valid(receipt_tween):
		receipt_tween.kill()
	current_window = id
	clear_children(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.15, 0.10, 0.09, 0.56)
	dim.size = overlay.size
	overlay.add_child(dim)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 660
	panel.add_theme_stylebox_override("panel", style(Color("fff0d8"), 22))
	center.add_child(panel)
	dialog = VBoxContainer.new()
	dialog.add_theme_constant_override("separation", 8)
	panel.add_child(dialog)
	label(dialog, title, 29)
	if not body.is_empty():
		var description := label(dialog, body)
		description.custom_minimum_size.x = 616
	overlay.show()
	if receipt:
		panel.modulate.a = 0.25
		receipt_tween = create_tween()
		receipt_tween.tween_property(panel, "modulate:a", 1.0, 0.22)

func persist() -> void:
	save_warning = "" if Ledger.write(state, save_path) else "Не удалось записать сохранение."

func menu() -> void:
	phase = "menu"
	set_phone(false)
	var slot := Ledger.read(save_path)
	window("Хрупкий груз", "Почтовая мастерская\n\n" + ("Единственный слот: день %d." % int(slot.day) if not slot.is_empty() else "Доступных сохранений пока нет."), "menu")
	action(dialog, "Продолжить", load_game.bind(slot), not slot.is_empty())
	action(dialog, "Новая игра", confirm_new)
	action(dialog, "Загрузить", list_save.bind(slot), not slot.is_empty())
	action(dialog, "Выйти", get_tree().quit)

func list_save(slot: Dictionary) -> void:
	window("Загрузить игру", "Один слот · День %d\nСохранено %s" % [int(slot.day), slot.timestamp], "load")
	action(dialog, "Загрузить этот слот", load_game.bind(slot))
	action(dialog, "Назад", menu)

func confirm_new() -> void:
	if Ledger.read(save_path).is_empty():
		new_game()
		return
	window("Начать заново?", "Новая игра заменит сохранение в единственном слоте.", "new")
	action(dialog, "Заменить сохранение", new_game)
	action(dialog, "Назад", menu)

func new_game() -> void:
	state = Ledger.new_game()
	persist()
	start_day()

func load_game(slot: Dictionary) -> void:
	if slot.is_empty():
		return
	state = slot.duplicate(true)
	if state.stage == "closed":
		phase = "closed"
		order.clear()
		pieces.clear()
		show_day_end()
	else:
		if state.stage == "claim":
			cancel_drag()
			pieces.clear()
			order = []
			claims = state.pending.duplicate()
			claim_reason = state.reason
			claim_selection = {}
			phase = "claim"
			set_phone(false)
			open_claim(true)
		else:
			start_day()

func start_day() -> void:
	order = []
	pieces.clear()
	phase = "choice"
	set_phone(false)
	hide_window()
	if int(state.day) == 1:
		accept(Catalog.DAYS[0][0])
	else:
		notice = "День начался. Выберите заказ в телефоне."
		show_app("orders")
		set_phone(true)

func accept(entry: Array) -> void:
	if phase != "choice" or order_resolved(entry[0]):
		return
	order = entry.duplicate(true)
	phase = "pack"
	time_left = float(order[2])
	pieces.clear()
	selected = {}
	paper_cut = false
	for i in range(order[1].size()):
		var key: String = order[1][i]
		var data: Array = Catalog.GOODS[key]
		add_piece(key, Vector2(25 + (i % 2) * 129, 336 + floori(i / 2.0) * 148), Vector2(data[2], data[3]), "cargo")
	add_materials("paper", 6)
	for id in ["extra", "bubble", "divider", "tape", "mat"]:
		if owns(id):
			add_materials(id, {"extra": 3, "bubble": 2, "divider": 2, "tape": 1, "mat": 1}[id])
	if owns("scissors"):
		add_piece("a4", Vector2(840, 616), Vector2(42, 65), "tool")
		add_piece("scissors", Vector2(886, 618), Vector2(64, 61), "tool")
	notice = "Перетащите вещи в коробку. Подвиньте бумагу вплотную к хрупким вещам."
	hide_window()
	set_phone(false)

func order_resolved(title: String) -> bool:
	return title in state.completed or title in state.failed

func attempts() -> int:
	return state.completed.size() + state.failed.size()

func owns(id: String) -> bool:
	return int(state.owned.get(id, 0)) > 0

func add_piece(id: String, pos: Vector2, dimensions: Vector2, role: String) -> void:
	var rect := Rect2(pos, dimensions)
	pieces.append({"kind": id, "rect": rect, "home": rect, "role": role, "turned": false, "inside": false})

func add_materials(id: String, count: int) -> void:
	var index := 0
	for piece in pieces:
		index += int(piece.role == "pad")
	var dimensions: Vector2 = {"bubble": Vector2(126, 121), "mat": Vector2(129, 134), "divider": Vector2(24, 110), "tape": Vector2(82, 24)}.get(id, Vector2(29, 64))
	for i in range(count):
		var cell := index + i
		var home := Vector2(298 + (cell % 12) * 43, 617 + floori(cell / 12.0) * 41)
		add_piece(id, home, Vector2(35, 33), "pad")
		pieces.back().working_size = dimensions

func box_area() -> Rect2:
	return Rect2(319, 215, 565 if owns("large") else 499, 314)

func _process(delta: float) -> void:
	if phase == "pack" and not phone_open and current_window.is_empty():
		time_left = maxf(0.0, time_left - delta)
		if time_left <= 0:
			fail("Время вышло. Эти вещи остались в мастерской.", order[1])
	if not state.is_empty():
		var quota: int = Catalog.QUOTAS[int(state.day) - 1]
		hud.text = "День %d / 3    ·    Попытки %d / %d    ·    %d монет    ·    Долг %d    %s" % [
			int(state.day), attempts(), quota, int(state.balance), int(state.debt),
			"    ·    %02d:%02d" % [floori(ceil(time_left) / 60.0), int(ceil(time_left)) % 60] if phase == "pack" else ""]
	order_text.text = order_summary(order) if phase == "pack" else ""
	status_text.text = (save_warning + " " + notice).strip_edges()
	rotate_button.disabled = selected.is_empty() or phase != "pack" or selected.role == "tool" or phone_open or not current_window.is_empty()
	var area := Rect2(319, 215, 499, 314) if state.is_empty() else box_area()
	workbench.sync(area, pieces, held, shipment, phase == "pack")
	queue_redraw()

func order_summary(entry: Array) -> String:
	var total := Catalog.value(entry[1])
	var rows: Array[String] = []
	for key in entry[1]:
		rows.append("%s · %d" % [Catalog.GOODS[key][0], Catalog.GOODS[key][1]])
	return "%s\n%s\nГруз %d · Оплата %d\n%d сек. · %s" % [entry[0], "\n".join(rows), total, total / 2, entry[2],
		"Сложный · 2 прокладки или покрытие" if entry[3] else "Обычный · 1 прокладка на вещь"]

func layered(piece: Dictionary) -> bool:
	return piece.kind in ["bubble", "mat", "tape"]

func valid_at(piece: Dictionary, rect: Rect2) -> bool:
	if piece.role == "tool" or not box_area().encloses(rect):
		return false
	for other in pieces:
		if is_same(other, piece) or not other.inside:
			continue
		if not layered(other) and not layered(piece) and rect.intersects(other.rect):
			return false
		if layered(piece) and layered(other) and rect.intersects(other.rect):
			return false
	return true

func uncovered() -> Array:
	var result: Array = []
	for piece in pieces:
		if piece.role != "cargo" or not piece.inside:
			continue
		var strength := 0
		for pad in pieces:
			if pad.role != "pad" or not pad.inside:
				continue
			var pad_rect: Rect2 = pad.rect
			var cargo_rect: Rect2 = piece.rect
			if layered(pad):
				if pad_rect.has_point(cargo_rect.get_center()):
					strength += 1 if pad.kind == "tape" else 2
			elif pad_rect.intersects(cargo_rect.grow(23)):
				strength += 2 if pad.kind == "divider" else 1
		if strength < (2 if order[3] else 1):
			result.append(piece)
	return result

func missing() -> Array:
	return pieces.filter(func(piece): return piece.role == "cargo" and not piece.inside)

func names(entries: Array) -> String:
	var result: Array[String] = []
	for piece in entries:
		result.append(Catalog.GOODS[piece.kind][0])
	return ", ".join(result)

func cancel_drag() -> void:
	if not held.is_empty():
		held.rect = held_start
		held.turned = held_rotation
		held = {}
	shipment = Rect2()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				close_or_pause()
				get_viewport().set_input_as_handled()
			KEY_TAB:
				toggle_phone()
				get_viewport().set_input_as_handled()
			KEY_R:
				if not phone_open and current_window.is_empty():
					rotate_item()
					get_viewport().set_input_as_handled()
	if current_window == "cut":
		handle_cut(event)
		return
	if phone_open or not current_window.is_empty() or phase != "pack":
		return
	if event is InputEventMouseMotion:
		if not held.is_empty():
			held.rect.position = event.position - grab_offset
		elif shipment.has_area():
			shipment.position = event.position - grab_offset
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if not held.is_empty():
			drop_piece(event.position)
		elif shipment.has_area():
			shipment = Rect2()
			if BELT.has_point(event.position):
				send()

func _unhandled_input(event: InputEvent) -> void:
	if phase != "pack" or phone_open or not current_window.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for i in range(pieces.size() - 1, -1, -1):
			var piece := pieces[i]
			if piece.rect.has_point(event.position) and not (piece.role == "tool" and piece.kind == "a4"):
				held = piece
				selected = piece
				held_start = piece.rect
				held_rotation = piece.turned
				grab_offset = event.position - held_start.position
				if piece.role == "pad" and not piece.inside:
					grab_offset = piece.working_size / 2.0
					piece.rect = Rect2(event.position - grab_offset, piece.working_size)
				return
		if shipping_handle().has_point(event.position):
			shipment = box_area()
			grab_offset = event.position - shipment.position

func drop_piece(at: Vector2) -> void:
	var piece := held
	held = {}
	if piece.kind == "scissors":
		piece.rect = piece.home
		for sheet in pieces:
			if sheet.kind == "a4" and sheet.rect.has_point(at) and not paper_cut:
				open_cut()
				break
		return
	if valid_at(piece, piece.rect):
		piece.inside = true
		tone(470)
	elif not box_area().grow(14).intersects(piece.rect) and not BELT.has_point(at):
		piece.rect = piece.home
		piece.turned = false
		piece.inside = false
	else:
		piece.rect = held_start
		piece.turned = held_rotation
		notice = "Здесь предмет пересекает край коробки или другую вещь."
	var need := uncovered()
	if not need.is_empty():
		notice = "Добавьте защиту: " + names(need)
	elif missing().is_empty():
		notice = "Груз защищён. Перетащите коробку за нижний край на конвейер."

func rotate_item() -> void:
	if phase != "pack" or selected.is_empty() or selected.role == "tool":
		return
	var before: Rect2 = selected.rect
	if held.is_empty() and not selected.inside and selected.role == "pad":
		selected.working_size = Vector2(selected.working_size.y, selected.working_size.x)
		return
	var after := Rect2(before.get_center() - Vector2(before.size.y, before.size.x) / 2.0, Vector2(before.size.y, before.size.x))
	if held.is_empty() and selected.inside and not valid_at(selected, after):
		notice = "Для поворота здесь мало места."
		return
	selected.rect = after
	selected.turned = not selected.turned
	if not held.is_empty():
		grab_offset += before.position - after.position

func shipping_handle() -> Rect2:
	var area := box_area()
	return Rect2(area.position.x, area.end.y, area.size.x, 37)

func send() -> void:
	var needed := missing()
	if not needed.is_empty():
		notice = "В коробке не хватает: " + names(needed)
		return
	var exposed := uncovered()
	phase = "shipping"
	shipment = Rect2(968, 493, 181, 140)
	var tween := create_tween()
	tween.tween_property(self, "shipment:position:y", -170.0, 0.72)
	await tween.finished
	shipment = Rect2()
	for id in ["extra", "bubble", "divider"]:
		if pieces.any(func(piece): return piece.kind == id and piece.inside):
			state.owned[id] = int(state.owned[id]) - 1
	if not exposed.is_empty():
		fail("При перевозке повредились вещи с недостаточной защитой.", exposed.map(func(piece): return piece.kind))
		return
	deliver()

func deliver() -> void:
	var reward := Catalog.value(order[1]) / 2
	Ledger.credit(state, reward)
	state.earned = int(state.earned) + reward
	state.gross = int(state.gross) + reward
	state.parcels = int(state.parcels) + 1
	state.items = int(state.items) + order[1].size()
	state.completed.append(order[0])
	tone(660)
	finish_attempt("Доставлено. Оплата: %d монет. Выберите следующий заказ." % reward)

func finish_attempt(message: String) -> void:
	pieces.clear()
	order = []
	notice = message
	hide_window()
	if attempts() >= Catalog.QUOTAS[int(state.day) - 1]:
		state.days = int(state.days) + 1
		state.stage = "closed"
		Ledger.charge(state, Catalog.ELECTRICITY)
		phase = "closed"
		persist()
		show_day_end()
	else:
		state.stage = "start"
		phase = "choice"
		persist()
		show_app("orders")
		set_phone(true)

func show_day_end(animate := true) -> void:
	window("Итоги дня", "Доставлено: %d · Провалено: %d\nЗаработано: %d монет\nЭлектричество: −%d монет\nБаланс после оплаты: %d · Долг: %d" % [
		state.completed.size(), state.failed.size(), int(state.gross), Catalog.ELECTRICITY, int(state.balance), int(state.debt)], "day_end", animate)
	action(dialog, "Открыть магазин", func(): hide_window(); show_app("shop"); set_phone(true))
	action(dialog, "Следующий день" if int(state.day) < 3 else "Итоги игры", next_day)

func next_day() -> void:
	if int(state.day) == 3:
		set_phone(false)
		window("Мастерская закрыта", stats(), "end")
		action(dialog, "В главное меню", menu)
		return
	state.day = int(state.day) + 1
	state.stage = "start"
	state.gross = 0
	state.completed = []
	state.failed = []
	persist()
	start_day()

func fail(reason: String, keys: Array) -> void:
	cancel_drag()
	set_phone(false)
	claim_reason = reason
	claims = keys.duplicate()
	claim_selection = {}
	phase = "claim"
	state.stage = "claim"
	state.pending = claims
	state.reason = reason
	state.claim_order = order[0]
	persist()
	open_claim(true)

func trade_value() -> int:
	var total := 0
	for id in claim_selection:
		total += int(claim_selection[id]) * (int(Catalog.SHOP[id][1]) / 2)
	return total

func open_claim(animate := false) -> void:
	var lines: Array[String] = []
	for key in claims:
		lines.append("%s · %d монет" % [Catalog.GOODS[key][0], Catalog.GOODS[key][1]])
	var amount := Catalog.value(claims)
	var cash := int(state.balance)
	window("Чек на возмещение", "%s\n%s\nУщерб: %d · Баланс: %d монет." % [claim_reason, "\n".join(lines), amount, cash], "claim", animate)
	action(dialog, "Заплатить деньгами · %d" % amount, confirm_claim.bind("cash"), cash >= amount)
	var stock := HFlowContainer.new()
	dialog.add_child(stock)
	var maximum_credit := 0
	for id in state.owned:
		var units := int(state.owned[id])
		if units <= 0:
			continue
		var worth := int(Catalog.SHOP[id][1]) / 2
		maximum_credit += units * worth
		action(stock, "%s · %d · %d/%d" % [Catalog.SHOP[id][0], worth, int(claim_selection.get(id, 0)), units], select_trade.bind(id))
	var remainder := maxi(0, amount - trade_value())
	action(dialog, "Отдать выбранное имущество и доплатить %d" % remainder, confirm_claim.bind("trade"), trade_value() > 0 and cash >= remainder)
	if cash + maximum_credit < amount:
		action(dialog, "Списать %d и взять долг %d" % [cash, amount - cash], confirm_claim.bind("debt"))

func select_trade(id: String) -> void:
	var count := int(claim_selection.get(id, 0))
	claim_selection[id] = (count + 1) % (int(state.owned[id]) + 1)
	open_claim()

func confirm_claim(method: String) -> void:
	var amount := Catalog.value(claims)
	var due := maxi(0, amount - (trade_value() if method == "trade" else 0))
	var cash := int(state.balance)
	var losses: Array[String] = []
	if method == "trade":
		for id in claim_selection:
			if int(claim_selection[id]) > 0:
				losses.append("%s × %d" % [Catalog.SHOP[id][0], int(claim_selection[id])])
	var next := "После оплаты откроются итоги дня." if attempts() + 1 >= Catalog.QUOTAS[int(state.day) - 1] else "После оплаты можно взять следующий заказ."
	window("Подтвердить возмещение", "Списываем %d монет. Новый долг добавится на %d.\nИмущество: %s.\n%s" % [
		mini(cash, due), maxi(0, due - cash), ", ".join(losses) if not losses.is_empty() else "без потерь", next], "confirm_claim")
	action(dialog, "Оплатить и продолжить", settle.bind(method, due))
	action(dialog, "Вернуться к чеку", open_claim.bind(false))

func settle(method: String, due: int) -> void:
	if state.stage != "claim":
		return
	if method == "trade":
		for id in claim_selection:
			state.owned[id] = int(state.owned[id]) - int(claim_selection[id])
	Ledger.charge(state, due)
	state.damaged = int(state.damaged) + (claims.size() if claim_reason.begins_with("При перевозке") else 0)
	state.claims = int(state.claims) + Catalog.value(claims)
	state.failed.append(state.claim_order)
	state.claim_order = ""
	state.erase("pending")
	state.erase("reason")
	finish_attempt("Ущерб возмещён. Выберите следующий заказ.")

func set_phone(open: bool) -> void:
	phone_open = open
	if is_instance_valid(phone_tween):
		phone_tween.kill()
	phone_tween = create_tween()
	phone_tween.tween_property(phone, "position:y", 131.0 if open else 752.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	phone_button.text = "Телефон  ·  Tab  ↓" if open else "Телефон  ·  Tab  ↑"

func toggle_phone() -> void:
	if not current_window.is_empty() or phase not in ["pack", "choice", "closed"]:
		return
	cancel_drag()
	if phone_open:
		dismiss_phone()
	else:
		show_app(active_app)
		set_phone(true)

func dismiss_phone() -> void:
	set_phone(false)
	if phase == "closed":
		show_day_end(false)

func show_app(id: String) -> void:
	active_app = id
	clear_children(phone_content)
	match id:
		"orders":
			label(phone_content, "Заказы", 24)
			if phase != "choice":
				label(phone_content, "Завершите текущий заказ." if phase == "pack" else "Новые заказы появятся завтра.")
			else:
				for entry in Catalog.DAYS[int(state.day) - 1]:
					if not order_resolved(entry[0]):
						label(phone_content, order_summary(entry))
						action(phone_content, "Принять «%s»" % entry[0], accept.bind(entry))
						phone_content.add_child(HSeparator.new())
		"stats":
			label(phone_content, "Статистика", 24)
			label(phone_content, stats())
		"shop":
			label(phone_content, "Магазин", 24)
			label(phone_content, "Покупки доступны после закрытия дня." if phase != "closed" else "Баланс · %d монет" % int(state.balance))
			for key in Catalog.SHOP:
				var entry: Array = Catalog.SHOP[key]
				label(phone_content, "%s · %d монет\n%s\nЗачёт: %d · В наличии: %d" % [
					entry[0], entry[1], entry[2], int(entry[1]) / 2, int(state.owned.get(key, 0))])
				var buyable: bool = phase == "closed" and int(state.balance) >= int(entry[1]) and (entry[3] or not owns(key))
				action(phone_content, "Купить" if entry[3] or not owns(key) else "Куплено", buy.bind(key), buyable)
				phone_content.add_child(HSeparator.new())
	if phase == "closed":
		action(phone_content, "Вернуться к итогам дня", dismiss_phone)

func buy(id: String) -> void:
	var entry: Array = Catalog.SHOP[id]
	if phase != "closed" or int(state.balance) < int(entry[1]) or (owns(id) and not entry[3]):
		return
	state.balance = int(state.balance) - int(entry[1])
	state.owned[id] = int(state.owned.get(id, 0)) + 1
	persist()
	show_app("shop")

func stats() -> String:
	return "Посылки: %d\nЗавершённые дни: %d\nОтправленные предметы: %d\nЗаработано: %d монет\nПовреждено: %d\nВозмещение: %d монет\nБаланс: %d монет\nДолг: %d монет" % [
		int(state.parcels), int(state.days), int(state.items), int(state.earned), int(state.damaged), int(state.claims), int(state.balance), int(state.debt)]

func open_cut() -> void:
	cuts.clear()
	cut_start = Vector2.INF
	window("Нарежьте бумагу", "Проведите два вертикальных разреза от верхнего края листа\nдо нижнего, чтобы получить три полоски одинаковой ширины.", "cut")
	var gap := Control.new()
	gap.custom_minimum_size.y = 272
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog.add_child(gap)
	cut_hint = label(dialog, "Готово полосок: 0 из 3", 14)
	action(dialog, "Попробовать заново", open_cut)
	action(dialog, "Отмена", hide_window)
	# The sheet is above the modal backdrop and below its buttons.
	var sheet := Control.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(sheet)
	sheet.draw.connect(paint_sheet.bind(sheet))
	sheet.add_to_group("cut_sheet")

func paint_sheet(canvas: Control) -> void:
	canvas.draw_rect(CUT_SHEET, Color("f6dfb5"))
	canvas.draw_rect(CUT_SHEET, Color("ad8b60"), false, 2)
	for x in cuts:
		canvas.draw_line(Vector2(x, CUT_SHEET.position.y), Vector2(x, CUT_SHEET.end.y), Color("866356"), 3, true)
	if cut_start != Vector2.INF:
		canvas.draw_line(cut_start, get_local_mouse_position(), Color("937458"), 3, true)

func handle_cut(event: InputEvent) -> void:
	var canvas := get_tree().get_first_node_in_group("cut_sheet") as Control
	if canvas != null:
		canvas.queue_redraw()
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if CUT_SHEET.grow(14).has_point(event.position):
			cut_start = event.position
		return
	if cut_start == Vector2.INF:
		return
	var from := cut_start
	cut_start = Vector2.INF
	record_cut(from, event.position)

func record_cut(from: Vector2, to: Vector2) -> void:
	if minf(from.y, to.y) > CUT_SHEET.position.y + 20 or maxf(from.y, to.y) < CUT_SHEET.end.y - 20 or absf(from.x - to.x) > 33:
		cut_hint.text = "Проведите линию через весь лист сверху вниз."
		return
	var x := (from.x + to.x) / 2.0
	if x <= CUT_SHEET.position.x or x >= CUT_SHEET.end.x:
		return
	cuts.append(x)
	if cuts.size() != 2:
		cut_hint.text = "Первый разрез принят. Сделайте второй."
		return
	cuts.sort()
	var third := CUT_SHEET.size.x / 3.0
	if absf(cuts[0] - CUT_SHEET.position.x - third) > 26 or absf(cuts[1] - CUT_SHEET.position.x - third * 2) > 26:
		cuts.clear()
		cut_hint.text = "Полоски разной ширины. Попробуйте разделить лист на три равные части."
		return
	paper_cut = true
	for index in range(pieces.size() - 1, -1, -1):
		if pieces[index].kind == "a4":
			pieces.remove_at(index)
	add_materials("paper", 3)
	hide_window()
	notice = "Три новые прокладки лежат на столе."
	tone(550)

func close_or_pause() -> void:
	if current_window in ["cut", "settings", "leave"]:
		hide_window()
	elif current_window in ["load", "new"]:
		menu()
	elif phone_open:
		dismiss_phone()
	elif current_window.is_empty():
		settings()

func settings() -> void:
	if not current_window.is_empty() or phase == "shipping":
		return
	window("Пауза и настройки", "ЛКМ — перетащить. R — повернуть. Tab — телефон. Esc — вернуться.", "settings")
	action(dialog, "Продолжить", hide_window)
	volume_control("Музыка", music_volume, func(value): music_volume = value; music.volume_db = linear_to_db(maxf(0.001, value)))
	volume_control("Звуки", sound_volume, func(value): sound_volume = value; effects.volume_db = linear_to_db(maxf(0.001, value)); tone(470))
	action(dialog, "Оконный / полноэкранный режим", toggle_fullscreen)
	action(dialog, "В главное меню", confirm_menu)

func toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func confirm_menu() -> void:
	window("Вернуться в меню?", "Текущая укладка будет сброшена. Результаты законченных заказов, баланс и штрафы сохранятся.", "leave")
	action(dialog, "В главное меню", menu)
	action(dialog, "Остаться", hide_window)

func volume_control(copy: String, value: float, handler: Callable) -> void:
	label(dialog, copy)
	var bar := HSlider.new()
	bar.max_value = 1
	bar.step = 0.025
	bar.value = value
	bar.custom_minimum_size.y = 24
	bar.value_changed.connect(handler)
	dialog.add_child(bar)

func start_audio() -> void:
	music = AudioStreamPlayer.new()
	effects = AudioStreamPlayer.new()
	add_child(music)
	add_child(effects)
	music.stream = synth([261.63, 329.63, 392.0, 523.25, 293.66, 349.23, 440.0, 392.0], 0.9, true)
	music.volume_db = linear_to_db(music_volume)
	effects.volume_db = linear_to_db(sound_volume)
	music.play()

func tone(freq: float) -> void:
	effects.stream = synth([freq], 0.13, false)
	effects.play()

func synth(notes: Array, seconds: float, looped: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	var count := int(seconds * stream.mix_rate)
	var samples := PackedByteArray()
	samples.resize(notes.size() * count * 2)
	for note in range(notes.size()):
		for index in range(count):
			var t := float(index) / stream.mix_rate
			var envelope := sin(PI * index / count) * exp(-t * 3.0)
			var wave := sin(TAU * float(notes[note]) * t) + sin(TAU * float(notes[note]) * t * 2.0) * 0.2
			samples.encode_s16((note * count + index) * 2, int(wave * envelope * (2500 if looped else 5600)))
	stream.data = samples
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count * notes.size()
	return stream

func ink(copy: String, at: Vector2, size: int = 17, color: Color = INK) -> void:
	draw_string(ThemeDB.fallback_font, at, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	if world_view != null:
		draw_texture_rect(world_view.get_texture(), Rect2(0, 0, 1280, 800), false)
	draw_rect(Rect2(0, 0, 1280, 74), Color("ecd6b8"))
	draw_rect(Rect2(27, 101, 259, 223), Color("f7e8cd"))
	draw_rect(Rect2(29, 698, 801, 77), Color("f7e8cd"))
	draw_rect(Rect2(973, 108, 171, 35), Color("f7e8cd"))
	ink("КОНВЕЙЕР  ↑", Vector2(987, 132), 17)
	ink("Принятый заказ", Vector2(42, 97), 15)
	ink("Упаковочные материалы", Vector2(300, 608), 16)
	if phase == "pack" and not shipment.has_area():
		draw_rect(shipping_handle(), Color("c99972"))
		ink("Перетащите коробку отсюда на конвейер", shipping_handle().position + Vector2(14, 24), 16)
		if phase == "pack":
			var needs := uncovered()
			var mouse := get_local_mouse_position()
			for piece in pieces:
				if is_same(piece, held):
					continue
				if current_window.is_empty() and not phone_open and piece.rect.has_point(mouse):
					draw_rect(piece.rect.grow(3), Color("467966"), false, 3)
				if piece in needs:
					draw_rect(piece.rect.grow(2), Color("b16b52"), false, 2)
			if not held.is_empty():
				draw_rect(held.rect.grow(3), Color("467966") if valid_at(held, held.rect) else Color("bc645b"), false, 3)
