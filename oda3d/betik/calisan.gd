class_name Calisan
extends Node3D
## Bir çalışanın masası ve karakteri. Karakter, sunucudaki gerçek duruma göre davranır.

const RENK := {
	"bosta": Color("8aa5b0"), "sirada": Color("f2c14e"), "yonlendiriliyor": Color("4fd8eb"), "calisiyor": Color("4fd8eb"),
	"denetimde": Color("b69cff"), "onay": Color("f2c14e"), "bitti": Color("6fdc9a"), "hata": Color("ff7a70"),
}
const AD := {
	"bosta": "Boşta", "sirada": "Sırada", "yonlendiriliyor": "Yönlendiriyor", "calisiyor": "Çalışıyor",
	"denetimde": "Denetimde", "onay": "Onay bekliyor", "bitti": "Bitti", "hata": "Hata",
}
const HIZ := 2.2
const MASA_YANI := Vector3(-0.58, 0, 0.12)
const OTURMA := Vector3(0, 0.12, 0.0)

var bilgi := {}
var durum := ""
var denetci := false
var hologram := false
var rota: Array[Vector3] = []  ## Masanın yanından denetçinin masasına duraklar (dünya konumu)
var karakter: Node3D
var cikis := Vector3.ZERO  ## Masa sırasının arkasında, orta yola çıkılan nokta
var oda_z := 0.0
var molada := false

var _oynatici: AnimationPlayer
var _kollar: Kollar
var _dosya: MeshInstance3D
var _ekran_isik: OmniLight3D
var _ekran: StandardMaterial3D
var _uyari_isik: OmniLight3D
var _halkalar: Array[MeshInstance3D] = []
var _parcacik: GPUParticles3D
var _yol: Array[Vector3] = []  ## Şu an izlenen duraklar
var _mola_no := 0
var _bardak: MeshInstance3D
var _sira := 0  ## Rotada sıradaki durak
var _yon := 0  ## 1 denetçiye, -1 masaya, 0 duruyor
var _varinca := Callable()
var _yerinde := true  ## Kendi masasında mı
var _zaman := 0.0


func kur(b: Dictionary) -> void:
	bilgi = b
	denetci = b.get("denetci", false)
	hologram = b.get("yonlendirici", false)
	karakter = load("res://varlik/karakter/character-%s.glb" % _model_sec()).instantiate()
	add_child(karakter)
	_oynatici = karakter.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ["sit", "idle", "walk", "emote-yes", "emote-no"]:
		_oynatici.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_oynatici.playback_default_blend_time = 0.2
	_kollar = Kollar.new()
	karakter.find_children("*", "Skeleton3D", true, false)[0].add_child(_kollar)
	_dosya = _kutu(Vector3(0.2, 0.025, 0.26), Color("f4e3b2"))
	_dosya.position = Vector3(0, 0.27, 0.3)
	_dosya.visible = false
	karakter.add_child(_dosya)
	_bardak = MeshInstance3D.new()
	var bardak := CylinderMesh.new()
	bardak.top_radius = 0.04
	bardak.bottom_radius = 0.03
	bardak.height = 0.09
	_bardak.mesh = bardak
	_bardak.material_override = _mat(Color("f2f5f6"))
	_bardak.position = Vector3(0, 0.3, 0.27)
	_bardak.visible = false
	karakter.add_child(_bardak)
	if hologram:
		_hologram_kur()
	else:
		if float(b.get("renk", 0.0)) > 0.0:
			_renklendir(b.renk)
		_masa_kur()
		_masa_esyalari()
	durum_ayarla(b.get("durum", "bosta"))


func _model_sec() -> String:
	var secenek := ["male-a", "female-a", "male-c", "female-d", "male-d", "female-e", "male-f", "female-f", "male-b", "female-c"]
	var istenen: String = bilgi.get("karakter", "")
	if istenen and ResourceLoader.exists("res://varlik/karakter/character-%s.glb" % istenen):
		return istenen
	return secenek[absi(str(bilgi.id).hash()) % secenek.size()]


static func mobilya(ad: String) -> Node3D:
	## Kenney modellerinin başlangıç noktası köşededir; tabanın ortasına alınır.
	var dis := Node3D.new()
	var ic: Node3D = load("res://varlik/mobilya/%s.glb" % ad).instantiate()
	dis.add_child(ic)
	var kutu := AABB()
	for m: MeshInstance3D in ic.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var n: Node = m
		while n != dis:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b := t * m.get_aabb()
		kutu = b if kutu.size == Vector3.ZERO else kutu.merge(b)
	if ad == "desk" or ad.begins_with("bookcase"):
		for m: MeshInstance3D in ic.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				m.set_surface_override_material(i, ortak_mat(Color("8a5f42") if i == 0 else Color("a87854")))
	# Paketteki pembe kumaşlar kurumsal griye çevrilir.
	for m: MeshInstance3D in ic.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var eski := m.get_active_material(i) as BaseMaterial3D
			if eski and eski.albedo_color.r - eski.albedo_color.g > 0.1 and absf(eski.albedo_color.b - eski.albedo_color.g) < 0.09:
				m.set_surface_override_material(i, ortak_mat(Color("4a6272")))
	ic.position -= Vector3(kutu.get_center().x, kutu.position.y, kutu.get_center().z)
	return dis


func _koy(ad: String, yer: Vector3, aci := 0.0) -> Node3D:
	var m := mobilya(ad)
	add_child(m)
	m.position = yer
	m.rotation_degrees.y = aci
	return m


func _masa_kur() -> void:
	_koy("desk", Vector3(0, 0, 0.36), 180)
	_koy("chairDesk", Vector3(0, 0, -0.06), 180)
	_koy("computerScreen", Vector3(-0.17, 0.384, 0.42), 180).scale = Vector3.ONE * 0.85
	_koy("computerKeyboard", Vector3(0.0, 0.384, 0.27), 180)
	_koy("computerMouse", Vector3(0.19, 0.384, 0.27), 180)
	_koy("plantSmall%d" % (1 + absi(str(bilgi.id).hash()) % 2), Vector3(0.28, 0.384, 0.45))
	var panel := MeshInstance3D.new()
	panel.mesh = QuadMesh.new()
	(panel.mesh as QuadMesh).size = Vector2(0.29, 0.16)
	_ekran = StandardMaterial3D.new()
	_ekran.emission_enabled = true
	_ekran.albedo_color = Color.BLACK
	panel.material_override = _ekran
	panel.position = Vector3(-0.17, 0.545, 0.375)
	panel.rotation_degrees.y = 180
	add_child(panel)
	_ekran_isik = OmniLight3D.new()
	_ekran_isik.position = Vector3(-0.1, 0.55, 0.25)
	_ekran_isik.omni_range = 0.9
	add_child(_ekran_isik)
	_uyari_isik = OmniLight3D.new()
	_uyari_isik.position = Vector3(0, 1.1, 0.4)
	_uyari_isik.omni_range = 1.8
	add_child(_uyari_isik)


func _renklendir(kaydirma: float) -> void:
	## Aynı modeli kullanan iki kişi ayırt edilsin diye kıyafet ve saç rengi kayar. Paletin ten bölümü değişmez.
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
uniform sampler2D doku : source_color, filter_nearest;
uniform float kaydirma;
void fragment() {
	vec3 c = texture(doku, UV).rgb;
	bool ten = UV.y > 0.5 && UV.y < 0.75 && UV.x < 0.5;
	if (!ten) {
		float a = kaydirma * 6.28318;
		vec3 k = vec3(0.57735);
		vec3 d = clamp(c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a)), 0.0, 1.0);
		float g = dot(c, vec3(0.3, 0.59, 0.11));
		// Siyah ve gri saçlar renk almadığı için hafifçe açılır.
		c = max(max(c.r, c.g), c.b) - min(min(c.r, c.g), c.b) < 0.12 && g < 0.3 ? c + vec3(0.13, 0.07, 0.03) : d;
	}
	ALBEDO = c;
	ROUGHNESS = 0.8;
}
"""
	m.set_shader_parameter("doku", load("res://varlik/karakter/Textures/colormap.png"))
	m.set_shader_parameter("kaydirma", kaydirma)
	for x: MeshInstance3D in karakter.find_children("*", "MeshInstance3D", true, false):
		x.material_override = m


func _parca(mesh: Mesh, yer: Vector3, renk: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = yer
	m.material_override = ortak_mat(renk)
	add_child(m)
	return m


func _masa_kutusu(boyut: Vector3, yer: Vector3, renk: Color, aci := 0.0) -> void:
	var k := _kutu(boyut, renk)
	k.position = yer
	k.rotation_degrees.y = aci
	add_child(k)


func _masa_esyalari() -> void:
	## İsimlik ve kupa herkeste vardır; gerisi mesleğe göredir. Masa üstü y = 0.384.
	const UST := 0.384
	_masa_kutusu(Vector3(0.46, 0.1, 0.012), Vector3(0, 0.27, 0.562), Color("16303b"))
	var ad := Label3D.new()
	ad.text = bilgi.ad
	ad.font_size = 48
	ad.pixel_size = 0.0012
	ad.outline_size = 0
	ad.modulate = Color("d8f6fb")
	ad.position = Vector3(0, 0.27, 0.57)
	add_child(ad)
	var kupa := CylinderMesh.new()
	kupa.top_radius = 0.026
	kupa.bottom_radius = 0.022
	kupa.height = 0.06
	_parca(kupa, Vector3(0.3, UST + 0.03, 0.29), [Color("e0665c"), Color("f2c14e"), Color("6fdc9a"), Color("f2f5f6"), Color("b69cff")][absi(str(bilgi.id).hash()) % 5])
	var id: String = bilgi.id
	if id in ["yazilim", "hata", "web", "mobil", "oyun", "testci", "analiz"]:
		_koy("computerScreen", Vector3(0.17, UST, 0.46), 180).scale = Vector3.ONE * 0.75
	if id in ["ozet", "ilan", "teklif", "karar", "planlama", "veronica", "senaryo", "soru"]:
		for i in 4:
			_masa_kutusu(Vector3(0.13, 0.008, 0.17), Vector3(0.13, UST + 0.005 + i * 0.009, 0.43), Color("eef3f4"), i * 7.0 - 9.0)
	if id in ["ders", "hikaye", "sunum", "matematik"]:
		for i in 3:
			_masa_kutusu(Vector3(0.17, 0.03, 0.12), Vector3(0.12, UST + 0.016 + i * 0.031, 0.44), [Color("b13e63"), Color("3e6fb1"), Color("d8a13a")][i], i * 11.0)
	if id in ["matematik", "soru", "teklif", "karar"]:
		_masa_kutusu(Vector3(0.07, 0.014, 0.11), Vector3(-0.27, UST + 0.008, 0.27), Color("2b3a42"), 12.0)
		_masa_kutusu(Vector3(0.055, 0.004, 0.025), Vector3(-0.262, UST + 0.017, 0.235), Color("a9d8b8"), 12.0)
	if id in ["tasarim", "web", "tanitim", "yayin"]:
		_masa_kutusu(Vector3(0.2, 0.012, 0.14), Vector3(-0.25, UST + 0.007, 0.25), Color("1b242a"), -8.0)
		_masa_kutusu(Vector3(0.17, 0.004, 0.11), Vector3(-0.25, UST + 0.015, 0.25), Color("4fd8eb"), -8.0)
	if id in ["shorts", "senaryo", "oyun", "yazilim"]:
		var halka := TorusMesh.new()
		halka.inner_radius = 0.05
		halka.outer_radius = 0.066
		_parca(halka, Vector3(-0.29, UST + 0.012, 0.25), Color("1b242a"))
	if id in ["shorts", "musteri", "mobil"]:
		_masa_kutusu(Vector3(0.05, 0.008, 0.1), Vector3(0.12, UST + 0.005, 0.38), Color("0b0f12"), 20.0)
	if id in ["shorts", "senaryo", "yayin"]:
		var kol := CylinderMesh.new()
		kol.top_radius = 0.006
		kol.bottom_radius = 0.006
		kol.height = 0.18
		_parca(kol, Vector3(0.1, UST + 0.09, 0.5), Color("2b3a42"))
		var bas := SphereMesh.new()
		bas.radius = 0.028
		bas.height = 0.07
		_parca(bas, Vector3(0.1, UST + 0.2, 0.48), Color("9fb2ba"))


func _hologram_kur() -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode unshaded;
uniform sampler2D doku : source_color;
varying vec3 dunya;
void vertex() { dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float kenar = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float tarama = 0.9 + 0.1 * sin(dunya.y * 90.0 - TIME * 5.0);
	float yuz = dot(texture(doku, UV).rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = vec3(0.1, 0.62, 0.8) * (0.08 + 1.5 * yuz * yuz + 0.8 * kenar) * tarama;
}
"""
	m.set_shader_parameter("doku", load("res://varlik/karakter/Textures/colormap.png"))
	for x: MeshInstance3D in karakter.find_children("*", "MeshInstance3D", true, false):
		x.material_override = m
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	karakter.scale = Vector3.ONE * 1.35
	karakter.position.y = 0.2
	var taban := MeshInstance3D.new()
	var s := CylinderMesh.new()
	s.top_radius = 0.42
	s.bottom_radius = 0.5
	s.height = 0.1
	taban.mesh = s
	taban.position.y = 0.05
	taban.material_override = _mat(Color("16303b"))
	add_child(taban)
	for i in 3:
		var h := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.4 + i * 0.09
		t.outer_radius = t.inner_radius + 0.012
		h.mesh = t
		h.position.y = 0.13 + i * 0.32
		h.material_override = _mat(Color("4fd8eb"), 1.6)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(h)
		_halkalar.append(h)
	_parcacik = GPUParticles3D.new()
	_parcacik.amount = 90
	_parcacik.lifetime = 2.5
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.48
	p.emission_ring_inner_radius = 0.3
	p.emission_ring_height = 0.05
	p.direction = Vector3.UP
	p.spread = 4.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.55
	_parcacik.process_material = p
	var nokta := SphereMesh.new()
	nokta.radius = 0.007
	nokta.height = 0.014
	nokta.radial_segments = 6
	nokta.rings = 3
	nokta.material = _mat(Color("8eeaff"), 2.5)
	_parcacik.draw_pass_1 = nokta
	_parcacik.position.y = 0.12
	add_child(_parcacik)
	var isik := OmniLight3D.new()
	isik.light_color = Color("4fd8eb")
	isik.light_energy = 1.2
	isik.omni_range = 2.4
	isik.position.y = 0.9
	add_child(isik)
	_ekran_isik = isik


static func _mat(renk: Color, parlama := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = renk
	m.roughness = 0.7
	if parlama > 0.0:
		m.emission_enabled = true
		m.emission = renk
		m.emission_energy_multiplier = parlama
	return m


static var _ortak := {}
static func ortak_mat(renk: Color) -> StandardMaterial3D:
	## Değiştirilmeyecek yüzeyler aynı malzemeyi paylaşır; ekran kartı bunları birlikte çizer.
	if not _ortak.has(renk):
		_ortak[renk] = _mat(renk)
	return _ortak[renk]


static var _kup: BoxMesh
static func kup() -> BoxMesh:
	if _kup == null:
		_kup = BoxMesh.new()
	return _kup


static func _kutu(boyut: Vector3, renk: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = kup()
	m.scale = boyut
	m.material_override = ortak_mat(renk)
	return m


func bas_konumu() -> Vector3:
	return karakter.global_position + Vector3.UP * (1.12 if hologram else 0.86)


func yuruyor() -> bool:
	return _yon != 0


func durum_ayarla(yeni: String) -> void:
	if yeni == durum:
		return
	durum = yeni
	if hologram:
		_kollar.mod = Kollar.Mod.YONLENDIR if yeni == "yonlendiriliyor" else Kollar.Mod.YOK
		_oyna("idle")
		return
	if yeni == "denetimde" and not denetci:
		if molada:
			_masaya_git(func() -> void: _git(1, _bekle_denetcide))
		else:
			_git(1, _bekle_denetcide)
	elif yeni in ["bosta", "calisiyor", "denetimde"]:
		_masaya_git(_otur)
	elif not _yerinde:
		_masaya_git(_ayaga_kalk)
	else:
		_ayaga_kalk()


func molaya_uygun() -> bool:
	return not hologram and not molada and _yerinde and _yon == 0 and durum == "bosta"


func mola(yol: Array[Vector3], sure: float, aci := PI, bardak := true) -> void:
	molada = true
	_mola_no += 1
	var no := _mola_no
	_yerinde = false
	_yol = yol
	karakter.global_position = _yol[0]
	_sira = 1
	_yon = 1
	_varinca = func() -> void:
		_oyna("idle")
		karakter.global_rotation.y = aci
		_kollar.mod = Kollar.Mod.TASI if bardak else Kollar.Mod.YOK
		_bardak.visible = bardak
		await get_tree().create_timer(sure).timeout
		if molada and no == _mola_no and _yon == 0:
			_masaya_git(_otur)
	_oyna("walk")


func _oyna(ad: String) -> void:
	if _oynatici.current_animation != ad:
		_oynatici.play(ad)


func _otur() -> void:
	karakter.position = OTURMA
	karakter.rotation = Vector3.ZERO
	_oyna("sit")
	_kollar.mod = Kollar.Mod.YAZ if durum in ["calisiyor", "denetimde"] else Kollar.Mod.YOK


func _ayaga_kalk() -> void:
	karakter.position = MASA_YANI
	karakter.rotation = Vector3.ZERO
	_kollar.mod = Kollar.Mod.KALDIR if durum == "onay" else Kollar.Mod.YOK
	_oyna({"hata": "emote-no", "bitti": "emote-yes"}.get(durum, "idle"))
	if durum == "bitti":
		await get_tree().create_timer(4.0).timeout
		if durum == "bitti" and _yerinde:
			_otur()


func _bekle_denetcide() -> void:
	karakter.global_rotation.y = PI
	_oyna("idle")


func _masaya_git(sonra: Callable) -> void:
	if _yerinde:
		sonra.call()
	else:
		_git(-1, func() -> void:
			_yerinde = true
			molada = false
			_bardak.visible = false
			sonra.call())


func _git(yon: int, sonra: Callable) -> void:
	## Yolda karar değişirse aynı duraklardan geri dönülür; böylece duvardan geçilmez.
	if rota.is_empty():
		return
	if _yerinde:
		_yol = rota
		_yerinde = false
		karakter.global_position = _yol[0]
		_sira = 1
	elif _yon != yon:
		_sira = clampi(_sira + yon, 0, _yol.size() - 1)
	_yon = yon
	_varinca = sonra
	_dosya.visible = yon > 0
	_kollar.mod = Kollar.Mod.TASI if yon > 0 else Kollar.Mod.YOK
	_oyna("walk")


func _process(delta: float) -> void:
	_zaman += delta
	if hologram:
		var hizli := durum == "yonlendiriliyor"
		karakter.position.y = 0.2 + 0.03 * sin(_zaman * 1.6)
		for i in _halkalar.size():
			_halkalar[i].rotation = Vector3(0.12 * sin(_zaman * (3.0 if hizli else 0.8) + i), 0, 0.12 * cos(_zaman * (3.0 if hizli else 0.8) + i))
			_halkalar[i].scale = Vector3.ONE * (1.0 + (0.12 if hizli else 0.03) * sin(_zaman * (7.0 if hizli else 1.5) + i * 2.0))
		_parcacik.speed_scale = 3.0 if hizli else 1.0
		_ekran_isik.light_energy = 2.6 if hizli else 1.2
		return
	if _yon != 0:
		var hedef := _yol[_sira]
		var fark := hedef - karakter.global_position
		fark.y = 0.0
		if fark.length() <= HIZ * delta:
			karakter.global_position = hedef
			if (_sira == _yol.size() - 1) if _yon > 0 else (_sira == 0):
				_yon = 0
				_varinca.call()
			else:
				_sira += _yon
		else:
			karakter.global_position += fark.normalized() * HIZ * delta
			karakter.global_rotation.y = lerp_angle(karakter.global_rotation.y, atan2(fark.x, fark.z), minf(1.0, delta * 12.0))
	var renk: Color = RENK.get(durum, RENK.bosta)
	var calisiyor := _yerinde and durum in ["calisiyor", "denetimde"]
	_ekran.emission = renk if calisiyor else Color("23424e")
	_ekran.emission_energy_multiplier = 1.6 + 0.3 * sin(_zaman * 9.0) if calisiyor else 0.6
	_ekran_isik.light_color = renk
	_ekran_isik.light_energy = 0.45 if calisiyor else 0.0
	_uyari_isik.light_color = renk
	_uyari_isik.light_energy = (1.6 + 1.4 * sin(_zaman * 6.0)) if durum == "hata" else (0.9 if durum in ["onay", "bitti"] else 0.0)
	if durum != "onay" and _kollar.mod == Kollar.Mod.KALDIR:
		_kollar.mod = Kollar.Mod.YOK
	if durum in ["onay", "hata", "sirada"] or not _yerinde:
		return
	# Boştayken arada etrafa bakınır.
	karakter.rotation.y = 0.18 * sin(_zaman * 0.5 + float(str(bilgi.id).hash() % 7)) if durum == "bosta" else 0.0


func _exit_tree() -> void:
	_varinca = Callable()
