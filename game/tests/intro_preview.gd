extends SceneTree
## Run with Godot --path game --script res://tests/intro_preview.gd --fixed-fps 60
## Captures real in-engine screenshots of the updated title screen and all 4 opening story cards.
var folder := "res://../docs/intro-preview/"

func _initialize() -> void:
	run.call_deferred()

func wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw

func shoot(label: String) -> void:
	var err := root.get_texture().get_image().save_png(folder + label + ".png")
	print("preview ", label, " err=", err)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280, 720)
	root.get_node("SfxManager").muted = true

	await wait_frames(4)
	shoot("title_menu")

	var intro = game.intro_cards
	game.title_screen.visible = false
	intro.play(Callable(), false)
	for i in range(4):
		intro._show_card(i, false)
		# 快进到插画淡入完成且文案完整显示的稳定帧
		for _t in range(45):
			intro._process(0.05)
		await wait_frames(3)
		shoot("card_%d" % (i + 1))

	quit(0)
