extends Node
## Global localization manager (Autoload: Locale).
## 100% EN / TR parity across Start Screen, Space HUD, Ship Tiers, Bosses, Upgrades, Pause, and 3D Boarding.
## Always load()-before-save() on user://settings.cfg so shared settings are never wiped.

signal language_changed(lang: String)

const SETTINGS_PATH := "user://settings.cfg"
const SUPPORTED_LANGUAGES: Array[String] = ["en", "tr"]

const TRANSLATIONS: Dictionary = {
	"game_title": {"en": "BREACH ZERO 3D", "tr": "BREACH ZERO 3D"},
	"game_subtitle": {"en": "ORBITAL STRIKE & BOARDING EDITION", "tr": "YÖRÜNGE TAARRUZ & ÇIKARMA SÜRÜMÜ"},
	"press_to_start": {"en": "LAUNCH MISSION", "tr": "GÖREVİ BAŞLAT"},
	"lang_button": {"en": "LANGUAGE: ENGLISH", "tr": "DİL: TÜRKÇE"},
	"score": {"en": "SCORE: %d", "tr": "SKOR: %d"},
	"best_score": {"en": "BEST: %d", "tr": "EN İYİ: %d"},
	"new_best": {"en": "NEW BEST: %d!", "tr": "YENİ REKOR: %d!"},
	"hp": {"en": "HULL: %d", "tr": "GÖVDE: %d"},
	"hp_fraction": {"en": "HULL: %d / %d", "tr": "GÖVDE: %d / %d"},
	"shield_fraction": {"en": "SHIELD: %d / %d", "tr": "KALKAN: %d / %d"},
	"suit_fraction": {"en": "SUIT: %d / %d", "tr": "ZIRH: %d / %d"},
	"suit_repaired": {"en": "+1 SUIT REPAIR!", "tr": "+1 ZIRH ONARIMI!"},
	"boost_label": {"en": "AFTERBURNER", "tr": "İTİCİ GÜÇ"},
	"telemetry_fmt": {"en": "VEL %3d m/s   •   SECTOR %d", "tr": "HIZ %3d m/s   •   SEKTÖR %d"},
	"space_controls": {
		"en": "MOUSE Steer + LMB Fire  •  WASD Thrust  •  E/SPACE Climb  •  Q/CTRL Dive  •  SHIFT Roll  •  ESC Pause",
		"tr": "FARE Yön + SOL TIK Ateş  •  WASD İtki  •  E/SPACE Yüksel  •  Q/CTRL Dal  •  SHIFT Kaçın  •  ESC Duraklat",
	},
	"tier_0": {"en": "TIER 1 • DELTA INTERCEPTOR", "tr": "SEVİYE 1 • DELTA ÖNLEYİCİ"},
	"tier_1": {"en": "TIER 2 • TWIN-CANNON STRIKER", "tr": "SEVİYE 2 • ÇİFT TOPLU TAARRUZ"},
	"tier_2": {"en": "TIER 3 • VANGUARD CANARD", "tr": "SEVİYE 3 • ÖNCÜ KANART"},
	"tier_3": {"en": "TIER 4 • HEAVY ASSAULT + DRONE", "tr": "SEVİYE 4 • AĞIR TAARRUZ + DRON"},
	"tier_4": {"en": "TIER 5 • MAGNETIC RAILGUN + EMP", "tr": "SEVİYE 5 • MANYETİK RAYLI + EMP"},
	"tier_5": {"en": "TIER 6 • APEX VALKYRIE", "tr": "SEVİYE 6 • APEX VALKÜR"},
	"boss_sub_0": {"en": "ORBITAL ASSAULT CRUISER", "tr": "YÖRÜNGE TAARRUZ KRUVAZÖRÜ"},
	"boss_sub_1": {"en": "SIEGE RAMMING DESTROYER", "tr": "KUŞATMA KOÇBAŞI MUHRİBİ"},
	"boss_sub_2": {"en": "BIOMECHANICAL MOTHERSHIP", "tr": "BİYOMEKANİK ANA GEMİ"},
	"boss_sub_3": {"en": "CELESTIAL RESONANCE ENGINE", "tr": "GÖKSEL REZONANS MOTORU"},
	"boss_sub_4": {"en": "SOVEREIGN VOLCANIC DREADNOUGHT", "tr": "VOLKANİK HÜKÜMDAR DRETNOTU"},
	"phase_2_tag": {"en": "PHASE 2 OVERDRIVE!", "tr": "FAZ 2 AŞIRI YÜK!"},
	"buff_rapid": {"en": "RAPID FIRE %.1fs", "tr": "SERİ ATIŞ %.1fs"},
	"buff_rockets": {"en": "ROCKETS %.1fs", "tr": "ROKETLER %.1fs"},
	"game_over": {"en": "HULL BREACHED", "tr": "GÖVDE PARÇALANDI"},
	"play_again": {"en": "RELAUNCH", "tr": "TEKRAR BAŞLAT"},
	"paused": {"en": "MISSION PAUSED", "tr": "GÖREV DURAKLATILDI"},
	"resume": {"en": "RESUME", "tr": "DEVAM ET"},
	"music_on": {"en": "MUSIC: ON", "tr": "MÜZİK: AÇIK"},
	"music_off": {"en": "MUSIC: OFF", "tr": "MÜZİK: KAPALI"},
	"sfx_on": {"en": "SFX: ON", "tr": "SES EFEKTİ: AÇIK"},
	"sfx_off": {"en": "SFX: OFF", "tr": "SES EFEKTİ: KAPALI"},
	"commander_title": {"en": "APEX OVERLORD • SOVEREIGN GUARD COMMANDER", "tr": "APEX OVERLORD • HÜKÜMDAR MUHAFIZ KOMUTANI"},
	"exit_game": {"en": "EXIT GAME", "tr": "OYUNDAN ÇIK"},
	"quality_ultra": {"en": "GRAPHICS: ULTRA", "tr": "GRAFİK: ULTRA"},
	"quality_high": {"en": "GRAPHICS: HIGH", "tr": "GRAFİK: YÜKSEK"},
	"quality_mobile": {"en": "GRAPHICS: MOBILE", "tr": "GRAFİK: MOBİL"},
	"sandbox_on": {"en": "FREE HANGAR: ON", "tr": "SERBEST HANGAR: AÇIK"},
	"sandbox_off": {"en": "FREE HANGAR: OFF", "tr": "SERBEST HANGAR: KAPALI"},
	"cam_chase": {"en": "[C] CHASE CAM", "tr": "[C] TAKİP KAMERASI"},
	"cam_orbit": {"en": "[C] SHOWCASE ORBIT", "tr": "[C] SERGİ YÖRÜNGESİ"},
	"summon_boss": {"en": "[B] SUMMON BOSS", "tr": "[B] BOSS ÇAĞIR"},
	"warning_boss": {"en": "WARNING: BOSS INCOMING!", "tr": "UYARI: BOSS GELİYOR!"},
	"upgrade_title": {"en": "BOSS DEFEATED! CHOOSE AN UPGRADE", "tr": "BOSS YENİLDİ! YÜKSELTME SEÇ"},
	"upgrade_hint": {"en": "CLICK A MODULE OR PRESS [1]  [2]  [3]", "tr": "BİR MODÜLE TIKLA VEYA [1]  [2]  [3] TUŞUNA BAS"},
	"loop_victory_title": {"en": "CONGRATULATIONS — LOOP %d CLEAR!", "tr": "TEBRİKLER — LOOP %d TAMAMLANDI!"},
	"loop_victory_body": {
		"en": "You defeated the final boss %s!\nNow you will begin Loop %d without leaving any of your upgrades, ship tier, or score behind.",
		"tr": "Tebrikler, son boss %s düşmanını yendin!\nŞimdi tüm yükseltmelerin, gemi seviyen ve skorunla Loop %d'e devam edeceksin.",
	},
	"loop_victory_continue": {"en": "CONTINUE TO LOOP %d", "tr": "LOOP %d'E DEVAM ET"},
	"skip_intro": {"en": "[SPACE / ESC / CLICK] SKIP", "tr": "[SPACE / ESC / TIKLA] GEÇ"},
	"skip_intro_touch": {"en": "TAP TO SKIP", "tr": "GEÇMEK İÇİN DOKUN"},
	"deck_title": {"en": "BOARDING %s", "tr": "%s ÇIKARMASI"},
	"deck_suffix": {"en": "DECK", "tr": "GÜVERTE"},
	"deck_01_sub": {"en": "ARMORED HANGAR", "tr": "ZIRHLI HANGAR"},
	"deck_02_sub": {"en": "THRUSTER ENGINE BAY", "tr": "İTİCİ MOTOR DAİRESİ"},
	"deck_03_sub": {"en": "BIO-MECHANICAL DRONE BAY", "tr": "BİYOMEKANİK DRON KOVANI"},
	"deck_04_sub": {"en": "CRYSTALLINE REACTOR", "tr": "KRİSTAL REAKTÖR ODASI"},
	"deck_05_sub": {"en": "OBSIDIAN THRONE BRIDGE", "tr": "OBSİDYEN TAHT KÖPRÜSÜ"},
	"boarding_breach": {"en": "HULL BREACHED! BOARDING %s...", "tr": "GÖVDE DELİNDİ! %s ÇIKARMASI BAŞLIYOR..."},
	"hostiles_left": {"en": "HOSTILES: %d", "tr": "DÜŞMAN: %d"},
	"crit_ready": {"en": "POST-DODGE CRIT READY!", "tr": "KAÇINMA KRİTİĞİ HAZIR!"},
	"deck_cleared": {"en": "DECK CLEARED! RETURNING TO ORBIT...", "tr": "GÜVERTE TEMİZLENDİ! YÖRÜNGEYE DÖNÜLÜYOR..."},
	"boarding_failed": {"en": "BOARDING FAILED", "tr": "ÇIKARMA BAŞARISIZ"},
	"boarding_controls": {
		"en": "WASD Move  •  MOUSE Aim/Camera  •  LMB 3-Hit Energy Blade  •  SPACE Jump  •  SHIFT/CTRL Dodge (CRIT!)",
		"tr": "WASD Hareket  •  FARE Bakış  •  SOL TIK 3'lü Enerji Kılıcı  •  SPACE Zıpla  •  SHIFT/CTRL Kaçınma (KRİTİK!)",
	},
	"boarding_controls_touch": {"en": "STICK Move | SLASH Combo | DODGE | JUMP", "tr": "ÇUBUK Hareket | KILIÇ Kombo | KAÇIN | ZIPLA"},
	"rotate_title": {"en": "ROTATE DEVICE", "tr": "CİHAZI YATAY ÇEVİR"},
	"rotate_body": {"en": "Play BREACH ZERO 3D in landscape mode.", "tr": "BREACH ZERO 3D'yi yatay modda oyna."},
	"touch_move": {"en": "MOVE", "tr": "HAREKET"},
	"touch_aim_auto": {"en": "STEER", "tr": "YÖN"},
	"touch_dash": {"en": "BOOST", "tr": "HIZ"},
	"touch_up": {"en": "UP", "tr": "YUK"},
	"touch_down": {"en": "DN", "tr": "AŞA"},
	"touch_fire": {"en": "FIRE", "tr": "ATEŞ"},
	"touch_slash": {"en": "SLASH", "tr": "KILIÇ"},
	"touch_jump": {"en": "JUMP", "tr": "ZIPLA"},
	"touch_dodge": {"en": "DODGE", "tr": "KAÇIN"},
	"upg_piercing_title": {"en": "PIERCING SHOTS", "tr": "DELİCİ MERMİLER"},
	"upg_piercing_badge": {"en": "+1 PIERCE", "tr": "+1 DELME"},
	"upg_piercing_desc": {"en": "Primary bolts pierce through +1 additional hostile target.", "tr": "Ana atışlar +1 ek düşmanın içinden delip geçer."},
	"upg_ricochet_title": {"en": "RICOCHET", "tr": "SEKEN ATIŞ"},
	"upg_ricochet_badge": {"en": "+1 BOUNCE", "tr": "+1 SEKME"},
	"upg_ricochet_desc": {"en": "Bolts ricochet to the nearest unhit target (+1 bounce).", "tr": "Mermiler en yakın vurulmamış düşmana seker (+1 sekme)."},
	"upg_dash_nova_title": {"en": "DASH NOVA", "tr": "KAÇINMA NOVASI"},
	"upg_dash_nova_badge": {"en": "22m NOVA BLAST", "tr": "22m NOVA PATLAMA"},
	"upg_dash_nova_desc": {"en": "Activating Afterburner Roll unleashes a high-damage plasma nova blast.", "tr": "İtici Güç kaçınması çevredeki düşmanlara plazma patlaması vurur."},
	"upg_rocket_core_title": {"en": "ROCKET CORE", "tr": "ROKET ÇEKİRDEĞİ"},
	"upg_rocket_core_badge": {"en": "+20% HOMING ROCKETS", "tr": "+%20 GÜDÜMLÜ ROKET"},
	"upg_rocket_core_desc": {"en": "+20% chance per volley to launch explosive homing rockets (up to 80%).", "tr": "Her atışta patlayıcı güdümlü roket fırlatma şansı +%20 (maks %80)."},
	"upg_overclock_title": {"en": "OVERCLOCK", "tr": "AŞIRI HIZLANDIRMA"},
	"upg_overclock_badge": {"en": "+12% ROF / +10% VEL", "tr": "+%12 ATIŞ / +%10 HIZ"},
	"upg_overclock_desc": {"en": "Boosts fire rate (+12%) & bolt speed (+10%). Stacks up to 3x.", "tr": "Atış hızını (+%12) ve mermi hızını (+%10) artırır. 3x birikir."},
	"upg_nano_repair_title": {"en": "NANO REPAIR", "tr": "NANO ONARIM"},
	"upg_nano_repair_badge": {"en": "+2 HULL / +1 PER 20 KILLS", "tr": "+2 GÖVDE / 20 DÜŞMAN +1"},
	"upg_nano_repair_desc": {"en": "Immediately restores +2 Hull & repairs +1 Hull every 20 kills.", "tr": "Anında +2 Gövde onarır ve her 20 düşmanda +1 Gövde yeniler."},
}

var current_language: String = "en"


func _ready() -> void:
	_load_language()


func _load_language() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved := String(cfg.get_value("general", "language", "en"))
		if saved in SUPPORTED_LANGUAGES:
			current_language = saved


func set_language(lang: String) -> void:
	if not (lang in SUPPORTED_LANGUAGES) or lang == current_language:
		return
	current_language = lang
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("general", "language", current_language)
	cfg.save(SETTINGS_PATH)
	language_changed.emit(current_language)


func toggle_language() -> void:
	var next_lang := "tr" if current_language == "en" else "en"
	set_language(next_lang)


func t(key: String) -> String:
	if TRANSLATIONS.has(key):
		var entry: Dictionary = TRANSLATIONS[key]
		if entry.has(current_language):
			return String(entry[current_language])
		if entry.has("en"):
			return String(entry["en"])
	return key
