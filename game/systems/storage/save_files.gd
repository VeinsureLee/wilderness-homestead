extends RefCounted
## 单个槽位的磁盘操作。只把可读取的旧主档纳入备份，损坏的主档不能挤掉正常备份。
const Schema := preload("res://systems/storage/save_schema.gd")
const DIRECTORY := "user://saves"
const SLOT_COUNT := 3
const BACKUP_COUNT := 3

var error := ""

func path(slot: int, copy: int = 0) -> String:
	var suffix := "" if copy == 0 else ".bak%d" % copy
	return "%s/slot_%d%s.json" % [DIRECTORY, slot, suffix]

func valid_slot(slot: int) -> bool:
	return slot >= 1 and slot <= SLOT_COUNT

func occupied(slot: int) -> bool:
	if not valid_slot(slot):
		return false
	for copy in range(BACKUP_COUNT + 1):
		if FileAccess.file_exists(path(slot, copy)):
			return true
	return false

func _decode(contents: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(contents) != OK or not Schema.accepts(parser.data):
		return {}
	return parser.data

func read(slot: int, copy: int = 0) -> Dictionary:
	if not valid_slot(slot) or copy < 0 or copy > BACKUP_COUNT:
		return {}
	var filename := path(slot, copy)
	if not FileAccess.file_exists(filename):
		return {}
	return _decode(FileAccess.get_file_as_string(filename))

func _fail(message: String) -> bool:
	error = message
	return false

func _stage(filename: String, contents: String) -> bool:
	var file := FileAccess.open(filename, FileAccess.WRITE)
	if file == null:
		return _fail("无法创建临时文件，请检查磁盘空间和写入权限。")
	var written := file.store_string(contents)
	file.flush()
	var status := file.get_error()
	file.close()
	if not written or status != OK or FileAccess.get_file_as_string(filename) != contents:
		return _fail("文件未完整写入，请检查磁盘空间。")
	return true

func _replace(source: String, target: String) -> bool:
	if DirAccess.rename_absolute(source, target) != OK:
		return _fail("无法替换存档文件，请检查文件占用和权限。")
	return true

func _backup(slot: int) -> bool:
	var primary := path(slot)
	if not FileAccess.file_exists(primary):
		return true
	var old := FileAccess.open(primary, FileAccess.READ)
	if old == null:
		return _fail("原存档无法读取，已停止覆盖。")
	var previous := old.get_as_text()
	var status := old.get_error()
	old.close()
	if status != OK and status != ERR_FILE_EOF:
		return _fail("原存档读取失败，已停止覆盖。")
	if _decode(previous).is_empty():
		# 保留坏档供手工找回，恢复后第一次保存也不会轮换掉可用备份。
		return _stage(primary + ".damaged", previous)
	var staged := primary + ".previous"
	if not _stage(staged, previous):
		return false
	for index in range(BACKUP_COUNT, 1, -1):
		var source := path(slot, index - 1)
		if FileAccess.file_exists(source) and not _replace(source, path(slot, index)):
			return false
	return _replace(staged, path(slot, 1))

func commit(slot: int, payload: Dictionary) -> bool:
	error = ""
	if not valid_slot(slot):
		return _fail("无效的存档槽位。")
	if DirAccess.make_dir_recursive_absolute(DIRECTORY) != OK:
		return _fail("无法创建存档目录。")
	var primary := path(slot)
	var staged := primary + ".tmp"
	var contents := JSON.stringify(payload, "", false, true)
	if not _stage(staged, contents):
		return false
	# 已比对文件和原文，再对写出的 JSON 做结构校验，最后才替换主档。
	if _decode(contents).is_empty():
		return _fail("新存档校验失败，已停止覆盖。")
	if not _backup(slot):
		return false
	return _replace(staged, primary)

func erase(slot: int) -> bool:
	error = ""
	if not valid_slot(slot):
		return _fail("无效的存档槽位。")
	var primary := path(slot)
	var files := [primary + ".tmp", primary + ".previous", primary + ".damaged"]
	for index in range(BACKUP_COUNT, 0, -1):
		files.append(path(slot, index))
	files.append(primary)
	for filename in files:
		if FileAccess.file_exists(filename) and DirAccess.remove_absolute(filename) != OK:
			return _fail("未能删除全部文件，请检查文件权限。")
	return true
