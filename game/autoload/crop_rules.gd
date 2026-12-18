class_name CropRules
extends RefCounted
## 田间、商店和图鉴使用同一套生长阶段与采收规则。天数指已经结算的湿润天数。

const KINDS := {
	"root": "直根", "tuber": "地下结实", "bulb": "鳞茎",
	"head": "结球菜", "floret": "侧芽再生", "cut": "割叶留茬",
	"grain": "抽穗谷物", "paddy": "水田谷物", "stalk": "高秆结穗",
	"trellis": "搭架攀藤", "bush": "直立果丛", "runner": "匍匐走茎",
	"vine": "地蔓瓜类", "flower": "引蜂花卉"
}
const MATURE := 4
const AFTER_PICK := 5
const FLOWER_RANGE := 2

static func needs_trellis(c: Dictionary) -> bool:
	return c.get("growth") == "trellis"

static func benefits_from_flowers(c: Dictionary) -> bool:
	return c.get("growth") in ["bush", "runner", "vine", "trellis"]

static func underground(c: Dictionary) -> bool:
	return c.get("growth") in ["root", "tuber", "bulb"]

static func action(c: Dictionary) -> String:
	match c.get("growth"):
		"tuber", "bulb": return "挖取"
		"root": return "拔取"
		"grain", "paddy", "cut": return "收割"
		"stalk": return "掰取"
		"flower": return "剪花"
		"head": return "收菜"
		_: return "采摘"

static func yield_text(c: Dictionary) -> String:
	if int(c.yield_min) == int(c.yield_max):
		return str(int(c.yield_min))
	return "%d～%d" % [c.yield_min, c.yield_max]

static func repeat_text(c: Dictionary) -> String:
	return "每 %d 天复收" % c.regrow_days if int(c.regrow_days) > 0 else "一次收获"

static func cycle_length(c: Dictionary, plant: Dictionary) -> int:
	if plant.get("regrowing", false):
		return maxi(1, int(c.get("regrow_days", 0)))
	return maxi(1, int(c.get("grow_days", 1)))

static func days_left(c: Dictionary, plant: Dictionary) -> int:
	if plant.get("mature", false):
		return 0
	return maxi(1, cycle_length(c, plant) - int(plant.get("days_grown", 0)))

static func stage(c: Dictionary, plant: Dictionary) -> int:
	if plant.get("mature", false):
		return MATURE
	var days := int(plant.get("days_grown", 0))
	if plant.get("regrowing", false):
		return AFTER_PICK if days * 2 < cycle_length(c, plant) else 3
	for i in range(MATURE - 1, 0, -1):
		if days >= int(c.stage_days[i]):
			return i
	return 0

static func stage_name(c: Dictionary, plant: Dictionary) -> String:
	var index := stage(c, plant)
	if index == AFTER_PICK:
		match c.growth:
			"cut": return "留茬"
			"floret": return "发侧芽"
			"flower": return "再抽枝"
			_: return "采后再生"
	return String(c.stage_names[index])

static func grow(c: Dictionary, plant: Dictionary, fertility := SoilRules.DEFAULT) -> void:
	SoilRules.grow(c, plant, fertility)

static func start_regrowth(plant: Dictionary) -> void:
	SoilRules.reset_cycle(plant)
	plant["regrowing"] = true
	plant["mature"] = false
	plant["days_grown"] = 0

static func summary(c: Dictionary) -> String:
	var months := ""
	for s in c.seasons:
		months += String(ItemDB.SEASON_NAMES[s]).left(1)
	var extra := ""
	if needs_trellis(c):
		extra = " · 需藤架"
	elif c.get("water_edge", false):
		extra = " · 临水自灌"
	elif c.growth == "flower":
		extra = " · 引蜂"
	return "%s · %d 天首收 · %s%s" % [months, c.grow_days, repeat_text(c), extra]

# 每天浇水且成熟当天采收。月底浇的水在下月一日清晨结算。
static func forecast(c: Dictionary, season: String, first_day: int, fertility := SoilRules.DEFAULT) -> Dictionary:
	var n := TimeManager.DAYS_PER_SEASON
	var base := TimeManager.SEASONS.find(season) * n
	var date := base + first_day
	var picks: Array[int] = []
	var left := int(c.grow_days)*10
	var first := 0
	var first_duration := ceili(float(left)/SoilRules.rate(c,fertility))
	# 和实际过夜共用地力、休眠、单茬溢出归零规则，复收会改变下一茬的速度。
	for i in range(n * TimeManager.SEASONS.size() + first_duration):
		if c.seasons.has(TimeManager.season_on(date)):
			left -= SoilRules.rate(c,fertility)
		date += 1
		if left <= 0:
			if first == 0:
				first = date
			if date > base + n:
				break
			picks.append(date - base)
			fertility = clampi(fertility+SoilRules.harvest_delta(c),0,100)
			left = int(c.regrow_days)*10
			if left == 0:
				break
	return {"first": first, "picks": picks, "duration":first_duration}
