extends SceneTree
## Performance probe (2.7): opens the game scene in a window with vsync off,
## lets it settle, then measures frame time and draw calls with the ASCII pass on
## and off. Needs a GPU, so not headless:
##   "$GODOT" --path . --script tools/perf_probe.gd
## Optional: -- --scene=res://player/player_test.tscn --seconds=6 --size=1280x720
## Prints one line per pass and quits.

## Loaded at run time: the game's scripts name autoloads, which do not exist yet
## when this script is compiled.

var _scene_path := "res://game/game.tscn"
var _seconds := 6.0
var _size := Vector2i(1280, 720)


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene_path = arg.trim_prefix("--scene=")
		elif arg.begins_with("--seconds="):
			_seconds = float(arg.trim_prefix("--seconds="))
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			_size = Vector2i(int(p[0]), int(p[1]))
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(_size)
	var scene: Node = load(_scene_path).instantiate()
	root.add_child(scene)
	var ascii := scene.get_node_or_null(^"AsciiPost") as Node3D
	print("PERF scene %s, window %dx%d, renderer %s, GPU %s" % [_scene_path, _size.x, _size.y,
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	await _settle(2.0)
	if ascii:
		ascii.visible = true
		await _measure("ascii on ")
		ascii.visible = false
		await _settle(1.0)
	await _measure("ascii off")
	quit()


func _settle(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


## Average and worst frame time over `_seconds`, plus draw calls and objects of the last frame.
func _measure(label: String) -> void:
	var frames := 0
	var worst := 0.0
	var start := Time.get_ticks_usec()
	var last := start
	var end := start + int(_seconds * 1000000.0)
	while last < end:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
	var avg_ms := (last - start) / 1000.0 / frames
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
	print("PERF %s  avg %.1f fps (%.2f ms)  worst %.1f ms  draw calls %d  objects %d  VRAM %.0f MB" % [
		label, 1000.0 / avg_ms, avg_ms, worst, draws, objects, vram])
