extends Node

const LOGICAL_W := 640.0
const LOGICAL_H := 360.0

const K: Array[String] = [
	"E", "S", "L", "H", "W", "B", "A", "Z", "K", "P", "N", "G", "Y", "I", "M", "D", "V", "U", "Q", "O", "C", "X",
	"R", "F", "J", "T", "e", "l", "b", "q", "y", "z", "w", "v", "a", "d", "g", "j", "n", "o", "p", "x", "u",
	"f", "c", "s", "h", "m", "k", "t", "r", "i", "1", "2", "3", "4", "5", "6"
]

const TM: Array[String] = ["Первый", "Сильный", "Слабый", "Последний"]
const RN: Array[String] = ["", "обычный", "редкий", "эпический"]
const SELLP: Array[int] = [0, 10, 24, 55]

const RR := {
	"1": 2, "2": 2, "3": 2, "4": 2, "5": 3, "6": 2,
	"k": 3, "t": 3, "r": 3, "i": 3,
	"B": 1, "S": 1, "L": 1, "E": 1, "I": 1, "M": 1, "D": 1,
	"H": 2, "A": 2, "K": 2, "P": 2, "G": 2, "V": 2, "U": 2, "Q": 2,
	"N": 3, "W": 3, "Z": 3, "Y": 3, "O": 3, "C": 3, "X": 3,
	"f": 1, "c": 1, "s": 2, "h": 2, "m": 3,
	"R": 2, "F": 2, "J": 3, "T": 2,
	"e": 2, "l": 2, "b": 2, "q": 2, "y": 2, "z": 2, "w": 3, "v": 2, "a": 2, "d": 3, "g": 2, "j": 2, "n": 2, "o": 2, "p": 2, "x": 2, "u": 2
}

const CATS := [
	["dmg", "⚔ Урон и крит", "множители и прибавки к урону выстрела"],
	["dot", "☠ Яды и кровь", "урон со временем и усиление этих эффектов"],
	["ctl", "❄ Контроль", "замедление, паралич, заморозка"],
	["aoe", "💥 Область", "удар по нескольким врагам: молнии, всплески, взрывы"],
	["mob", "🥚 Мобы", "призванные существа, которые грызут врагов"],
	["cha", "🔗 Цепочки и повторы", "повторные выстрелы и гарантии срабатывания"],
	["eco", "🪙 Экономика", "кровь за выстрелы и убийства"],
	["sup", "🛡 Поддержка", "ауры для соседних башен"],
	["wpn", "🦷 Оружие", "вставляется в слот оружия"]
]

const CK := {
	"dmg": "EeBuMUgyPHp",
	"dot": "SKlODbAInVj",
	"ctl": "LQq",
	"aoe": "YzZwCkit",
	"mob": "WGo",
	"cha": "NdXxRFJTa",
	"eco": "rv",
	"sup": "123456",
	"wpn": "fcshm"
}

const SYN := {
	"fD": ["Рваная рана", "кровотечение ×2"],
	"fS": ["Ядовитый клык", "яд ×2"],
	"cZ": ["Разряд", "молния бьёт 4 цели"],
	"cQ": ["Захват", "паралич 2.5 с"],
	"sA": ["Кислотное облако", "всплеск ещё и разъедает"],
	"sS": ["Токсичное облако", "всплеск ещё и травит"],
	"hM": ["Таран", "урон ×1.3 сверху"],
	"hE": ["Раскол", "крит ×5 вместо ×3"],
	"hQ": ["Нокдаун", "паралич 2 с"],
	"mS": ["Токсичный рой", "яд на всех целях роя"],
	"mD": ["Кровавый рой", "кровь на всех целях роя"]
}

const TR := {
	"R": ["hit", "other"],
	"F": ["kill", "reset"],
	"J": ["crit", "again"],
	"T": ["stat", "again"]
}

const RFT := {
	"kill": "убийство",
	"crit": "крит",
	"hit": "попадание",
	"stat": "яд/кровь на цели"
}

const RFA := {
	"reset": "без перезарядки",
	"again": "ещё выстрел по цели",
	"other": "выстрел в другого"
}

const STM := {
	"one": "Хватит 1 шт. (копии не складываются)",
	"bool": "2-я копия = доп. шанс сработать",
	"dim": "Копии убывают: 100% → 65% → 48%",
	"cap2": "До 2 копий (лимит 6 мобов/башню)",
	"gold": "1-я +2🩸, 2-я +1🩸, 3-я +0",
	"aur": "Только на соседние башни (складываются)",
	"aur1": "На соседей (хватит 1 шт.)",
	"wpn": "Слот оружия / в ветке = доп. удар"
}

const SU := {
	"1": ["am", 0.25, 120.0, Color("#ff9ecb")],
	"2": ["ar", 0.22, 120.0, Color("#7ee8ff")],
	"3": ["ag", 0.15, 120.0, Color("#b8ff6a")],
	"4": ["ab", 0.12, 120.0, Color("#ffd34d")],
	"5": ["q", 0.4, 200.0, Color("#ffb300")],
	"6": ["ap", 1.0, 120.0, Color("#9be05a")]
}

const PT: Array[Vector2] = [
	Vector2(0, 60),
	Vector2(500, 60),
	Vector2(500, 170),
	Vector2(120, 170),
	Vector2(120, 290),
	Vector2(640, 290)
]

const PERKS := [
	{"id": "dmg", "i": "⚔️", "n": "Гиперметаболизм", "d": "Урон всех башен +18% (складывается).", "v": 0.18},
	{"id": "spd", "i": "⚡", "n": "Миелинизация", "d": "Скорость стрельбы всех башен +15%.", "v": 0.15},
	{"id": "prb", "i": "🎯", "n": "Острый рефлекс", "d": "Шанс срабатывания всех органов +8%.", "v": 0.08},
	{"id": "dot", "i": "☠️", "n": "Биохимическая ярость", "d": "Урон ядов, крови и змеиного яда +35%.", "v": 0.35},
	{"id": "ap", "i": "🧪", "n": "Бронебойные ферменты", "d": "Игнорирование 45% брони и +35% урона по щитам.", "v": 0.45},
	{"id": "int", "i": "🏦", "n": "Сложный процент", "d": "Проценты с запаса крови ×1.5 и лимит процентов +45.", "v": 1.0},
	{"id": "cap", "i": "🧠", "n": "Расширение черепа", "d": "Все текущие и новые мозги получают +2 ёмкости.", "v": 2.0},
	{"id": "hp", "i": "❤️", "n": "Регенерация тканей", "d": "+5 ❤ сейчас и +5 к максимуму жизней.", "v": 5.0},
	{"id": "adr", "i": "💉", "n": "Выброс катехоламинов", "d": "Адреналин длится +2 с и заряжается убийствами на 25% быстрее.", "v": 1.0},
	{"id": "gld", "i": "🪙", "n": "Трофейный инстинкт", "d": "+20% крови за убийство врагов.", "v": 0.2},
	{"id": "rng", "i": "🔭", "n": "Дальновидность", "d": "Дальность всех башен +15%.", "v": 0.15},
	{"id": "mob", "i": "🥚", "n": "Симбиоз роя", "d": "Мобы наносят +35% урона и живут на 2 с дольше.", "v": 0.35}
]

const BOSSN: Array[String] = [
	"",
	"ЦИТОКИНОВЫЙ ШТОРМ",
	"БАГРОВЫЙ ПАТОГЕН",
	"ХИТИНОВЫЙ ТИТАН",
	"ИММУННЫЙ КОЛОСС",
	"НЕЙРО-ПОЖИРАТЕЛЬ",
	"АУТОИММУННЫЙ ЛЕВИАФАН",
	"АПЕКС-ВИРУС"
]

const EN_INF := [
	["Кокк", "Обычный вирус-возбудитель."],
	["Бегун (с w2)", "Быстрый жгутиконосец с малым запасом здоровья."],
	["Громила (с w3)", "Высокое здоровье; с 4-й волны лечится, пока не отравлен и не кровоточит."],
	["Босс (каждые 5 волн)", "Фазы иммунитета, призыв свиты, волна лечения (лечит себя, если без яда/крови). На w30 — Финальный босс!"],
	["Панцирник (с w4)", "Плоская броня режет частые мелкие удары (Клешня/Рой). Пробивается Рогом, критами, кислотой (режет броню вдвое) и ядом/кровью."],
	["Щитоносец (с w6)", "Мембранный щит поглощает урон и блокирует яд/кровь/стан. Восстанавливается через 2.5 с без урона."],
	["Слизевик (с w7)", "Полный иммунитет к яду и змеиному яду, но получает ×1.35 урона от кровотечения."],
	["Митозник (с w8)", "При смерти делится на 2 шустрые микроклетки."],
	["Микроклетка", "Мелкий быстрый потомок Митозника."],
	["Антитело (с w9)", "Раз в 3.2 с выпускает импульс в ближайшую башню и отключает 1 случайный орган на 3.5 с."]
]

const WAVE_MESSAGES := {
	2: "Новые враги: быстрые бегуны.",
	3: "Новые враги: громилы с большим запасом здоровья.",
	4: "Новые враги: 🛡 Панцирники (броня режет мелкие удары — бери Рог, кислоту или яд). Громилы начинают лечиться!",
	5: "⚠ Босс-волна! У босса есть фазы иммунитета, призыв и волна лечения (яд и кровь блокируют его лечение).",
	6: "Новые враги: 🔵 Щитоносцы — щит блокирует эффекты и восстанавливается без урона.",
	7: "Новые враги: 🟣 Слизевики — иммунны к яду, но получают ×1.35 от кровотечения.",
	8: "Новые враги: 🧬 Митозники — при смерти делятся на 2 шустрые микроклетки.",
	9: "Новые враги: 🚫 Антитела — отключают случайный орган в ближайшей башне на 3.5 с!",
	30: "👑 ФИНАЛЬНЫЙ БОСС: Аутоиммунный Левиафан! Победи его, чтобы выиграть забег."
}

const ENEMY_COLORS: Array[Color] = [
	Color("#d8d35a"), Color("#ff9f43"), Color("#8d9bb0"), Color("#e03052"), Color("#7d93ab"),
	Color("#4ec8f0"), Color("#9855e8"), Color("#ff72b6"), Color("#ffaad4"), Color("#d99eff")
]

var O: Dictionary = {}
var CN: Dictionary = {}
var CO: Dictionary = {}
var SL: Array[float] = []
var TOT: float = 0.0
var _tex_cache: Dictionary = {}

func _ready() -> void:
	var txt := FileAccess.get_file_as_string("res://data/organs.json")
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		O = parsed
	for i in range(CATS.size()):
		var c = CATS[i]
		CN[c[0]] = c[1]
		CO[c[0]] = i
	for k in K:
		if O.has(k):
			O[k]["r"] = RR.get(k, 1)
			var cat := "cha"
			for ckey in CK.keys():
				if CK[ckey].contains(k):
					cat = ckey
					break
			O[k]["c"] = cat
	SL.clear()
	TOT = 0.0
	for i in range(1, PT.size()):
		var l := PT[i].distance_to(PT[i - 1])
		SL.append(l)
		TOT += l

func safe_organ_filename(k: String) -> String:
	if k.length() == 1:
		var code := k.unicode_at(0)
		if code >= 65 and code <= 90:
			return "u_%s.svg" % k
		if code >= 97 and code <= 122:
			return "l_%s.svg" % k
	return "d_%s.svg" % k

func get_organ_texture(k: String) -> Texture2D:
	if _tex_cache.has(k):
		return _tex_cache[k]
	var path := "res://assets/organs/" + safe_organ_filename(k)
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			tex = res
	if tex == null and FileAccess.file_exists(path):
		var svg_str := FileAccess.get_file_as_string(path)
		var img := Image.new()
		if img.load_svg_from_string(svg_str, 1.0) == OK:
			tex = ImageTexture.create_from_image(img)
	_tex_cache[k] = tex
	return tex

func rarity_color(k: String) -> Color:
	var o: Dictionary = O.get(k, {})
	if o.get("lg", 0) == 1:
		return Color("#ffb300")
	var r: int = int(o.get("r", 1))
	if r >= 3:
		return Color("#b46cff")
	if r == 2:
		return Color("#4d9bff")
	return Color("#d9a640")

func rq_text(k: String) -> String:
	var o: Dictionary = O.get(k, {})
	var rq: String = str(o.get("rq", ""))
	if rq.is_empty():
		return ""
	var parts: Array[String] = []
	for i in range(rq.length()):
		var c := rq.substr(i, 1)
		if O.has(c):
			parts.append(str(O[c]["i"]) + " " + str(O[c]["n"]))
	return "Нужен выше: " + " или ".join(parts)

func kids_of(k: String) -> Array[String]:
	var res: Array[String] = []
	for z in K:
		var rq: String = str(O[z].get("rq", ""))
		if not rq.is_empty() and rq.contains(k):
			res.append(z)
	return res

func syn_list(k: String) -> Array[String]:
	var res: Array[String] = []
	var is_w: bool = int(O[k].get("w", 0)) == 1
	for q in SYN.keys():
		var q_str := str(q)
		var match_k: bool = (q_str.substr(0, 1) == k) if is_w else (q_str.substr(1, 1) == k)
		if match_k:
			var oth: String = q_str.substr(1, 1) if is_w else q_str.substr(0, 1)
			res.append(str(O[oth]["i"]) + " " + str(SYN[q][0]) + " — " + str(SYN[q][1]))
	return res

func branch_cost(n: int) -> int:
	if n < 4:
		return [0, 40, 70, 100][n]
	return 100 + 30 * (n - 3)

func cap_cost(cap: int) -> int:
	return 30 + 10 * (cap - 6)

func path_at(d: float) -> Vector2:
	var rem := d
	var i := 0
	while i < SL.size() - 1 and rem > SL[i]:
		rem -= SL[i]
		i += 1
	var t := clampf(rem / maxf(0.001, SL[i]), 0.0, 1.0)
	return PT[i].lerp(PT[i + 1], t)

func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)

func base_hp(w: int) -> float:
	return 30.0 * pow(1.115, minf(float(w), 15.0)) * pow(1.08, maxf(0.0, float(w - 15))) * (1.0 + float(w) * 0.03)

func build_wave(w: int) -> Array[Dictionary]:
	var n := 6 + w * 2
	var arr: Array[Dictionary] = []
	for k in range(n - 1, -1, -1):
		var ty := 0
		if w % 5 == 0 and k == 0:
			ty = 3
		elif w >= 9 and k % 9 == 4:
			ty = 9
		elif w >= 8 and k % 8 == 3:
			ty = 7
		elif w >= 7 and k % 7 == 5:
			ty = 6
		elif w >= 6 and k % 6 == 2:
			ty = 5
		elif w >= 4 and k % 5 == 1:
			ty = 4
		elif w >= 3 and k % 4 == 2:
			ty = 2
		elif w >= 2 and k % 3 == 1:
			ty = 1
		arr.append({"ty": ty, "w": w})
	return arr
