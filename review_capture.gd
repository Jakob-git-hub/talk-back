extends Node


func _ready() -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var original: Node = load("res://main.tscn").instantiate()
	add_child(original)
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png("user://talk-back-before-" + stamp + ".png")
	if error != OK:
		push_error("Could not save baseline screenshot: %s" % error)
	original.queue_free()
	await get_tree().process_frame
	var comparison: Node = load("res://preview.tscn").instantiate()
	add_child(comparison)
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	error = get_viewport().get_texture().get_image().save_png("user://talk-back-after-" + stamp + ".png")
	if error != OK:
		push_error("Could not save preview screenshot: %s" % error)
