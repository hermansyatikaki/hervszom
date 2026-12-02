extends Node2D

const Catalog = preload("res://scripts/catalog.gd")
const Profile = preload("res://scripts/profile.gd")
const SIZE = Vector2(1280,720)
const ARENA = Rect2(28,105,1224,590)
const MAX_ENEMIES = 72
const MAX_FX = 110
const MAX_LOOT = 100
var profile = Profile.new()
var font = ThemeDB.fallback_font
var textures: Dictionary = {}
var screen = "home"
var buttons: Array = []
var stage_index = 0
var player = Vector2(640,390)
var facing = 1.0
var hp = 100.0
var max_hp = 100.0
var attack_cd = 0.0
var enemies: Array = []
var loot: Array = []
var effects: Array = []
var shots: Array = []
var cooldowns = [0.0,0.0,0.0,0.0]
var active = [0.0,0.0,0.0,0.0]
var wave = 1
var spawn_left = 0
var spawn_clock = 0.0
var wave_delay = 1.5
var wave_ready = false
var kills = 0
var earned_coins = 0
var earned_gems = 0
var elapsed = 0.0
var pulse_clock = 0.0
var save_clock = 0.0
var joy_id = -1
var joy_origin = Vector2(135,590)
var joy = Vector2.ZERO
var attack_id = -1
var paused = false
var won = false
var notice = ""
var notice_time = 0.0
var rng = RandomNumberGenerator.new()
var obstacles: Array = []
var scenery: Array = []
var panel_cache: Dictionary = {}
var dirty = true

func _ready() -> void:
	rng.randomize()
	profile.load_data()
	for i in range(4):
		textures["hero"+str(i)] = load("res://assets/hero%d.svg" % i)
	for key in Catalog.ENEMIES:
		textures[key] = load("res://assets/%s.svg" % key)
	get_tree().auto_accept_quit = true
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if profile != null:
			profile.save_data()
		if screen == "battle":
			paused = true
			joy = Vector2.ZERO
			joy_id = -1
			attack_id = -1

func start_stage(index: int) -> void:
	stage_index = index
	screen = "battle"
	paused = false
	won = false
	player = Vector2(640,390)
	max_hp = 120.0 + profile.level * 9.0 + int(profile.abilities[0]) * 22.0
	hp = max_hp
	attack_cd = 0.0
	facing = 1.0
	enemies.clear()
	loot.clear()
	effects.clear()
	shots.clear()
	cooldowns = [0.0,0.0,0.0,0.0]
	active = [0.0,0.0,0.0,0.0]
	wave = 1
	wave_delay = 1.3
	wave_ready = false
	spawn_left = 0
	spawn_clock = 0.0
	kills = 0
	earned_coins = 0
	earned_gems = 0
	elapsed = 0.0
	pulse_clock = 0.0
	save_clock = 0.0
	joy_id = -1
	attack_id = -1
	joy = Vector2.ZERO
	build_map()

func build_map() -> void:
	obstacles.clear()
	scenery.clear()
	var map_rng = RandomNumberGenerator.new()
	map_rng.seed = 713 + stage_index * 191
	for i in range(5 + stage_index):
		var p = Vector2(map_rng.randf_range(220,1060),map_rng.randf_range(190,585))
		if p.distance_to(player) > 150.0:
			obstacles.append(Rect2(p,Vector2(66,44)))
	for i in range(55):
		scenery.append(Vector2(map_rng.randf_range(40,1240),map_rng.randf_range(120,680)))

func _process(delta: float) -> void:
	var had_notice = notice_time > 0.0
	notice_time = maxf(0.0,notice_time-delta)
	if had_notice and notice_time <= 0.0:
		dirty = true
	if screen == "battle" and not paused:
		tick(minf(delta,0.05))
	if screen == "battle" or notice_time > 0.0 or dirty:
		queue_redraw()
		dirty = false

func tick(dt: float) -> void:
	elapsed += dt
	save_clock += dt
	if save_clock >= 15.0:
		save_clock = 0.0
		profile.save_data()
	var key_dir = Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var motion = (joy + key_dir).limit_length(1.0)
	if absf(motion.x) > 0.05:
		facing = signf(motion.x)
	var speed = 232.0 + int(profile.abilities[2])*13.0
	player = move_actor(player,motion*speed*dt,20.0)
	attack_cd = maxf(0.0,attack_cd-dt)
	for i in range(4):
		cooldowns[i] = maxf(0.0,float(cooldowns[i])-dt)
		active[i] = maxf(0.0,float(active[i])-dt)
	if attack_id != -1 or Input.is_physical_key_pressed(KEY_SPACE):
		attack()
	pulse_clock += dt
	if pulse_clock >= 0.48:
		pulse_clock = 0.0
		if active[1] > 0.0:
			hit_radius(player,142.0+float(profile.skills[1])*9.0,5.0+float(profile.skills[1])*4.0)
		if active[3] > 0.0:
			var target = nearest_enemy(290.0)
			if not target.is_empty():
				fx(target.p,70.0,Color("c9a4ff"),0.45,"lightning")
				target.hp -= 24.0+float(profile.skills[3])*13.0
	update_waves(dt)
	if screen != "battle":
		dirty = true
		return
	update_enemies(dt)
	update_shots(dt)
	update_loot(dt)
	for i in range(effects.size()-1,-1,-1):
		effects[i].life -= dt
		if effects[i].life <= 0.0:
			effects.remove_at(i)
	if hp <= 0.0:
		finish_stage(false)

func move_actor(p: Vector2, change: Vector2, radius: float) -> Vector2:
	var next = p + change
	next = next.clamp(ARENA.position+Vector2.ONE*radius,ARENA.end-Vector2.ONE*radius)
	for rect in obstacles:
		if rect.grow(radius).has_point(next):
			var x = Vector2(next.x,p.y)
			var y = Vector2(p.x,next.y)
			if not rect.grow(radius).has_point(x):
				next = x
			elif not rect.grow(radius).has_point(y):
				next = y
			else:
				next = p
	return next

func update_waves(dt: float) -> void:
	var count = int(Catalog.STAGES[stage_index].waves)
	if not wave_ready:
		wave_delay -= dt
		if wave_delay <= 0.0:
			wave_ready = true
			spawn_left = 8+wave*4+stage_index*3
			spawn_clock = 0.0
			if wave == count:
				spawn_enemy(Catalog.STAGES[stage_index].boss,true)
			notify("WAVE %d / %d" % [wave,count])
		return
	spawn_clock -= dt
	if spawn_left > 0 and spawn_clock <= 0.0 and enemies.size() < MAX_ENEMIES:
		spawn_clock = maxf(0.14,0.55-wave*0.035)
		var pool = ["walker","walker","runner"]
		if wave >= 2 or stage_index >= 1:
			pool.append("tank")
		if wave >= 3 or stage_index >= 2:
			pool.append("spitter")
		spawn_enemy(pool[rng.randi_range(0,pool.size()-1)],false)
		spawn_left -= 1
	if spawn_left == 0 and enemies.is_empty():
		if wave >= count:
			finish_stage(true)
		else:
			wave += 1
			wave_ready = false
			wave_delay = 2.0

func spawn_enemy(kind: String, boss: bool) -> void:
	if enemies.size() >= MAX_ENEMIES:
		return
	var d = Catalog.ENEMIES[kind]
	var r = float(d.radius)
	var p = Vector2.ZERO
	var side = rng.randi_range(0,3)
	match side:
		0: p = Vector2(ARENA.position.x+r,rng.randf_range(ARENA.position.y+r,ARENA.end.y-r))
		1: p = Vector2(ARENA.end.x-r,rng.randf_range(ARENA.position.y+r,ARENA.end.y-r))
		2: p = Vector2(rng.randf_range(ARENA.position.x+r,ARENA.end.x-r),ARENA.position.y+r)
		3: p = Vector2(rng.randf_range(ARENA.position.x+r,ARENA.end.x-r),ARENA.end.y-r)
	var scale_hp = 1.0+stage_index*0.22+(wave-1)*0.09
	var total = float(d.hp)*scale_hp
	enemies.append({"kind":kind,"p":p,"hp":total,"max_hp":total,"r":r,"boss":boss,"cd":rng.randf_range(0.4,1.5),"phase":rng.randf_range(0.0,TAU),"tell":0.0})

func update_enemies(dt: float) -> void:
	for i in range(enemies.size()-1,-1,-1):
		var e = enemies[i]
		if e.hp <= 0.0:
			kill_enemy(e)
			enemies.remove_at(i)
			continue
		var d = Catalog.ENEMIES[e.kind]
		var offset = player-Vector2(e.p)
		var dist = offset.length()
		var dir = offset.normalized()
		var speed = float(d.speed)*(1.0+stage_index*0.05)
		if active[1] > 0.0 and dist < 142.0+float(profile.skills[1])*9.0:
			speed *= 0.42
		var ranged = e.kind == "spitter" or e.kind == "architect"
		var keep_distance = 210.0 if ranged else float(e.r)+23.0
		if e.tell > 0.0:
			e.tell -= dt
			if e.tell <= 0.0:
				if dist < 125.0+float(e.r):
					damage_player(float(d.damage)*1.65)
				fx(e.p,125.0+float(e.r),Color("ef785f"),0.4,"ring")
				e.cd = 2.1
		elif dist > keep_distance:
			var tangent = Vector2(-dir.y,dir.x)*sin(elapsed*1.8+float(e.phase))*0.21
			var next = move_actor(e.p,(dir+tangent).normalized()*speed*dt,float(e.r)*0.65)
			if next.distance_to(e.p) < 0.1:
				next = move_actor(e.p,Vector2(-dir.y,dir.x)*speed*dt,float(e.r)*0.65)
			e.p = next
		e.cd = maxf(0.0,float(e.cd)-dt)
		if e.cd <= 0.0 and e.tell <= 0.0:
			if ranged and dist < 390.0:
				var angles = [-0.34,0.0,0.34] if e.kind == "architect" else [0.0]
				for angle in angles:
					if shots.size() < 64:
						shots.append({"p":e.p,"v":dir.rotated(angle)*250.0,"life":2.0,"damage":float(d.damage)})
				e.cd = 1.6
			elif e.kind == "ravager" and dist < 260.0 and dist > 100.0:
				fx(e.p,70.0,Color("ce6b92"),0.4,"nova")
				e.p = move_actor(e.p,dir*minf(140.0,dist-50.0),float(e.r)*0.65)
				e.cd = 1.9
			elif e.boss and dist < 165.0:
				e.tell = 0.8
				e.cd = 2.0
			elif dist < float(e.r)+28.0:
				damage_player(float(d.damage))
				e.cd = 0.85

func update_shots(dt: float) -> void:
	for i in range(shots.size()-1,-1,-1):
		var s = shots[i]
		s.p += s.v*dt
		s.life -= dt
		var hit = Vector2(s.p).distance_to(player)<25.0
		if hit:
			damage_player(float(s.damage))
		if hit or s.life <= 0.0 or not ARENA.has_point(s.p):
			shots.remove_at(i)

func damage_player(amount: float) -> void:
	if active[2] > 0.0:
		fx(player,44.0,Color("a6e78d"),0.22,"ring")
		return
	hp = maxf(0.0,hp-amount)
	fx(player,32.0,Color("f26e78"),0.3,"ring")

func nearest_enemy(radius: float) -> Dictionary:
	var best: Dictionary = {}
	var dist = radius*radius
	for e in enemies:
		var d = player.distance_squared_to(e.p)
		if e.hp > 0.0 and d < dist:
			best = e
			dist = d
	return best

func attack() -> void:
	if attack_cd > 0.0:
		return
	attack_cd = maxf(0.22,0.49-int(profile.abilities[2])*0.018)
	var target = nearest_enemy(146.0)
	var direction = Vector2(facing,0)
	if not target.is_empty():
		direction = (Vector2(target.p)-player).normalized()
		if absf(direction.x) > 0.1:
			facing = signf(direction.x)
	var damage = 23.0+profile.level*3.0+int(profile.abilities[1])*7.0
	for e in enemies:
		var v = Vector2(e.p)-player
		if v.length() < 110.0+float(e.r) and (v.length() < 55.0 or v.normalized().dot(direction)>0.12):
			e.hp -= damage
			fx(e.p,20.0,Color("ffe5b3"),0.2,"ring")
	fx(player+direction*38.0,78.0,Color("ffce77"),0.23,"slash",direction.angle())

func hit_radius(center: Vector2, radius: float, damage: float) -> void:
	for e in enemies:
		if center.distance_to(e.p) <= radius+float(e.r)*0.3:
			e.hp -= damage

func use_skill(i: int) -> void:
	if cooldowns[i] > 0.0 or paused or screen != "battle":
		return
	var s = Catalog.SKILLS[i]
	var lv = float(profile.skills[i])
	cooldowns[i] = maxf(3.0,float(s.cooldown)-(lv-1.0)*0.45)
	active[i] = float(s.duration)+(lv-1.0)*0.45 if float(s.duration)>0.0 else 0.0
	match i:
		0:
			var r = 150.0+lv*12.0
			hit_radius(player,r,65.0+lv*22.0)
			fx(player,r,Color(s.color),0.55,"nova")
		1: fx(player,142.0+lv*9.0,Color(s.color),0.65,"nova")
		2: fx(player,62.0,Color(s.color),0.65,"nova")
		3: fx(player,200.0,Color(s.color),0.7,"nova")

func kill_enemy(e: Dictionary) -> void:
	kills += 1
	var d = Catalog.ENEMIES[e.kind]
	profile.add_xp(int(d.xp))
	fx(e.p,float(e.r)*1.5,Color(d.color),0.4,"burst")
	var fortune = int(profile.abilities[3])*0.025
	var roll = rng.randf()
	if e.boss:
		drop(e.p,"gem",5+stage_index)
		drop(Vector2(e.p)+Vector2(24,0),"coin",60+stage_index*15)
	elif roll < 0.035+fortune:
		drop(e.p,"gem",1)
	elif roll < 0.16+fortune:
		drop(e.p,"heal",18)
	elif roll < 0.89:
		drop(e.p,"coin",rng.randi_range(4,9))

func drop(p: Vector2, kind: String, amount: int) -> void:
	if loot.size() >= MAX_LOOT:
		collect(kind,amount)
		return
	loot.append({"p":p,"kind":kind,"amount":amount,"life":35.0})

func collect(kind: String, amount: int) -> void:
	match kind:
		"coin":
			profile.coins += amount
			earned_coins += amount
		"gem":
			profile.gems += amount
			earned_gems += amount
		"heal": hp = minf(max_hp,hp+amount)

func update_loot(dt: float) -> void:
	for i in range(loot.size()-1,-1,-1):
		var item = loot[i]
		item.life -= dt
		var offset = player-Vector2(item.p)
		if offset.length()<145.0:
			item.p += offset.normalized()*minf(offset.length(),dt*470.0)
		if Vector2(item.p).distance_to(player)<25.0:
			collect(item.kind,int(item.amount))
			loot.remove_at(i)
		elif item.life <= 0.0:
			loot.remove_at(i)

func fx(p: Vector2,r: float,color: Color,life: float,kind: String,angle: float=0.0) -> void:
	if effects.size() >= MAX_FX:
		effects.pop_front()
	effects.append({"p":p,"r":r,"color":color,"life":life,"total":life,"kind":kind,"angle":angle})

func finish_stage(victory: bool) -> void:
	if screen != "battle":
		return
	won = victory
	if victory:
		for item in loot:
			if item.kind != "heal":
				collect(item.kind,int(item.amount))
		var reward = int(Catalog.STAGES[stage_index].reward)
		collect("coin",reward)
		collect("gem",3+stage_index)
		profile.add_xp(40+stage_index*20)
		profile.unlocked = maxi(profile.unlocked,mini(stage_index+1,4))
	profile.save_data()
	joy_id = -1
	attack_id = -1
	joy = Vector2.ZERO
	screen = "result"
	dirty = true

func notify(message: String) -> void:
	notice = message
	notice_time = 2.2

func panel(rect: Rect2, fill: Color, outline: Color=Color("394952"), radius: int=12) -> void:
	var key = str(fill)+str(outline)+str(radius)
	if not panel_cache.has(key):
		var style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = outline
		style.set_border_width_all(1)
		style.set_corner_radius_all(radius)
		panel_cache[key] = style
	draw_style_box(panel_cache[key],rect)

func label_at(value: String, p: Vector2, size: int=22, color: Color=Color("e5edf0")) -> void:
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func centered(value: String, p: Vector2, size: int=22, color: Color=Color("e5edf0")) -> void:
	var width = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	label_at(value,p-Vector2(width/2.0,0),size,color)

func button(rect: Rect2, title: String, action: String, accent: Color=Color("5ee0c1"), enabled: bool=true, small: bool=false) -> void:
	var base = Color("20363c") if enabled else Color("252b31")
	panel(rect,base,accent if enabled else Color("41484e"),10)
	centered(title,rect.get_center()+Vector2(0,7),17 if small else 22,accent if enabled else Color("77838a"))
	if enabled:
		buttons.append({"rect":rect,"action":action})

func bar(rect: Rect2, fraction: float, color: Color) -> void:
	draw_rect(rect,Color("121b23"))
	draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(fraction,0.0,1.0),rect.size.y)),color)

func sprite(key: String, p: Vector2, extent: float, flip: float=1.0, tint: Color=Color.WHITE) -> void:
	if not textures.has(key):
		return
	draw_set_transform(p,0.0,Vector2(flip,1.0))
	draw_texture_rect(textures[key],Rect2(Vector2.ONE*-extent/2.0,Vector2.ONE*extent),false,tint)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	buttons.clear()
	if screen == "battle":
		draw_battle()
	else:
		draw_rect(Rect2(Vector2.ZERO,SIZE),Color("111d27"))
		for i in range(13):
			draw_line(Vector2(i*110-180,720),Vector2(i*110+150,0),Color(0.22,0.32,0.37,0.14),1.0)
		draw_header()
		match screen:
			"home": draw_home()
			"stages": draw_stages()
			"upgrade": draw_upgrades()
			"skins": draw_skins()
			"result": draw_result()
	if notice_time > 0.0:
		panel(Rect2(440,95,400,42),Color("17272e"),Color("5ee0c1"),8)
		centered(notice,Vector2(640,123),18,Color("e1faf3"))

func draw_header() -> void:
	draw_rect(Rect2(0,0,1280,80),Color("172630"))
	label_at("HERO / ZOMBIE",Vector2(34,48),28,Color("5ee0c1"))
	label_at("LV. %02d" % profile.level,Vector2(365,37),18)
	bar(Rect2(365,48,130,7),float(profile.xp)/float(profile.level*100),Color("5ee0c1"))
	panel(Rect2(796,17,205,45),Color("1c2e38"),Color("45514b"),9)
	draw_circle(Vector2(819,39),10,Color("f2bc67"))
	label_at("COINS  %d" % profile.coins,Vector2(837,46),20,Color("f5d190"))
	panel(Rect2(1016,17,230,45),Color("1c2e38"),Color("4c4565"),9)
	draw_colored_polygon(PackedVector2Array([Vector2(1040,26),Vector2(1051,39),Vector2(1040,52),Vector2(1029,39)]),Color("c6a7ff"))
	label_at("GEMS  %d" % profile.gems,Vector2(1060,46),20,Color("d0b6ff"))
	if screen != "home":
		button(Rect2(33,91,120,40),"‹  BACK","home",Color("9eb3bd"),true,true)

func draw_home() -> void:
	panel(Rect2(34,105,760,460),Color("182a33"),Color("394f55"),18)
	for i in range(6):
		draw_arc(Vector2(570,352),100+i*28,0,TAU,72,Color(0.31,0.77,0.67,0.12),2.0,true)
	sprite("hero"+str(profile.selected_skin),Vector2(567,348),330,1.0)
	sprite("walker",Vector2(715,430),100,1.0,Color(0.65,0.7,0.7,0.9))
	sprite("runner",Vector2(680,233),86,-1.0,Color(0.65,0.7,0.7,0.9))
	label_at("OPERATION  /  01",Vector2(63,159),18,Color("6f9ea0"))
	label_at("THE LAST",Vector2(63,235),51)
	label_at("VANGUARD",Vector2(63,294),55,Color("5ee0c1"))
	label_at("Survive the outbreak.",Vector2(65,350),24)
	label_at("Become the final defense.",Vector2(65,384),24,Color("9eb3bd"))
	button(Rect2(64,463,290,65),"START MISSION","stages")
	panel(Rect2(816,105,430,219),Color("1a2a34"),Color("344853"),14)
	label_at("HERO LOADOUT",Vector2(839,145),19,Color("9eb3bd"))
	sprite("hero"+str(profile.selected_skin),Vector2(910,228),126)
	label_at(Catalog.SKINS[profile.selected_skin].name,Vector2(981,207),21,Color("e4f3f1"))
	label_at("Level %d" % profile.level,Vector2(981,239),20,Color("5ee0c1"))
	button(Rect2(971,258,249,44),"CHANGE SKIN","skins",Color("a6bfc7"),true,true)
	panel(Rect2(816,342,430,223),Color("1a2a34"),Color("344853"),14)
	label_at("COMBAT LAB",Vector2(839,385),20,Color("9eb3bd"))
	label_at("Abilities and active skills",Vector2(839,426),25)
	label_at("Upgrade your permanent stats",Vector2(839,457),18,Color("9eb3bd"))
	button(Rect2(839,485,381,53),"UPGRADE HERO","upgrade")
	label_at("CAMPAIGN PROGRESS",Vector2(38,611),18,Color("9eb3bd"))
	for i in range(5):
		panel(Rect2(34+i*245,629,225,57),Color("1b3038") if i<=profile.unlocked else Color("202a30"),Color("5ee0c1") if i==profile.unlocked else Color("394952"),8)
		label_at("%02d  %s" % [i+1,"AVAILABLE" if i<=profile.unlocked else "LOCKED"],Vector2(51+i*245,665),19,Color("b8d9d4") if i<=profile.unlocked else Color("788a91"))

func draw_stages() -> void:
	label_at("SELECT YOUR MISSION",Vector2(183,125),31)
	for i in range(Catalog.STAGES.size()):
		var s = Catalog.STAGES[i]
		var y = 155+i*103
		var open_stage = i<=profile.unlocked
		panel(Rect2(34,y,1212,91),Color("1b2c36"),Color("4e7777") if open_stage else Color("36454d"),10)
		draw_rect(Rect2(46,y+10,82,71),Color(s.color))
		centered("%02d" % (i+1),Vector2(87,y+56),32,Color("e4efee"))
		label_at(s.name,Vector2(152,y+32),24)
		label_at(s.desc+"  /  %d waves" % s.waves,Vector2(152,y+62),18,Color("a3b6bd"))
		sprite(s.boss,Vector2(831,y+46),83)
		label_at("+%d coins" % s.reward,Vector2(899,y+52),20,Color("f4c77e"))
		button(Rect2(1052,y+19,171,53),"DEPLOY" if open_stage else "LOCKED","stage:%d" % i,Color("5ee0c1"),open_stage,true)

func draw_upgrades() -> void:
	label_at("COMBAT LAB",Vector2(184,125),31)
	label_at("PERMANENT ABILITIES",Vector2(36,171),19,Color("9eb3bd"))
	label_at("ACTIVE SKILLS",Vector2(658,171),19,Color("9eb3bd"))
	var descs = ["+22 maximum HP per rank","+7 attack damage per rank","Movement and attack speed","Higher rare drop probability"]
	for i in range(4):
		var y = 187+i*120
		var lv = int(profile.abilities[i])
		var slv = int(profile.skills[i])
		var s = Catalog.SKILLS[i]
		panel(Rect2(34,y,590,109),Color("1b2c36"),Color("394952"),10)
		label_at(Catalog.ABILITIES[i]+"  /  LV %d" % lv,Vector2(53,y+32),23)
		label_at(descs[i],Vector2(53,y+60),17,Color("9eb3bd"))
		bar(Rect2(53,y+79,245,6),float(lv)/10.0,Color("5ee0c1"))
		var cost = 80+lv*55
		button(Rect2(424,y+30,180,50),"MAX" if lv>=10 else "%d COINS" % cost,"ability:%d" % i,Color("5ee0c1"),lv<10 and profile.coins>=cost,true)
		panel(Rect2(656,y,590,109),Color("1b2c36"),Color("394952"),10)
		label_at(s.name+"  /  LV %d" % slv,Vector2(675,y+29),21,Color(s.color))
		label_at(s.desc,Vector2(675,y+55),16,Color("a4b6be"))
		var detail = "DMG %d" % (65+slv*22) if i==0 else "DURATION %.1fs" % (float(s.duration)+(slv-1)*0.45)
		label_at(detail+"  /  CD %.1fs" % maxf(3.0,float(s.cooldown)-(slv-1)*0.45),Vector2(675,y+81),16,Color("d3e4e8"))
		var skill_cost = 70+slv*45
		button(Rect2(1046,y+30,180,50),"MAX" if slv>=10 else "%d COINS" % skill_cost,"skillup:%d" % i,Color(s.color),slv<10 and profile.coins>=skill_cost,true)

func draw_skins() -> void:
	label_at("HERO ARMORY",Vector2(182,125),31)
	for i in range(4):
		var s = Catalog.SKINS[i]
		var x = 34+i*306
		var accent = Color(s.color)
		panel(Rect2(x,166,290,503),Color("1b2c36"),accent if profile.selected_skin==i else Color("394952"),14)
		for r in [75,92,109]:
			draw_arc(Vector2(x+145,354),r,0,TAU,48,Color(accent,0.2),2.0,true)
		sprite("hero"+str(i),Vector2(x+145,354),224)
		centered(s.name,Vector2(x+145,510),22,accent)
		centered(s.desc,Vector2(x+145,545),16,Color("a6b7be"))
		var owned = profile.owned.has(i)
		var title = "EQUIPPED" if profile.selected_skin==i else ("EQUIP" if owned else "%d GEMS" % s.price)
		button(Rect2(x+20,598,250,49),title,"skin:%d" % i,accent,profile.selected_skin!=i and (owned or profile.gems>=int(s.price)),true)

func draw_result() -> void:
	panel(Rect2(355,155,570,500),Color("1a2c36"),Color("5ee0c1") if won else Color("ed7e81"),18)
	centered("MISSION COMPLETE" if won else "HERO DOWN",Vector2(640,221),36,Color("5ee0c1") if won else Color("ed7e81"))
	centered(Catalog.STAGES[stage_index].name,Vector2(640,260),20,Color("a5b9be"))
	centered("%d ZOMBIES ELIMINATED" % kills,Vector2(640,322),24)
	centered("+%d COINS   /   +%d GEMS" % [earned_coins,earned_gems],Vector2(640,371),25,Color("f3c780"))
	centered("HERO LEVEL %d" % profile.level,Vector2(640,418),21)
	button(Rect2(403,467,474,62),"NEXT MISSION" if won and stage_index<4 else "RETRY MISSION","next" if won and stage_index<4 else "retry")
	button(Rect2(403,547,474,55),"RETURN TO BASE","home",Color("a2b9c2"))

func draw_battle() -> void:
	var base = Color(Catalog.STAGES[stage_index].color)
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("101a22"))
	draw_rect(ARENA,base.darkened(0.48))
	for x in range(28,1253,48):
		draw_line(Vector2(x,105),Vector2(x,695),Color(base.lightened(0.3),0.22),1.0)
	for y in range(105,696,48):
		draw_line(Vector2(28,y),Vector2(1252,y),Color(base.lightened(0.3),0.22),1.0)
	for p in scenery:
		draw_line(p,p+Vector2(12,3),Color(base.lightened(0.18),0.5),2.0)
	for r in obstacles:
		draw_rect(Rect2(r.position+Vector2(5,6),r.size),Color(0.02,0.04,0.06,0.55))
		draw_rect(r,base.lightened(0.13))
		draw_rect(r,base.lightened(0.36),false,2.0)
		for i in range(3):
			draw_line(r.position+Vector2(10+i*18,8),r.position+Vector2(10+i*18,r.size.y-8),base.darkened(0.3),3.0)
	if active[1]>0.0:
		var rad = 142.0+float(profile.skills[1])*9.0
		draw_circle(player,rad,Color(0.25,0.72,1.0,0.12))
		draw_arc(player,rad,elapsed,elapsed+TAU,64,Color("72d8ff"),2.0,true)
		for i in range(12):
			var at = player+Vector2.from_angle(elapsed*0.8+i*TAU/12.0)*rad*0.89
			draw_line(at-Vector2(5,0),at+Vector2(5,0),Color("8ce1ff"),2.0,true)
	for item in loot:
		var p = Vector2(item.p)+Vector2(0,sin(elapsed*5.0+float(item.p.x))*3.0)
		match item.kind:
			"coin":
				draw_circle(p,9,Color("e4a74c"))
				draw_arc(p,7,0,TAU,18,Color("ffe6a1"),2.0,true)
			"gem":
				draw_colored_polygon(PackedVector2Array([p+Vector2(0,-12),p+Vector2(9,0),p+Vector2(0,12),p+Vector2(-9,0)]),Color("c29eff"))
			"heal":
				draw_circle(p,10,Color("35664b"))
				draw_line(p-Vector2(6,0),p+Vector2(6,0),Color("a8f2a2"),4.0)
				draw_line(p-Vector2(0,6),p+Vector2(0,6),Color("a8f2a2"),4.0)
	for e in enemies:
		if e.tell>0.0:
			draw_circle(e.p,125.0+float(e.r),Color(0.95,0.29,0.19,0.18))
			draw_arc(e.p,125.0+float(e.r),0,TAU,48,Color("ed725a"),3.0,true)
		var flip = 1.0 if player.x>=e.p.x else -1.0
		var bob = sin(elapsed*7.0+float(e.phase))*2.5
		sprite(e.kind,Vector2(e.p)+Vector2(0,bob),float(e.r)*2.7,flip)
		if e.hp<e.max_hp or e.boss:
			bar(Rect2(e.p-Vector2(float(e.r),float(e.r)*1.35),Vector2(float(e.r)*2.0,5)),float(e.hp)/float(e.max_hp),Color("ef7774"))
	for s in shots:
		draw_circle(s.p,12,Color(0.55,0.9,0.22,0.24))
		draw_circle(s.p,6,Color("c3f57e"))
	var bob = sin(elapsed*11.0)*2.3 if joy.length()>0.1 or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D) else sin(elapsed*3.0)*1.2
	sprite("hero"+str(profile.selected_skin),player+Vector2(0,bob),86.0,facing)
	if active[2]>0.0:
		draw_circle(player,55,Color(0.45,0.95,0.47,0.14))
		draw_arc(player,55,0,TAU,48,Color("a6e78d"),3.0,true)
	if active[3]>0.0:
		for i in range(3):
			var p = player+Vector2.from_angle(elapsed*3.0+i*TAU/3.0)*73.0
			draw_circle(p,13,Color(0.7,0.45,1.0,0.25))
			draw_circle(p,6,Color("d4b6ff"))
	for e in effects:
		var t = clampf(float(e.life)/float(e.total),0.0,1.0)
		var c = Color(e.color,t)
		var p = Vector2(e.p)
		var r = float(e.r)
		match e.kind:
			"slash":
				draw_arc(p,r*0.7,float(e.angle)-1.0,float(e.angle)+1.0,20,c,10.0*t,true)
			"lightning":
				draw_polyline(PackedVector2Array([p+Vector2(-10,-r),p+Vector2(13,-r*0.6),p+Vector2(-8,-r*0.4),p]),c,5.0,true)
			"burst":
				for i in range(6):
					var v = Vector2.from_angle(i*TAU/6.0)
					draw_circle(p+v*r*(1.0-t),3.0*t+1.0,c)
			_:
				draw_arc(p,r*(1.0-0.6*t),0,TAU,48,c,4.0*t+1.0,true)
	draw_battle_hud()
	if paused:
		draw_rect(Rect2(Vector2.ZERO,SIZE),Color(0.03,0.06,0.09,0.8))
		buttons.clear()
		panel(Rect2(405,204,470,314),Color("1c303a"),Color("5ee0c1"),16)
		centered("MISSION PAUSED",Vector2(640,273),34)
		button(Rect2(445,315,390,63),"RESUME","resume")
		button(Rect2(445,401,390,63),"RETURN TO BASE","quit",Color("e6a4a4"))

func draw_battle_hud() -> void:
	draw_rect(Rect2(0,0,1280,100),Color("16252e"))
	label_at("HERO  /  LV %d" % profile.level,Vector2(25,31),19,Color("cfe6df"))
	bar(Rect2(25,43,285,13),hp/max_hp,Color("65d29e"))
	label_at("%d / %d HP" % [int(hp),int(max_hp)],Vector2(25,79),17,Color("a7bdbd"))
	centered("WAVE %d / %d" % [wave,Catalog.STAGES[stage_index].waves],Vector2(640,36),26)
	centered(Catalog.STAGES[stage_index].name,Vector2(640,64),17,Color("9eb3bd"))
	label_at("COINS %d   GEMS %d" % [earned_coins,earned_gems],Vector2(900,32),18,Color("f1cb8d"))
	label_at("KILLS %d" % kills,Vector2(900,66),18,Color("b9c7ce"))
	button(Rect2(1196,20,62,60),"II","pause",Color("b9c7ce"),true,true)
	for e in enemies:
		if e.boss:
			bar(Rect2(425,83,430,7),float(e.hp)/float(e.max_hp),Color("ed7774"))
			break
	var j = joy_origin if joy_id!=-1 else Vector2(135,590)
	draw_circle(j,72,Color(0.06,0.12,0.17,0.72))
	draw_arc(j,72,0,TAU,48,Color(0.6,0.78,0.8,0.55),2.0,true)
	draw_circle(j+joy*52.0,29,Color(0.35,0.72,0.71,0.85))
	centered("MOVE",j+Vector2(0,100),15,Color("c2d3d7"))
	var a = Vector2(1176,600)
	draw_circle(a,55,Color(0.32,0.24,0.16,0.87))
	draw_arc(a,55,0,TAU,48,Color("f4c272"),3.0,true)
	centered("ATTACK",a+Vector2(0,7),19,Color("ffe4b5"))
	buttons.append({"rect":Rect2(a-Vector2(55,55),Vector2(110,110)),"action":"attack"})
	var positions = [Vector2(1046,601),Vector2(1080,494),Vector2(1176,478),Vector2(964,544)]
	var names = ["NOVA","FROST","AEGIS","STORM"]
	for i in range(4):
		var p = positions[i]
		var c = Color(Catalog.SKILLS[i].color)
		draw_circle(p,43,Color(0.06,0.12,0.17,0.88))
		draw_arc(p,43,0,TAU,40,c if cooldowns[i]<=0.0 else Color("5a6571"),2.5,true)
		if active[i]>0.0:
			draw_arc(p,39,0,TAU,36,c,4.0,true)
		centered("%.1f" % cooldowns[i] if cooldowns[i]>0.0 else names[i],p+Vector2(0,5),16,c)
		if active[i]>0.0:
			centered("%.1fs" % active[i],p+Vector2(0,24),13,c)
		buttons.append({"rect":Rect2(p-Vector2(43,43),Vector2(86,86)),"action":"cast:%d" % i})

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			press(event.position,event.index)
		else:
			release(event.index)
	elif event is InputEventScreenDrag:
		drag(event.position,event.index)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		if event.pressed:
			press(event.position,1000)
		else:
			release(1000)
	elif event is InputEventMouseMotion and not DisplayServer.is_touchscreen_available():
		drag(event.position,1000)
	elif event is InputEventKey and event.pressed and not event.echo:
		if screen=="battle":
			match event.physical_keycode:
				KEY_ESCAPE: toggle_pause()
				KEY_1: use_skill(0)
				KEY_2: use_skill(1)
				KEY_3: use_skill(2)
				KEY_4: use_skill(3)

func press(p: Vector2,id: int) -> void:
	for b in buttons:
		if b.rect.has_point(p):
			if b.action=="attack":
				if attack_id==-1:
					attack_id = id
					attack()
			else:
				activate(b.action)
			return
	if screen=="battle" and not paused and p.x<430.0 and p.y>380.0 and joy_id==-1:
		joy_id = id
		joy_origin = p.clamp(Vector2(85,435),Vector2(360,615))
		drag(p,id)

func drag(p: Vector2,id: int) -> void:
	if id==joy_id:
		joy = ((p-joy_origin)/52.0).limit_length(1.0)

func release(id: int) -> void:
	if id==joy_id:
		joy_id = -1
		joy = Vector2.ZERO
	if id==attack_id:
		attack_id = -1

func toggle_pause() -> void:
	paused = not paused
	joy = Vector2.ZERO
	joy_id = -1
	attack_id = -1

func activate(action: String) -> void:
	if action.begins_with("stage:"):
		var index = int(action.get_slice(":",1))
		if index<=profile.unlocked:
			start_stage(index)
	elif action.begins_with("cast:"):
		use_skill(int(action.get_slice(":",1)))
	elif action.begins_with("ability:"):
		if profile.upgrade_ability(int(action.get_slice(":",1))):
			notify("ABILITY UPGRADED")
	elif action.begins_with("skillup:"):
		if profile.upgrade_skill(int(action.get_slice(":",1))):
			notify("SKILL UPGRADED")
	elif action.begins_with("skin:"):
		var index = int(action.get_slice(":",1))
		if not profile.owned.has(index):
			var price = int(Catalog.SKINS[index].price)
			if profile.gems<price:
				return
			profile.gems -= price
			profile.owned.append(index)
		profile.selected_skin = index
		profile.save_data()
		notify("SKIN EQUIPPED")
	else:
		match action:
			"home","stages","upgrade","skins": screen = action
			"pause","resume": toggle_pause()
			"quit":
				profile.save_data()
				paused = false
				screen = "home"
			"next": start_stage(mini(stage_index+1,4))
			"retry": start_stage(stage_index)
	buttons.clear()
	queue_redraw()
