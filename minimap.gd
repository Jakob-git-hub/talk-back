extends Control

var game: Node3D


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	draw_circle(center, radius, Color(0.045, 0.08, 0.09, 0.9))
	draw_circle(center, radius - 5, Color(0.16, 0.27, 0.25, 0.95))
	draw_line(center + Vector2(-radius + 8, 0), center + Vector2(radius - 8, 0), Color(0.55, 0.61, 0.57, 0.8), 11)
	draw_line(center + Vector2(0, -radius + 8), center + Vector2(0, radius - 8), Color(0.55, 0.61, 0.57, 0.8), 11)
	if not is_instance_valid(game) or not is_instance_valid(game.player):
		return
	for officer in game.police.officers:
		if not is_instance_valid(officer):
			continue
		var offset: Vector3 = officer.global_position - game.player.global_position
		var dot := Vector2(offset.x, offset.z) * 1.5
		if dot.length() < radius - 8:
			draw_circle(center + dot, 3.5, Color(1.0, 0.42, 0.3))
	draw_circle(center, 4.0, Color(1.0, 0.95, 0.78))
	draw_arc(center, radius - 2, 0, TAU, 48, Color(0.86, 0.93, 0.85, 0.85), 2)
