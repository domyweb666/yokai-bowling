class_name Settings
extends RefCounted
## 玩家的開關（聲音、震動），存在手機裡。

const SAVE_PATH := "user://settings.cfg"
## 測試會改成別的檔，免得動到玩家的設定
static var save_path := SAVE_PATH
static var sound := true
static var haptics := true
## 回合制新玩法。關掉就是舊的即時玩法
static var turn_mode := true


static func load_file() -> void:
	var f := ConfigFile.new()
	var ok := f.load(save_path) == OK
	sound = bool(f.get_value("settings", "sound", true)) if ok else true
	haptics = bool(f.get_value("settings", "haptics", true)) if ok else true
	turn_mode = bool(f.get_value("settings", "turn_mode", true)) if ok else true


static func save_file() -> void:
	var f := ConfigFile.new()
	f.set_value("settings", "sound", sound)
	f.set_value("settings", "haptics", haptics)
	f.set_value("settings", "turn_mode", turn_mode)
	f.save(save_path)


## 手機震一下。電腦上沒有作用。
static func buzz(ms: int, strength := 0.5) -> void:
	if haptics:
		Input.vibrate_handheld(ms, strength)
