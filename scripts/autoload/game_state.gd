extends Node

signal ui_changed(flags: int) # bit 1 = panels/inv, bit 2 = brain
signal message_logged(text: String)
signal brain_pulsed(tower: Dictionary)
signal brain_disabled_changed(tower: Dictionary)
signal gacha_opened(win_key: String)
signal perk_modal_requested
signal win_modal_requested

const SAVE_PATH := "user://nervy_save_v1.json"

var gold: int = 260
var lives: int = 25
var max_lives: int = 25
var wave: int = 0
var run: bool = false
var over: bool = false
var pause: bool = false
var won: bool = false
var pend_win: bool = false

var en: Array[Dictionary] = []
var tw: Array[Dictionary] = []
var mites: Array[Dictionary] = []
var fl_fx: Array[Dictionary] = []
var pt: Array[Dictionary] = []
var tx: Array[Dictionary] = []
var vx: Array[Dictionary] = []
var dc: Array[Dictionary] = []
var lk: Array[Dictionary] = []
var bn: Variant = null
var sq: Array[Dictionary] = []
var _delayed_shots: Array[Dictionary] = []

var wtot: int = 0
var leaked: int = 0
var perks: Dictionary = {}
var kills: int = 0
var adk: int = 0
var inv: Dictionary = {}
var sp_inv: Array[Dictionary] = []

var ts: int = -1 # selected tower index (-1 = none)
var pk: Variant = null # null or {"k": "sp"|"w"|"i", "i": int}
var arm: String = "" # armed organ key
var sid: int = 1
var spd: int = 1

var qt: float = 0.0
var adr: float = 0.0
var adc: float = 0.0
var shk: float = 0.0
var fla: float = 0.0

var _au_timer: float = 0.0
var _save_timer: float = 0.0
var _perk_timer: float = -1.0
var _last_info: String = "Нажми на поле, чтобы вырастить мозг (50). Цель — победить финального босса на 30-й волне."

func _ready() -> void:
	_init_fresh_state()
	load_game()

func _init_fresh_state() -> void:
	gold = 260
	lives = 25
	max_lives = 25
	wave = 0
	run = false
	over = false
	pause = false
	won = false
	pend_win = false
	en.clear()
	tw.clear()
	mites.clear()
	fl_fx.clear()
	pt.clear()
	tx.clear()
	vx.clear()
	dc.clear()
	lk.clear()
	sq.clear()
	_delayed_shots.clear()
	bn = null
	wtot = 0
	leaked = 0
	perks.clear()
	kills = 0
	adk = 0
	ts = -1
	pk = null
	arm = ""
	sid = 1
	spd = 1
	qt = 0.0
	adr = 0.0
	adc = 0.0
	shk = 0.0
	fla = 0.0
	_perk_timer = -1.0

	inv.clear()
	for k in GameData.K:
		inv[k] = 0
	var starter := {
		"1": 1, "2": 1, "4": 1, "k": 1, "r": 1,
		"E": 1, "S": 1, "L": 1, "H": 1, "A": 1, "N": 1, "Y": 1, "M": 1, "D": 1,
		"f": 2, "c": 1, "R": 1, "F": 1, "J": 1, "T": 1, "e": 1
	}
	for k in starter.keys():
		inv[k] = starter[k]
	sp_inv = [{"id": 1, "dmg": 14, "rate": 0.6, "range": 130, "lv": 0}]

func reset_game() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_init_fresh_state()
	say("Нажми на поле, чтобы вырастить мозг (50). Цель — победить финального босса на 30-й волне.")
	ui_changed.emit(3)

func _process(delta: float) -> void:
	var rd := minf(0.05, delta)
	var dt := rd * float(spd)

	if _perk_timer > 0.0:
		_perk_timer -= rd
		if _perk_timer <= 0.0:
			_perk_timer = -1.0
			perk_modal_requested.emit()

	_save_timer += rd
	if _save_timer >= 2.0:
		_save_timer = 0.0
		save_game()

	if over or pause:
		return

	adr = maxf(0.0, adr - dt)
	adc = maxf(0.0, adc - dt)
	shk = maxf(0.0, shk - rd)
	fla = maxf(0.0, fla - rd)

	if run:
		qt -= dt
		if not sq.is_empty() and qt <= 0.0:
			var it: Dictionary = sq.pop_front()
			qt = maxf(0.36, 0.68 - float(wave) * 0.008)
			en.append(mk_en(int(it["ty"]), int(it["w"]), 0.0))
			if sq.size() <= int(floor(float(wtot) * 0.55)):
				ui_changed.emit(1)
		if sq.is_empty() and en.is_empty():
			run = false
			SoundFX.clear()
			var int_mul := 1.0 + float(pk_n("int")) * 0.5
			var int_cap := 30 + wave * 6 + pk_n("int") * 45
			var intr := mini(int_cap, int(floor(float(gold) * 0.1 * int_mul)))
			var bns := 25 + wave * 5 + intr
			gold += bns
			var hmsg := ""
			if leaked == 0 and lives < max_lives:
				lives = mini(max_lives, lives + 1)
				hmsg = " · +1 ❤ (без утечек!)"
			banner("✦ ВОЛНА %d ПРОЙДЕНА" % wave, "+%d 🩸 (проц. +%d)%s" % [bns, intr, hmsg], Color("#ffd34d"))
			say("Волна %d пройдена: +%d крови (проценты +%d)%s" % [wave, bns, intr, hmsg])
			ui_changed.emit(1)

	# Process enemies
	for i in range(en.size()):
		var e: Dictionary = en[i]
		if e.get("dead", false):
			continue
		if float(e.get("hf", 0.0)) > 0.0:
			e["hf"] = float(e["hf"]) - rd
		if float(e.get("imm", 0.0)) > 0.0:
			e["imm"] = float(e["imm"]) - dt
		if float(e.get("msh", 0.0)) > 0.0:
			if float(e.get("shd", 0.0)) > 0.0:
				e["shd"] = float(e["shd"]) - dt
			elif float(e.get("sh", 0.0)) < float(e["msh"]):
				e["sh"] = minf(float(e["msh"]), float(e["sh"]) + float(e["msh"]) * 0.14 * dt)
		if float(e.get("pois", 0.0)) > 0.0:
			e["pois"] = float(e["pois"]) - dt
			hit(e, float(e.get("pdps", 5.0)) * dt, true)
		if float(e.get("slow", 0.0)) > 0.0:
			e["slow"] = float(e["slow"]) - dt
		if float(e.get("vuln", 0.0)) > 0.0:
			e["vuln"] = float(e["vuln"]) - dt
		if float(e.get("bld", 0.0)) > 0.0:
			e["bld"] = float(e["bld"]) - dt
			hit(e, float(e.get("bdps", 3.0)) * dt, true)
			if randf() < dt * 2.2:
				decal(float(e["x"]) + (randf() - 0.5) * 6.0, float(e["y"]) + (randf() - 0.5) * 6.0, 3.5, Color("#b80d2c"), 3.0)
		if float(e.get("vn", 0.0)) > 0.0:
			e["vn"] = float(e["vn"]) - dt
			hit(e, float(e.get("vdps", 15.0)) * dt, true)
		if e.get("dead", false) and not e.get("dk", false) and e.get("src", null) != null:
			e["dk"] = true
			dk(e)
		if e.get("dead", false):
			continue
		var has_dot := float(e.get("pois", 0.0)) > 0.0 or float(e.get("bld", 0.0)) > 0.0 or float(e.get("vn", 0.0)) > 0.0
		if float(e.get("rg", 0.0)) > 0.0 and not has_dot:
			e["hp"] = minf(float(e["mx"]), float(e["hp"]) + float(e["mx"]) * float(e["rg"]) * dt)
		if int(e["ty"]) == 3:
			e["smt"] = float(e["smt"]) - dt
			if float(e["smt"]) <= 0.0:
				var is_fin := int(e.get("fin", 0)) == 1
				e["smt"] = 4.6 if is_fin else 5.8
				var ew := int(e["w"])
				var mty := 1 if ew <= 10 else (5 if ew <= 20 else 8)
				var cnt := 3 if is_fin else 2
				for k in range(cnt):
					en.append(mk_en(mty, ew, maxf(0.0, float(e["d"]) - 14.0 + float(k) * 10.0)))
				vfx("ring", float(e["x"]), float(e["y"]), {"r": 48.0, "col": Color("#c77dff"), "w": 3.0, "m": 0.45})
				pop(float(e["x"]), float(e["y"]) - 28.0, "⚡ ПРИЗЫВ!", Color("#d8b0ff"))
			e["hlt"] = float(e["hlt"]) - dt
			if float(e["hlt"]) <= 0.0:
				var is_fin2 := int(e.get("fin", 0)) == 1
				e["hlt"] = 5.6 if is_fin2 else 6.8
				vfx("cloud", float(e["x"]), float(e["y"]), {"r": 120.0, "col": Color("#4fd36b"), "m": 0.6})
				if not has_dot:
					e["hp"] = minf(float(e["mx"]), float(e["hp"]) + float(e["mx"]) * 0.04)
				for q in en:
					if q != e and not q.get("dead", false) and Vector2(float(q["x"]), float(q["y"])).distance_to(Vector2(float(e["x"]), float(e["y"]))) < 120.0:
						var q_dot := float(q.get("pois", 0.0)) > 0.0 or float(q.get("bld", 0.0)) > 0.0 or float(q.get("vn", 0.0)) > 0.0
						if not q_dot:
							q["hp"] = minf(float(q["mx"]), float(q["hp"]) + float(q["mx"]) * 0.15)
				pop(float(e["x"]), float(e["y"]) - 36.0, "✚ БИО-ПУЛЬС", Color("#4fd36b"))
		if e.has("sil"):
			e["sil"] = float(e["sil"]) - dt
			if float(e["sil"]) <= 0.0:
				e["sil"] = 5.2 if int(e["ty"]) == 3 else 3.2
				var rad := 190.0 if int(e["ty"]) == 3 else 145.0
				var ep := Vector2(float(e["x"]), float(e["y"]))
				var best_t: Variant = null
				var best_dist := 1e9
				for t in tw:
					var tp := Vector2(float(t["x"]), float(t["y"]))
					var dist := tp.distance_to(ep)
					if dist < rad:
						var flat := fl(t)
						var t_dis: Dictionary = t.get("dis", {})
						var has_act := false
						for idx in range(flat.size()):
							if flat[idx]["o"] != null and float(t_dis.get(idx, 0.0)) <= 0.0:
								has_act = true
								break
						if has_act and dist < best_dist:
							best_dist = dist
							best_t = t
				if best_t != null:
					var t: Dictionary = best_t
					var flat2 := fl(t)
					var t_dis2: Dictionary = t.get("dis", {})
					var act: Array[int] = []
					for idx in range(flat2.size()):
						if flat2[idx]["o"] != null and float(t_dis2.get(idx, 0.0)) <= 0.0:
							act.append(idx)
					if not act.is_empty():
						var ix: int = act[randi() % act.size()]
						var oo: String = str(flat2[ix]["o"])
						t_dis2[ix] = 3.5
						t["dis"] = t_dis2
						fl_fx.append({"a": float(e["x"]), "b": float(e["y"]), "c": float(t["x"]), "d": float(t["y"]), "t": 0.32, "m": 0.32, "z": true, "col": Color("#e080ff"), "w": 4.0})
						vfx("ring", float(t["x"]), float(t["y"]), {"r": 34.0, "col": Color("#ff4d6d"), "w": 2.5, "m": 0.4})
						pop(float(t["x"]), float(t["y"]) - 28.0, "🚫 " + str(GameData.O[oo]["n"]), Color("#ff7aa2"))
						if ts >= 0 and ts < tw.size() and tw[ts] == t:
							brain_disabled_changed.emit(t)
		if float(e.get("stun", 0.0)) > 0.0:
			e["stun"] = float(e["stun"]) - dt
		var spd_step := 0.0
		if float(e.get("stun", 0.0)) <= 0.0:
			spd_step = (42.0 + float(wave) * 0.85) * float(e.get("sp", 1.0)) * (0.55 if float(e.get("slow", 0.0)) > 0.0 else 1.0) * dt
		e["d"] = float(e["d"]) + spd_step
		if float(e["d"]) >= GameData.TOT:
			e["dead"] = true
			var dmg_l := 5 if int(e["ty"]) == 3 else 1
			lives -= dmg_l
			leaked += dmg_l
			SoundFX.hurt()
			shk = 0.48
			fla = 0.55
			vfx("ring", 640.0, 290.0, {"r": 90.0, "col": Color("#ff3355"), "w": 5.0, "m": 0.55})
			fx(634.0, 290.0, Color("#ff3355"), 22, 130.0, "blood")
			ui_changed.emit(1)
			if lives <= 0:
				over = true
				banner("☠ ОРГАНИЗМ ПОГИБ", "Нажми ⟲ чтобы начать заново", Color("#ff4d6d"))
				say("Организм погиб. Нажми ⟲, чтобы начать заново.")
		var p := GameData.path_at(minf(float(e["d"]), GameData.TOT))
		var prev_p := Vector2(float(e["x"]), float(e["y"]))
		if p.distance_to(prev_p) > 0.05:
			e["ang"] = (p - prev_p).angle()
		e["x"] = p.x
		e["y"] = p.y

	# Filter dead enemies
	for i in range(en.size() - 1, -1, -1):
		if en[i].get("dead", false):
			en.remove_at(i)

	# Auras
	_au_timer -= dt
	if _au_timer <= 0.0:
		_au_timer = 0.2
		aur()

	# Delayed shots (Echo, Reflex, Sight, Parasite)
	for i in range(_delayed_shots.size() - 1, -1, -1):
		var ds: Dictionary = _delayed_shots[i]
		ds["t"] = float(ds["t"]) - dt
		if float(ds["t"]) <= 0.0:
			_delayed_shots.remove_at(i)
			var t: Dictionary = ds["t_ref"]
			if not (t in tw) or t.get("sp") == null or t.get("wp") == null:
				continue
			var target: Variant = ds["e_ref"]
			if ds.get("bat", false):
				var eff_r := float(t["sp"]["range"]) * float(GameData.O[t["wp"]]["rg"]) * float(t.get("ag", 1.0)) * (1.0 + pk_v("rng"))
				var tp := Vector2(float(t["x"]), float(t["y"]))
				for cand in en:
					if cand != target and not cand.get("dead", false) and tp.distance_to(Vector2(float(cand["x"]), float(cand["y"]))) < eff_r:
						target = cand
						break
			if target != null and not target.get("dead", false):
				shoot(t, target, bool(ds["rep"]), bool(ds["rf"]))

	# Towers
	var p_spd := 1.0 + pk_v("spd")
	var p_rng := 1.0 + pk_v("rng")
	for t in tw:
		var t_dis: Dictionary = t.get("dis", {})
		if not t_dis.is_empty():
			var changed := false
			for k in t_dis.keys().duplicate():
				t_dis[k] = float(t_dis[k]) - dt
				if float(t_dis[k]) <= 0.0:
					t_dis.erase(k)
					changed = true
			if changed and ts >= 0 and ts < tw.size() and tw[ts] == t:
				brain_disabled_changed.emit(t)
		t["cd"] = float(t.get("cd", 0.0)) - dt * (3.0 if adr > 0.0 else 1.0) * float(t.get("ar", 1.0)) * p_spd
		if float(t["cd"]) > 0.0 or t.get("sp") == null or t.get("wp") == null:
			continue
		var rg := float(t["sp"]["range"]) * float(GameData.O[t["wp"]]["rg"]) * float(t.get("ag", 1.0)) * p_rng
		var b: Variant = null
		var tm := int(t.get("tm", 0))
		var tp := Vector2(float(t["x"]), float(t["y"]))
		for e in en:
			if e.get("dead", false):
				continue
			if tp.distance_to(Vector2(float(e["x"]), float(e["y"]))) < rg:
				if b == null:
					b = e
				else:
					var take := false
					match tm:
						0: take = float(e["d"]) > float(b["d"])
						1: take = float(e["hp"]) > float(b["hp"])
						2: take = float(e["hp"]) < float(b["hp"])
						3: take = float(e["d"]) < float(b["d"])
					if take:
						b = e
		if b != null:
			shoot(t, b, false, false)
			t["cd"] = 0.08 if t.get("rs", false) else float(t["sp"]["rate"]) * float(GameData.O[t["wp"]]["rt"])
			t["rs"] = false

	# Mites
	for m in mites:
		m["t"] = float(m["t"]) - dt
		var b: Variant = null
		var bd := 1e9
		var mp := Vector2(float(m["x"]), float(m["y"]))
		var hp_pos := Vector2(float(m["hx"]), float(m["hy"]))
		var m_rg := float(m.get("rg", 0.0))
		for e in en:
			if e.get("dead", false):
				continue
			var ep := Vector2(float(e["x"]), float(e["y"]))
			if m_rg > 0.0 and ep.distance_to(hp_pos) > m_rg:
				continue
			var d := ep.distance_to(mp)
			if d < bd:
				bd = d
				b = e
		if b != null:
			var bp := Vector2(float(b["x"]), float(b["y"]))
			m["ang"] = (bp - mp).angle()
			if bd > 8.0:
				var dir := (bp - mp) / bd
				m["x"] = float(m["x"]) + dir.x * 98.0 * dt
				m["y"] = float(m["y"]) + dir.y * 98.0 * dt
			else:
				hit(b, float(m.get("dps", 14.0)) * dt, false)
		else:
			var hd := hp_pos.distance_to(mp)
			if hd > 24.0:
				m["ang"] = (hp_pos - mp).angle()
				var dir2 := (hp_pos - mp) / hd
				m["x"] = float(m["x"]) + dir2.x * 65.0 * dt
				m["y"] = float(m["y"]) + dir2.y * 65.0 * dt
	for i in range(mites.size() - 1, -1, -1):
		if float(mites[i]["t"]) <= 0.0:
			mites.remove_at(i)

	# Visual FX ticks (real time rd)
	for i in range(fl_fx.size() - 1, -1, -1):
		fl_fx[i]["t"] = float(fl_fx[i]["t"]) - rd
		if float(fl_fx[i]["t"]) <= 0.0:
			fl_fx.remove_at(i)
	for i in range(pt.size() - 1, -1, -1):
		var p: Dictionary = pt[i]
		p["t"] = float(p["t"]) - rd
		if float(p["t"]) <= 0.0:
			pt.remove_at(i)
			continue
		p["x"] = float(p["x"]) + float(p["vx"]) * rd
		p["y"] = float(p["y"]) + float(p["vy"]) * rd
		var dr := 0.91 if str(p["k"]) == "blood" else 0.94
		p["vx"] = float(p["vx"]) * dr
		p["vy"] = float(p["vy"]) * dr
		if str(p["k"]) == "ember":
			p["vy"] = float(p["vy"]) - 24.0 * rd
	for i in range(vx.size() - 1, -1, -1):
		vx[i]["t"] = float(vx[i]["t"]) - rd
		if float(vx[i]["t"]) <= 0.0:
			vx.remove_at(i)
	for i in range(dc.size() - 1, -1, -1):
		dc[i]["t"] = float(dc[i]["t"]) - rd
		if float(dc[i]["t"]) <= 0.0:
			dc.remove_at(i)
	if bn != null:
		bn["t"] = float(bn["t"]) - rd
		if float(bn["t"]) <= 0.0:
			bn = null
	for i in range(tx.size() - 1, -1, -1):
		tx[i]["t"] = float(tx[i]["t"]) - rd
		tx[i]["y"] = float(tx[i]["y"]) - 26.0 * rd
		if float(tx[i]["t"]) <= 0.0:
			tx.remove_at(i)

# --- Helpers ---
func pk_n(id: String) -> int:
	return int(perks.get(id, 0))

func pk_v(id: String) -> float:
	for p in GameData.PERKS:
		if str(p["id"]) == id:
			return float(pk_n(id)) * float(p["v"])
	return 0.0

func adr_cost() -> int:
	return 25 + wave * 6

func adr_req() -> int:
	return maxi(8, int(round(20.0 * pow(0.78, float(pk_n("adr"))))))

func can_early() -> bool:
	return run and not over and not pause and sq.size() <= int(floor(float(wtot) * 0.55)) and (wave != 30 or won)

func early_bonus() -> int:
	return 15 + wave * 4 + mini(40, (sq.size() + en.size()) * 2)

func say(text: String) -> void:
	_last_info = text
	if text.begins_with("🔒") or text.begins_with("⚠ Перегрузка") or text.begins_with("Не хватает") or text.contains("только оружие"):
		SoundFX.err()
	message_logged.emit(text)

func get_last_info() -> String:
	return _last_info

func fx(px: float, py: float, col: Color, n: int, sp: float = 65.0, k: String = "orb") -> void:
	if pt.size() > 480:
		return
	for i in range(n):
		var a := randf() * TAU
		var v := sp * (0.35 + randf() * 0.95)
		var m := (0.35 + randf() * 0.35) * (1.4 if k == "ember" else 1.0)
		var sz := 2.2 if k == "spark" else (2.8 if k == "blood" else 1.8 + randf() * 2.2)
		pt.append({
			"x": px, "y": py,
			"vx": cos(a) * v,
			"vy": sin(a) * v - (28.0 if k == "ember" else 0.0),
			"t": m, "m": m, "col": col, "sz": sz, "k": k
		})

func vfx(ty: String, px: float, py: float, opts: Dictionary = {}) -> void:
	if vx.size() > 90:
		vx.pop_front()
	var m := float(opts.get("m", 0.45))
	var d := opts.duplicate()
	d["ty"] = ty
	d["x"] = px
	d["y"] = py
	d["t"] = m
	d["m"] = m
	vx.append(d)

func decal(px: float, py: float, r: float, col: Color, m: float = 4.5) -> void:
	if dc.size() > 42:
		dc.pop_front()
	dc.append({"x": px, "y": py, "r": r, "col": col, "t": m, "m": m, "a": randf() * TAU})

func banner(s: String, sub: String = "", col: Color = Color("#ffb3c6")) -> void:
	bn = {"s": s, "sub": sub, "col": col, "t": 2.2, "m": 2.2}

func pop(px: float, py: float, s: String, col: Color, big: bool = false) -> void:
	if tx.size() > 55:
		tx.pop_front()
	var m := 1.15 if big else 0.9
	tx.append({"x": px, "y": py, "s": s, "col": col, "t": m, "m": m, "big": big})

# --- Tree & Tower Operations ---
func mk_n() -> Dictionary:
	return {"o": null, "k": []}

func back(n: Dictionary) -> void:
	if n.get("o") != null:
		var oid := str(n["o"])
		inv[oid] = int(inv.get(oid, 0)) + 1
	for c in n.get("k", []):
		back(c)

func _fix(n: Dictionary, d: int) -> void:
	var oid = n.get("o")
	var need: int = int(GameData.O[oid]["r"]) if oid != null and GameData.O.has(oid) else 0
	var kids: Array = n["k"]
	while kids.size() < need:
		kids.append(mk_n())
	while kids.size() > need:
		back(kids.pop_back())
	for c in kids:
		_fix(c, d + 1)

func _chq(n: Dictionary, par: Variant) -> void:
	var oid = n.get("o")
	if oid != null and GameData.O.has(oid):
		var rq: String = str(GameData.O[oid].get("rq", ""))
		if not rq.is_empty():
			if par == null or not rq.contains(str(par)):
				inv[str(oid)] = int(inv.get(str(oid), 0)) + 1
				say("🔒 %s %s вернулся в инвентарь. %s" % [str(GameData.O[oid]["i"]), str(GameData.O[oid]["n"]), GameData.rq_text(str(oid))])
				n["o"] = null
	for c in n.get("k", []):
		_chq(c, n.get("o"))

func norm(t: Dictionary) -> void:
	t["_f"] = null
	for r in t["br"]:
		_chq(r, null)
	for r in t["br"]:
		_fix(r, 0)
	t["_f"] = null

func _walk_fl(n: Dictionary, p: int, res: Array) -> void:
	var i := res.size()
	res.append({"o": n.get("o"), "p": p, "n": n})
	for c in n.get("k", []):
		_walk_fl(c, i, res)

func fl(t: Dictionary) -> Array:
	if t.get("_f") != null:
		return t["_f"]
	var res: Array = []
	for b in t["br"]:
		_walk_fl(b, -1, res)
	t["_f"] = res
	return res

func _walk_lay(n: Dictionary, d: int, st: Dictionary) -> void:
	n["d"] = d
	st["max_d"] = maxi(int(st["max_d"]), d)
	var kids: Array = n["k"]
	if kids.is_empty():
		n["y"] = float(st["row"])
		st["row"] = float(st["row"]) + 1.0
	else:
		for c in kids:
			_walk_lay(c, d + 1, st)
		n["y"] = (float(kids[0]["y"]) + float(kids[-1]["y"])) * 0.5

func lay(t: Dictionary, portrait_mode: bool = false) -> Dictionary:
	var st := {"row": 0.0, "max_d": 0}
	for b in t["br"]:
		_walk_lay(b, 0, st)
		st["row"] = float(st["row"]) + 0.35
	var row := float(st["row"]) - 0.35
	var max_d := int(st["max_d"])
	var sp := maxf(row - 1.0, 0.0)
	var rh := minf(80.0, 270.0 / maxf(sp, 1.0))
	var y0 := 190.0 - sp * rh * 0.5
	var flat := fl(t)
	if portrait_mode:
		var cw := minf(78.0, 380.0 / maxf(sp, 1.0))
		t["dx"] = 100.0
		var bh := 380.0 + float(max_d) * 100.0 + 90.0
		for q in flat:
			var n: Dictionary = q["n"]
			n["x"] = 320.0 - sp * cw * 0.5 + float(n["y"]) * cw
			n["py"] = 380.0 + float(n["d"]) * 100.0
		return {"rh": cw, "bh": bh}
	t["dx"] = minf(95.0, 330.0 / maxf(float(max_d), 1.0))
	for q in flat:
		var n: Dictionary = q["n"]
		n["py"] = y0 + float(n["y"]) * rh
		n["x"] = 285.0 + float(n["d"]) * float(t["dx"])
	return {"rh": rh, "bh": 360.0}

func mk_sp(w: int) -> Dictionary:
	var b := mini(10, int(floor(float(w) / 3.0)))
	sid += 1
	return {
		"id": sid,
		"dmg": int(round(9.0 + float(b) + randf() * 14.0)),
		"rate": snappedf(maxf(0.28, 0.4 + randf() * 0.48 - float(b) * 0.008), 0.01),
		"range": int(round(102.0 + float(b * 2) + randf() * 58.0)),
		"lv": 0
	}

func up_sp(q: Dictionary, n: int = 1) -> void:
	for i in range(n):
		q["lv"] = int(q.get("lv", 0)) + 1
		q["dmg"] = maxi(int(q["dmg"]) + 2, int(round(float(q["dmg"]) * 1.2)))
		q["rate"] = snappedf(maxf(0.2, float(q["rate"]) * 0.92), 0.01)
		q["range"] = int(round(float(q["range"]) + 14.0))

func reroll_sp(q: Dictionary) -> void:
	var lv := int(q.get("lv", 0))
	var n := mk_sp(wave)
	q["dmg"] = n["dmg"]
	q["rate"] = n["rate"]
	q["range"] = n["range"]
	q["lv"] = 0
	if lv > 0:
		up_sp(q, lv)

func has_parent(k: String) -> bool:
	var rq: String = str(GameData.O[k].get("rq", ""))
	if rq.is_empty():
		return true
	for i in range(rq.length()):
		var c := rq.substr(i, 1)
		if int(inv.get(c, 0)) > 0:
			return true
		for t in tw:
			for n in fl(t):
				if n["o"] == c:
					return true
	return false

func rnd_organ(rar: int = 0) -> String:
	var ks: Array[String] = []
	for k in GameData.K:
		if rar == 0 or int(GameData.O[k]["r"]) == rar:
			ks.append(k)
	var weights: Array[float] = []
	var total := 0.0
	for k in ks:
		var base_w: float = 1.0 if rar > 0 else float([6, 3, 1][int(GameData.O[k]["r"]) - 1])
		var w := base_w * (1.0 if has_parent(k) else 0.32)
		weights.append(w)
		total += w
	var r := randf() * total
	for i in range(ks.size() - 1):
		r -= weights[i]
		if r <= 0.0:
			return ks[i]
	return ks[-1]

func mk_en(ty: int, w: int, d0: float = 0.0) -> Dictionary:
	var b := GameData.base_hp(w)
	var hm: float = [1.0, 0.58, 2.8, 18.0 if w == 30 else 13.0, 1.55, 0.95, 1.35, 1.2, 0.38, 1.15][ty]
	var sp: float = [1.0, 1.68, 0.62, 0.48, 0.78, 0.95, 0.92, 0.88, 1.38, 0.95][ty]
	var m: float = b * hm
	var p := GameData.path_at(d0)
	var rg := 0.025 if (ty == 2 and w >= 4) else (0.012 if ty == 3 else (0.008 if w >= 12 else 0.0))
	var e := {
		"d": d0, "hp": m, "mx": m,
		"pois": 0.0, "slow": 0.0, "vuln": 0.0, "bld": 0.0, "vn": 0.0, "stun": 0.0,
		"x": p.x, "y": p.y, "ty": ty, "sp": sp, "w": w, "rg": rg,
		"hf": 0.0, "imm": 0.0, "ang": 0.0, "dead": false
	}
	if ty == 4:
		e["arm"] = int(round(5.0 + float(w) * 1.35))
	if ty == 5:
		e["sh"] = m * 0.55
		e["msh"] = m * 0.55
		e["shd"] = 0.0
	if ty == 6:
		e["imp"] = true
	if ty == 7:
		e["spl"] = true
	if ty == 9:
		e["sil"] = 2.4
	if ty == 3:
		e["fin"] = 1 if w == 30 else 0
		var bidx := mini(GameData.BOSSN.size() - 1, int(ceil(float(w) / 5.0)))
		e["bn"] = GameData.BOSSN[bidx] if bidx < GameData.BOSSN.size() else "АПЕКС-ВИРУС"
		e["ph"] = [0.75, 0.5, 0.25] if w == 30 else [0.66, 0.33]
		e["smt"] = 5.2
		e["hlt"] = 6.5
		if w == 30:
			e["sil"] = 5.0
	return e

func aur() -> void:
	lk.clear()
	for t in tw:
		t["am"] = 1.0
		t["ar"] = 1.0
		t["ag"] = 1.0
		t["ab"] = 0.0
		t["ap"] = false
		t["bf"] = 0
		t["sa"] = 0.0
		t["sk"] = Color.WHITE
	for s in tw:
		var sp_pos := Vector2(float(s["x"]), float(s["y"]))
		for n in fl(s):
			var oid = n["o"]
			if oid == null or not GameData.SU.has(str(oid)):
				continue
			var u: Array = GameData.SU[str(oid)]
			s["sa"] = maxf(float(s["sa"]), float(u[2]))
			s["sk"] = u[3]
			for t in tw:
				if t == s:
					continue
				if Vector2(float(t["x"]), float(t["y"])).distance_to(sp_pos) > float(u[2]):
					continue
				t["bf"] = int(t["bf"]) + 1
				lk.append({"a": s, "b": t, "col": u[3]})
				var prop: String = u[0]
				if prop == "q":
					t["am"] = float(t["am"]) + 0.4
					t["ar"] = float(t["ar"]) + 0.25
				elif prop == "ab":
					t["ab"] = float(t["ab"]) + float(u[1])
				elif prop == "ap":
					t["ap"] = true
				else:
					t[prop] = float(t[prop]) + float(u[1])

func hit(e: Dictionary, d: float, dot: bool = false) -> void:
	if e.get("dead", false):
		return
	if float(e.get("imm", 0.0)) > 0.0:
		if not dot and randf() < 0.28:
			pop(float(e["x"]), float(e["y"]) - 16.0, "🛡 ИММУН", Color("#ffd34d"))
		return
	if float(e.get("vuln", 0.0)) > 0.0:
		d *= 1.35
	if float(e.get("sh", 0.0)) > 0.0:
		var sm := 1.0 + float(pk_n("ap")) * 0.35
		var sd := d * sm
		e["shd"] = 2.5
		if float(e["sh"]) >= sd:
			e["sh"] = float(e["sh"]) - sd
			e["hf"] = 0.08
			return
		d -= float(e["sh"]) / sm
		e["sh"] = 0.0
		vfx("ring", float(e["x"]), float(e["y"]), {"r": 24.0, "col": Color("#7ee8ff"), "w": 3.0, "m": 0.35})
		fx(float(e["x"]), float(e["y"]), Color("#7ee8ff"), 10, 95.0, "spark")
		pop(float(e["x"]), float(e["y"]) - 18.0, "💥 ЩИТ СБИТ", Color("#7ee8ff"))
	if not dot and float(e.get("arm", 0.0)) > 0.0:
		var ea := float(e["arm"]) * (0.5 if float(e.get("vuln", 0.0)) > 0.0 else 1.0) * maxf(0.1, 1.0 - pk_v("ap"))
		d = maxf(d * 0.15, d - ea)
	e["hp"] = float(e["hp"]) - d
	if not dot:
		e["hf"] = 0.13
	if int(e["ty"]) == 3 and e.has("ph") and not (e["ph"] as Array).is_empty() and float(e["hp"]) > 0.0 and float(e["hp"]) / float(e["mx"]) <= float(e["ph"][0]):
		(e["ph"] as Array).pop_front()
		e["imm"] = 2.2
		e["stun"] = 0.0
		e["slow"] = 0.0
		vfx("ring", float(e["x"]), float(e["y"]), {"r": 60.0, "col": Color("#ffd34d"), "w": 4.0, "m": 0.6})
		fx(float(e["x"]), float(e["y"]), Color("#ffd34d"), 24, 130.0, "spark")
		pop(float(e["x"]), float(e["y"]) - 28.0, "🛡 ФАЗА ИММУНИТЕТА!", Color("#ffd34d"), true)
		SoundFX.adr()
	if float(e["hp"]) <= 0.0 and not e.get("dead", false):
		e["dead"] = true
		kills += 1
		adk = mini(adr_req(), adk + (8 if int(e["ty"]) == 3 else 1))
		var dc_col: Color = Color("#b84dff") if float(e.get("vn", 0.0)) > 0.0 else (Color("#8be04a") if float(e.get("pois", 0.0)) > 0.0 else GameData.ENEMY_COLORS[int(e["ty"])])
		fx(float(e["x"]), float(e["y"]), dc_col, 28 if int(e["ty"]) == 3 else 12, 140.0 if int(e["ty"]) == 3 else 90.0, "blood")
		vfx("ring", float(e["x"]), float(e["y"]), {"r": 65.0 if int(e["ty"]) == 3 else 20.0, "col": dc_col, "w": 4.0 if int(e["ty"]) == 3 else 2.0, "m": 0.36})
		decal(float(e["x"]), float(e["y"]), 24.0 if int(e["ty"]) == 3 else (9.0 + randf() * 5.0), dc_col, 5.0)
		var ew := int(e.get("w", wave))
		var rw_mul: float = [1.0, 1.0, 2.0, 8.0, 1.5, 1.5, 1.5, 1.2, 0.4, 1.8][int(e["ty"])]
		var rw := int(round(float(8 + (ew >> 1)) * rw_mul * (1.0 + pk_v("gld"))))
		if rw > 0:
			gold += rw
			pop(float(e["x"]), float(e["y"]) - 14.0, "+" + str(rw), Color("#ff6b8a"))
		if e.get("spl", false):
			for k in range(2):
				var ch := mk_en(8, ew, maxf(0.0, float(e["d"]) + (8.0 if k > 0 else -8.0)))
				en.append(ch)
			vfx("ring", float(e["x"]), float(e["y"]), {"r": 26.0, "col": Color("#ff85c0"), "w": 2.5, "m": 0.4})
			pop(float(e["x"]), float(e["y"]) - 24.0, "🧬 ДЕЛЕНИЕ!", Color("#ff9ecb"))
		if e.get("cont", false):
			var ep := Vector2(float(e["x"]), float(e["y"]))
			var cands: Array[Dictionary] = []
			for q in en:
				if q != e and not q.get("dead", false) and not q.get("imp", false) and float(q.get("sh", 0.0)) <= 0.0:
					cands.append(q)
			cands.sort_custom(func(a, b): return ep.distance_squared_to(Vector2(float(a["x"]), float(a["y"]))) < ep.distance_squared_to(Vector2(float(b["x"]), float(b["y"]))))
			for j in range(mini(2, cands.size())):
				var q: Dictionary = cands[j]
				q["pois"] = maxf(float(q.get("pois", 0.0)), float(e.get("pd", 4.0)))
				q["pdps"] = maxf(float(q.get("pdps", 0.0)), float(e.get("pdps", 5.0)))
				q["pd"] = float(e.get("pd", 4.0))
				q["src"] = e.get("src")
				fl_fx.append({"a": float(e["x"]), "b": float(e["y"]), "c": float(q["x"]), "d": float(q["y"]), "t": 0.26, "m": 0.26, "z": true, "col": Color("#8be04a"), "w": 3.5})
				vfx("ring", float(q["x"]), float(q["y"]), {"r": 22.0, "col": Color("#8be04a"), "w": 2.0, "m": 0.35})
		if int(e["ty"]) == 3:
			SoundFX.boss()
			var bkeys := ["k", "t", "r", "i", "5"]
			var bk: String = bkeys[randi() % bkeys.size()]
			inv[bk] = int(inv.get(bk, 0)) + 1
			var bsp := mk_sp(wave)
			if wave >= 15:
				up_sp(bsp, 1)
			sp_inv.append(bsp)
			lives = mini(max_lives, lives + 2)
			ui_changed.emit(2)
			shk = 0.6
			fla = 0.3
			vfx("phoenix", float(e["x"]), float(e["y"]), {"r": 110.0, "col": Color("#ffd34d"), "m": 0.85})
			fx(float(e["x"]), float(e["y"]), Color("#ffd34d"), 46, 190.0, "spark")
			banner("👑 %s ПОВЕРЖЕН!" % str(e.get("bn", "БОСС")), "+2 ❤ · %s + Спинной мозг" % str(GameData.O[bk]["n"]), Color("#ffd34d"))
			say("Босс повержен! +2 ❤, награда: %s %s, спинной мозг и мутация на выбор!" % [str(GameData.O[bk]["i"]), str(GameData.O[bk]["n"])])
			if int(e.get("fin", 0)) == 1 and not won:
				won = true
				pend_win = true
			_perk_timer = 0.65
		if int(e["ty"]) != 8 and randf() < 0.035:
			var q_sp := mk_sp(wave)
			sp_inv.append(q_sp)
			ui_changed.emit(2)
			say("С врага выпал спинной мозг (урон %d)" % int(q_sp["dmg"]))
		if int(e["ty"]) != 8 and randf() < 0.16:
			var k_drop := rnd_organ(0)
			inv[k_drop] = int(inv.get(k_drop, 0)) + 1
			say("С врага выпал орган: %s %s" % [str(GameData.O[k_drop]["i"]), str(GameData.O[k_drop]["n"])])
			ui_changed.emit(2)
		ui_changed.emit(1)

func dk(e: Dictionary) -> void:
	var t = e.get("src")
	if t == null or not (t in tw) or t.get("wp") == null or t.get("ft") == null:
		return
	var flat := fl(t)
	var ft: Array = t["ft"]
	var on := func(c: String) -> bool:
		for i in range(flat.size()):
			if flat[i]["o"] == c and i < ft.size() and ft[i]:
				return true
		return false
	if on.call("v"):
		var b := 3 + (wave >> 1)
		gold += b
		pop(float(e["x"]), float(e["y"]) - 26.0, "+%d 🦅" % b, Color("#ff6b8a"))
	if on.call("F"):
		t["rs"] = true
	if on.call("t"):
		shk = 0.28
		vfx("phoenix", float(e["x"]), float(e["y"]), {"r": 90.0, "col": Color("#ffb02a"), "m": 0.7})
		decal(float(e["x"]), float(e["y"]), 40.0, Color("#3d1404"), 5.0)
		fx(float(e["x"]), float(e["y"]), Color("#ffb02a"), 30, 180.0, "ember")
		pop(float(e["x"]), float(e["y"]) - 30.0, "🔥 ВОЗРОЖДЕНИЕ +10", Color("#ffb02a"), true)
		gold += 10
		var ep := Vector2(float(e["x"]), float(e["y"]))
		for q in en:
			if not q.get("dead", false) and ep.distance_to(Vector2(float(q["x"]), float(q["y"]))) < 90.0:
				hit(q, float(t.get("ld", 20.0)), false)

func shoot(t: Dictionary, e: Dictionary, rep: bool = false, rf: bool = false) -> void:
	var wp_id: String = str(t["wp"])
	var W: Dictionary = GameData.O[wp_id]
	var p_dmg := 1.0 + pk_v("dmg")
	var p_prb := pk_v("prb")
	var p_dot := 1.0 + pk_v("dot")
	var p_rng := 1.0 + pk_v("rng")

	var dmg := float(t["sp"]["dmg"]) * float(W["dm"]) * float(t.get("am", 1.0)) * p_dmg
	var crit := false
	var pois := bool(t.get("ap", false))
	var slow := false
	var dbl := false
	var mite := 0
	var acid := false
	var arc := false
	var kill := false
	var pm := 1.0
	var splash := false
	var dur := 1.0
	var mul := 1.0
	var bleed := false
	var cont := false
	var stun := false
	var venom := false
	var tent := false
	var echo := false
	var lens := false
	var liv := false
	var thr := false
	var frz := false
	var fev := false
	var nm := false
	var arx := false
	var scav := false
	var adn := false
	var rad := false
	var brood := false
	var pls := false
	var bat := false
	var met := false
	var nuke := false
	var gld := 0
	var moon := false

	var trg: Array[String] = []
	var sw: Array[String] = []
	var ft: Array[bool] = []
	var oks: Array[bool] = []
	var fo: Dictionary = {}
	var oc: Dictionary = {}
	var flat := fl(t)
	var occ := 0
	for q in flat:
		if q["o"] != null:
			occ += 1

	var t_dis: Dictionary = t.get("dis", {})
	for i in range(flat.size()):
		var nd: Dictionary = flat[i]
		var o = nd["o"]
		var p: int = int(nd["p"])
		var dis := float(t_dis.get(i, 0.0)) > 0.0
		var ok: bool = (o != null) and (not dis) and (p < 0 or bool(ft[p]))
		oks.append(ok)
		var f := false
		if ok:
			var o_str := str(o)
			f = (p >= 0 and fo.get(p, false)) or (randf() < float(GameData.O[o_str]["p"]) + float(t.get("ab", 0.0)) + p_prb)
		ft.append(f)
		if not f:
			continue
		var o_key := str(o)
		var c := int(oc.get(o_key, 0)) + 1
		oc[o_key] = c
		var dim := 1.0 / (1.0 + 0.55 * float(c - 1))
		match o_key:
			"E": crit = true
			"S": pois = true
			"L": slow = true
			"H": dbl = true
			"W":
				if c <= 2: mite += 1
			"B": dmg += (6.0 + float(wave) * 0.5) * dim
			"A": acid = true
			"Z": arc = true
			"K": pm = maxf(pm, 2.0)
			"P": kill = true
			"N": fo[i] = true
			"Y": splash = true
			"G":
				if c <= 2: mite += (2 if c == 1 else 1)
			"I": dur = maxf(dur, 2.0)
			"M": mul *= 1.0 + 0.25 * dim
			"D": bleed = true
			"V": cont = true
			"U": mul *= 1.0 + 1.0 * dim
			"Q": stun = true
			"O": venom = true
			"C": tent = true
			"X": echo = true
			"e": lens = true
			"l": liv = true
			"b": thr = true
			"q": frz = true
			"y": fev = true
			"z": nm = true
			"w": arx = true
			"v": scav = true
			"a": adn = true
			"d": fo[i] = true
			"g": mul *= 1.0 + 0.04 * float(occ) * dim
			"j": rad = true
			"n": dur = 3.0
			"o": brood = true
			"p": pls = true
			"x": bat = true
			"k": met = true
			"t": nuke = true
			"r": gld += (2 if c == 1 else (1 if c == 2 else 0))
			"i": moon = true
			"u": dmg += (10.0 + float(wave) * 0.8) * dim
		if GameData.TR.has(o_key):
			trg.append(o_key)
		if int(GameData.O[o_key].get("w", 0)) == 1:
			sw.append(o_key)

	var sy: Dictionary = {}
	for i in range(flat.size()):
		if ft[i] and flat[i]["o"] != null:
			var sk_id := wp_id + str(flat[i]["o"])
			if GameData.SYN.has(sk_id):
				sy[sk_id] = true

	t["ft"] = ft
	t["ok"] = oks
	t["lt"] = Time.get_ticks_msec() / 1000.0
	if ts >= 0 and ts < tw.size() and tw[ts] == t:
		SoundFX.fire()
		brain_pulsed.emit(t)

	if crit:
		dmg *= (5.0 if sy.has("hE") else 3.0) * (1.5 if lens else 1.0)
	if sy.has("hM"):
		mul *= 1.3
	if fev and (float(e.get("pois", 0.0)) > 0.0 or float(e.get("bld", 0.0)) > 0.0 or float(e.get("vuln", 0.0)) > 0.0 or float(e.get("vn", 0.0)) > 0.0):
		mul *= 1.5
	dmg *= mul
	t["ld"] = dmg
	var hit_cnt := (3 if pls else 2) if dbl else 1
	for k in range(hit_cnt):
		hit(e, dmg, false)

	pop(float(e["x"]) + (randf() - 0.5) * 10.0, float(e["y"]) - 12.0, ("★" if crit else "") + str(int(round(dmg * float(hit_cnt)))), Color("#ffd34d") if crit else Color.WHITE, crit)
	fx(float(e["x"]), float(e["y"]), Color("#ffd34d") if crit else (Color("#8be04a") if pois else Color("#ff8fab")), 16 if crit else 7, 110.0 if crit else 70.0, "spark" if crit else "orb")
	if crit:
		vfx("crit", float(e["x"]), float(e["y"]), {"r": 26.0, "col": Color("#ffd34d"), "m": 0.32})
	var sk_keys := sy.keys()
	if not sk_keys.is_empty():
		t["st"] = Time.get_ticks_msec() / 1000.0
	for i in range(sk_keys.size()):
		var q_k: String = sk_keys[i]
		pop(float(e["x"]), float(e["y"]) - 28.0 - float(i * 12), "✦ " + str(GameData.SYN[q_k][0]), Color("#ffd34d"))
		fx(float(e["x"]), float(e["y"]), Color("#ffd34d"), 12, 100.0, "spark")
		vfx("ring", float(e["x"]), float(e["y"]), {"r": 32.0, "col": Color("#ffd34d"), "w": 2.5, "m": 0.38})

	var p_dps := (5.0 + dmg * 0.28) * pm * (2.0 if sy.has("fS") else 1.0) * (1.5 if liv else 1.0) * p_dot
	var b_dps := (3.0 + dmg * 0.22) * (2.0 if sy.has("fD") else 1.0) * (2.0 if thr else 1.0) * p_dot
	var v_dps := (15.0 + dmg * 0.65) * p_dot
	var now_s := Time.get_ticks_msec() / 1000.0

	var app_pois := func(q: Dictionary) -> void:
		if float(q.get("sh", 0.0)) > 0.0 or float(q.get("imm", 0.0)) > 0.0:
			return
		if q.get("imp", false):
			if now_s - float(q.get("it", -999.0)) > 0.9:
				q["it"] = now_s
				pop(float(q["x"]), float(q["y"]) - 20.0, "ИММУН ЯД", Color("#c77dff"))
			return
		q["pdps"] = maxf(float(q.get("pdps", 0.0)), p_dps)
		q["pois"] = maxf(float(q.get("pois", 0.0)), 4.0 * dur)
		q["pd"] = maxf(float(q.get("pd", 0.0)), 4.0 * dur)
		q["src"] = t

	var app_bld := func(q: Dictionary) -> void:
		if float(q.get("sh", 0.0)) > 0.0 or float(q.get("imm", 0.0)) > 0.0:
			return
		q["bdps"] = maxf(float(q.get("bdps", 0.0)), b_dps * (1.35 if q.get("imp", false) else 1.0))
		q["bld"] = maxf(float(q.get("bld", 0.0)), 3.0 * dur)
		q["src"] = t

	var app_ven := func(q: Dictionary) -> void:
		if float(q.get("sh", 0.0)) > 0.0 or float(q.get("imm", 0.0)) > 0.0:
			return
		if q.get("imp", false):
			if now_s - float(q.get("it", -999.0)) > 0.9:
				q["it"] = now_s
				pop(float(q["x"]), float(q["y"]) - 20.0, "ИММУН ЯД", Color("#c77dff"))
			return
		q["vdps"] = maxf(float(q.get("vdps", 0.0)), v_dps)
		q["vn"] = maxf(float(q.get("vn", 0.0)), 3.0 * dur)
		q["src"] = t

	if pois:
		app_pois.call(e)
	if slow and float(e.get("sh", 0.0)) <= 0.0 and float(e.get("imm", 0.0)) <= 0.0:
		e["slow"] = maxf(float(e.get("slow", 0.0)), 2.0 * dur)
	if acid and float(e.get("imm", 0.0)) <= 0.0:
		e["vuln"] = maxf(float(e.get("vuln", 0.0)), 3.0 * dur)
	if bleed:
		app_bld.call(e)
		fx(float(e["x"]), float(e["y"]), Color("#e32040"), 5, 55.0, "blood")
	if venom:
		app_ven.call(e)
		fx(float(e["x"]), float(e["y"]), Color("#b84dff"), 6, 65.0, "orb")
	if stun and int(e["ty"]) != 3 and float(e.get("sh", 0.0)) <= 0.0 and float(e.get("imm", 0.0)) <= 0.0:
		e["stun"] = 2.5 if sy.has("cQ") else (2.0 if sy.has("hQ") else 1.0)
		vfx("ring", float(e["x"]), float(e["y"]), {"r": 20.0, "col": Color("#9ef0ff"), "w": 2.0, "m": 0.28})
	if cont:
		e["cont"] = true
	if adn:
		t["rs"] = true
	if rad:
		vfx("cloud", float(e["x"]), float(e["y"]), {"r": 70.0, "col": Color("#9be04a"), "m": 0.55})
		decal(float(e["x"]), float(e["y"]), 36.0, Color("#7ad42c"), 4.5)
		fx(float(e["x"]), float(e["y"]), Color("#b8ff3c"), 18, 110.0, "orb")
		var ep := Vector2(float(e["x"]), float(e["y"]))
		for q in en:
			if not q.get("dead", false) and ep.distance_to(Vector2(float(q["x"]), float(q["y"]))) < 70.0:
				app_pois.call(q)
	if frz and float(e.get("sh", 0.0)) <= 0.0 and float(e.get("imm", 0.0)) <= 0.0:
		e["stun"] = maxf(float(e.get("stun", 0.0)), 0.5 if int(e["ty"]) == 3 else 1.2)
		vfx("ring", float(e["x"]), float(e["y"]), {"r": 24.0, "col": Color("#9fe6ff"), "w": 3.0, "m": 0.35})
		fx(float(e["x"]), float(e["y"]), Color("#d6f7ff"), 8, 75.0, "spark")

	var m_own := 0
	for m in mites:
		if m.get("src") == t:
			m_own += 1
	var m_dps := (7.0 + float(t["sp"]["dmg"]) * 0.45) * float(t.get("am", 1.0)) * p_dmg * (1.65 if brood else 1.0) * (1.0 + pk_v("mob"))
	var m_rg := maxf(155.0, float(t["sp"]["range"]) * float(W["rg"]) * float(t.get("ag", 1.0)) * p_rng * 1.4)
	for k in range(mite):
		if mites.size() < 24 and m_own + k < 6:
			mites.append({
				"x": float(t["x"]) + float(k * 5), "y": float(t["y"]),
				"hx": float(t["x"]), "hy": float(t["y"]),
				"rg": m_rg, "src": t,
				"t": (6.5 if brood else 4.0) + float(pk_n("mob")) * 2.0,
				"dps": m_dps, "ang": 0.0
			})

	if kill and not e.get("dead", false) and float(e["hp"]) < float(e["mx"]) * 0.25 and float(e.get("imm", 0.0)) <= 0.0:
		vfx("exec", float(e["x"]), float(e["y"]), {"r": 24.0, "col": Color("#ff4d6d"), "m": 0.4})
		fx(float(e["x"]), float(e["y"]), Color("#ff4d6d"), 16, 120.0, "spark")
		hit(e, float(e["hp"]) + 1.0, true)
	if scav and e.get("dead", false):
		var sb := 3 + (wave >> 1)
		gold += sb
		pop(float(e["x"]), float(e["y"]) - 26.0, "+%d 🦅" % sb, Color("#ff6b8a"))
	if gld > 0:
		gold += gld
		pop(float(t["x"]), float(t["y"]) - 24.0, "+" + str(gld), Color("#ffd34d"))
		fx(float(t["x"]), float(t["y"]), Color("#ffd34d"), 4, 45.0, "spark")
	if met:
		shk = 0.45
		vfx("meteor", float(e["x"]), float(e["y"]), {"r": 80.0, "col": Color("#ff7a2a"), "m": 0.72})
		decal(float(e["x"]), float(e["y"]), 44.0, Color("#1a0705"), 6.5)
		fx(float(e["x"]), float(e["y"]), Color("#ff8a3c"), 36, 200.0, "ember")
		fx(float(e["x"]), float(e["y"]), Color("#ffe066"), 18, 140.0, "spark")
		pop(float(e["x"]), float(e["y"]) - 30.0, "☄ МЕТЕОР", Color("#ff9e4a"), true)
		var ep_m := Vector2(float(e["x"]), float(e["y"]))
		for q in en.duplicate():
			if not q.get("dead", false) and ep_m.distance_to(Vector2(float(q["x"]), float(q["y"]))) < 80.0:
				hit(q, dmg * 3.0, false)
	if moon:
		shk = 0.35
		fla = 0.3
		vfx("moon", 320.0, 180.0, {"r": 380.0, "col": Color("#ff2a55"), "m": 0.95})
		pop(float(t["x"]), float(t["y"]) - 40.0, "🌑 КРОВАВАЯ ЛУНА", Color("#ff4d6d"), true)
		for q in en.duplicate():
			if not q.get("dead", false):
				fl_fx.append({"a": float(q["x"]), "b": float(q["y"]) - 120.0, "c": float(q["x"]), "d": float(q["y"]), "t": 0.28, "m": 0.28, "z": false, "col": Color("#ff335c"), "w": 5.0})
				hit(q, dmg * 1.5, false)
	if nuke and e.get("dead", false):
		shk = 0.32
		vfx("phoenix", float(e["x"]), float(e["y"]), {"r": 90.0, "col": Color("#ffb02a"), "m": 0.7})
		decal(float(e["x"]), float(e["y"]), 42.0, Color("#3d1404"), 5.0)
		fx(float(e["x"]), float(e["y"]), Color("#ffb02a"), 34, 185.0, "ember")
		pop(float(e["x"]), float(e["y"]) - 30.0, "🔥 ВОЗРОЖДЕНИЕ +10", Color("#ffb02a"), true)
		gold += 10
		var ep_n := Vector2(float(e["x"]), float(e["y"]))
		for q in en.duplicate():
			if not q.get("dead", false) and ep_n.distance_to(Vector2(float(q["x"]), float(q["y"]))) < 90.0:
				hit(q, dmg, false)
	if tent:
		vfx("tentacle", float(t["x"]), float(t["y"]), {"r": 75.0, "col": Color("#c47aff"), "m": 0.45})
		fx(float(t["x"]), float(t["y"]), Color("#c47aff"), 12, 100.0, "orb")
		var tp_t := Vector2(float(t["x"]), float(t["y"]))
		for q in en.duplicate():
			if not q.get("dead", false) and tp_t.distance_to(Vector2(float(q["x"]), float(q["y"]))) < 75.0:
				hit(q, dmg * 0.6, false)

	var eff_r := float(t["sp"]["range"]) * float(W["rg"]) * float(t.get("ag", 1.0)) * p_rng
	if echo and not rep:
		vfx("ring", float(t["x"]), float(t["y"]), {"r": 34.0, "col": Color("#e8b8ff"), "w": 2.0, "m": 0.35})
		_delayed_shots.append({"t": 0.4, "t_ref": t, "e_ref": e, "rep": true, "rf": false, "bat": bat})

	if int(W.get("mt", 0)) > 0:
		var mt_cands: Array[Dictionary] = []
		var tp_m := Vector2(float(t["x"]), float(t["y"]))
		for q in en:
			if q != e and not q.get("dead", false) and tp_m.distance_to(Vector2(float(q["x"]), float(q["y"]))) < eff_r:
				mt_cands.append(q)
		mt_cands.sort_custom(func(a, b): return float(a["d"]) > float(b["d"]))
		for j in range(mini(int(W["mt"]) - 1, mt_cands.size())):
			var q: Dictionary = mt_cands[j]
			if sy.has("mS"):
				app_pois.call(q)
			if sy.has("mD"):
				app_bld.call(q)
			hit(q, dmg, false)
			fl_fx.append({"a": float(t["x"]), "b": float(t["y"]), "c": float(q["x"]), "d": float(q["y"]), "t": 0.15, "m": 0.15, "z": false, "col": Color("#ffe066"), "w": 3.0})

	if splash or int(W.get("sp", 0)) > 0:
		var sr := 85.0 if nm else 55.0
		var is_sp := int(W.get("sp", 0)) > 0
		vfx("cloud", float(e["x"]), float(e["y"]), {"r": sr, "col": Color("#a8f042") if is_sp else Color("#b88cff"), "m": 0.42})
		decal(float(e["x"]), float(e["y"]), sr * 0.45, Color("#78c420") if is_sp else Color("#7a48c4"), 3.5)
		var ep_s := Vector2(float(e["x"]), float(e["y"]))
		for q in en.duplicate():
			if q != e and not q.get("dead", false) and ep_s.distance_to(Vector2(float(q["x"]), float(q["y"]))) < sr:
				hit(q, dmg * (1.0 if nm else 0.5), false)
				if sy.has("sA") and float(q.get("imm", 0.0)) <= 0.0:
					q["vuln"] = 3.0 * dur
				if sy.has("sS"):
					app_pois.call(q)

	if arc:
		var ep_a := Vector2(float(e["x"]), float(e["y"]))
		var arc_cands: Array[Dictionary] = []
		for q in en:
			if q != e and not q.get("dead", false) and ep_a.distance_to(Vector2(float(q["x"]), float(q["y"]))) < 90.0:
				arc_cands.append(q)
		arc_cands.sort_custom(func(a, b): return ep_a.distance_squared_to(Vector2(float(a["x"]), float(a["y"]))) < ep_a.distance_squared_to(Vector2(float(b["x"]), float(b["y"]))))
		var arc_lim := (4 if sy.has("cZ") else 2) + (3 if arx else 0)
		for j in range(mini(arc_lim, arc_cands.size())):
			var q: Dictionary = arc_cands[j]
			hit(q, dmg * (1.0 if arx else 0.6), false)
			fl_fx.append({"a": float(e["x"]), "b": float(e["y"]), "c": float(q["x"]), "d": float(q["y"]), "t": 0.2, "m": 0.2, "z": true, "col": Color("#7ee8ff"), "w": 5.0 if arx else 3.5})
			fx(float(q["x"]), float(q["y"]), Color("#9ef4ff"), 6, 80.0, "spark")

	for si in range(sw.size()):
		var wk := sw[si]
		var W2: Dictionary = GameData.O[wk]
		var d2 := float(t["sp"]["dmg"]) * float(W2["dm"]) * mul * p_dmg
		var wrg := float(t["sp"]["range"]) * float(W2["rg"]) * float(t.get("ag", 1.0)) * p_rng
		var tp_w := Vector2(float(t["x"]), float(t["y"]))
		var e2: Variant = e if not e.get("dead", false) else null
		if e2 == null:
			var best_d := -1.0
			for q in en:
				if not q.get("dead", false) and tp_w.distance_to(Vector2(float(q["x"]), float(q["y"]))) < wrg and float(q["d"]) > best_d:
					best_d = float(q["d"])
					e2 = q
		if e2 == null:
			continue
		var tg: Array[Dictionary] = [e2]
		if int(W2.get("mt", 0)) > 0:
			var w2_cands: Array[Dictionary] = []
			for q in en:
				if q != e2 and not q.get("dead", false) and tp_w.distance_to(Vector2(float(q["x"]), float(q["y"]))) < wrg:
					w2_cands.append(q)
			w2_cands.sort_custom(func(a, b): return float(a["d"]) > float(b["d"]))
			for j in range(mini(int(W2["mt"]) - 1, w2_cands.size())):
				tg.append(w2_cands[j])
		for q in tg:
			hit(q, d2, false)
			fl_fx.append({"a": float(t["x"]), "b": float(t["y"]), "c": float(q["x"]), "d": float(q["y"]), "t": 0.16, "m": 0.16, "z": false, "col": Color("#ffe066"), "w": 3.5})
			pop(float(q["x"]), float(q["y"]) - 12.0, str(int(round(d2))), Color("#ffe066"))
		if int(W2.get("sp", 0)) > 0:
			vfx("cloud", float(e2["x"]), float(e2["y"]), {"r": 55.0, "col": Color("#a8f042"), "m": 0.38})
			var ep2 := Vector2(float(e2["x"]), float(e2["y"]))
			for q in en.duplicate():
				if q != e2 and not q.get("dead", false) and ep2.distance_to(Vector2(float(q["x"]), float(q["y"]))) < 55.0:
					hit(q, d2 * 0.5, false)
		fx(float(e2["x"]), float(e2["y"]), Color("#ffe066"), 8, 85.0, "spark")
		pop(float(t["x"]), float(t["y"]) - 38.0 - float(si * 12), str(W2["i"]), Color("#ffe066"))

	if not rf:
		for ti in range(trg.size()):
			var o_tr := trg[ti]
			var pair: Array = GameData.TR[o_tr]
			var c0: String = pair[0]
			var a0: String = pair[1]
			var cond: bool = (c0 == "hit") or (c0 == "crit" and crit) or (c0 == "kill" and bool(e.get("dead", false))) or (c0 == "stat" and not bool(e.get("dead", false)) and (float(e.get("pois", 0.0)) > 0.0 or float(e.get("vn", 0.0)) > 0.0 or float(e.get("bld", 0.0)) > 0.0))
			if cond:
				pop(float(t["x"]), float(t["y"]) - 26.0 - float(ti * 12), str(GameData.O[o_tr]["i"]) + " " + str(GameData.O[o_tr]["n"]), Color("#7ee8ff"))
				fx(float(t["x"]), float(t["y"]), Color("#7ee8ff"), 10, 80.0, "spark")
				vfx("ring", float(t["x"]), float(t["y"]), {"r": 28.0, "col": Color("#7ee8ff"), "w": 2.0, "m": 0.3})
				if a0 == "reset":
					t["rs"] = true
				elif a0 == "again":
					_delayed_shots.append({"t": 0.15, "t_ref": t, "e_ref": e, "rep": true, "rf": true, "bat": false})
				else:
					var tp_r := Vector2(float(t["x"]), float(t["y"]))
					var ep_r := Vector2(float(e["x"]), float(e["y"]))
					var best_q: Variant = null
					var best_qd := 1e9
					for z in en:
						if z != e and not z.get("dead", false) and tp_r.distance_to(Vector2(float(z["x"]), float(z["y"]))) < eff_r:
							var qd := ep_r.distance_squared_to(Vector2(float(z["x"]), float(z["y"])))
							if qd < best_qd:
								best_qd = qd
								best_q = z
					if best_q != null:
						_delayed_shots.append({"t": 0.15, "t_ref": t, "e_ref": best_q, "rep": true, "rf": true, "bat": false})

	var bc0 := Color("#ffd34d") if crit else (Color("#c77dff") if venom else (Color("#9be84a") if pois else (Color("#7ee8ff") if slow else (Color("#ff9e66") if wp_id == "h" else (Color("#ff7096") if wp_id == "c" else Color("#fff0f5"))))))
	fl_fx.append({"a": float(t["x"]), "b": float(t["y"]), "c": float(e["x"]), "d": float(e["y"]), "t": 0.15, "m": 0.15, "z": false, "col": bc0, "w": 6.0 if wp_id == "h" else (5.5 if crit else 3.8)})

# --- Player Actions ---
func try_place_or_select(pos: Vector2) -> void:
	if over or pause:
		return
	for i in range(tw.size()):
		var t := tw[i]
		if pos.distance_to(Vector2(float(t["x"]), float(t["y"]))) < 20.0:
			ts = i
			pk = null
			arm = ""
			ui_changed.emit(3)
			return
	for j in range(GameData.PT.size() - 1):
		if GameData.seg_dist(pos, GameData.PT[j], GameData.PT[j + 1]) < 30.0:
			say("Тут идёт путь врагов.")
			return
	if gold < 50:
		say("Не хватает крови: мозг стоит 50.")
		return
	gold -= 50
	SoundFX.place()
	vfx("ring", pos.x, pos.y, {"r": 42.0, "col": Color("#ff85b3"), "w": 3.0, "m": 0.45})
	fx(pos.x, pos.y, Color("#ffb3cf"), 16, 95.0, "spark")
	var nt := {
		"x": pos.x, "y": pos.y,
		"br": [mk_n()], "sp": null, "wp": null,
		"cd": 0.0, "cap": 6 + int(pk_v("cap")), "paid": 50, "dis": {}, "tm": 0
	}
	norm(nt)
	tw.append(nt)
	ts = tw.size() - 1
	pk = null
	arm = ""
	ui_changed.emit(3)

func start_wave() -> void:
	if over or pause:
		return
	if run:
		if not can_early():
			return
		var eb := early_bonus()
		gold += eb
		pop(320.0, 40.0, "+%d 🩸 РАННИЙ ВЫЗОВ" % eb, Color("#7ee8ff"), true)
		SoundFX.buy()
	else:
		leaked = 0
	SoundFX.wave()
	wave += 1
	var nw := GameData.build_wave(wave)
	for item in nw:
		sq.append(item)
	wtot = (wtot + nw.size()) if run else nw.size()
	qt = minf(qt, 0.0)
	run = true
	vfx("ring", 0.0, 60.0, {"r": 75.0, "col": Color("#ff4d6d") if wave % 5 == 0 else Color("#7ee8ff"), "w": 4.0, "m": 0.7})
	var bn_title := ("👑 ФИНАЛЬНАЯ ВОЛНА 30" if wave == 30 else ("⚠ БОСС-ВОЛНА %d" % wave if wave % 5 == 0 else "ВОЛНА %d" % wave))
	var bidx := mini(GameData.BOSSN.size() - 1, int(ceil(float(wave) / 5.0)))
	var bn_sub := ("Аутоиммунный Левиафан идёт в бой!" if wave == 30 else (("%s с фазами щита и призывом" % GameData.BOSSN[bidx]) if wave % 5 == 0 else "Врагов в волне: %d" % nw.size()))
	banner(bn_title, bn_sub, Color("#ff5c7a") if wave % 5 == 0 else Color("#9ef0ff"))
	if GameData.WAVE_MESSAGES.has(wave):
		say(GameData.WAVE_MESSAGES[wave])
	ui_changed.emit(3)

func roll_gacha() -> void:
	if gold < 30 or over:
		return
	gold -= 30
	var k := rnd_organ(0)
	inv[k] = int(inv.get(k, 0)) + 1
	gacha_opened.emit(k)
	ui_changed.emit(2)

func buy_sp() -> void:
	if gold < 40 or over:
		return
	gold -= 40
	SoundFX.buy()
	var q := mk_sp(wave)
	sp_inv.append(q)
	say("Купил спинной мозг: урон %d, темп %s, дальн. %d" % [int(q["dmg"]), str(q["rate"]), int(q["range"])])
	ui_changed.emit(2)

func activate_adr() -> void:
	if over or pause:
		return
	var free := adk >= adr_req()
	var cost := adr_cost()
	if not free and (gold < cost or adc > 0.0):
		return
	if free:
		adk = 0
	else:
		gold -= cost
		adc = 28.0
	SoundFX.adr()
	adr = 6.0 + float(pk_n("adr") * 2)
	shk = maxf(shk, 0.2)
	for t in tw:
		fx(float(t["x"]), float(t["y"]), Color("#ffd34d"), 16, 110.0, "spark")
		vfx("ring", float(t["x"]), float(t["y"]), {"r": 55.0, "col": Color("#ffd34d"), "w": 3.5, "m": 0.5})
	banner("⚡ АДРЕНАЛИН!", ("Бесплатный заряд! " if free else "") + "Скорость атаки всех башен ×3 на %d с" % int(adr), Color("#ffd34d"))
	say("Адреналин: башни стреляют втрое быстрее %d с." % int(adr))
	ui_changed.emit(3)

func add_branch(t_idx: int) -> void:
	if t_idx < 0 or t_idx >= tw.size():
		return
	var t := tw[t_idx]
	var n: int = (t["br"] as Array).size()
	var c := GameData.branch_cost(n)
	if gold >= c:
		gold -= c
		t["paid"] = int(t["paid"]) + c
		(t["br"] as Array).append(mk_n())
		norm(t)
		SoundFX.buy()
	else:
		say("Не хватает крови на ветку.")
	ui_changed.emit(3)

func add_cap(t_idx: int) -> void:
	if t_idx < 0 or t_idx >= tw.size():
		return
	var t := tw[t_idx]
	var c := GameData.cap_cost(int(t["cap"]))
	if gold >= c:
		gold -= c
		t["paid"] = int(t["paid"]) + c
		t["cap"] = int(t["cap"]) + 2
		SoundFX.buy()
	else:
		say("Не хватает крови на ёмкость.")
	ui_changed.emit(3)

func sell_tower(t_idx: int) -> void:
	if t_idx < 0 or t_idx >= tw.size():
		return
	var t := tw[t_idx]
	var r := int(floor(float(t["paid"]) * 0.5))
	SoundFX.sell()
	for b in t["br"]:
		back(b)
	if t.get("wp") != null:
		var wp_id := str(t["wp"])
		inv[wp_id] = int(inv.get(wp_id, 0)) + 1
	if t.get("sp") != null:
		sp_inv.append(t["sp"])
	t["wp"] = null
	t["sp"] = null
	gold += r
	tw.remove_at(t_idx)
	ts = -1
	pk = null
	arm = ""
	say("Башня продана: +%d крови, всё снаряжение вернулось в инвентарь." % r)
	ui_changed.emit(3)

func put_in_slot(t_idx: int, slot: Dictionary, id: String) -> bool:
	if t_idx < 0 or t_idx >= tw.size():
		return false
	var t := tw[t_idx]
	var kind: String = str(slot.get("k", ""))
	if kind == "sp":
		var sp_id := int(id.substr(1)) if id.begins_with("#") else int(id)
		var found := -1
		for j in range(sp_inv.size()):
			if int(sp_inv[j]["id"]) == sp_id:
				found = j
				break
		if found >= 0:
			var old = t.get("sp")
			t["sp"] = sp_inv[found]
			sp_inv.remove_at(found)
			if old != null:
				sp_inv.append(old)
		norm(t)
		pk = null
		arm = ""
		SoundFX.place()
		ui_changed.emit(3)
		return true
	if int(inv.get(id, 0)) <= 0:
		return false
	var flat := fl(t)
	var nd: Variant = flat[int(slot["i"])] if kind == "i" and int(slot["i"]) >= 0 and int(slot["i"]) < flat.size() else null
	if kind == "i" and nd != null:
		var rq: String = str(GameData.O[id].get("rq", ""))
		if not rq.is_empty():
			var p_idx: int = int(nd["p"])
			var p_org = flat[p_idx]["o"] if p_idx >= 0 else null
			if p_idx < 0 or p_org == null or not rq.contains(str(p_org)):
				say("🔒 %s: %s" % [str(GameData.O[id]["n"]), GameData.rq_text(id)])
				return false
		if nd["n"].get("o") == null:
			var occ := 0
			for q in flat:
				if q["o"] != null:
					occ += 1
			if occ >= int(t["cap"]):
				say("⚠ Перегрузка мозга: ёмкость %d. Увеличь её за кровь (⚡)." % int(t["cap"]))
				return false
	if kind == "w":
		if int(GameData.O[id].get("w", 0)) != 1:
			say("В слот оружия — только оружие.")
			return false
		if t.get("wp") != null:
			var owp := str(t["wp"])
			inv[owp] = int(inv.get(owp, 0)) + 1
		t["wp"] = id
	elif nd != null:
		if nd["n"].get("o") != null:
			var old_o := str(nd["n"]["o"])
			inv[old_o] = int(inv.get(old_o, 0)) + 1
		nd["n"]["o"] = id
	inv[id] = int(inv.get(id, 0)) - 1
	norm(t)
	pk = null
	arm = ""
	SoundFX.place()
	ui_changed.emit(3)
	return true

func remove_slot(t_idx: int, slot: Dictionary) -> void:
	if t_idx < 0 or t_idx >= tw.size():
		return
	var t := tw[t_idx]
	var kind := str(slot.get("k", ""))
	if kind == "sp":
		if t.get("sp") != null:
			sp_inv.append(t["sp"])
		t["sp"] = null
	elif kind == "w":
		if t.get("wp") != null:
			var wp_id := str(t["wp"])
			inv[wp_id] = int(inv.get(wp_id, 0)) + 1
		t["wp"] = null
	elif kind == "i":
		var flat := fl(t)
		var idx := int(slot.get("i", -1))
		if idx >= 0 and idx < flat.size():
			var n: Dictionary = flat[idx]["n"]
			if n.get("o") != null:
				var oid := str(n["o"])
				inv[oid] = int(inv.get(oid, 0)) + 1
				n["o"] = null
	norm(t)
	pk = null
	arm = ""
	SoundFX.remove()
	ui_changed.emit(3)

func move_slot(t_idx: int, src: Dictionary, dst: Dictionary) -> void:
	if t_idx < 0 or t_idx >= tw.size():
		return
	if src.get("k") == dst.get("k") and int(src.get("i", -1)) == int(dst.get("i", -1)):
		return
	var t := tw[t_idx]
	var flat := fl(t)
	var sn: Variant = flat[int(src["i"])]["n"] if src["k"] == "i" else null
	var dn: Variant = flat[int(dst["i"])]["n"] if dst["k"] == "i" else null
	var a: Variant = sn["o"] if sn != null else t.get("wp")
	var b: Variant = dn["o"] if dn != null else t.get("wp")
	if a == null:
		return
	var a_id := str(a)
	if dst["k"] == "w" and int(GameData.O[a_id].get("w", 0)) != 1:
		say("В слот оружия — только оружие.")
		return
	if src["k"] == "w" and b != null and int(GameData.O[str(b)].get("w", 0)) != 1:
		say("В слот оружия — только оружие.")
		return
	if sn != null:
		sn["o"] = null
	else:
		t["wp"] = null
	inv[a_id] = int(inv.get(a_id, 0)) + 1
	var find_idx := func(node_dict: Variant) -> Dictionary:
		if node_dict == null:
			return {"k": "w"}
		var cur_f := fl(t)
		for idx in range(cur_f.size()):
			if cur_f[idx]["n"] == node_dict:
				return {"k": "i", "i": idx}
		return {"k": "i", "i": -1}
	var dst_slot: Dictionary = find_idx.call(dn)
	if not put_in_slot(t_idx, dst_slot, a_id):
		if sn != null:
			sn["o"] = a_id
		else:
			t["wp"] = a_id
		inv[a_id] = int(inv.get(a_id, 0)) - 1
		ui_changed.emit(3)
		return
	if b != null:
		var p2: Dictionary = find_idx.call(sn)
		if p2["k"] == "w" or int(p2["i"]) >= 0:
			put_in_slot(t_idx, p2, str(b))
	ui_changed.emit(3)

func merge_org(id: String) -> String:
	if int(inv.get(id, 0)) < 3:
		return ""
	var o: Dictionary = GameData.O[id]
	var nr := mini(3, int(o["r"]) + 1)
	inv[id] = int(inv.get(id, 0)) - 3
	var nk := rnd_organ(nr)
	if nk == id:
		var alt: Array[String] = []
		for z in GameData.K:
			if int(GameData.O[z]["r"]) == nr and z != id:
				alt.append(z)
		if not alt.is_empty():
			nk = alt[randi() % alt.size()]
	inv[nk] = int(inv.get(nk, 0)) + 1
	SoundFX.gacha()
	say("⚗️ Слияние 3× %s → %s %s (%s)!" % [str(o["n"]), str(GameData.O[nk]["i"]), str(GameData.O[nk]["n"]), GameData.RN[int(GameData.O[nk]["r"])]])
	pop(320.0, 160.0, "⚗ " + str(GameData.O[nk]["n"]), Color("#ffd34d"), true)
	ui_changed.emit(3)
	return nk

func sell_org(id: String, cnt: int = 1) -> void:
	var n := mini(int(inv.get(id, 0)), cnt)
	if n <= 0:
		return
	var rw: int = GameData.SELLP[int(GameData.O[id]["r"])] * n
	inv[id] = int(inv.get(id, 0)) - n
	gold += rw
	SoundFX.sell()
	say("🩸 Продано %d× %s: +%d крови." % [n, str(GameData.O[id]["n"]), rw])
	ui_changed.emit(3)

func sell_all_excess() -> void:
	var tot := 0
	for k in GameData.K:
		var c := int(inv.get(k, 0))
		if c > 2:
			var ex := c - 2
			tot += ex * GameData.SELLP[int(GameData.O[k]["r"])]
			inv[k] = 2
	if tot > 0:
		gold += tot
		SoundFX.sell()
		say("🩸 Проданы все излишки (>2 шт): +%d крови." % tot)
		ui_changed.emit(3)

func pick_perk(id: String) -> void:
	var p: Dictionary = {}
	for item in GameData.PERKS:
		if str(item["id"]) == id:
			p = item
			break
	if p.is_empty():
		return
	perks[id] = int(perks.get(id, 0)) + 1
	if id == "cap":
		for t in tw:
			t["cap"] = int(t["cap"]) + 2
	if id == "hp":
		max_lives += 5
		lives = mini(max_lives, lives + 5)
	SoundFX.clear()
	say("🧬 Выбрана мутация: %s %s — %s" % [str(p["i"]), str(p["n"]), str(p["d"])])
	banner("🧬 " + str(p["n"]).to_upper(), str(p["d"]), Color("#e0b8ff"))
	pause = false
	ui_changed.emit(3)
	if pend_win:
		pend_win = false
		win_modal_requested.emit()

func place_tag_text(k: String, t: Variant) -> String:
	var o: Dictionary = GameData.O[k]
	if int(o.get("w", 0)) == 1:
		return "[color=#9ef2ff]🦷 Слот оружия (или в ветку = доп. удар)[/color]"
	if GameData.SU.has(k):
		return "[color=#8fffa6]🛡 Любая ветка (работает и без оружия)[/color]"
	var rq: String = str(o.get("rq", ""))
	if not rq.is_empty():
		var has_t := false
		var has_i := false
		var parts: Array[String] = []
		for i in range(rq.length()):
			var c := rq.substr(i, 1)
			parts.append(str(GameData.O[c]["i"]) + " " + str(GameData.O[c]["n"]))
			if int(inv.get(c, 0)) > 0:
				has_i = true
			if t != null:
				for n in fl(t):
					if n["o"] == c:
						has_t = true
		var lbl := " / ".join(parts)
		if has_t:
			return "[color=#8fffa6]🔗 После: %s ✓ в башне[/color]" % lbl
		if has_i:
			return "[color=#9ef2ff]🔗 После: %s (есть в сумке)[/color]" % lbl
		return "[color=#ff9db0]🔗 После: %s (нет родителя)[/color]" % lbl
	return "[color=#9ef2ff]🧠 Любая ветка мозга[/color]"

func org_live(k: String, t: Variant) -> String:
	var o: Dictionary = GameData.O[k]
	var w := maxi(1, wave)
	var p_dmg := 1.0 + pk_v("dmg")
	var p_dot := 1.0 + pk_v("dot")
	var p_rng := 1.0 + pk_v("rng")
	var p_spd := 1.0 + pk_v("spd")
	var sp: Variant = t.get("sp") if t != null else null
	var flat := fl(t) if t != null else []
	var occ := 0
	for q in flat:
		if q["o"] != null:
			occ += 1
	var has := func(c: String) -> bool:
		for q in flat:
			if q["o"] == c:
				return true
		return false
	var t_wp: Variant = t.get("wp") if t != null else null
	var wp_dm := float(GameData.O[str(t_wp)]["dm"]) if t_wp != null else 1.0
	var ed := (float(sp["dmg"]) * wp_dm * float(t.get("am", 1.0)) * p_dmg) if sp != null else (14.0 * p_dmg)
	if int(o.get("w", 0)) == 1:
		if sp == null:
			return "Поставь спинной мозг, чтобы увидеть точный DPS этой башни."
		var dm := int(round(float(sp["dmg"]) * float(o["dm"]) * float(t.get("am", 1.0)) * p_dmg))
		var rt := snappedf(float(sp["rate"]) * float(o["rt"]) / float(t.get("ar", 1.0)) / p_spd, 0.01)
		var rg := int(round(float(sp["range"]) * float(o["rg"]) * float(t.get("ag", 1.0)) * p_rng))
		var dps := int(round(float(dm) / maxf(0.01, rt) * float(o.get("mt", 1))))
		return "В слоте оружия сейчас: [b]%d[/b] ур/выстр · раз в [b]%s с[/b] · R[b]%d[/b] · база ~[b]%d DPS[/b]%s" % [dm, str(rt), rg, dps, (" (%d цели)" % int(o["mt"])) if int(o.get("mt", 0)) > 0 else ""]
	if GameData.SU.has(k):
		var rad := int(GameData.SU[k][2])
		if t != null:
			var cnt := 0
			var tp := Vector2(float(t["x"]), float(t["y"]))
			for z in tw:
				if z != t and tp.distance_to(Vector2(float(z["x"]), float(z["y"]))) <= float(rad):
					cnt += 1
			return "Аура R%d: сейчас бафает башен рядом — [b]%d[/b]%s" % [rad, cnt, "" if cnt > 0 else " (поставь башни поближе!)"]
		return "Аура радиуса [b]%d[/b] на соседние башни." % rad
	if k in ["S", "j", "l", "K"]:
		var pm: float = (2.0 if (bool(has.call("K")) or k == "K") else 1.0) * (2.0 if (t != null and t_wp == "f") else 1.0) * (1.5 if (bool(has.call("l")) or k == "l") else 1.0)
		var dur: int = 3 if bool(has.call("n")) else (2 if bool(has.call("I")) else 1)
		var dps: float = (5.0 + ed * 0.28) * pm * p_dot
		return "Яд сейчас: [b]~%.1f ур/с[/b] × %d с = [b]~%d[/b] урона (мимо брони)" % [dps, 4 * dur, int(round(dps * 4.0 * float(dur)))]
	if k in ["D", "b"]:
		var bm: float = (2.0 if (t != null and t_wp == "f") else 1.0) * (2.0 if (bool(has.call("b")) or k == "b") else 1.0)
		var dur: int = 3 if bool(has.call("n")) else (2 if bool(has.call("I")) else 1)
		var dps: float = (3.0 + ed * 0.22) * bm * p_dot
		return "Кровотечение сейчас: [b]~%.1f ур/с[/b] × %d с = [b]~%d[/b] (по Слизевикам ×1.35)" % [dps, 3 * dur, int(round(dps * 3.0 * float(dur)))]
	if k == "O":
		var dur: int = 3 if bool(has.call("n")) else (2 if bool(has.call("I")) else 1)
		var dps: float = (15.0 + ed * 0.65) * p_dot
		return "Смерт. яд сейчас: [b]~%.1f ур/с[/b] × %d с = [b]~%d[/b] урона" % [dps, 3 * dur, int(round(dps * 3.0 * float(dur)))]
	if k == "B":
		return "На волне %d: [b]+%.1f[/b] к урону (до критов и множителей)" % [w, 6.0 + float(w) * 0.5]
	if k == "u":
		return "На волне %d: [b]+%.1f[/b] к урону сверху" % [w, 10.0 + float(w) * 0.8]
	if k == "g":
		return "Сейчас в башне %d орг. → [b]+%d%%[/b] к урону%s" % [occ, occ * 4, (" (с этим будет +%d%%)" % (occ * 4 + 4)) if t != null else ""]
	if k in ["W", "G", "o"]:
		var br: bool = bool(has.call("o")) or k == "o"
		var dps: float = (7.0 + (float(sp["dmg"]) if sp != null else 14.0) * 0.45) * (float(t.get("am", 1.0)) if t != null else 1.0) * p_dmg * (1.65 if br else 1.0) * (1.0 + pk_v("mob"))
		var dur: float = (6.5 if br else 4.0) + float(pk_n("mob") * 2)
		var wp_rg: float = float(GameData.O[str(t_wp)]["rg"]) if t_wp != null else 1.0
		var rg: int = int(round(maxf(155.0, float(sp["range"]) * wp_rg * float(t.get("ag", 1.0)) * p_rng * 1.4))) if sp != null else 182
		return "Моб сейчас: [b]~%.1f ур/с[/b] · живёт [b]%s с[/b] · зона R[b]%d[/b]" % [dps, str(dur), rg]
	if k in ["E", "e"]:
		var cm: float = (5.0 if (t != null and t_wp == "h") else 3.0) * (1.5 if (bool(has.call("e")) or k == "e") else 1.0)
		return "Крит на этой башне: [b]×%s[/b] (≈ [b]%d[/b] урона)" % [str(cm), int(round(ed * cm))]
	if k == "v":
		return "На волне %d: [b]+%d 🩸[/b] за каждое убийство (включая яд/кровь)" % [w, 3 + (w >> 1)]
	if k == "k":
		return "Метеор сейчас: [b]~%d[/b] урона всем в радиусе 80" % int(round(ed * 3.0))
	if k == "i":
		return "Кровавая луна сейчас: [b]~%d[/b] урона ВСЕМ врагам на поле" % int(round(ed * 1.5))
	if k in ["Z", "w"]:
		var cnt: int = (4 if (t != null and t_wp == "c") else 2) + (3 if (bool(has.call("w")) or k == "w") else 0)
		var pct: int = 100 if (bool(has.call("w")) or k == "w") else 60
		return "Молния сейчас: [b]%d цели[/b] в R90 по [b]%d%%[/b] (~%d ур.)" % [cnt, pct, int(round(ed * float(pct) / 100.0))]
	if k in ["Y", "z"]:
		var nm: bool = bool(has.call("z")) or k == "z"
		return "Всплеск сейчас: [b]%s[/b] (~%d ур.) в радиусе [b]%d[/b]" % ["100%" if nm else "50%", int(round(ed * (1.0 if nm else 0.5))), 85 if nm else 55]
	if k in ["I", "n"]:
		var m: int = 3 if (k == "n" or bool(has.call("n"))) else 2
		return "Длительность эффектов: яд [b]%dс[/b], кровь/змея/кислота [b]%dс[/b], замедл. [b]%dс[/b]" % [4 * m, 3 * m, 2 * m]
	return ""

# --- Save / Load ---
func _serialize_branch(n: Dictionary) -> Dictionary:
	var kids: Array = []
	for c in n.get("k", []):
		kids.append(_serialize_branch(c))
	return {"o": n.get("o"), "k": kids}

func save_game() -> void:
	if over:
		if FileAccess.file_exists(SAVE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
		return
	var tw_arr: Array = []
	for t in tw:
		var br_arr: Array = []
		for b in t["br"]:
			br_arr.append(_serialize_branch(b))
		tw_arr.append({
			"x": t["x"], "y": t["y"],
			"br": br_arr,
			"sp": t.get("sp"),
			"wp": t.get("wp"),
			"cap": t["cap"],
			"paid": t["paid"],
			"tm": int(t.get("tm", 0))
		})
	var data := {
		"gold": gold,
		"lives": lives,
		"maxLives": max_lives,
		"wave": wave - (1 if run else 0),
		"inv": inv,
		"sp": sp_inv,
		"sid": sid,
		"perks": perks,
		"kills": kills,
		"won": won,
		"adk": adk,
		"tw": tw_arr
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var s: Dictionary = parsed
	if not s.has("tw"):
		return
	gold = int(s.get("gold", 260))
	lives = int(s.get("lives", 25))
	max_lives = int(s.get("maxLives", 25))
	wave = maxi(0, int(s.get("wave", 0)))
	perks = s.get("perks", {})
	kills = int(s.get("kills", 0))
	won = bool(s.get("won", false))
	adk = int(s.get("adk", 0))
	var s_inv: Dictionary = s.get("inv", {})
	for k in GameData.K:
		inv[k] = int(s_inv.get(k, 0))
	sp_inv.clear()
	for q in s.get("sp", []):
		var qd := {"lv": 0}
		qd.merge(q, true)
		sp_inv.append(qd)
	sid = maxi(sid, int(s.get("sid", 1)))
	tw.clear()
	for t in s.get("tw", []):
		var sp_val = t.get("sp")
		if sp_val != null:
			var spd_d := {"lv": 0}
			spd_d.merge(sp_val, true)
			sp_val = spd_d
		var nt := {
			"x": float(t["x"]), "y": float(t["y"]),
			"br": t.get("br", [mk_n()]),
			"sp": sp_val,
			"wp": t.get("wp"),
			"cap": int(t.get("cap", 6)),
			"paid": int(t.get("paid", 50)),
			"tm": int(t.get("tm", 0)),
			"cd": 0.0,
			"dis": {}
		}
		norm(nt)
		tw.append(nt)
	ts = -1
