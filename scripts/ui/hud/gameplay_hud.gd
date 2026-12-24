class_name UIGameplayHud
extends RefCounted

# Owns the gameplay HUD safe frame, bottom stacked lane, and composes core diegetic HUD widgets.

var safe_frame: Control
var bottom_stack: VBoxContainer
var prompt := UIInteractionPrompt.new()
var toast := UIToastNotification.new()
var subtitles := UISubtitleManager.new()
var broadcast := UIBroadcastCaption.new()
var compass := UICompassWidget.new()


func build(viewport_root: Control) -> void:
	safe_frame = Control.new()
	safe_frame.name = "HudSafeFrame"
	safe_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport_root.add_child(safe_frame)

	prompt.build(viewport_root, safe_frame)

	bottom_stack = VBoxContainer.new()
	bottom_stack.name = "BottomHudStack"
	bottom_stack.anchor_left = 0.10
	bottom_stack.anchor_right = 0.90
	bottom_stack.anchor_top = 0.56
	bottom_stack.anchor_bottom = 0.975
	bottom_stack.alignment = BoxContainer.ALIGNMENT_END
	bottom_stack.add_theme_constant_override("separation", 8)
	bottom_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_frame.add_child(bottom_stack)

	subtitles.build(bottom_stack)
	toast.build(bottom_stack)
	compass.build(safe_frame)
	broadcast.build(bottom_stack)


func set_visible(vis: bool) -> void:
	if safe_frame != null:
		safe_frame.visible = vis


func tick(delta: float) -> void:
	toast.tick(delta)
	subtitles.tick(delta)
	broadcast.tick(delta)


func apply_styles() -> void:
	prompt.apply_style()
	toast.apply_style()
	subtitles.apply_style()
	subtitles.rebuild_rows()
