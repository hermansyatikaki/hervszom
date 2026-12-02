extends Node2D

const Catalog = preload("res://scripts/catalog.gd")
const Profile = preload("res://scripts/profile.gd")
const SIZE = Vector2(1280,720)
const ARENA = Rect2(28,105,1224,590)
const MAX_ENEMIES = 72
const MAX_FX = 110
const MAX_LOOT = 100
const Sound = preload("res://scripts/sound.gd")
var sound = Sound.new()
var attack_anim: float = 0.0
var damage_numbers: Array = []
var hit_flash: float = 0.0
var move_amount: float = 0.0
var music_enabled: bool = true
var effects_enabled: bool = true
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
	music_enabled = profile.music_enabled
	effects_enabled = profile.effects_enabled
	for i in range(4):
		textures["hero"+str(i)] = load("res://assets/art/hero%d.png" % i)
		textures["hero"+str(i)+"_walk"] = load("res://assets/art/hero%d_walk.png" % i)
		textures["skill"+str(i)] = load("res://assets/art/skill%d.png" % i)
	for key in Catalog.ENEMIES:
		textures[key] = load("res://assets/art/%s.png" % key)
		textures[str(key)+"_walk"] = load("res://assets/art/%s_walk.png" % key)
	for i in range(5):
		textures["stage"+str(i)] = load("res://assets/art/stage%d.jpg" % i)
		textures["arena"+str(i)] = load("res://assets/art/arena%d.jpg" % i)
	for key in ["lobby","avatar"]:
		textures[key] = load("res://assets/art/%s.jpg" % key)
	textures["barricade"] = load("res://assets/art/barricade.png")
	add_child(sound)
	sound.music_enabled = music_enabled
	sound.effects_enabled = effects_enabled
	sound.play_music("lobby")
	get_tree().auto_accept_quit = true
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_instance_valid(sound) and is_instance_valid(sound.music):
			sound.music.stream_paused = true
		if profile != null:
			profile.save_data()
		if screen == "battle":
			paused = true
			joy = Vector2.ZERO
			joy_id = -1
			attack_id = -1

	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if is_instance_valid(sound) and is_instance_valid(sound.music):
			sound.music.stream_paused = false

func start_stage(index: int) -> void:
	stage_index = index
	screen = "battle"
	sound.play_music("combat")
	damage_numbers.clear()
	attack_anim = 0.0
	hit_flash = 0.0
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
	move_amount = motion.length()
	attack_anim = maxf(0.0,attack_anim-dt)
	hit_flash = maxf(0.0,hit_flash-dt)
	for i in range(damage_numbers.size()-1,-1,-1):
		damage_numbers[i].life -= dt
		if damage_numbers[i].life <= 0.0:
			damage_numbers.remove_at(i)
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
				hurt_enemy(target,24.0+float(profile.skills[3])*13.0)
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
				sound.play_fx("boss")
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
	hit_flash = 0.18
	sound.play_fx("hit")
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
	attack_anim = 0.23
	sound.play_fx("attack")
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
			hurt_enemy(e,damage)
			fx(e.p,20.0,Color("ffe5b3"),0.2,"ring")
	fx(player+direction*38.0,78.0,Color("ff3357"),0.23,"slash",direction.angle())

func hit_radius(center: Vector2, radius: float, damage: float) -> void:
	for e in enemies:
		if center.distance_to(e.p) <= radius+float(e.r)*0.3:
			hurt_enemy(e,damage)

func use_skill(i: int) -> void:
	if cooldowns[i] > 0.0 or paused or screen != "battle":
		return
	var s = Catalog.SKILLS[i]
	sound.play_fx(["nova","frost","aegis","storm"][i])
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
	sound.play_fx("death")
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
	sound.play_fx(kind)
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
	sound.play_music("lobby")
	sound.play_fx("win" if victory else "lose")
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

func hurt_enemy(e: Dictionary, amount: float) -> void:
	e.hp -= amount
	if damage_numbers.size() >= 48:
		damage_numbers.pop_front()
	damage_numbers.append({"p":e.p,"amount":int(amount),"life":0.65})

func panel(rect: Rect2, fill: Color, outline: Color=Color("394952"), radius: int=12) -> void:
	var key = str(fill)+str(outline)+str(radius)
	if not panel_cache.has(key):
		var style = StyleBoxFlat.new()
		style.shadow_color = Color(0.02,0.02,0.08,0.45)
		style.shadow_size = 4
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

func button(rect: Rect2, title: String, action: String, accent: Color=Color("f05468"), enabled: bool=true, small: bool=false) -> void:
	var base = Color("721f38") if enabled and action=="stages" else (Color("1b203d") if enabled else Color("171925"))
	if enabled:
		draw_rect(rect.grow(2),Color(accent,0.11),false,3.0)
	panel(rect,base,accent if enabled else Color("36394b"),5)
	centered(title,rect.get_center()+Vector2(0,7),17 if small else 22,Color("ffffff") if enabled else Color("777c91"))
	if enabled:
		buttons.append({"rect":rect,"action":action})

func bar(rect: Rect2, fraction: float, color: Color) -> void:
	draw_rect(rect,Color("121b23"))
	draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(fraction,0.0,1.0),rect.size.y)),color)

func sprite(key: String, p: Vector2, extent: float, flip: float=1.0, tint: Color=Color.WHITE, moving: bool=false) -> void:
	if not textures.has(key):
		return
	var bounce = sin(elapsed*11.0+p.x*0.02)*0.025 if screen=="battle" else 0.0
	draw_set_transform(p,0.0,Vector2(flip*(1.0+bounce),1.0-bounce))
	var dst = Rect2(-extent*0.5,-extent*0.78,extent,extent)
	if screen=="battle" and moving and textures.has(key+"_walk"):
		var frame = int(elapsed*10.0+absf(p.x)*0.02)%4
		draw_texture_rect_region(textures[key+"_walk"],dst,Rect2(frame*256,0,256,256),tint)
	else:
		draw_texture_rect(textures[key],dst,false,tint)
	draw_set_transform(Vector2.ZERO)

func art(key: String, rect: Rect2, tint: Color=Color.WHITE) -> void:
	if textures.has(key):
		draw_texture_rect(textures[key],rect,false,tint)

func glow_text(value: String, p: Vector2, size: int, color: Color) -> void:
	for offset in [Vector2(-2,0),Vector2(2,0),Vector2(0,-2),Vector2(0,2)]:
		label_at(value,p+offset,size,Color(0.02,0.02,0.07,0.9))
	label_at(value,p,size,color)

func currency(rect: Rect2, amount: int, gem: bool) -> void:
	panel(rect,Color(0.04,0.04,0.1,0.86),Color("4d426b"),6)
	var p = rect.position+Vector2(25,rect.size.y/2.0)
	if gem:
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-14),p+Vector2(12,0),p+Vector2(0,14),p+Vector2(-12,0)]),Color("c19aff"))
		draw_line(p-Vector2(0,12),p+Vector2(-10,0),Color("f9eaff"),2.0,true)
	else:
		draw_circle(p,12,Color("eead37"))
		draw_arc(p,9,0,TAU,28,Color("ffec94"),2.0,true)
		centered("$",p+Vector2(0,5),15,Color("fff4c3"))
	label_at(str(amount),p+Vector2(24,7),21,Color("fff5db") if not gem else Color("eedbff"))

func _draw() -> void:
	buttons.clear()
	if screen == "battle":
		draw_battle()
	else:
		art("lobby",Rect2(Vector2.ZERO,SIZE),Color.WHITE if screen=="home" else Color(0.40,0.42,0.60,1.0))
		if screen!="home":
			draw_rect(Rect2(Vector2.ZERO,SIZE),Color(0.025,0.026,0.09,0.70))
		draw_header()
		match screen:
			"home": draw_home()
			"stages": draw_stages()
			"upgrade": draw_upgrades()
			"skins": draw_skins()
			"result": draw_result()
			"settings": draw_settings()
	if notice_time > 0.0:
		panel(Rect2(420,86,440,45),Color("20172e"),Color("d46379"),5)
		centered(notice,Vector2(640,115),21,Color("fff0ef"))

func draw_header() -> void:
	draw_rect(Rect2(0,0,1280,78),Color(0.025,0.025,0.075,0.85))
	art("avatar",Rect2(22,9,60,60))
	draw_arc(Vector2(52,39),32,0,TAU,48,Color("d48cff"),2.0,true)
	label_at("KAEL",Vector2(99,31),22)
	label_at("Lv. %02d" % profile.level,Vector2(99,57),17,Color("ffd66e"))
	bar(Rect2(171,47,145,8),float(profile.xp)/float(profile.level*100),Color("f5c35c"))
	currency(Rect2(805,15,190,46),profile.coins,false)
	currency(Rect2(1007,15,180,46),profile.gems,true)
	if screen=="home":
		button(Rect2(1200,14,59,48),"⚙","settings",Color("9691c9"),true,true)
	else:
		button(Rect2(22,90,116,42),"‹  BACK","home",Color("827fc8"),true,true)

func draw_home() -> void:
	draw_rect(Rect2(0,78,280,642),Color(0.035,0.03,0.09,0.78))
	button(Rect2(24,112,232,64),"▶  PLAY","stages",Color("ff5365"))
	button(Rect2(24,193,232,54),"HERO","skins",Color("777bb7"))
	button(Rect2(24,260,232,54),"UPGRADE","upgrade",Color("777bb7"))
	button(Rect2(24,327,232,54),"CAMPAIGN","stages",Color("777bb7"))
	button(Rect2(24,394,232,54),"SETTINGS","settings",Color("777bb7"))
	glow_text("HERO",Vector2(301,198),82,Color("f6f6ff"))
	glow_text("VS",Vector2(425,244),31,Color("ffffff"))
	glow_text("ZOMBIE",Vector2(301,322),88,Color("ff294d"))
	glow_text("THE LAST VANGUARD",Vector2(309,365),24,Color("e7c6ed"))
	panel(Rect2(303,569,570,110),Color(0.045,0.04,0.11,0.88),Color("644a86"),6)
	label_at("CAMPAIGN  /  %02d" % (profile.unlocked+1),Vector2(321,599),18,Color("a9b1e0"))
	label_at(Catalog.STAGES[profile.unlocked].name,Vector2(321,633),25)
	label_at("%d stages unlocked" % (profile.unlocked+1),Vector2(321,657),17,Color("bdabd2"))
	button(Rect2(24,620,232,58),"DEPLOY","stages",Color("ec3d55"))

func draw_stages() -> void:
	label_at("CAMPAIGN  /  STAGE SELECT",Vector2(160,124),29)
	for i in range(5):
		var s = Catalog.STAGES[i]
		var x = 29+i*247
		var open_stage = i<=profile.unlocked
		var accent = Color("66c9ff") if open_stage else Color("625577")
		var r = Rect2(x,172,234,500)
		panel(r,Color("101228"),accent,8)
		art("stage"+str(i),Rect2(x+6,179,222,302),Color.WHITE if open_stage else Color(0.42,0.4,0.55,1.0))
		draw_rect(Rect2(x+6,436,222,45),Color(0.025,0.025,0.08,0.72))
		centered("STAGE %02d" % (i+1),Vector2(x+117,468),21,accent)
		var parts = str(s.name).split(" ")
		var first = str(parts[0])
		var rest = " ".join(parts.slice(1))
		centered(first,Vector2(x+117,516),21)
		centered(rest,Vector2(x+117,543),21)
		centered("%d waves  /  %d coins" % [s.waves,s.reward],Vector2(x+117,576),15,Color("f2c76b"))
		button(Rect2(x+12,605,210,49),"DEPLOY" if open_stage else "LOCKED","stage:%d" % i,accent,open_stage,true)

func draw_upgrades() -> void:
	label_at("UPGRADE & SKILL",Vector2(160,124),30)
	panel(Rect2(28,151,1224,92),Color("12152f"),Color("62558c"),6)
	label_at("LEVEL HERO",Vector2(51,183),18,Color("d2c5f9"))
	label_at("Lv. %d  →  Lv. %d" % [profile.level,profile.level+1],Vector2(51,217),26)
	bar(Rect2(330,186,690,13),float(profile.xp)/float(profile.level*100),Color("38e3ec"))
	label_at("EXP  %d / %d" % [profile.xp,profile.level*100],Vector2(330,221),18,Color("d8ccea"))
	label_at("ABILITY",Vector2(31,282),22,Color("c7baf0"))
	label_at("ACTIVE SKILL",Vector2(651,282),22,Color("c7baf0"))
	var descs = ["+22 maximum HP","+7 attack damage","Movement / attack speed","Rare drop chance"]
	for i in range(4):
		var y = 299+i*99
		var lv = int(profile.abilities[i])
		var slv = int(profile.skills[i])
		var sk = Catalog.SKILLS[i]
		panel(Rect2(28,y,598,92),Color("15172e"),Color("4f496f"),5)
		label_at(Catalog.ABILITIES[i]+"  /  Lv. %d" % lv,Vector2(46,y+30),21)
		label_at(descs[i],Vector2(46,y+57),17,Color("a7a9cf"))
		bar(Rect2(46,y+70,240,7),float(lv)/10.0,Color("38e3ec"))
		var cost = 80+lv*55
		button(Rect2(442,y+21,170,51),"MAX" if lv>=10 else "%d COINS" % cost,"ability:%d" % i,Color("b189ff"),lv<10 and profile.coins>=cost,true)
		panel(Rect2(648,y,604,92),Color("15172e"),Color("4f496f"),5)
		art("skill"+str(i),Rect2(658,y+10,72,72))
		label_at(sk.name+" / Lv. %d" % slv,Vector2(743,y+29),19,Color(sk.color))
		var detail = "DMG %d" % (65+slv*22) if i==0 else "DURATION %.1fs" % (float(sk.duration)+(slv-1)*0.45)
		label_at(detail+" / CD %.1fs" % maxf(3.0,float(sk.cooldown)-(slv-1)*0.45),Vector2(743,y+58),15,Color("d6cee9"))
		var skill_cost = 70+slv*45
		button(Rect2(1070,y+21,166,51),"MAX" if slv>=10 else "%d COINS" % skill_cost,"skillup:%d" % i,Color(sk.color),slv<10 and profile.coins>=skill_cost,true)

func draw_skins() -> void:
	label_at("HERO  /  KAEL",Vector2(160,124),30)
	art("lobby",Rect2(30,149,718,533))
	draw_rect(Rect2(30,149,718,533),Color(0.04,0.03,0.10,0.13))
	panel(Rect2(766,150,486,175),Color("14162f"),Color("6a5c93"),6)
	label_at("KAEL  /  ASSAULT",Vector2(789,185),28,Color("ffca67"))
	label_at("Lv. %d     HP %d" % [profile.level,120+profile.level*9+int(profile.abilities[0])*22],Vector2(789,225),23)
	label_at("ATK %d     SPD %d" % [23+profile.level*3+int(profile.abilities[1])*7,232+int(profile.abilities[2])*13],Vector2(789,263),21,Color("e0cdea"))
	label_at("SKINS",Vector2(788,306),17,Color("b3a8e3"))
	for i in range(4):
		var sk = Catalog.SKINS[i]
		var y = 339+i*84
		var accent = Color(sk.color)
		panel(Rect2(766,y,486,77),Color("15172f"),accent if i==profile.selected_skin else Color("484566"),6)
		art("hero"+str(i),Rect2(775,y+2,73,73))
		label_at(sk.name,Vector2(858,y+29),18,accent)
		label_at(sk.desc,Vector2(858,y+54),13,Color("a5a5c6"))
		var owned = profile.owned.has(i)
		var title = "EQUIPPED" if profile.selected_skin==i else ("EQUIP" if owned else "%d GEMS" % sk.price)
		button(Rect2(1122,y+17,117,44),title,"skin:%d" % i,accent,profile.selected_skin!=i and (owned or profile.gems>=int(sk.price)),true)

func draw_settings() -> void:
	label_at("SETTINGS",Vector2(160,124),30)
	panel(Rect2(270,190,740,350),Color("14162e"),Color("62538b"),8)
	label_at("AUDIO",Vector2(300,242),24,Color("c7baf0"))
	label_at("Music",Vector2(300,320),25)
	button(Rect2(770,279,200,58),"ON" if music_enabled else "OFF","music",Color("86b6ff"))
	label_at("Sound effects",Vector2(300,414),25)
	button(Rect2(770,373,200,58),"ON" if effects_enabled else "OFF","sfx",Color("86b6ff"))
	button(Rect2(300,462,670,52),"RETURN","home",Color("9c82dc"))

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
	art("arena"+str(stage_index),Rect2(Vector2.ZERO,SIZE))
	for r in obstacles:
		art("barricade",Rect2(r.position-Vector2(11,19),r.size+Vector2(22,30)))
	for i in range(24):
		var p = Vector2(fmod(float(i)*211.0+elapsed*13.0,1280.0),fmod(float(i)*97.0-elapsed*27.0+7200.0,720.0))
		draw_circle(p,1.5+float(i%3)*0.6,Color(1.0,0.34,0.12,0.35+0.22*sin(elapsed*4.0+float(i))))
	if active[1]>0.0:
		var rad = 142.0+float(profile.skills[1])*9.0
		draw_circle(player,rad,Color(0.12,0.49,1.0,0.22))
		draw_arc(player,rad-4,0,TAU,64,Color(0.24,0.7,1.0,0.25),15.0,true)
		draw_arc(player,rad,elapsed,elapsed+TAU,64,Color("72d8ff"),2.0,true)
		for i in range(12):
			var at = player+Vector2.from_angle(elapsed*0.8+i*TAU/12.0)*rad*0.89
			var v = Vector2.from_angle(elapsed*0.8+i*TAU/12.0)
			draw_colored_polygon(PackedVector2Array([at-v.orthogonal()*10.0,at+v*26.0,at+v.orthogonal()*10.0]),Color(0.38,0.82,1.0,0.8))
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
		draw_set_transform(Vector2(e.p)+Vector2(0,12),0.0,Vector2(1.0,0.33))
		draw_circle(Vector2.ZERO,float(e.r)*0.85,Color(0.0,0.0,0.03,0.50))
		draw_set_transform(Vector2.ZERO)
		sprite(e.kind,Vector2(e.p)+Vector2(0,bob),float(e.r)*(3.3 if e.boss else 2.9),flip,Color.WHITE,e.tell<=0.0 and player.distance_to(e.p)>float(e.r)+24.0)
		if e.hp<e.max_hp or e.boss:
			bar(Rect2(e.p-Vector2(float(e.r),float(e.r)*1.35),Vector2(float(e.r)*2.0,5)),float(e.hp)/float(e.max_hp),Color("ef7774"))
	for s in shots:
		draw_circle(s.p,12,Color(0.55,0.9,0.22,0.24))
		draw_circle(s.p,6,Color("c3f57e"))
	var bob = sin(elapsed*11.0)*2.3 if joy.length()>0.1 or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D) else sin(elapsed*3.0)*1.2
	draw_set_transform(player+Vector2(0,15),0.0,Vector2(1.0,0.32))
	draw_circle(Vector2.ZERO,34.0,Color(0.0,0.0,0.03,0.55))
	draw_set_transform(Vector2.ZERO)
	var attack_shift = sin(attack_anim/0.23*PI)*9.0*facing
	sprite("hero"+str(profile.selected_skin),player+Vector2(attack_shift,bob),126.0,facing,Color("ff999c") if hit_flash>0.0 else Color.WHITE,move_amount>0.05)
	if active[2]>0.0:
		draw_circle(player,63,Color(1.0,0.65,0.10,0.16))
		draw_arc(player,63,0,TAU,48,Color(1.0,0.60,0.12,0.28),14.0,true)
		draw_arc(player,63,0,TAU,48,Color("ffdd82"),3.0,true)
		for i in range(6):
			draw_arc(player,54.0,float(i)*TAU/6.0+elapsed,float(i)*TAU/6.0+elapsed+0.38,10,Color("fff2a8"),2.5,true)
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
				for k in range(4):
					draw_arc(p,r*(0.62+0.04*k),float(e.angle)-1.4,float(e.angle)+1.4,32,Color(c,0.18*t+float(k)*0.11*t),float(20-k*5)*t+1.0,true)
				draw_arc(p,r*0.77,float(e.angle)-1.2,float(e.angle)+1.2,32,Color(1.0,0.92,0.90,t),2.0,true)
			"nova":
				for k in range(3):
					var rr = r*(1.0-0.48*t)+float(k)*5.0
					draw_arc(p,rr,elapsed*6.0+float(k),elapsed*6.0+float(k)+TAU*0.82,60,Color(c,0.4*t),10.0-float(k)*3.0,true)
					draw_arc(p,rr,elapsed*6.0+float(k),elapsed*6.0+float(k)+TAU*0.82,60,Color(1.0,0.94,0.96,t),1.5,true)
			"lightning":
				draw_polyline(PackedVector2Array([p+Vector2(-10,-r),p+Vector2(13,-r*0.6),p+Vector2(-8,-r*0.4),p]),c,5.0,true)
			"burst":
				for i in range(6):
					var v = Vector2.from_angle(i*TAU/6.0)
					draw_circle(p+v*r*(1.0-t),3.0*t+1.0,c)
			_:
				draw_arc(p,r*(1.0-0.6*t),0,TAU,48,c,4.0*t+1.0,true)
	for number in damage_numbers:
		var np = Vector2(number.p)+Vector2(-14,-38-(0.65-float(number.life))*60.0)
		glow_text(str(number.amount),np,22,Color("fff4dd"))
	if hit_flash>0.0:
		draw_rect(Rect2(Vector2.ZERO,SIZE),Color(0.85,0.05,0.15,hit_flash*0.28))
	draw_battle_hud()
	if paused:
		draw_rect(Rect2(Vector2.ZERO,SIZE),Color(0.03,0.06,0.09,0.8))
		buttons.clear()
		panel(Rect2(405,204,470,314),Color("1c303a"),Color("5ee0c1"),16)
		centered("MISSION PAUSED",Vector2(640,273),34)
		button(Rect2(445,315,390,63),"RESUME","resume")
		button(Rect2(445,401,390,63),"RETURN TO BASE","quit",Color("e6a4a4"))

func draw_battle_hud() -> void:
	panel(Rect2(16,13,354,78),Color(0.02,0.025,0.075,0.84),Color("5b5079"),8)
	art("avatar",Rect2(24,20,63,63))
	label_at("Lv. %d  KAEL" % profile.level,Vector2(99,39),20)
	bar(Rect2(99,50,253,14),hp/max_hp,Color("65f094"))
	centered("%d / %d" % [int(hp),int(max_hp)],Vector2(225,82),15,Color("e9fff2"))
	panel(Rect2(479,13,322,70),Color(0.02,0.025,0.075,0.84),Color("5b5079"),8)
	centered("WAVE %d / %d" % [wave,Catalog.STAGES[stage_index].waves],Vector2(640,42),25)
	centered("%02d:%02d" % [int(elapsed/60.0),int(elapsed)%60],Vector2(640,67),17,Color("d6cbe9"))
	panel(Rect2(911,13,278,70),Color(0.02,0.025,0.075,0.84),Color("5b5079"),8)
	label_at("KILLS %d" % kills,Vector2(925,39),22,Color("ff9d9d"))
	label_at("COIN %d   GEM %d" % [earned_coins,earned_gems],Vector2(925,67),17,Color("ffe5a0"))
	button(Rect2(1203,17,58,61),"Ⅱ","pause",Color("b9b4e5"),true,true)
	for e in enemies:
		if e.boss:
			panel(Rect2(363,91,554,41),Color("251126"),Color("ed3858"),3)
			centered("BOSS  /  "+str(e.kind).to_upper(),Vector2(640,109),16,Color("ffdfdf"))
			bar(Rect2(377,115,526,9),float(e.hp)/float(e.max_hp),Color("ff284d"))
			break
	var j = joy_origin if joy_id!=-1 else Vector2(135,590)
	draw_circle(j,77,Color(0.025,0.04,0.13,0.64))
	draw_arc(j,77,0,TAU,64,Color("61c8ff"),2.0,true)
	for k in range(4):
		var v = Vector2.from_angle(float(k)*PI/2.0)
		var q = j+v*62.0
		draw_colored_polygon(PackedVector2Array([q+v*7,q-v*4+v.orthogonal()*6,q-v*4-v.orthogonal()*6]),Color(0.44,0.74,1.0,0.5))
	draw_circle(j+joy*52.0,27,Color(0.36,0.68,0.95,0.8))
	var a = Vector2(1180,607)
	draw_circle(a,60,Color(0.75,0.05,0.18,0.22))
	draw_circle(a,54,Color(0.38,0.03,0.13,0.9))
	draw_arc(a,54,0,TAU,64,Color("ff3d5e"),5.0,true)
	draw_arc(a,50,0,TAU,64,Color("ffbdc4"),2.0,true)
	draw_line(a+Vector2(-20,23),a+Vector2(25,-25),Color.WHITE,9.0,true)
	draw_line(a+Vector2(-23,5),a+Vector2(2,28),Color.WHITE,5.0,true)
	buttons.append({"rect":Rect2(a-Vector2(55,55),Vector2(110,110)),"action":"attack"})
	var positions = [Vector2(1042,613),Vector2(1081,508),Vector2(1190,482),Vector2(944,555)]
	for i in range(4):
		var p = positions[i]
		var c = Color(Catalog.SKILLS[i].color)
		draw_circle(p,46,Color(c,0.18))
		art("skill"+str(i),Rect2(p-Vector2(34,34),Vector2(68,68)),Color(0.36,0.36,0.48) if cooldowns[i]>0.0 else Color.WHITE)
		draw_arc(p,43,0,TAU,48,c if cooldowns[i]<=0.0 else Color("77728d"),3.0,true)
		if cooldowns[i]>0.0:
			draw_circle(p,36,Color(0.02,0.02,0.08,0.42))
			centered("%.1f" % cooldowns[i],p+Vector2(0,8),25,Color.WHITE)
		if active[i]>0.0:
			draw_arc(p,47,0,TAU,36,c,4.0,true)
			centered("%.1fs" % active[i],p+Vector2(0,59),14,c)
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
	if not action.begins_with("cast:"):
		sound.play_fx("click")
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
			"home","stages","upgrade","skins","settings": screen = action
			"music":
				music_enabled = not music_enabled
				sound.set_music_enabled(music_enabled)
				profile.music_enabled = music_enabled
				profile.save_data()
			"sfx":
				effects_enabled = not effects_enabled
				sound.effects_enabled = effects_enabled
				profile.effects_enabled = effects_enabled
				profile.save_data()
			"pause","resume": toggle_pause()
			"quit":
				profile.save_data()
				paused = false
				screen = "home"
				sound.play_music("lobby")
			"next": start_stage(mini(stage_index+1,4))
			"retry": start_stage(stage_index)
	buttons.clear()
	queue_redraw()
