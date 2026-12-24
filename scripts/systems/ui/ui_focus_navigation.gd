class_name UIFocusNavigation
extends RefCounted

# Shared focus-graph linking and UI button SFX hook helpers for diegetic sheets.


static func link_lr(a: Control, b: Control) -> void:
	if a == null or b == null:
		return
	a.focus_neighbor_right = a.get_path_to(b)
	b.focus_neighbor_left = b.get_path_to(a)


static func link_tb(a: Control, b: Control) -> void:
	if a == null or b == null:
		return
	a.focus_neighbor_bottom = a.get_path_to(b)
	b.focus_neighbor_top = b.get_path_to(a)


static func wire_focus_row(row: Array[Button], wrap_x: bool = false) -> void:
	for i in range(row.size()):
		row[i].focus_mode = Control.FOCUS_ALL
		if i > 0:
			link_lr(row[i - 1], row[i])
	if wrap_x and row.size() > 1:
		link_lr(row[row.size() - 1], row[0])


static func hook_buttons_in_subtree(root_n: Node, sfx_callback: Callable) -> void:
	if root_n == null or not sfx_callback.is_valid():
		return
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Button:
			var b := cur as Button
			if not b.has_meta(&"_dt_sfx_hooked"):
				b.set_meta(&"_dt_sfx_hooked", true)
				b.mouse_entered.connect(func(): sfx_callback.call("ui_hover", -12.0))
				b.focus_entered.connect(func(): sfx_callback.call("ui_hover", -11.0))
				b.pressed.connect(func(): sfx_callback.call("ui_click", -7.0))
		for ch in cur.get_children():
			stack.append(ch)
