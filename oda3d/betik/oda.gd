extends Node3D
## Jarvis Ofis'in 3D odası. Sunucunun /api/durum verisini okur; görev verme ve durdurma aynı sunucudan geçer.

const ODA_DERINLIK := 4.8
const MASA_SIRALARI := [0.8, -0.95]  ## Ön ve arka masa sırasının oda ortasına uzaklığı
const MASA_ARKASI := -0.72
const YAN_ALAN := 3.2  ## Sağ kanattaki ortak alanların eni
const KORIDOR := 1.1  ## Sıralar arasındaki koridorun eni
const KORIDOR_Z := ODA_DERINLIK / 2.0 + KORIDOR / 2.0
const YAN_KORIDOR := 1.3  ## İki koridoru sağdan bağlar
const ORTAK_DERINLIK := 3.5
const KISI_ARASI := 2.0
const KILIT_PORTU := 47471
const AYAR := "user://ayar.cfg"
const GOREV_AD := {"durduruldu": "Durduruldu"}
const ALCAK_DUVAR := 0.45
const KAPI := 0.8
const SIRA_ARASI := ODA_DERINLIK + KORIDOR
const CANLI := ["sirada", "yonlendiriliyor", "calisiyor", "denetimde"]

var adres := "http://127.0.0.1:4747"
var anahtar := ""
var calisanlar := {}  ## kimlik -> Calisan
var son := {}
var secili := ""
var gece := true
var yaw := 0.13
var pitch := 0.72
var uzaklik := 5.6
var orta := Vector3(0, 0.25, 0.2)
var genislik := 8.0

var _bina: Bina
var _gorunum: OptionButton
var _bakis := Vector3.ZERO  ## Yumuşatılmış kamera hedefi
var _uzak := 0.0
var _sinir := AABB()
var _kaydir := false
var _mola_sayac := 12.0
var _molada := {}  ## kimlik -> mola yeri sırası

var _kamera: Camera3D
var _ortam: Environment
var _gunes: DirectionalLight3D
var _odalar: Node3D
var _duzen := ""
var _surukle := false
var _surukleme := 0.0
var _durum_istek: HTTPRequest
var _anahtar_istek: HTTPRequest
var _gorev_istek: HTTPRequest
var _etiketler := {}
var _katman: Control
var _baglanti: Label
var _metin: TextEdit
var _hedef: OptionButton
var _demo: CheckBox
var _gonder: Button
var _mesaj: Label
var _panel: PanelContainer
var _panel_baslik: Label
var _panel_metin: RichTextLabel
var _durdur: Button
var _hizli: CheckBox
var _alt: PanelContainer
var _ek_satiri: HFlowContainer
var _ekler: Array[Dictionary] = []
var _devam := ""  ## Düzelttirilen görevin kimliği
var _liste: PanelContainer
var _liste_kutu: VBoxContainer
var _liste_imza := ""
var _secili_gorev := ""
var _dosya_satiri: HFlowContainer
var _dosya_imza := ""
var _acik_dosya := ""  ## "görev/adım/sıra"; boşsa rapor görünür
var _dosya_metni := ""
var _duzelt: Button
var _kabul: Button
var _klasor: Button
var _isik_dugme: Button
var _fps_dugme: Button
var _bildirim: PanelContainer
var _bildirim_sayac := 0
var _dosya_penceresi: FileDialog
var _onceki_durumlar := {}
var _kilit := TCPServer.new()
var _sunucu_pid := -1  ## Sunucuyu bu uygulama açtıysa süreç numarası
var _acilis_mesaji := "Ofis kapalı. baslat.bat dosyasını aç."
var _kapat_onayi: ConfirmationDialog


func _ready() -> void:
	var cek := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			adres = "http://127.0.0.1:%d" % a.trim_prefix("--port=").to_int()
		if a.begins_with("--cek="):
			cek = a.trim_prefix("--cek=")
	# Derlenmiş uygulama tek pencere açar ve sunucuyu kendisi başlatır.
	var uygulama := OS.has_feature("template") and cek == ""
	if uygulama:
		if await _zaten_acik():
			get_tree().quit()
			return
		_kilit.listen(KILIT_PORTU, "127.0.0.1")
	get_tree().auto_accept_quit = false
	_sahne_kur()
	_arayuz_kur()
	if cek == "":
		_ayar_yukle()
		get_window().files_dropped.connect(_dosyalar_ekle)
	if uygulama:
		await _sunucuyu_baslat()
	_durum_istek = _istek(_durum_geldi)
	_anahtar_istek = _istek(_anahtar_geldi)
	_gorev_istek = _istek(_gorev_geldi)
	_anahtar_istek.request(adres + "/")
	_durum_istek.request(adres + "/api/durum")
	if cek:
		_goruntu_al(cek)


func _zaten_acik() -> bool:
	## Windows aynı portun iki kez dinlenmesine izin verebilir; bu yüzden bağlanılarak bakılır.
	var b := StreamPeerTCP.new()
	if b.connect_to_host("127.0.0.1", KILIT_PORTU) != OK:
		return false
	for i in 20:
		b.poll()
		if b.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			await get_tree().create_timer(0.3).timeout
			return true
		if b.get_status() == StreamPeerTCP.STATUS_ERROR:
			return false
		await get_tree().create_timer(0.05).timeout
	return false


func _sunucuyu_baslat() -> void:
	## Ofis zaten açıksa ona bağlanır; değilse sunucuyu gizli olarak başlatır.
	_baglanti.text = "Ofis açılıyor"
	var h := HTTPRequest.new()
	h.timeout = 2.0
	add_child(h)
	h.request(adres + "/api/durum")
	var yanit: Array = await h.request_completed
	h.queue_free()
	if yanit[1] == 200:
		return
	var betik := OS.get_executable_path().get_base_dir().path_join("server.js")
	if not FileAccess.file_exists(betik):
		_acilis_mesaji = "server.js bulunamadı. JarvisOfis.exe, ofis klasöründe durmalı."
		return
	_sunucu_pid = OS.create_process("node", [betik, "--sahip=%d" % OS.get_process_id()], false)
	_acilis_mesaji = "Node.js bulunamadı. nodejs.org adresinden kur." if _sunucu_pid <= 0 else "Ofis açılıyor. Uzun sürerse baslat.bat ile açıp hatayı oku."
	await get_tree().create_timer(1.2).timeout


func _ayar_yukle() -> void:
	var a := ConfigFile.new()
	if a.load(AYAR) != OK:
		return
	gece = a.get_value("gorunum", "gece", true)
	Engine.max_fps = a.get_value("gorunum", "fps", 30)
	_hizli.button_pressed = a.get_value("gorev", "hizli", false)
	_isik_dugme.text = "Gündüz" if gece else "Gece"
	_fps_dugme.text = "%d FPS" % Engine.max_fps
	_isik_uygula()


func _ayar_kaydet() -> void:
	var a := ConfigFile.new()
	a.set_value("gorunum", "gece", gece)
	a.set_value("gorunum", "fps", Engine.max_fps)
	a.set_value("gorev", "hizli", _hizli.button_pressed)
	a.save(AYAR)


func _kapat() -> void:
	var suren: Array = son.get("gorevler", []).filter(func(g: Dictionary) -> bool: return g.durum in CANLI)
	if _sunucu_pid > 0 and not suren.is_empty():
		_kapat_onayi.popup_centered()
	else:
		get_tree().quit()


func _istek(sonra: Callable) -> HTTPRequest:
	var h := HTTPRequest.new()
	h.timeout = 8.0
	h.request_completed.connect(sonra)
	add_child(h)
	return h


# ---------- Sahne ----------
func _sahne_kur() -> void:
	_ortam = Environment.new()
	_ortam.background_mode = Environment.BG_COLOR
	_ortam.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_ortam.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_ortam.glow_enabled = true
	_ortam.glow_intensity = 0.5
	_ortam.glow_bloom = 0.05
	_ortam.ssao_enabled = true
	_ortam.ssao_radius = 0.35
	_ortam.fog_enabled = true
	_ortam.fog_mode = Environment.FOG_MODE_DEPTH
	_ortam.fog_density = 1.0
	_ortam.fog_sky_affect = 0.0
	var w := WorldEnvironment.new()
	w.environment = _ortam
	add_child(w)
	_gunes = DirectionalLight3D.new()
	_gunes.rotation_degrees = Vector3(-55, 35, 0)
	_gunes.shadow_enabled = true
	_gunes.directional_shadow_max_distance = 55.0
	add_child(_gunes)
	_kamera = Camera3D.new()
	_kamera.fov = 38
	_kamera.far = 160.0
	add_child(_kamera)
	_odalar = Node3D.new()
	add_child(_odalar)
	_isik_uygula()


func _isik_uygula() -> void:
	_ortam.background_color = Color("071016") if gece else Color("b9d3dc")
	_ortam.ambient_light_color = Color("b8c9d6") if gece else Color("ffffff")
	_ortam.ambient_light_energy = 0.7 if gece else 0.75
	_gunes.light_color = Color("d6e6ff") if gece else Color("fff3dc")
	_gunes.light_energy = 0.8 if gece else 1.25
	_ortam.fog_light_color = _ortam.background_color
	if _bina:
		_bina.isik_uygula(gece)


func _blok(boyut: Vector3, yer: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Calisan.kup()
	m.scale = boyut
	m.position = yer
	m.material_override = mat
	_odalar.add_child(m)


func _odalari_kur(d: Dictionary) -> void:
	for c in _odalar.get_children():
		c.queue_free()
	for e: Control in _etiketler.values():
		e.queue_free()
	calisanlar.clear()
	_etiketler.clear()
	var ekipler: Array = d.ekipler.filter(func(e: Dictionary) -> bool: return d.calisanlar.any(func(c: Dictionary) -> bool: return c.ekip == e.id))
	# Üçten çok departman iki sıraya dizilir. Yönetim arka sıranın ortasındadır.
	var arka_sayi := ekipler.size() if ekipler.size() <= 3 else ceili(ekipler.size() / 2.0)
	var y := ekipler.find_custom(func(e: Dictionary) -> bool: return e.id == "yonetim")
	if y >= 0:
		var yonetim: Dictionary = ekipler.pop_at(y)
		ekipler.insert(arka_sayi / 2, yonetim)
	var siralar := [ekipler.slice(0, arka_sayi), ekipler.slice(arka_sayi)].filter(func(l: Array) -> bool: return not l.is_empty())
	var uye := func(e: Dictionary) -> Array: return d.calisanlar.filter(func(c: Dictionary) -> bool: return c.ekip == e.id)
	var en_al := func(e: Dictionary) -> float: return maxf(2.8, _sutun(uye.call(e).size()) * KISI_ARASI + 0.4)
	var topla := func(l: Array) -> float: return l.reduce(func(t: float, e: Dictionary) -> float: return t + en_al.call(e), 0.0)
	genislik = siralar.map(topla).max()

	var on := (siralar.size() - 1) * SIRA_ARASI + ODA_DERINLIK / 2.0 + 0.3
	var ortak_on := -ODA_DERINLIK / 2.0 - KORIDOR
	var arka := ortak_on - ORTAK_DERINLIK
	var sol := -genislik / 2.0
	var sag := genislik / 2.0 + YAN_KORIDOR + YAN_ALAN
	var merkez := Vector3((sol + sag) / 2.0, 0, (on + arka) / 2.0)
	_bina = Bina.new()
	_odalar.add_child(_bina)
	_blok(Vector3(sag - sol + 0.3, 0.2, on - arka + 0.2), merkez - Vector3(0, 0.106, 0), Calisan._mat(Color("132a34")))
	_bina.zemin(Vector2(sag - sol, on - ortak_on), Vector3(merkez.x, 0, (on + ortak_on) / 2.0), Color("4c5d66"), Vector2(0.55, 0.55), 0.7)
	_blok(Vector3(sag - sol + 0.3, 0.02, 0.02), Vector3(merkez.x, 0.0, on + 0.1), Calisan._mat(Color("4fd8eb"), 1.3))
	_bina.ortak_kur(sol, sag, ortak_on, arka)
	_bina.yan_kur(sag - YAN_ALAN, sag, on, ortak_on)
	_bina.sehir_kur(sol, sag, on, arka)
	_bina.cam_duvar(Vector3(sag + 0.05, 0, arka), Vector3(sag + 0.05, 0, on), 0.5)
	_bina.cam_duvar(Vector3(sol - 0.05, 0, arka), Vector3(sol - 0.05, 0, on), 0.5)
	for i in siralar.size():
		var oran: float = genislik / topla.call(siralar[i])
		var x := -genislik / 2.0
		for e: Dictionary in siralar[i]:
			var en: float = en_al.call(e) * oran
			_oda_kur(e, uye.call(e), x, en, i * SIRA_ARASI)
			_bina.alanlar.append([e.ad, Vector3(x + en / 2.0, 0.3, i * SIRA_ARASI), en])
			x += en
	_rotalari_kur()
	_sinir = AABB(Vector3(sol, 0.3, arka), Vector3(sag - sol, 0.0, on - arka))
	_bina.isik_uygula(gece)
	_gorunum.clear()
	_gorunum.add_item("Bütün ofis")
	for g: Array in _bina.alanlar:
		_gorunum.add_item(g[0])
	_goster(0)
	_bakis = orta
	_uzak = uzaklik
	_molada.clear()
	_hedef.clear()
	_hedef.add_item("Otomatik")
	_hedef.set_item_metadata(0, "otomatik")
	for e: Dictionary in ekipler:
		var secilebilir: Array = uye.call(e).filter(func(c: Dictionary) -> bool: return not c.get("denetci", false) and not c.get("yonlendirici", false))
		if secilebilir.is_empty():
			continue
		_hedef.add_separator(e.ad)
		for c: Dictionary in secilebilir:
			_hedef.add_item(c.ad)
			_hedef.set_item_metadata(_hedef.item_count - 1, c.id)


func _sutun(kisi: int) -> int:
	return ceili(kisi / 2.0)


func _goster(i: int) -> void:
	## Kamerayı bütün ofise ya da seçilen alana götürür.
	_gorunum.select(i)
	var boyut := get_viewport().get_visible_rect().size
	var egim := tan(deg_to_rad(_kamera.fov / 2.0)) * boyut.x / boyut.y
	yaw = 0.13 if i == 0 else 0.0
	pitch = 0.8 if i == 0 else 0.68
	if i == 0:
		orta = _sinir.get_center() + Vector3(0, 0, 0.35)
		uzaklik = clampf((_sinir.size.x / 2.0 + 0.4) / egim + _sinir.size.z / 2.0 * cos(pitch), 5.0, 40.0) * 1.17
	else:
		var a: Array = _bina.alanlar[i - 1]
		orta = a[1]
		uzaklik = (a[2] / 2.0 + 0.5) / egim + 2.6


func _oda_kur(ekip: Dictionary, uyeler: Array, x: float, en: float, z: float) -> void:
	var duvar := Calisan._mat(Color("20424f"))
	var serit := Calisan._mat(Color("4fd8eb"), 1.3)
	var cam := StandardMaterial3D.new()
	cam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cam.albedo_color = Color(0.45, 0.85, 0.95, 0.13)
	cam.roughness = 0.1
	var ox := x + en / 2.0
	var arka := z - ODA_DERINLIK / 2.0
	# Kapı ve orta yol, masa sütunlarının arasındaki boşluğa denk gelir.
	var sutun := _sutun(uyeler.size())
	var aralik := minf(en / sutun, KISI_ARASI * 1.2)
	var kapi := ox + (0.0 if sutun % 2 == 0 else aralik / 2.0)
	# Duvarlar alçaktır ki arkadaki odalar görünsün; ortadaki kapı koridora açılır.
	var boy := ALCAK_DUVAR
	for p: Array in [[x, kapi - KAPI / 2.0], [kapi + KAPI / 2.0, x + en]]:
		_blok(Vector3(p[1] - p[0], boy, 0.08), Vector3((p[0] + p[1]) / 2.0, boy / 2.0, arka), duvar)
		_blok(Vector3(p[1] - p[0], 0.014, 0.09), Vector3((p[0] + p[1]) / 2.0, boy, arka), serit)
	var hali: Color = {"yonetim": Color("2c4a5e"), "kazanc": Color("2f5449"), "oyun": Color("4a3a5c"), "yazilim": Color("2b4568"), "youtube": Color("5c3438"), "okul": Color("5a4a30")}.get(ekip.id, Color("2c4a55"))
	_bina.zemin(Vector2(en - 0.12, ODA_DERINLIK - 0.05), Vector3(ox, 0.006, z), hali, Vector2(0.4, 0.4), 0.88)
	_bina.departman(ekip.id, x, en, z, arka)
	for kenar: float in [x, x + en]:
		_blok(Vector3(0.03, boy, ODA_DERINLIK), Vector3(kenar, boy / 2.0, z), cam)
		_blok(Vector3(0.035, 0.012, ODA_DERINLIK), Vector3(kenar, boy, z), serit)
	# Departman adı odanın önünde yerde yazar; karakterler ve etiketler üstünü kapatmaz.
	var yazi := Label3D.new()
	yazi.text = ekip.ad
	yazi.font_size = 96
	yazi.pixel_size = 0.0034
	yazi.modulate = Color("bfeff7")
	yazi.outline_size = 0
	yazi.rotation_degrees.x = -90
	yazi.position = Vector3(ox, 0.03, z + 1.95)
	_odalar.add_child(yazi)
	for k in uyeler.size():
		var c := Calisan.new()
		_odalar.add_child(c)
		# Önce ön sıra dolar; arka sıradakiler sağa yaslanır ki Jarvis'in arkası boş kalsın.
		var arkada := k >= sutun
		var yer := k if not arkada else k - sutun + (2 * sutun - uyeler.size())
		var masa_z: float = z + MASA_SIRALARI[1 if arkada else 0]
		c.position = Vector3(ox + (yer - (sutun - 1) / 2.0) * aralik, 0, masa_z)
		c.cikis = Vector3(kapi, 0, masa_z + MASA_ARKASI)
		c.oda_z = z
		c.kur(uyeler[k])
		calisanlar[uyeler[k].id] = c
		_etiketler[uyeler[k].id] = _etiket_yap()


func _rotalari_kur() -> void:
	var denetciler := calisanlar.values().filter(func(c: Calisan) -> bool: return c.denetci)
	if denetciler.is_empty():
		return
	var varis: Vector3 = denetciler[0].global_position + Vector3(0, 0, 0.98)
	for c: Calisan in calisanlar.values():
		var yol := _koridora(c, KORIDOR_Z)
		yol.append(Vector3(varis.x, 0, KORIDOR_Z))
		yol.append(varis)
		c.rota = yol


func _koridora(c: Calisan, z: float) -> Array[Vector3]:
	## Masanın yanından, sandalyenin arkasından ve orta yoldan koridora.
	var bas := c.to_global(Calisan.MASA_YANI)
	var yol: Array[Vector3] = [bas, Vector3(bas.x, 0, c.cikis.z), c.cikis, Vector3(c.cikis.x, 0, z)]
	return yol


func _mola_yolu(c: Calisan, yer: Vector3) -> Array[Vector3]:
	## Masadan arka kapıya, koridora, gerekirse yan koridordan kafeye; duvardan geçmez.
	var koridor := c.oda_z - KORIDOR_Z
	var yol := _koridora(c, koridor)
	var x := genislik / 2.0 + YAN_KORIDOR * 0.4
	if yer.x > genislik / 2.0 + YAN_KORIDOR and yer.z > -KORIDOR_Z:  # Dinlenme alanı
		yol.append(Vector3(x, 0, koridor))
		yol.append(Vector3(x, 0, yer.z))
	else:
		if koridor > 0.0:
			yol.append(Vector3(x, 0, koridor))
			yol.append(Vector3(x, 0, -KORIDOR_Z))
		yol.append(Vector3(yer.x, 0, -KORIDOR_Z))
	yol.append(yer)
	return yol


func _molalar(delta: float) -> void:
	## Boştaki çalışanlar arada kafeye gider. Görev gelince kendileri masaya döner.
	_mola_sayac -= delta
	if _mola_sayac > 0.0 or calisanlar.is_empty():
		return
	_mola_sayac = randf_range(5.0, 11.0)
	for k: String in _molada.keys():
		if not calisanlar[k].molada:
			_molada.erase(k)
	var uygun := calisanlar.values().filter(func(c: Calisan) -> bool: return c.molaya_uygun())
	var yerler := range(_bina.mola_yerleri.size()).filter(func(i: int) -> bool: return not _molada.values().has(i))
	if uygun.is_empty() or _molada.size() >= 4 or yerler.is_empty():
		return
	var c: Calisan = uygun.pick_random()
	var i: int = yerler.pick_random()
	_molada[c.bilgi.id] = i
	var m: Array = _bina.mola_yerleri[i]
	c.mola(_mola_yolu(c, m[0]), randf_range(12.0, 26.0), m[1], m[2])


# ---------- Sunucu ----------
func _anahtar_geldi(_s: int, kod: int, _b: PackedStringArray, govde: PackedByteArray) -> void:
	if kod == 200:
		var r := RegEx.create_from_string("ofis-anahtar\" content=\"(\\w+)\"").search(govde.get_string_from_utf8())
		anahtar = r.get_string(1) if r else ""


func _durum_geldi(_s: int, kod: int, _b: PackedStringArray, govde: PackedByteArray) -> void:
	var d: Variant = JSON.parse_string(govde.get_string_from_utf8()) if kod == 200 else null
	if d is Dictionary:
		if son.is_empty():
			_anahtar_istek.cancel_request()
			_anahtar_istek.request(adres + "/")
		_uygula(d)
	else:
		son = {}
		_baglanti.text = _acilis_mesaji
		_baglanti.modulate = Color("ff7a70")
	await get_tree().create_timer(0.5 if kod == 200 else 2.0).timeout
	_durum_istek.request(adres + "/api/durum")


func _uygula(d: Dictionary) -> void:
	son = d
	var hak: Variant = d.get("hak")
	var sayac := "Bugün kalan ücretsiz istek: %d / %d" % [hak.kalan, hak.sinir] if hak is Dictionary else "Bugün %d ücretsiz istek" % d.istek
	if d.get("gemini", false):
		sayac += ", Gemini yedekte"
	_baglanti.text = d.uyari if d.uyari else sayac
	_baglanti.modulate = Color("f2c14e") if d.uyari else Color("8aa5b0")
	var duzen := JSON.stringify(d.calisanlar.map(func(c: Dictionary) -> Array: return [c.id, c.ad, c.ekip, c.get("karakter", "")]))
	if duzen != _duzen:
		_duzen = duzen
		_odalari_kur(d)
	for c: Dictionary in d.calisanlar:
		var k: Calisan = calisanlar[c.id]
		k.bilgi = c
		k.durum_ayarla(c.durum)
		var kutu: Control = _etiketler[c.id]
		var renk: Color = Calisan.RENK.get(c.durum, Calisan.RENK.bosta)
		kutu.get_node("d/u/nokta").modulate = renk
		kutu.get_node("d/u/ad").text = c.ad
		kutu.get_node("d/u/durum").text = Calisan.AD.get(c.durum, c.durum)
		kutu.get_node("d/u/durum").modulate = renk
		kutu.get_node("d/u/durum").visible = c.durum != "bosta"
		var satir: Label = kutu.get_node("d/satir")
		satir.text = c.satir if c.durum in CANLI else ""
		satir.visible = satir.text != ""
		kutu.z_index = 1 if c.durum != "bosta" else 0
		kutu.reset_size()
	_bina.canli(d)
	_bitenleri_bildir(d)
	_liste_ciz()
	_panel_ciz()


func _gonder_post(yol: String, govde: Dictionary) -> void:
	_mesaj.text = ""
	_gonder.disabled = true
	if _gorev_istek.request(adres + yol, ["Content-Type: application/json", "X-Ofis-Anahtar: " + anahtar], HTTPClient.METHOD_POST, JSON.stringify(govde)) != OK:
		_gonder.disabled = false
		_mesaj.text = "İstek gönderilemedi."


func _gorev_geldi(_s: int, kod: int, _b: PackedStringArray, govde: PackedByteArray) -> void:
	_gonder.disabled = false
	if kod == 201:
		_metin.text = ""
		_ekler.clear()
		_devam = ""
		_ek_ciz()
	elif kod != 200:
		var j: Variant = JSON.parse_string(govde.get_string_from_utf8())
		_mesaj.text = j.hata if j is Dictionary and j.has("hata") else "Ofise ulaşılamadı."
		if kod == 403:
			_anahtar_istek.request(adres + "/")


func _gorev_ver() -> void:
	if _metin.text.strip_edges() == "" or _gonder.disabled:
		return
	if _ekler.any(func(e: Dictionary) -> bool: return e.id == ""):
		_mesaj.text = "Dosya hâlâ okunuyor, birazdan yeniden dene."
		return
	_gonder_post("/api/gorev", {"metin": _metin.text, "hedef": _hedef.get_selected_metadata(), "demo": _demo.button_pressed and _devam == "",
		"hizli": _hizli.button_pressed, "ekler": _ekler, "devam": _devam})


# ---------- Arayüz ----------
func _stil(renk: Color, kenar := Color.TRANSPARENT, bosluk := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = renk
	s.border_color = kenar
	s.set_border_width_all(1 if kenar.a > 0.0 else 0)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(bosluk)
	return s


func _tema() -> Theme:
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = ["Segoe UI", "Noto Sans", "sans-serif"]
	t.default_font = f
	t.default_font_size = 15
	var cizgi := Color("1d3a46")
	var cam := Color("4fd8eb")
	for tur in ["Button", "OptionButton"]:
		t.set_stylebox("normal", tur, _stil(Color("10222b"), cizgi, 8))
		t.set_stylebox("hover", tur, _stil(Color("16303b"), cam, 8))
		t.set_stylebox("pressed", tur, _stil(Color("0c1920"), cam, 8))
		t.set_stylebox("disabled", tur, _stil(Color("0c1920"), cizgi, 8))
		t.set_stylebox("focus", tur, _stil(Color.TRANSPARENT, cam, 8))
	t.set_stylebox("normal", "TextEdit", _stil(Color("071016"), cizgi, 8))
	t.set_stylebox("focus", "TextEdit", _stil(Color.TRANSPARENT, cam, 8))
	t.set_stylebox("panel", "PanelContainer", _stil(Color(0.047, 0.098, 0.125, 0.94), cizgi, 12))
	for tur in ["Label", "Button", "OptionButton", "CheckBox", "TextEdit"]:
		t.set_color("font_color", tur, Color("dbe9ee"))
	t.set_color("checkbox_unchecked_color", "CheckBox", Color("8aa5b0"))
	t.set_color("checkbox_checked_color", "CheckBox", cam)
	t.set_color("default_color", "RichTextLabel", Color("dbe9ee"))
	return t


func _dugme(yazi: String, is_: Callable) -> Button:
	var b := Button.new()
	b.text = yazi
	if is_.is_valid():
		b.pressed.connect(is_)
	return b


func _arayuz_kur() -> void:
	var ust := CanvasLayer.new()
	add_child(ust)
	_katman = Control.new()
	_katman.theme = _tema()
	_katman.set_anchors_preset(Control.PRESET_FULL_RECT)
	_katman.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ust.add_child(_katman)

	var ust_panel := PanelContainer.new()
	ust_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	ust_panel.add_theme_stylebox_override("panel", _stil(Color(0.047, 0.098, 0.125, 0.94), Color("1d3a46"), 8))
	_katman.add_child(ust_panel)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	ust_panel.add_child(bar)
	var baslik := Label.new()
	baslik.text = "Jarvis Ofis"
	baslik.add_theme_font_size_override("font_size", 20)
	bar.add_child(baslik)
	_baglanti = Label.new()
	_baglanti.text = "bağlanıyor"
	_baglanti.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_baglanti)
	bar.add_child(_dugme("Görevler", func() -> void:
		_liste.visible = not _liste.visible
		_liste_imza = ""
		_liste_ciz()))
	_gorunum = OptionButton.new()
	_gorunum.add_item("Bütün ofis")
	_gorunum.tooltip_text = "Kamerayı bir bölüme götürür. Sağ tuşla sürükle: kaydır, çift tıkla: yaklaş."
	_gorunum.item_selected.connect(_goster)
	bar.add_child(_gorunum)
	var isik := _dugme("Gündüz", Callable())
	isik.pressed.connect(func() -> void:
		gece = not gece
		isik.text = "Gündüz" if gece else "Gece"
		_isik_uygula()
		_ayar_kaydet())
	_isik_dugme = isik
	bar.add_child(isik)
	var fps := _dugme("30 FPS", Callable())
	fps.tooltip_text = "Çizim hızı. 30 daha az pil ve ısı demektir."
	fps.pressed.connect(func() -> void:
		Engine.max_fps = 60 if Engine.max_fps == 30 else 30
		fps.text = "%d FPS" % Engine.max_fps
		_ayar_kaydet())
	_fps_dugme = fps
	bar.add_child(fps)
	var panel := _dugme("Tarayıcı", func() -> void: OS.shell_open(adres))
	panel.tooltip_text = "Canlı akışı ve ayrıntılı kaydı tarayıcıda açar"
	bar.add_child(panel)
	_kapat_onayi = ConfirmationDialog.new()
	_kapat_onayi.title = "Görev sürüyor"
	_kapat_onayi.dialog_text = "Şimdi kapatırsan süren görev yarım kalır."
	_kapat_onayi.ok_button_text = "Yine de kapat"
	_kapat_onayi.cancel_button_text = "Açık kalsın"
	_kapat_onayi.confirmed.connect(func() -> void: get_tree().quit())
	add_child(_kapat_onayi)

	var alt := PanelContainer.new()
	alt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	alt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_katman.add_child(alt)
	_alt = alt
	var satir := HBoxContainer.new()
	satir.add_theme_constant_override("separation", 12)
	alt.add_child(satir)
	_metin = TextEdit.new()
	_metin.placeholder_text = "Görevi yaz ya da ilanı yapıştır (Ctrl+Enter ile gönder)"
	_metin.custom_minimum_size.y = 62
	_metin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_metin.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_metin.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.ctrl_pressed and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_metin.accept_event()
			_gorev_ver())
	var sol := VBoxContainer.new()
	sol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	satir.add_child(sol)
	_ek_satiri = HFlowContainer.new()
	_ek_satiri.visible = false
	sol.add_child(_ek_satiri)
	_metin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sol.add_child(_metin)
	var sag := VBoxContainer.new()
	satir.add_child(sag)
	var ustu := HBoxContainer.new()
	ustu.add_theme_constant_override("separation", 10)
	sag.add_child(ustu)
	_hedef = OptionButton.new()
	_hedef.custom_minimum_size.x = 170
	ustu.add_child(_hedef)
	_demo = CheckBox.new()
	_demo.text = "Demo"
	_demo.tooltip_text = "Modellere istek atmaz"
	_gonder = _dugme("Görevi ver", _gorev_ver)
	var ana := _stil(Color("4fd8eb"), Color("4fd8eb"), 8)
	_gonder.add_theme_stylebox_override("normal", ana)
	_gonder.add_theme_stylebox_override("hover", _stil(Color("7be6f5"), Color("7be6f5"), 8))
	for r in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_gonder.add_theme_color_override(r, Color("04222a") if r != "font_pressed_color" else Color("dbe9ee"))
	ustu.add_child(_gonder)
	var altta := HBoxContainer.new()
	altta.add_theme_constant_override("separation", 10)
	sag.add_child(altta)
	var ekle := _dugme("Dosya ekle", func() -> void: _dosya_penceresi.popup_centered_ratio(0.6))
	ekle.tooltip_text = "Ders notu, ilan, belge: PDF, Word, PowerPoint ya da metin. Pencereye sürükleyip de bırakabilirsin."
	altta.add_child(ekle)
	_hizli = CheckBox.new()
	_hizli.text = "Hızlı"
	_hizli.tooltip_text = "Veronica denetlemez. Daha çabuk biter, daha az istek harcar."
	_hizli.toggled.connect(func(_a: bool) -> void: _ayar_kaydet())
	altta.add_child(_hizli)
	altta.add_child(_demo)
	_dosya_penceresi = FileDialog.new()
	_dosya_penceresi.access = FileDialog.ACCESS_FILESYSTEM
	_dosya_penceresi.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_dosya_penceresi.use_native_dialog = true
	_dosya_penceresi.filters = PackedStringArray(["*.pdf,*.docx,*.pptx,*.txt,*.md,*.csv;Belgeler", "*;Bütün dosyalar"])
	_dosya_penceresi.files_selected.connect(_dosyalar_ekle)
	add_child(_dosya_penceresi)
	_mesaj = Label.new()
	_mesaj.modulate = Color("ff7a70")
	_mesaj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mesaj.add_theme_font_size_override("font_size", 13)
	sag.add_child(_mesaj)

	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -396
	_panel.offset_right = -16
	_panel.offset_top = 82
	_panel.offset_bottom = -124
	_panel.visible = false
	_panel.z_index = 2
	_panel.add_theme_stylebox_override("panel", _stil(Color("0a171e"), Color("1d3a46"), 12))
	_katman.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	_panel_baslik = Label.new()
	_panel_baslik.add_theme_font_size_override("font_size", 18)
	v.add_child(_panel_baslik)
	_panel_metin = RichTextLabel.new()
	_panel_metin.bbcode_enabled = false  # Model çıktısı biçim komutu olarak yorumlanmaz.
	_panel_metin.selection_enabled = true
	_panel_metin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dosya_satiri = HFlowContainer.new()
	v.add_child(_dosya_satiri)
	v.add_child(_panel_metin)
	var d := HFlowContainer.new()
	v.add_child(d)
	_durdur = _dugme("Durdur", func() -> void:
		_post("/api/gorev/%s/durdur" % _panel_gorevi().get("id", ""), {}))
	_durdur.add_theme_color_override("font_color", Color("ff7a70"))
	d.add_child(_durdur)
	_kabul = _dugme("Kabul et", func() -> void: _post("/api/gorev/%s/kabul" % _panel_gorevi().get("id", ""), {}))
	d.add_child(_kabul)
	_duzelt = _dugme("Düzelttir", func() -> void:
		_devam = _panel_gorevi().get("id", "")
		_ek_ciz()
		_metin.grab_focus())
	_duzelt.tooltip_text = "Aynı çalışana, bu işin üstüne yeni istek ver"
	d.add_child(_duzelt)
	_klasor = _dugme("Klasörü aç", func() -> void: _post("/api/gorev/%s/klasor" % _panel_gorevi().get("id", ""), {}))
	d.add_child(_klasor)
	d.add_child(_dugme("Kapat", func() -> void:
		secili = ""
		_secili_gorev = ""
		_panel.visible = false))

	_liste = PanelContainer.new()
	_liste.anchor_bottom = 1.0
	_liste.offset_left = 16
	_liste.offset_right = 346
	_liste.offset_top = 82
	_liste.offset_bottom = -124
	_liste.visible = false
	_liste.z_index = 2
	_liste.add_theme_stylebox_override("panel", _stil(Color("0a171e"), Color("1d3a46"), 12))
	_katman.add_child(_liste)
	var kaydir := ScrollContainer.new()
	kaydir.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_liste.add_child(kaydir)
	_liste_kutu = VBoxContainer.new()
	_liste_kutu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kaydir.add_child(_liste_kutu)

	_bildirim = PanelContainer.new()
	_bildirim.anchor_left = 0.5
	_bildirim.anchor_right = 0.5
	_bildirim.anchor_top = 1.0
	_bildirim.anchor_bottom = 1.0
	_bildirim.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bildirim.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bildirim.visible = false
	_bildirim.z_index = 3
	_katman.add_child(_bildirim)
	_bildirim.add_child(Button.new())


# ---------- Görev listesi, dosyalar, ekler ----------
func _post(yol: String, govde: Dictionary, sonra := Callable()) -> void:
	var h := HTTPRequest.new()
	h.timeout = 60.0
	add_child(h)
	h.request_completed.connect(func(_s: int, kod: int, _b: PackedStringArray, g: PackedByteArray) -> void:
		h.queue_free()
		var j: Variant = JSON.parse_string(g.get_string_from_utf8())
		if kod >= 200 and kod < 300:
			if sonra.is_valid():
				sonra.call(j)
		else:
			_mesaj.text = j.hata if j is Dictionary and j.has("hata") else "Ofise ulaşılamadı.")
	h.request(adres + yol, ["Content-Type: application/json", "X-Ofis-Anahtar: " + anahtar], HTTPClient.METHOD_POST, JSON.stringify(govde))


func _dosyalar_ekle(yollar: PackedStringArray) -> void:
	_mesaj.text = ""
	for yol in yollar:
		if _ekler.size() >= 5:
			_mesaj.text = "En fazla 5 dosya eklenebilir."
			return
		var f := FileAccess.open(yol, FileAccess.READ)
		if f == null or f.get_length() == 0:
			_mesaj.text = "%s boş ya da okunamadı." % yol.get_file()
			continue
		if f.get_length() > 20_000_000:
			_mesaj.text = "%s çok büyük (en fazla 20 MB)." % yol.get_file()
			continue
		var kayit := {"id": "", "ad": yol.get_file(), "uzunluk": 0}
		_ekler.append(kayit)
		_ek_ciz()
		_post("/api/ek", {"ad": yol.get_file(), "icerik": Marshalls.raw_to_base64(f.get_buffer(f.get_length()))}, func(j: Dictionary) -> void:
			kayit.merge(j, true)
			_ek_ciz())
	# Okunamayan dosya listede asılı kalmasın.
	await get_tree().create_timer(35.0).timeout
	_ekler = _ekler.filter(func(e: Dictionary) -> bool: return e.id != "")
	_ek_ciz()


func _ek_ciz() -> void:
	for c in _ek_satiri.get_children():
		c.queue_free()
	var cip := func(yazi: String, sil: Callable) -> void:
		var b := _dugme(yazi + "  ×", sil)
		b.tooltip_text = "Kaldır"
		b.add_theme_font_size_override("font_size", 13)
		_ek_satiri.add_child(b)
	if _devam:
		cip.call("Düzelttiriliyor: önceki iş", func() -> void:
			_devam = ""
			_ek_ciz())
	for e in _ekler:
		var kisa: String = e.ad if e.ad.length() < 34 else e.ad.left(30) + "..."
		var bilgi := " (okunuyor)" if e.id == "" else (" (uzun, başı kullanılır)" if e.uzunluk > 80000 / _ekler.size() else "")
		cip.call(kisa + bilgi, func() -> void:
			_ekler.erase(e)
			_ek_ciz())
	_ek_satiri.visible = _devam != "" or not _ekler.is_empty()
	_hedef.disabled = _devam != ""
	_metin.placeholder_text = "Neyi değiştirsin? (ör. daha kısa yaz, 4 seçenekli yap)" if _devam else "Görevi yaz ya da ilanı yapıştır (Ctrl+Enter ile gönder)"


func _liste_ciz() -> void:
	if not _liste.visible:
		return
	var gorevler: Array = son.get("gorevler", [])
	var imza := JSON.stringify(gorevler.map(func(g: Dictionary) -> Array: return [g.id, g.durum])) + _secili_gorev
	if imza == _liste_imza:
		return
	_liste_imza = imza
	for c in _liste_kutu.get_children():
		c.queue_free()
	if gorevler.is_empty():
		var bos := Label.new()
		bos.text = "Henüz görev yok."
		_liste_kutu.add_child(bos)
	for g: Dictionary in gorevler:
		var b := _dugme("%s\n%s%s" % [str(g.metin).replace("\n", " ").left(80), "Demo, " if g.demo else "", GOREV_AD.get(g.durum, Calisan.AD.get(g.durum, g.durum))], func() -> void:
			_secili_gorev = g.id
			secili = ""
			_acik_dosya = ""
			_panel_ciz()
			_liste_ciz())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.clip_text = true
		b.custom_minimum_size.y = 52
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", Calisan.RENK.get(g.durum, Calisan.RENK.bosta).lerp(Color.WHITE, 0.45))
		if g.id == _secili_gorev:
			b.add_theme_stylebox_override("normal", _stil(Color("16303b"), Color("4fd8eb"), 8))
		_liste_kutu.add_child(b)


func _panel_gorevi() -> Dictionary:
	if _secili_gorev:
		for g: Dictionary in son.get("gorevler", []):
			if g.id == _secili_gorev:
				return g
		return {}
	return _gorevi(secili)


func _dosya_dugmeleri(g: Dictionary) -> void:
	var dosyalar := []
	var adimlar: Array = g.get("adimlar", [])
	for i in adimlar.size():
		var l: Variant = adimlar[i].get("dosyalar")
		if l is Array:
			for n in l.size():
				dosyalar.append(["%s/dosya/%d/%d" % [g.id, i, n], str(l[n]).replace("\\", "/").get_file()])
	var imza := JSON.stringify([dosyalar, _acik_dosya, g.get("id", "")])
	if imza == _dosya_imza:
		return
	_dosya_imza = imza
	for c in _dosya_satiri.get_children():
		c.queue_free()
	_dosya_satiri.visible = not dosyalar.is_empty()
	if dosyalar.is_empty():
		return
	for d: Array in [["", "Özet"]] + dosyalar:
		var b := _dugme(d[1], func() -> void: _dosya_ac(d[0]))
		b.add_theme_font_size_override("font_size", 13)
		if d[0] == _acik_dosya:
			b.add_theme_stylebox_override("normal", _stil(Color("16303b"), Color("4fd8eb"), 8))
		_dosya_satiri.add_child(b)


func _dosya_ac(yol: String) -> void:
	_acik_dosya = yol
	_dosya_metni = "Açılıyor"
	_panel_ciz()
	if yol == "":
		return
	var h := HTTPRequest.new()
	add_child(h)
	h.request(adres + "/api/gorev/" + yol, ["X-Ofis-Anahtar: " + anahtar])
	var y: Array = await h.request_completed
	h.queue_free()
	if _acik_dosya != yol:
		return
	var j: Variant = JSON.parse_string((y[3] as PackedByteArray).get_string_from_utf8())
	_dosya_metni = "Dosya açılamadı."
	if j is Dictionary:
		_dosya_metni = _sade_metin(j.metin) if j.has("metin") else str(j.get("hata", _dosya_metni))
	_panel_ciz()
	_panel_metin.scroll_to_line(0)


func _sade_metin(m: String) -> String:
	## Markdown işaretlerini okumayı kolaylaştıracak kadar temizler; dosyanın kendisi değişmez.
	m = RegEx.create_from_string("(?m)^#{1,6}\\s+(.+)$").sub(m, "■ $1", true)
	m = RegEx.create_from_string("\\*\\*(.+?)\\*\\*").sub(m, "$1", true)
	return RegEx.create_from_string("(?m)^(\\s*)[-*]\\s+").sub(m, "$1• ", true)


func _bitenleri_bildir(d: Dictionary) -> void:
	for g: Dictionary in d.gorevler:
		var once: String = _onceki_durumlar.get(g.id, "")
		_onceki_durumlar[g.id] = g.durum
		if once in CANLI and g.durum in ["bitti", "onay", "hata"]:
			_bildir({"bitti": "Bitti: ", "onay": "Bakman gerekiyor: ", "hata": "Tamamlanamadı: "}[g.durum] + str(g.metin).replace("\n", " ").left(28), g.id)


func _bildir(yazi: String, gorev: String) -> void:
	_bildirim.get_child(0).queue_free()
	var b := _dugme(yazi, func() -> void:
		_secili_gorev = gorev
		secili = ""
		_acik_dosya = ""
		_bildirim.visible = false
		_panel_ciz())
	b.tooltip_text = "Sonucu aç"
	_bildirim.add_child(b)
	_bildirim.visible = true
	_bildirim.reset_size()
	if not get_window().has_focus():
		get_window().request_attention()
		DisplayServer.beep()
	_bildirim_sayac += 1
	var ben := _bildirim_sayac
	await get_tree().create_timer(12.0).timeout
	if ben == _bildirim_sayac:
		_bildirim.visible = false


func _etiket_yap() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _stil(Color(0.027, 0.063, 0.086, 0.82), Color(0.31, 0.85, 0.92, 0.35), 6))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d := VBoxContainer.new()
	d.name = "d"
	d.add_theme_constant_override("separation", 1)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(d)
	var u := HBoxContainer.new()
	u.name = "u"
	u.alignment = BoxContainer.ALIGNMENT_CENTER
	u.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(u)
	for ad in ["nokta", "ad", "durum"]:
		var l := Label.new()
		l.name = ad
		l.add_theme_font_size_override("font_size", 15 if ad == "ad" else 12)
		if ad == "nokta":
			l.text = "●"
		u.add_child(l)
	var s := Label.new()
	s.name = "satir"
	s.add_theme_font_size_override("font_size", 12)
	s.modulate = Color("4fd8eb")
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.custom_minimum_size.x = 150
	s.clip_text = true
	d.add_child(s)
	_katman.add_child(p)
	_katman.move_child(p, 0)
	return p


func _gorevi(kimlik: String) -> Dictionary:
	## Çalışanın son görevi; Jarvis ve Veronica için kendilerinin karıştığı son görev.
	for g: Dictionary in son.get("gorevler", []):
		var adimlar: Array = g.adimlar
		if kimlik == "jarvis" and g.hedef == "otomatik":
			return g
		if g.hedef == kimlik or adimlar.any(func(a: Dictionary) -> bool: return a.calisan == kimlik):
			return g
		if calisanlar.has(kimlik) and calisanlar[kimlik].denetci and adimlar.any(func(a: Dictionary) -> bool: return a.get("denetim") is Dictionary):
			return g
	return {}


func _panel_ciz() -> void:
	var g := _panel_gorevi()
	var m := ""
	if calisanlar.has(secili):
		var c: Dictionary = calisanlar[secili].bilgi
		_panel_baslik.text = "%s, %s" % [c.ad, Calisan.AD.get(c.durum, c.durum).to_lower()]
		m = "%s\n\nModeller: %s\n" % [c.aciklama, c.model]
	elif not g.is_empty():
		var kim: Array = g.adimlar.map(func(a: Dictionary) -> String: return calisanlar[a.calisan].bilgi.ad if calisanlar.has(a.calisan) else a.calisan)
		_panel_baslik.text = "%s, %s" % [", ".join(kim) if not kim.is_empty() else "Görev", GOREV_AD.get(g.durum, Calisan.AD.get(g.durum, g.durum)).to_lower()]
	else:
		_panel.visible = false
		return
	var denetci_mi: bool = calisanlar.has(secili) and calisanlar[secili].denetci
	var suruyor: bool = g.get("durum", "") in CANLI
	_durdur.visible = suruyor
	_kabul.visible = g.get("durum", "") == "onay" and not g.adimlar.is_empty()
	_duzelt.visible = not g.is_empty() and not suruyor and not g.demo and not g.adimlar.is_empty()
	_dosya_dugmeleri({} if denetci_mi else g)
	_klasor.visible = _dosya_satiri.visible
	if not g.is_empty():
		m += "\nGÖREV\n%s\n" % str(g.metin).left(1200)
		if g.has("ekler") and not g.ekler.is_empty():
			m += "Ekler: %s\n" % ", ".join(g.ekler.map(func(e: Dictionary) -> String: return e.ad))
		if g.hata:
			m += "\nSORUN\n%s\n" % g.hata
		for a: Dictionary in g.adimlar:
			var dn: Variant = a.get("denetim")
			if a.get("rapor") and not denetci_mi:
				m += "\n%s\n" % _sade_metin(a.rapor)
			if dn is Dictionary:
				m += "\nVERONICA: %s\n%s\n" % [dn.karar, dn.ozet]
				for b: String in dn.bulgular:
					m += "• %s\n" % b
		if g.get("istek", 0):
			m += "\nHarcanan istek: %d\n" % g.istek
	if _acik_dosya != "" and not denetci_mi:
		m = _dosya_metni
	if _panel_metin.text != m:
		_panel_metin.text = m
	# Dosya okurken satırlar rahat sığsın diye panel genişler.
	_panel.offset_left = -minf(640.0 if _acik_dosya else 396.0, get_viewport().get_visible_rect().size.x * 0.5)
	_panel.visible = true


# ---------- Kamera ve girdi ----------
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			uzaklik = maxf(2.2, uzaklik * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			uzaklik = minf(44.0, uzaklik * 1.1)
		elif e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if e.pressed and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
				var bas := _kamera.project_ray_origin(e.position)
				var yer: Variant = Plane(Vector3.UP, 0.3).intersects_ray(bas, _kamera.project_ray_normal(e.position))
				if yer is Vector3:
					_tasi(yer)
					uzaklik = minf(uzaklik, 7.0)
			elif e.pressed:
				_kaydir = e.button_index == MOUSE_BUTTON_RIGHT
				_surukle = true
				_surukleme = 0.0
				_metin.release_focus()
			else:
				_surukle = false
				if _surukleme < 6.0 and e.button_index == MOUSE_BUTTON_LEFT:
					_sec(e.position)
	elif e is InputEventMouseMotion and _surukle:
		_surukleme += e.relative.length()
		if _kaydir:
			var k := uzaklik * 0.0011
			_tasi(orta - (Vector3(cos(yaw), 0, -sin(yaw)) * e.relative.x + Vector3(sin(yaw), 0, cos(yaw)) * e.relative.y * 1.3) * k)
			return
		yaw -= e.relative.x * 0.006
		pitch = clampf(pitch + e.relative.y * 0.005, 0.25, 1.35)


func _tasi(yer: Vector3) -> void:
	orta = Vector3(clampf(yer.x, _sinir.position.x, _sinir.end.x), 0.3, clampf(yer.z, _sinir.position.z, _sinir.end.z))


func _yakindaki(yer: Vector2) -> String:
	var en_yakin := clampf(700.0 / uzaklik, 34.0, 95.0)
	var bulunan := ""
	for k: String in calisanlar:
		var p := _kamera.unproject_position(calisanlar[k].karakter.global_position + Vector3.UP * 0.4)
		if p.distance_to(yer) < en_yakin:
			en_yakin = p.distance_to(yer)
			bulunan = k
	return bulunan


func _sec(yer: Vector2) -> void:
	secili = _yakindaki(yer)
	_secili_gorev = ""
	_acik_dosya = ""
	_panel_ciz()


func _process(delta: float) -> void:
	if _kilit.is_connection_available():  # Uygulamaya ikinci kez tıklandı.
		_kilit.take_connection()
		if get_window().mode == Window.MODE_MINIMIZED:
			get_window().mode = Window.MODE_WINDOWED
		get_window().move_to_foreground()
	if _kamera == null:
		return
	# Alttaki kutu ek dosyalarla büyür; yan paneller ona binmesin.
	var bosluk := -(_alt.size.y + 28.0)
	_panel.offset_bottom = bosluk
	_liste.offset_bottom = bosluk
	_bildirim.offset_bottom = bosluk
	_bildirim.offset_top = bosluk - _bildirim.get_combined_minimum_size().y
	# Bildirim yan panellerin arasındaki boşlukta durur, düğmeleri örtmez.
	var bos_orta := ((_liste.offset_right if _liste.visible else 0.0) + (_panel.offset_left if _panel.visible else 0.0)) * 0.5
	_bildirim.offset_left = bos_orta
	_bildirim.offset_right = bos_orta
	var yon := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var hiz := minf(1.0, delta * 7.0)
	_bakis = _bakis.lerp(orta, hiz)
	_uzak = lerpf(_uzak, uzaklik, hiz)
	_kamera.position = _bakis + yon * maxf(_uzak, 1.0)
	_kamera.look_at(_bakis)
	_ortam.fog_depth_begin = _uzak + 9.0
	_ortam.fog_depth_end = _uzak + 48.0
	_molalar(delta)
	# Alttaki görev kutusu ve açık bilgi paneli odayı kapatmasın diye görüntü kaydırılır.
	_kamera.v_offset = -0.05 * uzaklik
	_kamera.h_offset = lerpf(_kamera.h_offset, (0.13 * uzaklik if _panel.visible else 0.0) - (0.1 * uzaklik if _liste.visible else 0.0), minf(1.0, delta * 8.0))
	var uzerinde := _yakindaki(get_viewport().get_mouse_position())
	for k: String in calisanlar:
		var e: Control = _etiketler[k]
		var p: Vector3 = calisanlar[k].bas_konumu()
		e.visible = not _kamera.is_position_behind(p)
		# Uzaktan bakarken boştakilerin adı yalnızca üzerine gelince görünür; yoksa 25 etiket odayı kapatır.
		if _uzak > 14.0 and calisanlar[k].durum == "bosta" and k != secili and k != uzerinde:
			e.visible = false
		e.position = (_kamera.unproject_position(p) - Vector2(e.size.x / 2.0, e.size.y)).round()


func _notification(ne: int) -> void:
	if ne == NOTIFICATION_WM_CLOSE_REQUEST and _kapat_onayi:
		_kapat()
	# Pencere arkadayken ekran kartını boşuna yorma.
	elif ne == NOTIFICATION_APPLICATION_FOCUS_OUT:
		OS.low_processor_usage_mode = true
		OS.low_processor_usage_mode_sleep_usec = 100000
	elif ne == NOTIFICATION_APPLICATION_FOCUS_IN:
		OS.low_processor_usage_mode = false


func _goruntu_al(klasor: String) -> void:
	## Geliştirme aracı: --cek=<klasör> ile iki saniyede bir ekran görüntüsü alıp kapanır.
	_mola_sayac = 1.0
	for i in 24:
		await get_tree().create_timer(1.4).timeout
		if i >= 8:
			if i == 8:
				_secili_gorev = ""
				_liste.visible = false
				_mola_sayac = 0.0
			if i == 22:
				_isik_dugme.pressed.emit()
			_goster(0 if i >= 22 else mini(i - 8, _gorunum.item_count - 1))
			await get_tree().create_timer(0.9).timeout
			print("FPS ", Engine.get_frames_per_second(), " çizim ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if i == 0:
			_metin.text = "Demo: ğüşıöç İ örnek görev"
			_demo.button_pressed = true
			_gorev_ver()
		if i == 3:
			_liste.visible = true
			_secili_gorev = son.gorevler[-1].id if son.get("gorevler") else ""
		if i == 4 and _dosya_satiri.get_child_count() > 1:
			_dosya_satiri.get_child(_dosya_satiri.get_child_count() - 1).pressed.emit()
		if i == 5:
			_devam = "x"
			_ekler.append({"id": "a", "ad": "Ders notu.pdf", "uzunluk": 200000})
			_ek_ciz()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/oda%02d.png" % [klasor, i])
	get_tree().quit()
