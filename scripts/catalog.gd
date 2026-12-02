extends RefCounted

const STAGES = [
	{"name":"QUARANTINE DISTRICT","desc":"Abandoned streets • Patient Zero","color":"263c38","waves":4,"boss":"brute","reward":120},
	{"name":"ASHEN INDUSTRIAL","desc":"Toxic refinery • The Ravager","color":"44352c","waves":5,"boss":"ravager","reward":220},
	{"name":"BLACKOUT LAB","desc":"Underground facility • The Architect","color":"292b48","waves":6,"boss":"architect","reward":350},
	{"name":"FROST EXCLUSION","desc":"Frozen outpost • The Ravager","color":"274653","waves":7,"boss":"ravager","reward":500},
	{"name":"ZERO HOUR","desc":"Collapsed citadel • The Architect","color":"482d3c","waves":8,"boss":"architect","reward":700}
]
const ENEMIES = {
	"walker":{"hp":35.0,"speed":76.0,"damage":8.0,"radius":23.0,"xp":6,"color":"a7b77a"},
	"runner":{"hp":22.0,"speed":149.0,"damage":6.0,"radius":19.0,"xp":8,"color":"d4a878"},
	"tank":{"hp":125.0,"speed":53.0,"damage":20.0,"radius":35.0,"xp":18,"color":"839a9c"},
	"spitter":{"hp":48.0,"speed":65.0,"damage":12.0,"radius":24.0,"xp":12,"color":"9fd76b"},
	"brute":{"hp":500.0,"speed":65.0,"damage":24.0,"radius":55.0,"xp":90,"color":"e28155"},
	"ravager":{"hp":650.0,"speed":105.0,"damage":21.0,"radius":54.0,"xp":115,"color":"ce6b92"},
	"architect":{"hp":850.0,"speed":58.0,"damage":28.0,"radius":58.0,"xp":150,"color":"9a8ce9"}
}
const SKILLS = [
	{"name":"BLADE NOVA","desc":"Radial slash • instant damage","color":"ffb85e","cooldown":7.0,"duration":0.0},
	{"name":"FROST FIELD","desc":"Persistent slowing field","color":"72d8ff","cooldown":13.0,"duration":4.0},
	{"name":"AEGIS","desc":"Temporary damage immunity","color":"a6e78d","cooldown":17.0,"duration":3.0},
	{"name":"THUNDER ORBIT","desc":"Periodic lightning strikes","color":"c9a4ff","cooldown":19.0,"duration":5.0}
]
const SKINS = [
	{"name":"VANGUARD","desc":"Quarantine response armor","price":0,"color":"5ee0c1"},
	{"name":"CRIMSON RONIN","desc":"Red plated combat suit","price":30,"color":"f16b72"},
	{"name":"GLACIER WARDEN","desc":"Cryogenic field armor","price":55,"color":"7bcaff"},
	{"name":"VOID SENTINEL","desc":"Amethyst phase armor","price":90,"color":"bba0ff"}
]
const ABILITIES = ["Vitality","Power","Agility","Fortune"]
