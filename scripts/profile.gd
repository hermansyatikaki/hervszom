extends RefCounted

const PATH = "user://profile.json"
var coins: int = 180
var gems: int = 0
var level: int = 1
var xp: int = 0
var unlocked: int = 0
var selected_skin: int = 0
var owned: Array = [0]
var skills: Array = [1,1,1,1]
var abilities: Array = [0,0,0,0]
var music_enabled: bool = true
var effects_enabled: bool = true

func load_data() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var file = FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		return
	music_enabled = bool(data.get("music_enabled",true))
	effects_enabled = bool(data.get("effects_enabled",true))
	coins = maxi(0,int(data.get("coins",180)))
	gems = maxi(0,int(data.get("gems",0)))
	level = maxi(1,int(data.get("level",1)))
	xp = maxi(0,int(data.get("xp",0)))
	unlocked = clampi(int(data.get("unlocked",0)),0,4)
	owned = [0]
	var raw_owned = data.get("owned",[0])
	if raw_owned is Array:
		for value in raw_owned:
			var n = int(value)
			if n >= 0 and n < 4 and not owned.has(n):
				owned.append(n)
	selected_skin = clampi(int(data.get("selected_skin",0)),0,3)
	if not owned.has(selected_skin):
		selected_skin = 0
	for key in ["skills","abilities"]:
		var values = data.get(key,[])
		if values is Array and values.size() == 4:
			for i in range(4):
				if key == "skills":
					skills[i] = clampi(int(values[i]),1,10)
				else:
					abilities[i] = clampi(int(values[i]),0,10)

func save_data() -> void:
	var file = FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"coins":coins,"gems":gems,"level":level,"xp":xp,"unlocked":unlocked,"selected_skin":selected_skin,"owned":owned,"skills":skills,"abilities":abilities,"music_enabled":music_enabled,"effects_enabled":effects_enabled}))
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"),ProjectSettings.globalize_path(PATH))

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= level * 100:
		xp -= level * 100
		level += 1
		coins += 40
		gems += 2

func upgrade_skill(i: int) -> bool:
	var cost = 70 + int(skills[i]) * 45
	if skills[i] >= 10 or coins < cost:
		return false
	coins -= cost
	skills[i] += 1
	save_data()
	return true

func upgrade_ability(i: int) -> bool:
	var cost = 80 + int(abilities[i]) * 55
	if abilities[i] >= 10 or coins < cost:
		return false
	coins -= cost
	abilities[i] += 1
	save_data()
	return true
