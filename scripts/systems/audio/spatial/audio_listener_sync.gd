class_name AudioListenerSync
extends RefCounted

# Keeps the active 3D AudioListener aligned with player ear height and camera orientation.


static func sync_listener_transform(listener: AudioListener3D, player: ThirdPersonPlayer) -> void:
	if listener == null or not is_instance_valid(listener) or player == null or not is_instance_valid(player):
		return
	var ear_y: float = 1.00 if player.is_crouching_now else 1.56
	listener.global_position = player.global_position + Vector3(0.0, ear_y, 0.0)
	var yaw: float = player.camera_pivot.global_rotation.y if (player.camera_pivot != null and is_instance_valid(player.camera_pivot)) else player.global_rotation.y
	var pitch: float = player.camera_pivot.global_rotation.x * 0.25 if (player.camera_pivot != null and is_instance_valid(player.camera_pivot)) else 0.0
	listener.global_rotation = Vector3(pitch, yaw, 0.0)


static func get_listener_local_pos(listener: AudioListener3D, player: ThirdPersonPlayer) -> Vector3:
	if listener != null and is_instance_valid(listener):
		return listener.global_position
	if player != null and is_instance_valid(player):
		return player.global_position + Vector3(0.0, 1.56, 0.0)
	return Vector3.ZERO
