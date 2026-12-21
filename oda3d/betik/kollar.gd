class_name Kollar
extends SkeletonModifier3D
## Hazır animasyonun üstüne kol pozu ekler: yazma, taşıma, el kaldırma.

enum Mod { YOK, YAZ, TASI, KALDIR, YONLENDIR }

var mod := Mod.YOK
var _agirlik := 0.0
var _zaman := 0.0
var _son := Mod.YOK


func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	if s == null:
		return
	_zaman += delta
	if mod != Mod.YOK:
		_son = mod
	_agirlik = move_toward(_agirlik, 0.0 if mod == Mod.YOK else 1.0, delta * 5.0)
	if _agirlik <= 0.0:
		return
	for yan: float in [1.0, -1.0]:
		var kemik := s.find_bone("arm-left" if yan > 0.0 else "arm-right")
		var yon := _yon(yan)
		if kemik < 0 or yon == Vector3.ZERO:
			continue
		var poz := s.get_bone_global_pose(kemik)
		# Dinlenme pozunda kollar yana açıktır; o yönden istenen yöne çevrilir.
		var hedef := Quaternion(Vector3.RIGHT * yan, yon.normalized())
		poz.basis = Basis(poz.basis.get_rotation_quaternion().slerp(hedef, _agirlik))
		s.set_bone_global_pose(kemik, poz)


func _yon(yan: float) -> Vector3:
	match _son:
		Mod.YAZ:
			return Vector3(-0.2 * yan, -0.3 + 0.12 * sin(_zaman * 17.0 + yan * 1.6), 1.0)
		Mod.TASI:
			return Vector3(-0.12 * yan, -0.1, 1.0)
		Mod.KALDIR:
			return Vector3(-0.85 + 0.3 * sin(_zaman * 6.0), 1.0, 0.35) if yan < 0.0 else Vector3.ZERO
		Mod.YONLENDIR:
			return Vector3(0.9 * yan, 0.35 + 0.25 * sin(_zaman * 4.0 + yan), 0.5)
	return Vector3.ZERO
