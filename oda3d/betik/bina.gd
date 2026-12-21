class_name Bina
extends Node3D
## Şirket katı: ortak alanlar (toplantı, lobi, kafe, sunucu odası), departman eşyaları, cephe ve şehir.
## Panolar, saat, sunucu ışıkları ve "YAYINDA" tabelası sunucudaki gerçek duruma göre değişir.

const CEPHE := 1.75
const CAM_BOY := 0.95
const VURGU := Color("4fd8eb")
const METAL := Color("2b3a42")
const AHSAP := Color("8a5f42")
const DIP := -15.0

const ZEMIN_KOD := """
shader_type spatial;
uniform vec3 renk : source_color;
uniform vec2 karo;
uniform float derz;
varying vec3 d;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float satir = floor(d.z / karo.y);
	vec2 u = vec2(d.x / karo.x + (karo.x > karo.y * 2.0 ? h(vec2(satir, 3.0)) : 0.0), d.z / karo.y);
	vec2 f = fract(u);
	vec2 en = fwidth(vec2(d.x, d.z) / karo) * 0.7 + vec2(0.012) / karo;
	float c = min(smoothstep(0.0, en.x, min(f.x, 1.0 - f.x)), smoothstep(0.0, en.y, min(f.y, 1.0 - f.y)));
	ALBEDO = renk * (0.9 + 0.2 * h(floor(u))) * mix(derz, 1.0, c);
	ROUGHNESS = 0.55;
}
"""
const RAF_KOD := """
shader_type spatial;
uniform float hiz = 0.5;
varying vec3 d;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
void vertex() { d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = vec2(d.x * 22.0, d.y * 16.0);
	vec2 k = floor(u);
	vec2 f = fract(u) - 0.5;
	float r = h(k);
	float yan = step(0.45, r) * step(0.35, fract(r * 7.0 + TIME * hiz * (0.4 + r)));
	float nokta = smoothstep(0.32, 0.2, max(abs(f.x), abs(f.y) * 1.3));
	vec3 c = r > 0.93 ? vec3(1.0, 0.7, 0.25) : (r > 0.7 ? vec3(0.35, 1.0, 0.6) : vec3(0.25, 0.8, 1.0));
	ALBEDO = vec3(0.02, 0.035, 0.045) * (0.7 + 0.6 * step(0.12, fract(u.y / 3.0)));
	EMISSION = c * yan * nokta * 1.8;
	ROUGHNESS = 0.4;
}
"""
const OYUN_KOD := """
shader_type spatial;
render_mode unshaded;
void fragment() {
	vec2 u = floor(UV * vec2(32.0, 18.0)) / vec2(32.0, 18.0);
	float t = TIME * 0.25;
	vec3 c = mix(vec3(0.12, 0.2, 0.45), vec3(0.85, 0.45, 0.5), u.y);
	float tepe = 0.62 + 0.1 * sin((u.x + t) * 9.0) + 0.05 * sin((u.x + t) * 23.0);
	if (u.y > tepe) { c = vec3(0.12, 0.42, 0.3); }
	float oy = 0.45 - 0.16 * abs(sin(TIME * 2.2));
	if (abs(u.x - 0.3) < 0.05 && abs(u.y - oy) < 0.08) { c = vec3(1.0, 0.85, 0.35); }
	ALBEDO = c;
}
"""
const SEHIR_KOD := """
shader_type spatial;
uniform float gece = 1.0;
varying vec3 d;
varying vec3 n;
varying float tohum;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tohum = h(MODEL_MATRIX[3].xz);
}
void fragment() {
	float yan = abs(n.x) > 0.5 ? d.z : d.x;
	vec2 u = vec2(yan / 0.42, d.y / 0.5);
	vec2 k = floor(u);
	vec2 f = fract(u);
	float pencere = step(abs(n.y), 0.5) * step(0.2, f.x) * step(f.x, 0.8) * step(0.25, f.y) * step(f.y, 0.75);
	float r = h(k + tohum * 91.0);
	vec3 taban = mix(vec3(0.3, 0.38, 0.43), vec3(0.012, 0.024, 0.034), gece) * (0.75 + 0.5 * tohum);
	ALBEDO = mix(taban, mix(vec3(0.2, 0.31, 0.38), vec3(0.008, 0.016, 0.022), gece), pencere);
	EMISSION = pencere * gece * step(0.8, r) * mix(vec3(1.0, 0.68, 0.34), vec3(0.4, 0.75, 1.0), step(0.95, r)) * 0.22;
	ROUGHNESS = 0.8;
}
"""

const YOL_KOD := """
shader_type spatial;
uniform float gece = 1.0;
varying vec3 d;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 serit(float yan, float boy, float yol) {
	float m = fract((yan + 46.0) / 4.0) * 4.0 - 2.0;
	float yon = m > 0.0 ? 1.0 : -1.0;
	float s = smoothstep(0.12, 0.05, abs(abs(m) - 0.22));
	float u = (boy + yon * TIME * 1.6) / 1.3 + h(vec2(yol, yon)) * 9.0;
	float araba = step(0.55, h(vec2(floor(u), yol * 3.0 + yon))) * smoothstep(0.16, 0.08, abs(fract(u) - 0.5));
	return (yon > 0.0 ? vec3(1.0, 0.85, 0.6) : vec3(1.0, 0.16, 0.1)) * s * araba;
}
void vertex() { d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	ALBEDO = mix(vec3(0.24, 0.29, 0.32), vec3(0.015, 0.022, 0.028), gece);
	vec3 a = serit(d.x + 2.0, d.z, floor((d.x + 48.0) / 4.0)) + serit(d.z + 8.0, d.x, 40.0 + floor((d.z + 54.0) / 4.0));
	EMISSION = a * mix(0.25, 1.6, gece);
	ROUGHNESS = 0.9;
}
"""
const IKAZ_KOD := """
shader_type spatial;
render_mode unshaded;
void vertex() { COLOR.r = fract(MODEL_MATRIX[3].x * 0.37); }
void fragment() {
	ALBEDO = vec3(1.0, 0.08, 0.05) * (0.12 + 1.3 * smoothstep(0.75, 1.0, sin((TIME * 0.6 + COLOR.r) * 6.28318)));
}
"""

static var _golgeler := {}

var alanlar := []  ## [ad, merkez, genişlik]; kamera görünümleri
var mola_yerleri := []  ## [konum, bakış açısı, bardak var mı]

var _matlar := {}
var _silindirler := {}
var _pano: Label3D
var _toplanti_pano: Label3D
var _saat: Label3D
var _raf_isik: ShaderMaterial
var _yayin: StandardMaterial3D
var _sehir: ShaderMaterial
var _yol: ShaderMaterial
var _isiklar: Array[OmniLight3D] = []


# ---------- Yardımcılar ----------
func mat(renk: Color, parlama := 0.0, puruz := 0.7) -> StandardMaterial3D:
	var k := "%s/%s/%s" % [renk.to_html(), parlama, puruz]
	if not _matlar.has(k):
		var m := Calisan._mat(renk, parlama)
		m.roughness = puruz
		if renk.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_matlar[k] = m
	return _matlar[k]


static func _golge_mat(ad: String, kod: String) -> ShaderMaterial:
	if not _golgeler.has(ad):
		var s := Shader.new()
		s.code = kod
		_golgeler[ad] = s
	var m := ShaderMaterial.new()
	m.shader = _golgeler[ad]
	return m


func blok(boyut: Vector3, yer: Vector3, m: Material, ust: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = Calisan.kup()  # Tek küp ölçeklenir; aynı malzemeli parçalar toplu çizilir.
	n.scale = boyut
	n.material_override = m
	n.position = yer
	ust.add_child(n)
	return n


func silindir(r: float, boy: float, yer: Vector3, m: Material, ust: Node3D = self, ust_r := -1.0) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var k := Vector3(r, r if ust_r < 0.0 else ust_r, boy)
	if not _silindirler.has(k):
		var c := CylinderMesh.new()
		c.bottom_radius = k.x
		c.top_radius = k.y
		c.height = boy
		c.radial_segments = 20
		_silindirler[k] = c
	n.mesh = _silindirler[k]
	n.material_override = m
	n.position = yer
	ust.add_child(n)
	return n


func esya(ad: String, yer: Vector3, aci := 0.0, olcek := 1.0) -> void:
	var n := Calisan.mobilya(ad)
	n.position = yer
	n.rotation_degrees.y = aci
	n.scale = Vector3.ONE * olcek
	add_child(n)


func yazi(metin: String, yer: Vector3, boy: float, renk := Color("bfeff7"), ust: Node3D = self, yerde := false) -> Label3D:
	var l := Label3D.new()
	l.text = metin
	l.font_size = 72
	l.pixel_size = boy / 72.0
	l.modulate = renk
	l.outline_size = 0
	l.position = yer
	if yerde:
		l.rotation_degrees.x = -90
	ust.add_child(l)
	return l


func grup(yer: Vector3, aci := 0.0) -> Node3D:
	var g := Node3D.new()
	g.position = yer
	g.rotation_degrees.y = aci
	add_child(g)
	return g


func zemin(boyut: Vector2, yer: Vector3, renk: Color, karo: Vector2, derz := 0.6) -> void:
	## Karo, parke ya da halı deseni dünya konumundan hesaplanır; doku dosyası gerekmez.
	var m := _golge_mat("zemin", ZEMIN_KOD)
	m.set_shader_parameter("renk", renk)
	m.set_shader_parameter("karo", karo)
	m.set_shader_parameter("derz", derz)
	blok(Vector3(boyut.x, 0.012, boyut.y), yer, m)


func isik(yer: Vector3, renk: Color, guc: float, erim: float) -> void:
	var o := OmniLight3D.new()
	o.position = yer
	o.light_color = renk
	o.omni_range = erim
	o.set_meta("guc", guc)
	add_child(o)
	_isiklar.append(o)


func cam_duvar(a: Vector3, b: Vector3, boy: float) -> void:
	var orta := (a + b) / 2.0
	var boyut := Vector3(maxf(absf(b.x - a.x), 0.03), boy, maxf(absf(b.z - a.z), 0.03))
	blok(boyut, orta + Vector3.UP * boy / 2.0, mat(Color(0.45, 0.85, 0.95, 0.12), 0.0, 0.1)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blok(Vector3(boyut.x + 0.005, 0.014, boyut.z + 0.005), orta + Vector3.UP * boy, mat(Color("7fb9c6"), 0.35))
	for p: Vector3 in [a, b]:
		blok(Vector3(0.045, boy, 0.045), p + Vector3.UP * boy / 2.0, mat(METAL))


# ---------- Ortak alanlar ----------
func ortak_kur(sol: float, sag: float, on_z: float, arka_z: float) -> void:
	var en := sag - sol
	var z := (on_z + arka_z) / 2.0
	var x := sol
	for a: Array in [["Toplantı Salonu", 0.28, _toplanti], ["Lobi", 0.27, _lobi], ["Kafe", 0.26, _kafe], ["Sunucu Odası", 0.19, _sunucu]]:
		var w: float = en * a[1]
		var o := x + w / 2.0
		(a[2] as Callable).call(o, w, z, on_z - arka_z)
		yazi(a[0], Vector3(o, 0.022, on_z - 0.17), 0.2, Color("d4f4fa"), self, true)
		alanlar.append([a[0], Vector3(o, 0.65, z), w + 1.2])
		x += w
		if x < sag - 0.1:
			cam_duvar(Vector3(x, 0, arka_z), Vector3(x, 0, on_z), CAM_BOY)
	_cephe(sol, sag, arka_z, sol + en * 0.28, sol + en * 0.55)


func _cephe(sol: float, sag: float, z: float, lobi_sol: float, lobi_sag: float) -> void:
	var n := roundi((sag - sol) / 1.05)
	var adim := (sag - sol) / n
	var ox := (sol + sag) / 2.0
	for i in n + 1:
		blok(Vector3(0.07, CEPHE, 0.1), Vector3(sol + i * adim, CEPHE / 2.0, z), mat(METAL))
	blok(Vector3(sag - sol, 0.24, 0.12), Vector3(ox, 0.12, z), mat(Color("20424f")))
	blok(Vector3(sag - sol, 0.03, 0.06), Vector3(ox, 1.1, z), mat(METAL))
	blok(Vector3(sag - sol + 0.1, 0.09, 0.16), Vector3(ox, CEPHE, z), mat(METAL))
	blok(Vector3(sag - sol, 0.02, 0.02), Vector3(ox, CEPHE - 0.05, z + 0.09), mat(VURGU, 1.3))
	blok(Vector3(sag - sol, CEPHE, 0.02), Vector3(ox, CEPHE / 2.0, z), mat(Color(0.4, 0.75, 0.9, 0.1), 0.0, 0.05)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lobinin arkası dolu duvardır: asansörler, tabela, pano.
	var o := (lobi_sol + lobi_sag) / 2.0
	var w := lobi_sag - lobi_sol
	var boy := CEPHE + 0.25
	blok(Vector3(w, boy, 0.1), Vector3(o, boy / 2.0, z + 0.1), mat(Color("1a3541")))
	for i in int(w / 0.16):
		blok(Vector3(0.05, boy - 0.05, 0.03), Vector3(lobi_sol + 0.1 + i * 0.16, boy / 2.0, z + 0.16), mat(Color("274b58")))
	blok(Vector3(w, 0.025, 0.05), Vector3(o, boy, z + 0.15), mat(VURGU, 1.6))
	yazi("JARVIS OFİS", Vector3(o, 1.66, z + 0.2), 0.34, Color("d8fbff"))
	for s: float in [-1.0, 1.0]:
		var ax := o + s * w * 0.35
		blok(Vector3(0.86, 1.24, 0.06), Vector3(ax, 0.62, z + 0.19), mat(METAL, 0.0, 0.4))
		for k: float in [-0.18, 0.18]:
			blok(Vector3(0.345, 1.08, 0.03), Vector3(ax + k, 0.55, z + 0.225), mat(Color("9fb2ba"), 0.0, 0.25))
		yazi("▲ 13", Vector3(ax, 1.165, z + 0.23), 0.1, Color("ffcf70"))
	blok(Vector3(w * 0.38, 0.76, 0.05), Vector3(o, 1.0, z + 0.2), mat(Color("07131a"), 0.0, 0.3))
	_pano = yazi("", Vector3(o, 0.93, z + 0.235), 0.105, Color("a9ecf7"))
	_saat = yazi("", Vector3(o, 1.28, z + 0.235), 0.12, Color("ffcf70"))


func _toplanti(o: float, w: float, z: float, derin: float) -> void:
	zemin(Vector2(w, derin), Vector3(o, 0.002, z), Color("3c4f63"), Vector2(0.5, 0.5), 0.86)
	var on := z + derin / 2.0
	cam_duvar(Vector3(o - w / 2.0, 0, on), Vector3(o + w / 2.0 - 1.3, 0, on), CAM_BOY)
	cam_duvar(Vector3(o + w / 2.0 - 0.4, 0, on), Vector3(o + w / 2.0, 0, on), CAM_BOY)
	var uzun := w - 2.0
	blok(Vector3(uzun, 0.05, 0.9), Vector3(o, 0.4, z + 0.1), mat(AHSAP, 0.0, 0.4))
	blok(Vector3(uzun - 0.5, 0.012, 0.05), Vector3(o, 0.43, z + 0.1), mat(VURGU, 0.8))
	for s: float in [-1.0, 1.0]:
		blok(Vector3(0.12, 0.38, 0.6), Vector3(o + s * (uzun / 2.0 - 0.4), 0.19, z + 0.1), mat(METAL))
		esya("chairDesk", Vector3(o + s * (uzun / 2.0 + 0.3), 0, z + 0.1), 90.0 * s)
	var n := int(uzun / 0.55)
	for i in n:
		var x := o - uzun / 2.0 + (i + 0.5) * uzun / n
		esya("chairDesk", Vector3(x, 0, z + 0.8), 0)
		esya("chairDesk", Vector3(x, 0, z - 0.6), 180)
		if i % 2 == 0:
			esya("laptop", Vector3(x, 0.425, z - 0.15), 180, 0.85)
		else:
			blok(Vector3(0.17, 0.008, 0.23), Vector3(x, 0.43, z + 0.35), mat(Color("e8eef0")))
			silindir(0.03, 0.07, Vector3(x + 0.16, 0.46, z + 0.33), mat(Color("e8eef0")))
	# Sunum ekranı gerçek görev özetini gösterir.
	var e := Vector3(o, 0, z - derin / 2.0 + 0.32)
	blok(Vector3(1.9, 0.92, 0.05), e + Vector3.UP * 0.98, mat(Color("0a1419"), 0.0, 0.3))
	blok(Vector3(1.82, 0.84, 0.01), e + Vector3(0, 0.98, 0.03), mat(Color("0d3340"), 0.5))
	for s: float in [-0.5, 0.5]:
		blok(Vector3(0.05, 0.55, 0.05), e + Vector3(s, 0.27, 0), mat(METAL))
	for i in 3:
		_sarkit(Vector3(o + (i - 1) * uzun * 0.3, 1.3, z + 0.1), Color("ffe2b8"))
	_toplanti_pano = yazi("", e + Vector3(0, 0.98, 0.045), 0.1)
	for s: float in [-1.0, 1.0]:
		esya("pottedPlant", Vector3(o + s * (w / 2.0 - 0.35), 0, z - derin / 2.0 + 0.4), 45.0 * s, 1.3)
	esya("sideTableDrawers", Vector3(o - w / 2.0 + 0.25, 0, z + 0.9), 90)
	isik(Vector3(o, 1.7, z), Color("ffe2b8"), 1.0, 3.4)


func _lobi(o: float, w: float, z: float, derin: float) -> void:
	zemin(Vector2(w, derin), Vector3(o, 0.002, z), Color("7d8d94"), Vector2(0.6, 0.6), 0.75)
	# Resepsiyon
	var r := Vector3(o, 0, z - 0.35)
	blok(Vector3(1.7, 0.46, 0.3), r + Vector3(0, 0.23, 0.15), mat(Color("e4eaec"), 0.0, 0.35))
	blok(Vector3(1.8, 0.04, 0.42), r + Vector3(0, 0.48, 0.15), mat(AHSAP, 0.0, 0.35))
	blok(Vector3(1.6, 0.03, 0.01), r + Vector3(0, 0.08, 0.305), mat(VURGU, 1.5))
	for s: float in [-1.0, 1.0]:
		blok(Vector3(0.3, 0.4, 0.6), r + Vector3(s * 0.75, 0.2, -0.25), mat(Color("cfd8db"), 0.0, 0.4))
	yazi("RESEPSİYON", r + Vector3(0, 0.27, 0.305), 0.13, Color("1c6f80"))
	esya("laptop", r + Vector3(-0.35, 0.5, 0.15), 180)
	esya("plantSmall3", r + Vector3(0.6, 0.5, 0.15), 0, 1.4)
	esya("chairDesk", r + Vector3(0, 0, -0.35), 180)
	# Bekleme köşesi
	var k := z + 0.8
	var sag := o + w / 2.0
	esya("rugRound", Vector3(sag - 1.05, 0.012, k), 0, 1.7)
	esya("loungeDesignSofa", Vector3(sag - 0.3, 0, k), -90)
	esya("tableCoffeeGlass", Vector3(sag - 1.0, 0, k), 90)
	esya("books", Vector3(sag - 1.0, 0.235, k), 30)
	esya("loungeSofa", Vector3(o - w / 2.0 + 0.35, 0, k), 90)
	esya("coatRackStanding", Vector3(o - w / 2.0 + 0.3, 0, k - 0.95))
	for s: float in [-1.0, 1.0]:
		esya("pottedPlant", Vector3(o + s * w * 0.17, 0, z - derin / 2.0 + 0.42), 0, 1.0)
	isik(Vector3(o, 1.8, z + 0.3), Color("fff1d6"), 1.2, 3.6)


func _kafe(o: float, w: float, z: float, derin: float) -> void:
	zemin(Vector2(w, derin), Vector3(o, 0.002, z), Color("8d6a4c"), Vector2(1.1, 0.16), 0.72)
	var arka := z - derin / 2.0 + 0.33
	var x := o - w / 2.0 + 0.4
	esya("kitchenFridgeLarge", Vector3(x, 0, arka + 0.02))
	x += 0.52
	var i := 0
	while x + 0.25 < o + w / 2.0:
		esya(["kitchenCabinet", "kitchenCabinetDrawer", "kitchenSink"][i % 3], Vector3(x, 0, arka))
		if i == 0:
			esya("kitchenCoffeeMachine", Vector3(x, 0.45, arka))
		elif i == 1:
			esya("kitchenMicrowave", Vector3(x, 0.45, arka))
		elif i == 3:
			esya("toaster", Vector3(x, 0.45, arka))
		elif i > 3 and i % 3 != 2:
			esya("plantSmall1", Vector3(x, 0.45, arka), 0, 1.4)
		x += 0.43
		i += 1
	# Bar ve tabureler
	var bz := z - 0.35
	for j in 4:
		var bx := o - 0.65 + (j - 1.5) * 0.43
		esya("kitchenBar", Vector3(bx, 0, bz))
		if j % 2 == 0:
			esya("stoolBar", Vector3(bx + 0.2, 0, bz + 0.33), 180)
	silindir(0.03, 0.07, Vector3(o - 0.9, 0.455, bz), mat(Color("f2f5f6")))
	silindir(0.09, 0.03, Vector3(o - 0.4, 0.435, bz), mat(Color("f2c14e")))
	# Yuvarlak masalar
	for m: Vector3 in [Vector3(o + w / 2.0 - 0.75, 0, z - 0.1), Vector3(o + w / 2.0 - 1.0, 0, z + 1.0), Vector3(o - w / 2.0 + 0.95, 0, z + 0.9)]:
		esya("tableRound", m, 0, 0.85)
		silindir(0.03, 0.07, m + Vector3(0.12, 0.35, 0.05), mat(Color("f2f5f6")))
		for aci: float in [45.0, 225.0]:
			var y := Vector3(sin(deg_to_rad(aci)), 0, cos(deg_to_rad(aci)))
			esya("chairModernCushion", m + y * 0.46, aci)
	esya("trashcan", Vector3(o - w / 2.0 + 0.22, 0, z + 0.1))
	mola_yerleri.append_array([[Vector3(o - 0.05, 0, z + 0.95), PI, true], [Vector3(o + 0.4, 0, z + 0.4), PI * 1.2, true], [Vector3(o - 0.3, 0, z + 0.4), PI * 0.8, true]])
	for l in 3:
		_sarkit(Vector3(o - 1.1 + l * 0.45, 1.25, bz), Color("ffcf96"))
	isik(Vector3(o, 1.7, z), Color("ffcf96"), 1.3, 3.4)


func _sunucu(o: float, w: float, z: float, derin: float) -> void:
	zemin(Vector2(w, derin), Vector3(o, 0.002, z), Color("26343c"), Vector2(0.4, 0.4), 0.5)
	var on := z + derin / 2.0
	cam_duvar(Vector3(o - w / 2.0, 0, on), Vector3(o - 0.45, 0, on), CAM_BOY)
	cam_duvar(Vector3(o + 0.45, 0, on), Vector3(o + w / 2.0, 0, on), CAM_BOY)
	_raf_isik = _golge_mat("raf", RAF_KOD)
	var n := int((w - 0.4) / 0.52)
	for sira in 2:
		for i in n:
			_raf(Vector3(o + (i - (n - 1) / 2.0) * 0.52, 0, z - derin / 2.0 + 0.5 + sira * 1.25), Vector3(0.48, 1.25 - sira * 0.2, 0.5))
	for s: float in [-1.0, 1.0]:
		blok(Vector3(0.02, 0.008, derin - 0.4), Vector3(o + s * (w / 2.0 - 0.15), 0.014, z), mat(VURGU, 1.4))
	esya("cardboardBoxClosed", Vector3(o - w / 2.0 + 0.3, 0, on - 0.45), 15)
	isik(Vector3(o, 1.4, z), Color("4fb4ff"), 1.3, 2.8)


func _raf(yer: Vector3, boyut: Vector3) -> void:
	blok(boyut, yer + Vector3.UP * boyut.y / 2.0, mat(Color("11191e"), 0.0, 0.4))
	blok(Vector3(boyut.x - 0.06, boyut.y - 0.12, 0.01), yer + Vector3(0, boyut.y / 2.0, boyut.z / 2.0 + 0.005), _raf_isik)


func _sarkit(yer: Vector3, renk: Color) -> void:
	silindir(0.006, 0.4, yer + Vector3.UP * 0.25, mat(METAL))
	silindir(0.11, 0.1, yer, mat(METAL), self, 0.03)
	silindir(0.08, 0.01, yer - Vector3.UP * 0.052, mat(renk, 1.8))


func _kolon(yer: Vector3) -> void:
	silindir(0.11, 1.15, yer + Vector3.UP * 0.575, mat(Color("3a4d57")))
	silindir(0.118, 0.025, yer + Vector3.UP * 1.05, mat(VURGU, 1.3))
	silindir(0.15, 0.04, yer + Vector3.UP * 0.02, mat(METAL))


# ---------- Sağ kanat: baskı ve arşiv, dinlenme alanı ----------
func yan_kur(sol: float, sag: float, on: float, ortak_on: float) -> void:
	var w := sag - sol
	var o := (sol + sag) / 2.0
	var bas := ortak_on + 1.1
	var ara := bas + 3.6
	# Baskı ve arşiv
	zemin(Vector2(w, ara - bas), Vector3(o, 0.006, (bas + ara) / 2.0), Color("566570"), Vector2(0.45, 0.45), 0.8)
	yazi("Baskı ve Arşiv", Vector3(o, 0.03, ara - 0.25), 0.2, Color("d4f4fa"), self, true)
	alanlar.append(["Baskı ve Arşiv", Vector3(o, 0.4, (bas + ara) / 2.0), w + 1.4])
	for i in 4:
		esya("bookcaseClosedDoors" if i % 2 else "bookcaseClosed", Vector3(sag - 0.17, 0, bas + 0.35 + i * 0.44), -90)
	var y := grup(Vector3(o + 0.1, 0, bas + 0.3))
	blok(Vector3(0.62, 0.5, 0.46), Vector3(0, 0.25, 0), mat(Color("cfd8db"), 0.0, 0.4), y)
	blok(Vector3(0.62, 0.13, 0.46), Vector3(0, 0.57, 0), mat(Color("e8eef0"), 0.0, 0.4), y)
	blok(Vector3(0.66, 0.03, 0.5), Vector3(0, 0.65, 0), mat(METAL), y)
	blok(Vector3(0.16, 0.015, 0.1), Vector3(0.18, 0.67, 0.16), mat(VURGU, 1.0), y)
	blok(Vector3(0.3, 0.02, 0.22), Vector3(-0.42, 0.5, 0), mat(Color("9fb2ba")), y)
	blok(Vector3(0.21, 0.02, 0.16), Vector3(-0.42, 0.52, 0), mat(Color("ffffff")), y)
	# Su sebili
	var su := Vector3(sol + 0.75, 0, bas + 0.22)
	blok(Vector3(0.24, 0.55, 0.24), su + Vector3.UP * 0.275, mat(Color("e8eef0"), 0.0, 0.4))
	silindir(0.1, 0.26, su + Vector3.UP * 0.69, mat(Color(0.45, 0.8, 1.0, 0.55), 0.0, 0.1))
	esya("table", Vector3(o - 0.1, 0, bas + 1.75))
	for i in 3:
		blok(Vector3(0.17, 0.02 + i * 0.02, 0.23), Vector3(o - 0.4 + i * 0.27, 0.34 + i * 0.01, bas + 1.75), mat(Color("eef3f4")))
	esya("cardboardBoxClosed", Vector3(sag - 0.3, 0, ara - 0.75), 10)
	esya("cardboardBoxClosed", Vector3(sag - 0.32, 0.28, ara - 0.75), 25, 0.85)
	esya("cardboardBoxOpen", Vector3(sag - 0.65, 0, ara - 0.7), -12)
	# Ara duvar ve resimler (dinlenme alanına bakar)
	blok(Vector3(w, 0.95, 0.08), Vector3(o, 0.475, ara), mat(Color("20424f")))
	blok(Vector3(w, 0.014, 0.09), Vector3(o, 0.95, ara), mat(VURGU, 1.3))
	var renkler := [[Color("e0665c"), Color("f2c14e")], [Color("3e6fb1"), Color("6fdc9a")], [Color("b69cff"), Color("ffcf96")]]
	for i in 3:
		var r := Vector3(o + (i - 1) * 0.95, 0.62, ara + 0.045)
		blok(Vector3(0.6, 0.42, 0.02), r, mat(AHSAP))
		blok(Vector3(0.54, 0.36, 0.01), r + Vector3(0, 0, 0.01), mat(Color("f3ead8")))
		blok(Vector3(0.24, 0.2, 0.01), r + Vector3(-0.08, -0.03, 0.013), mat(renkler[i][0]))
		blok(Vector3(0.16, 0.26, 0.01), r + Vector3(0.12, 0.02, 0.016), mat(renkler[i][1]))
	isik(Vector3(o, 1.6, (bas + ara) / 2.0), Color("e8f4ff"), 0.9, 3.0)

	# Dinlenme alanı
	zemin(Vector2(w, on - ara), Vector3(o, 0.006, (ara + on) / 2.0), Color("7a5b43"), Vector2(1.1, 0.16), 0.72)
	yazi("Dinlenme Alanı", Vector3(o, 0.03, on - 0.25), 0.2, Color("d4f4fa"), self, true)
	alanlar.append(["Dinlenme Alanı", Vector3(o, 0.4, (ara + on) / 2.0 + 0.3), w + 3.6])
	var m := Vector3(o, 0, ara + 2.0)
	blok(Vector3(0.95, 0.04, 1.6), m + Vector3.UP * 0.4, mat(Color("1f6b5a"), 0.0, 0.4))
	blok(Vector3(0.02, 0.006, 1.6), m + Vector3.UP * 0.423, mat(Color("ffffff")))
	blok(Vector3(1.05, 0.09, 0.012), m + Vector3.UP * 0.465, mat(Color("dfe8ea")))
	for sx: float in [-0.4, 0.4]:
		for sz: float in [-0.68, 0.68]:
			blok(Vector3(0.04, 0.38, 0.04), m + Vector3(sx, 0.19, sz), mat(METAL))
	for s: float in [-1.0, 1.0]:
		silindir(0.06, 0.015, m + Vector3(0.22 * s, 0.43, 0.6 * s), mat(Color("c8453c")))
		blok(Vector3(0.025, 0.015, 0.09), m + Vector3(0.22 * s, 0.43, 0.69 * s), mat(AHSAP))
		mola_yerleri.append([m + Vector3(0, 0, 1.12 * s), PI if s > 0.0 else 0.0, false])
	silindir(0.014, 0.02, m + Vector3(-0.12, 0.435, 0.3), mat(Color("ffffff")))
	# Otomat
	var t := grup(Vector3(sag - 0.28, 0, ara + 3.7), -90)
	blok(Vector3(0.62, 1.1, 0.42), Vector3(0, 0.55, 0), mat(Color("b13e4b"), 0.0, 0.4), t)
	blok(Vector3(0.4, 0.72, 0.01), Vector3(-0.07, 0.68, 0.212), mat(Color("0d1c23"), 0.0, 0.2), t)
	for i in 4:
		for j in 4:
			blok(Vector3(0.06, 0.1, 0.02), Vector3(-0.21 + j * 0.093, 0.42 + i * 0.17, 0.218), mat([Color("f2c14e"), VURGU, Color("6fdc9a"), Color("ff7a70")][(i + j) % 4], 0.5), t)
	blok(Vector3(0.09, 0.2, 0.01), Vector3(0.22, 0.72, 0.213), mat(VURGU, 1.0), t)
	mola_yerleri.append([Vector3(sag - 0.95, 0, ara + 3.7), PI / 2.0, true])
	# Televizyon köşesi
	var k := ara + 5.4
	esya("rugRectangle", Vector3(o, 0.012, k), 90, 1.25)
	esya("loungeSofaLong", Vector3(sol + 0.75, 0, k), 90)
	esya("tableCoffee", Vector3(o + 0.1, 0, k), 90)
	esya("cabinetTelevision", Vector3(sag - 0.2, 0, k), -90)
	esya("televisionModern", Vector3(sag - 0.2, 0.31, k), -90)
	var tv := grup(Vector3(sag - 0.275, 0.56, k), -90)
	_ekran(Vector3.ZERO, Vector2(0.6, 0.34), tv)
	esya("speaker", Vector3(sag - 0.2, 0, k - 0.6), -90)
	esya("speaker", Vector3(sag - 0.2, 0, k + 0.6), -90)
	esya("loungeSofaOttoman", Vector3(o - 0.1, 0, k + 0.85))
	esya("lampSquareFloor", Vector3(sol + 0.4, 0, k + 0.75))
	for z: float in [ara + 0.35, on - 0.6]:
		esya("pottedPlant", Vector3(sag - 0.3, 0, z), 0, 1.3)
	isik(Vector3(o, 1.7, ara + 2.0), Color("ffe2b8"), 1.0, 3.2)
	isik(Vector3(o, 1.5, k), Color("ffcf96"), 0.9, 2.8)
	for z: float in [bas, ara, ara + 4.6, on - 0.1]:
		_kolon(Vector3(sol, 0, z))
	# Yön tabelası
	var d := Vector3(sol - 0.14, 0, bas - 0.12)
	silindir(0.02, 1.25, d + Vector3.UP * 0.625, mat(METAL))
	for i in 3:
		blok(Vector3(0.74, 0.16, 0.03), d + Vector3(0, 1.17 - i * 0.19, 0), mat(Color("16303b")))
		yazi(["← Lobi, Toplantı", "↑ Kafe, Sunucu", "↓ Dinlenme"][i], d + Vector3(0, 1.17 - i * 0.19, 0.018), 0.075, Color("d8f6fb"))


# ---------- Departman eşyaları ----------
func tahta(yer: Vector3, yuzey: Color, w := 1.0) -> Node3D:
	var g := grup(yer)
	for s: float in [-1.0, 1.0]:
		blok(Vector3(0.03, 0.98, 0.03), Vector3(s * (w / 2.0 + 0.01), 0.49, 0), mat(METAL), g)
		blok(Vector3(0.03, 0.025, 0.24), Vector3(s * (w / 2.0 + 0.01), 0.013, 0), mat(METAL), g)
	blok(Vector3(w, 0.6, 0.025), Vector3(0, 0.66, 0), mat(yuzey, 0.0, 0.5), g)
	blok(Vector3(w, 0.025, 0.06), Vector3(0, 0.36, 0.02), mat(METAL), g)
	return g


func departman(id: String, x: float, en: float, z: float, arka: float) -> void:
	## Eşyalar arka duvarın iki yanında durur; ortadaki kapı ve arkasındaki yürüme yolu boş kalır.
	var sol := x + 0.62
	var sag := x + en - 0.62
	var y := arka + 0.24
	match id:
		"yonetim":
			var g := tahta(Vector3(sol + 0.2, 0, y), Color("eef3f4"), 1.2)
			for i in 3:
				yazi(["PLAN", "SÜREN", "BİTEN"][i], Vector3(-0.4 + i * 0.4, 0.9, 0.016), 0.075, Color("3a5560"), g)
				for j in 3 - i % 2:
					blok(Vector3(0.24, 0.1, 0.01), Vector3(-0.4 + i * 0.4, 0.78 - j * 0.13, 0.016), mat([Color("f2c14e"), VURGU, Color("6fdc9a")][i]), g)
			esya("bookcaseClosedWide", Vector3(sol + 1.35, 0, y))
			_kupa(Vector3(sol + 1.2, 0.79, y))
			_kupa(Vector3(sol + 1.5, 0.79, y))
			esya("loungeDesignSofa", Vector3(sag - 0.2, 0, y + 0.02))
			esya("lampRoundFloor", Vector3(sag - 0.95, 0, y))
		"kazanc":
			var g := tahta(Vector3(sol + 0.05, 0, y), Color("eef3f4"))
			for i in 6:
				var b: float = [0.1, 0.16, 0.13, 0.24, 0.3, 0.4][i]
				blok(Vector3(0.09, b, 0.012), Vector3(-0.35 + i * 0.14, 0.41 + b / 2.0, 0.016), mat(Color("6fdc9a") if i > 2 else VURGU), g)
			esya("bookcaseClosedDoors", Vector3(sag - 0.4, 0, y))
			esya("bookcaseClosedDoors", Vector3(sag, 0, y))
			esya("cardboardBoxClosed", Vector3(sag - 0.4, 0.85, y), 10, 0.7)
			var kasa := grup(Vector3(sag + 0.38, 0, y + 0.02))
			blok(Vector3(0.28, 0.34, 0.28), Vector3(0, 0.17, 0), mat(Color("52636b"), 0.0, 0.35), kasa)
			silindir(0.06, 0.03, Vector3(0, 0.19, 0.15), mat(Color("cdb06a"), 0.0, 0.3), kasa).rotation_degrees.x = 90
		"oyun":
			esya("cabinetTelevision", Vector3(sol + 0.05, 0, y))
			esya("televisionModern", Vector3(sol + 0.05, 0.31, y))
			_ekran(Vector3(sol + 0.05, 0.56, y + 0.075), Vector2(0.6, 0.34), self)
			esya("speaker", Vector3(sol - 0.42, 0, y))
			esya("speaker", Vector3(sol + 0.54, 0, y))
			_atari(Vector3(sag - 0.35, 0, y), Color("b13e63"))
			_atari(Vector3(sag + 0.15, 0, y), Color("3e6fb1"))
		"yazilim":
			var g := tahta(Vector3(sol + 0.05, 0, y), Color("0f1c22"))
			var renkler := [Color("b69cff"), Color("6fdc9a"), VURGU, Color("f2c14e")]
			for i in 7:
				var u: float = [0.4, 0.55, 0.3, 0.62, 0.45, 0.2, 0.35][i]
				var girinti: float = [0.0, 0.08, 0.16, 0.16, 0.08, 0.08, 0.0][i]
				blok(Vector3(u, 0.03, 0.01), Vector3(-0.42 + girinti + u / 2.0, 0.89 - i * 0.075, 0.016), mat(renkler[i % 4], 0.8), g)
			_raf(Vector3(sag - 0.3, 0, y + 0.03), Vector3(0.45, 0.85, 0.36))
			_raf(Vector3(sag + 0.2, 0, y + 0.03), Vector3(0.45, 0.85, 0.36))
		"youtube":
			var g := grup(Vector3(sol + 0.1, 0, y - 0.05))
			blok(Vector3(1.25, 0.95, 0.02), Vector3(0, 0.49, 0), mat(Color("3fae5a")), g)
			blok(Vector3(1.25, 0.01, 0.42), Vector3(0, 0.02, 0.21), mat(Color("3fae5a")), g)
			for s: float in [-1.0, 1.0]:
				silindir(0.015, 1.0, Vector3(s * 0.65, 0.5, 0), mat(METAL), g)
			_kamera_ayak(Vector3(sag - 0.75, 0, y + 0.08), -70)
			_softbox(Vector3(sag + 0.3, 0, y + 0.05), -35)
			_yayin = Calisan._mat(Color("3a1418"))
			blok(Vector3(0.62, 0.17, 0.05), Vector3(sag - 0.2, ALCAK + 0.1, arka), _yayin)
			yazi("YAYINDA", Vector3(sag - 0.2, ALCAK + 0.1, arka + 0.03), 0.12, Color("ffd9d4"))
		"okul":
			var g := tahta(Vector3(sol + 0.1, 0, y), Color("1f4a3a"), 1.15)
			yazi("(a+b)² = a² + 2ab + b²", Vector3(0, 0.82, 0.016), 0.09, Color("f1f5ee"), g)
			yazi("2⁻³ = 1/8", Vector3(-0.25, 0.65, 0.016), 0.09, Color("ffe08a"), g)
			yazi("A + A·B = A", Vector3(0.1, 0.49, 0.016), 0.09, Color("f1f5ee"), g)
			esya("bookcaseOpen", Vector3(sag - 0.45, 0, y))
			esya("bookcaseOpen", Vector3(sag - 0.05, 0, y))
			for i in 4:
				esya("books", Vector3(sag - 0.45 + 0.4 * (i % 2), 0.1 if i < 2 else 0.36, y), 0, 1.1)
			var k := grup(Vector3(sag + 0.33, 0, y))
			silindir(0.09, 0.36, Vector3(0, 0.18, 0), mat(AHSAP), k, 0.05)
			var kure := MeshInstance3D.new()
			var top := SphereMesh.new()
			top.radius = 0.13
			top.height = 0.26
			kure.mesh = top
			kure.material_override = mat(Color("3f86c9"), 0.0, 0.4)
			kure.position.y = 0.5
			k.add_child(kure)
		_:
			esya("bookcaseOpenLow", Vector3(sol, 0, y))
	esya("pottedPlant", Vector3(x + en - 0.24, 0, z + 1.95), 0, 1.1)
	esya("pottedPlant", Vector3(x + 0.24, 0, z - 0.1), 40, 0.8)
	esya("trashcan", Vector3(x + 0.2, 0, z + 1.25), 90, 0.75)
	esya("trashcan", Vector3(x + en - 0.2, 0, z - 0.55), 90, 0.75)


const ALCAK := 0.55


func _kupa(yer: Vector3) -> void:
	var a := mat(Color("e6b94c"), 0.0, 0.25)
	silindir(0.045, 0.02, yer + Vector3.UP * 0.01, mat(METAL))
	silindir(0.012, 0.06, yer + Vector3.UP * 0.05, a)
	silindir(0.025, 0.08, yer + Vector3.UP * 0.12, a, self, 0.055)


func _ekran(yer: Vector3, boyut: Vector2, ust: Node3D) -> void:
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = boyut
	n.mesh = q
	n.material_override = _golge_mat("oyun", OYUN_KOD)
	n.position = yer
	ust.add_child(n)


func _atari(yer: Vector3, renk: Color) -> void:
	var g := grup(yer)
	blok(Vector3(0.38, 0.4, 0.34), Vector3(0, 0.2, 0), mat(renk), g)
	blok(Vector3(0.38, 0.05, 0.38), Vector3(0, 0.42, 0.03), mat(METAL), g)
	blok(Vector3(0.38, 0.5, 0.2), Vector3(0, 0.68, -0.07), mat(renk), g)
	blok(Vector3(0.38, 0.1, 0.28), Vector3(0, 0.93, -0.03), mat(Color("ffcf70"), 1.0), g)
	_ekran(Vector3(0, 0.68, 0.035), Vector2(0.3, 0.26), g)
	silindir(0.01, 0.07, Vector3(-0.08, 0.475, 0.12), mat(Color("e8eef0")), g)
	silindir(0.02, 0.015, Vector3(0.08, 0.45, 0.12), mat(Color("ff7a70"), 0.6), g)


func _ucayak(g: Node3D, boy: float) -> void:
	for i in 3:
		var a := TAU * i / 3.0
		var b := silindir(0.01, 0.42, Vector3(sin(a) * 0.09, 0.19, cos(a) * 0.09), mat(METAL), g)
		b.rotation = Vector3(-cos(a) * 0.45, 0, sin(a) * 0.45)
	silindir(0.012, boy - 0.35, Vector3(0, 0.35 + (boy - 0.35) / 2.0, 0), mat(METAL), g)


func _kamera_ayak(yer: Vector3, aci: float) -> void:
	var g := grup(yer, aci)
	_ucayak(g, 0.7)
	blok(Vector3(0.13, 0.13, 0.22), Vector3(0, 0.76, 0), mat(Color("161c20")), g)
	silindir(0.045, 0.12, Vector3(0, 0.76, 0.16), mat(Color("0b0f12"), 0.0, 0.2), g).rotation_degrees.x = 90


func _softbox(yer: Vector3, aci: float) -> void:
	var g := grup(yer, aci)
	_ucayak(g, 0.85)
	blok(Vector3(0.34, 0.34, 0.08), Vector3(0, 0.95, 0), mat(Color("161c20")), g)
	blok(Vector3(0.3, 0.3, 0.01), Vector3(0, 0.95, 0.045), mat(Color("fff3da"), 1.2), g)


# ---------- Şehir ----------
func sehir_kur(sol: float, sag: float, on: float, arka: float) -> void:
	_sehir = _golge_mat("sehir", SEHIR_KOD)
	blok(Vector3(sag - sol - 0.3, -DIP - 0.3, on - arka - 0.3), Vector3((sol + sag) / 2.0, (DIP - 0.3) / 2.0, (on + arka) / 2.0), _sehir)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var yerler: Array[Transform3D] = []
	for i in 23:
		for j in 19:
			var c := Vector2(i * 4.0 - 46.0 + rng.randf_range(-0.6, 0.6), j * 4.0 - 52.0 + rng.randf_range(-0.6, 0.6))
			var w := Vector2(rng.randf_range(1.8, 3.0), rng.randf_range(1.8, 3.0))
			var ofis := c.x + 2.8 > sol and c.x - 2.8 < sag and c.y + 2.8 > arka and c.y - 2.8 < on
			if ofis or rng.randf() < 0.12:
				continue
			# Yalnızca arkadaki kuleler kat hizasını geçer, ofisin önü kapanmaz.
			var tepe := rng.randf_range(-11.0, -3.0) if c.y > arka - 3.0 else rng.randf_range(-9.0, 1.5)
			yerler.append(Transform3D(Basis.from_scale(Vector3(w.x, tepe - DIP, w.y)), Vector3(c.x, (tepe + DIP) / 2.0, c.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = yerler.size()
	for i in yerler.size():
		mm.set_instance_transform(i, yerler[i])
	_trafik_kur()
	_ikaz_kur(yerler, rng)
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = _sehir
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)


func _trafik_kur() -> void:
	## Binaların arasındaki sokaklarda akan araç ışıkları tek bir yüzeye çizilir.
	_yol = _golge_mat("yol", YOL_KOD)
	blok(Vector3(110, 0.05, 90), Vector3(-2, DIP + 0.03, -14), _yol).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ikaz_kur(yerler: Array[Transform3D], rng: RandomNumberGenerator) -> void:
	var tepeler: Array[Vector3] = []
	for t in yerler:
		var tepe := t.origin.y + t.basis.y.length() / 2.0
		if tepe > -4.5 and rng.randf() < 0.5:
			tepeler.append(Vector3(t.origin.x, tepe + 0.12, t.origin.z))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Calisan.kup()
	mm.instance_count = tepeler.size()
	for i in tepeler.size():
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.14, 0.24, 0.14)), tepeler[i]))
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = _golge_mat("ikaz", IKAZ_KOD)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)


func isik_uygula(gece: bool) -> void:
	_yol.set_shader_parameter("gece", 1.0 if gece else 0.0)
	for o in _isiklar:
		o.light_energy = o.get_meta("guc") * (1.0 if gece else 0.35)
	_sehir.set_shader_parameter("gece", 1.0 if gece else 0.0)


# ---------- Canlı bilgiler ----------
func canli(d: Dictionary) -> void:
	var bugun := Time.get_date_string_from_system()
	var fark: int = Time.get_time_zone_from_system().bias * 60
	var biten := 0
	var suren := 0
	var onay := 0
	var simdiki := ""
	for g: Dictionary in d.gorevler:
		if g.durum in ["sirada", "yonlendiriliyor", "calisiyor", "denetimde"]:
			suren += 1
			if g.durum != "sirada":
				simdiki = str(g.metin).replace("\n", " ").left(30)
		elif g.durum == "onay":
			onay += 1
		elif g.durum == "bitti" and g.get("bitis") and Time.get_date_string_from_unix_time(int(g.bitis / 1000.0) + fark) == bugun:
			biten += 1
	var hak: Variant = d.get("hak")
	var kalan := "%d / %d" % [hak.kalan, hak.sinir] if hak is Dictionary else "-"
	_yaz(_pano, "Bugün biten: %d\nSüren: %d\nOnay bekleyen: %d\nKalan istek: %s" % [biten, suren, onay, kalan])
	_yaz(_toplanti_pano, "ŞU AN\n%s\n\nBiten %d, süren %d, onay %d" % [simdiki if simdiki else "Süren görev yok", biten, suren, onay])
	_yaz(_saat, Time.get_time_string_from_system().left(5))
	_raf_isik.set_shader_parameter("hiz", 3.0 if suren else 0.5)
	if _yayin:
		var acik: bool = d.calisanlar.any(func(c: Dictionary) -> bool: return c.ekip == "youtube" and c.durum in ["calisiyor", "denetimde"])
		_yayin.albedo_color = Color("ff3b30") if acik else Color("3a1418")
		_yayin.emission_enabled = acik
		_yayin.emission = Color("ff3b30")
		_yayin.emission_energy_multiplier = 1.6


func _yaz(l: Label3D, metin: String) -> void:
	if l.text != metin:
		l.text = metin
