class_name SealSystem
extends Node
## 同類相撞的封印與衝擊波。只處理「誰被封印、誰被炸飛」，不管分數和畫面。

signal sealed(pos: Vector3, kind: int)

var cfg: GameConfig


func setup(config: GameConfig) -> void:
	cfg = config


func request(a: Yokai, b: Yokai) -> void:
	if a.is_gone() or b.is_gone() or a.kind != b.kind:
		return
	var pos := (a.global_position + b.global_position) * 0.5
	var kind := a.kind
	a.vanish()
	b.vanish()
	sealed.emit(pos, kind)
	shockwave.call_deferred(pos, cfg.shock_radius, cfg.shock_impulse, cfg.shock_up)


## 以 pos 為中心把半徑內的妖怪掀飛。封印和大將倒下都用這個。
func shockwave(pos: Vector3, radius: float, impulse: float, up: float) -> void:
	for node in get_tree().get_nodes_in_group("yokai"):
		var y := node as Yokai
		if y == null or y.is_gone():
			continue
		var d := y.global_position - pos
		var dist := d.length()
		if dist > radius:
			continue
		var flat := Vector3(d.x, 0.0, d.z)
		if flat.length() < 0.01:
			flat = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
		var falloff := lerpf(1.0, 0.4, dist / radius)
		y.knock((flat.normalized() * impulse + Vector3.UP * up) * falloff)
