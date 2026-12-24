class_name UIAccessibility
extends RefCounted

# Responsive safe-frame layout scaling and high-contrast / text-scale accessibility refresh.


static func update_safe_frames(viewport: Viewport, sheets_safe_frame: Control, hud_safe_frame: Control) -> void:
	var vp_size: Vector2 = viewport.get_visible_rect().size if viewport != null else Vector2(1600.0, 900.0)
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = Vector2(1600.0, 900.0)
	var safe: Rect2 = DetourUITheme.compute_safe_sheet_rect(vp_size, 1620.0, 22.0, 12.0)
	if sheets_safe_frame != null:
		sheets_safe_frame.position = safe.position
		sheets_safe_frame.size = safe.size
	if hud_safe_frame != null:
		hud_safe_frame.position = safe.position
		hud_safe_frame.size = safe.size


static func apply_backdrop_style(overlay_backdrop: ColorRect) -> void:
	if overlay_backdrop != null:
		var hc: bool = UISettingsState.get_state().high_contrast
		overlay_backdrop.color = Color(0.01, 0.012, 0.016, 0.90) if hc else DetourUITheme.C_VIGNETTE


static func refresh_tree(root_node: Node) -> void:
	DetourUITheme.refresh_subtree_accessibility(root_node)
	DetourUITheme.refresh_action_badges(root_node)
