extends RefCounted
class_name WardrobeData

## Central Keepsake Catalog & Persistent Per-Role Outfit Manager.
## Stores which keepsakes Boy and Girl are currently wearing across the Collection Room,
## Main Menu diorama, Role Preview, Victory Showcase, and all gameplay levels!

const SAVE_PATH := "user://save_progress.cfg"

const ITEMS: Array[Dictionary] = [
	{
		"id": "swan_necklace",
		"name": "粉晶天鹅项链",
		"chapter": "第 1 关 · 微光蘑菇森林",
		"slot": "neck",
		"slot_label": "颈饰",
		"level_num": 1,
		"accent": Color(1.0, 0.72, 0.78),
		"preview_scale": 1.24,
		"preview_y": -0.38,
		"desc": "玫瑰金密镶碎钻与蜜桃粉切面水晶天鹅吊坠，穿戴后优雅垂坠在胸口，微微闪耀暖粉星光。",
	},
	{
		"id": "earbuds_case",
		"name": "星光无线耳机",
		"chapter": "第 1 关 · 微光蘑菇森林",
		"slot": "ear",
		"slot_label": "耳饰 / 腰挂",
		"level_num": 1,
		"accent": Color(0.68, 0.96, 0.84),
		"preview_scale": 1.78,
		"preview_y": 0.0,
		"desc": "珍珠白鹅卵石耳机盒配翡翠微光指示灯，穿戴后双耳戴上迷你无线耳机、腰间别着耳机充电仓。",
	},
	{
		"id": "guitar_charm",
		"name": "复古民谣吉他",
		"chapter": "第 2 关 · 萤火环林",
		"slot": "back",
		"slot_label": "背饰",
		"level_num": 2,
		"accent": Color(0.96, 0.80, 0.42),
		"preview_scale": 1.32,
		"preview_y": -0.05,
		"desc": "银边焦糖珐琅复古民谣吉他挂件，穿戴后帅气斜背在身后，琴头从肩后俏皮探出。",
	},
	{
		"id": "milk_tea",
		"name": "藏青盐咸奶绿",
		"chapter": "第 3 关 · 炽热秋枫林",
		"slot": "hand_r",
		"slot_label": "手持",
		"level_num": 3,
		"accent": Color(0.56, 0.90, 0.74),
		"preview_scale": 1.66,
		"preview_y": -0.02,
		"desc": "被寻找者最爱的一点点藏青盐咸奶绿！乳白微咸奶绿浮着晶莹冰块，杯底铺满 Q 弹半透明椰果，端在右手里满是甜甜思念。",
	},
	{
		"id": "pelican_pin",
		"name": "云巅迷你大鹈鹕",
		"chapter": "第 4 关 · 云巅飞瀑",
		"slot": "shoulder_l",
		"slot_label": "肩伴",
		"level_num": 4,
		"accent": Color(0.56, 0.90, 0.98),
		"preview_scale": 1.38,
		"preview_y": -0.10,
		"desc": "以云巅飞瀑里把 TA 叼走的大鹈鹕为原型精雕的迷你肩偶，流畅弯颈配招牌金橙长喙喉囊，穿戴后乖乖蹲在左肩上陪你同行。",
	},
	{
		"id": "perler_charm",
		"name": "手作像素拼豆挂饰",
		"chapter": "第 5 关 · 微光拼豆屋",
		"slot": "waist_l",
		"slot_label": "腰饰",
		"level_num": 5,
		"accent": Color(1.0, 0.84, 0.50),
		"preview_scale": 1.48,
		"preview_y": -0.02,
		"desc": "第 5 关微光拼豆屋里一粒粒亲手拼好并熨烫融合的 19×19 TA 像素头像成品挂件，穿戴后挂在左侧腰间轻轻摇曳。",
	},
	{
		"id": "basque_crown",
		"name": "小雏菊巴斯克发饰",
		"chapter": "第 6 关 · 微光甜品夜",
		"slot": "hair_pin",
		"slot_label": "发夹",
		"level_num": 6,
		"accent": Color(0.98, 0.90, 0.56),
		"preview_scale": 1.72,
		"preview_y": 0.0,
		"desc": "以深夜甜品夜的小雏菊开心果巴斯克为灵感制作的精致发夹，穿戴后俏皮别在鬓角刘海旁。",
	},
	{
		"id": "deer_mushroom_hat",
		"name": "鹿茸菇帽",
		"chapter": "第 7 关 · 沸腾鸳鸯锅",
		"slot": "head",
		"slot_label": "头饰",
		"level_num": 7,
		"accent": Color(0.92, 0.66, 0.34),
		"preview_scale": 1.06,
		"preview_y": -0.16,
		"desc": "贴合眉眼的深栗棕针织帽檐与三层饱满珊瑚鹿角菌簇，穿戴后 Q 弹软萌，回头率拉满！",
	},
	{
		"id": "keycap_charm",
		"name": "次元爱心键帽",
		"chapter": "第 8 关 · 键帽大营救",
		"slot": "shoulder_r",
		"slot_label": "肩饰 / 客制键帽",
		"level_num": 8,
		"accent": Color(1.0, 0.48, 0.76),
		"preview_scale": 1.48,
		"preview_y": -0.04,
		"desc": "突破次元壁纪念款客制化冰晶透光键帽！微凹磨砂晶透帽壳内封存着一颗发光 3D 像素红心与镀金十字轴芯，配迷你玫瑰金螺旋航插挂扣，穿戴后闪耀在右肩。",
	},
]

static var _loaded: bool = false
static var _equipped: Dictionary = {
	"boy": [] as Array[String],
	"girl": [] as Array[String],
}


static func load_wardrobe() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		for r in ["boy", "girl"]:
			var raw = cfg.get_value("wardrobe", "%s_items" % r, [])
			var clean: Array[String] = []
			if raw is Array:
				for it in raw:
					var sid := str(it)
					if has_item(sid) and not clean.has(sid):
						clean.append(sid)
			_equipped[r] = clean


static func save_wardrobe() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	for r in ["boy", "girl"]:
		cfg.set_value("wardrobe", "%s_items" % r, _equipped.get(r, []))
	cfg.save(SAVE_PATH)


static func has_item(item_id: String) -> bool:
	for it in ITEMS:
		if it["id"] == item_id:
			return true
	return false


static func get_item_info(item_id: String) -> Dictionary:
	for it in ITEMS:
		if it["id"] == item_id:
			return it
	return ITEMS[0]


static func get_equipped(role: String) -> Array[String]:
	load_wardrobe()
	var r := "boy" if role == "boy" else "girl"
	var out: Array[String] = []
	for sid in _equipped.get(r, []):
		out.append(str(sid))
	return out


static func is_equipped(role: String, item_id: String) -> bool:
	return get_equipped(role).has(item_id)


static func toggle_item(role: String, item_id: String) -> bool:
	load_wardrobe()
	if not has_item(item_id):
		return false
	var r := "boy" if role == "boy" else "girl"
	var list: Array[String] = get_equipped(r)
	var now_on := false
	if list.has(item_id):
		list.erase(item_id)
		now_on = false
	else:
		list.append(item_id)
		now_on = true
	_equipped[r] = list
	save_wardrobe()
	return now_on


static func equip_all(role: String) -> void:
	load_wardrobe()
	var r := "boy" if role == "boy" else "girl"
	var list: Array[String] = []
	for it in ITEMS:
		list.append(str(it["id"]))
	_equipped[r] = list
	save_wardrobe()


static func clear_role(role: String) -> void:
	load_wardrobe()
	var r := "boy" if role == "boy" else "girl"
	_equipped[r] = [] as Array[String]
	save_wardrobe()
