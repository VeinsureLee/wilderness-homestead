extends SceneTree
## Run with --headless --path game --script res://tests/intro_check.gd. No slot is written.
var errors := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		push_error(what)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280, 720)
	var sfx = root.get_node("SfxManager")
	sfx.muted = true

	var intro = game.intro_cards
	check(intro != null, "intro_cards attached")
	check(not intro.is_active(), "intro inactive on startup")
	check(intro._textures.size() == 4, "4 intro textures preloaded")
	for i in range(4):
		check(intro._textures[i] != null, "intro card texture %d loaded" % (i + 1))

	var done := [false]
	intro.play(func(): done[0] = true, false)
	check(intro.is_active() and intro.visible, "intro opens cleanly")
	check(intro._index == 0, "starts on card 1")
	check(sfx.bgm_suppressed, "card 1 suppresses spring bgm")

	# 第一次推进：瞬间显全当前页文字
	intro._advance_or_reveal()
	check(intro._index == 0 and intro._body_label.visible_characters == -1, "first advance reveals full text")

	# 第二次推进：翻到第 2 页（紫汐之夜）
	intro._advance_or_reveal()
	check(intro._index == 1 and sfx.bgm_suppressed, "card 2 suppresses bgm")

	# 翻到第 3 页（翠汐初醒）后释放轻音乐
	intro._advance_or_reveal()
	intro._advance_or_reveal()
	check(intro._index == 2 and not sfx.bgm_suppressed, "card 3 allows spring bgm fade-in")

	# 测试上一页回退
	intro._show_card(1, false)
	check(intro._index == 1 and sfx.bgm_suppressed, "previous card re-suppresses bgm")

	# 跳到第 4 页并结束
	intro._show_card(3, false)
	intro._advance_or_reveal()
	intro._advance_or_reveal()
	check(intro._closing, "card 4 advance enters fade-out close")
	for _f in range(40):
		intro._process(0.03)
	check(done[0] and not intro.is_active() and not intro.visible, "intro completes callback and hides")
	check(not sfx.bgm_suppressed, "bgm suppression cleared after finish")

	# 测试从标题界面预览序章与 Esc 跳过
	game.title_screen.replay_intro_requested.emit()
	check(not game.title_screen.visible and intro.is_active(), "title preview hides menu and opens intro")
	intro._begin_finish()
	for _f in range(40):
		intro._process(0.03)
	check(game.title_screen.visible and not intro.is_active(), "title preview restores title screen")

	print("intro_check errors=", errors)
	quit(errors)
