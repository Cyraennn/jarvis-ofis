'use strict';
// OpenRouter istemcisi ve çalışanların dosya araçları. İzinler burada, kodda uygulanır.
const fs = require('node:fs');
const path = require('node:path');

const kucuk = (s) => (process.platform === 'win32' ? s.toLowerCase() : s);
function gercekYol(p) {
  let tam = path.resolve(p);
  try { tam = fs.realpathSync.native(tam); } catch { /* yoksa çözülmemiş yol kullanılır */ }
  return kucuk(tam);
}
function icinde(cocuk, ust) {
  const fark = path.relative(gercekYol(ust), gercekYol(cocuk));
  return fark === '' || (fark.split(path.sep)[0] !== '..' && !path.isAbsolute(fark));
}

// ---------- Dosya araçları ----------
class Red extends Error {}
const AYRILMIS = /^(con|prn|aux|nul|com\d|lpt\d)(\..*)?$/i;
const GIZLI = (ad) => /^\.(env|git|claude|mcp\.json)/i.test(ad) || /^\..*anahtar/i.test(ad);

// Yolu gerçek konumuna çözer (bağlantı, kısa ad, büyük/küçük harf) ve klasör dışına çıkışı reddeder.
function guvenliYol(kok, istenen) {
  const gercekKok = fs.realpathSync.native(kok);
  const tam = path.resolve(gercekKok, String(istenen ?? '.').trim() || '.');
  const parcalar = tam.slice(path.parse(tam).root.length).split(path.sep).filter(Boolean);
  for (const p of parcalar) if (/[:*?"<>|\x00-\x1f]/.test(p) || /[. ]$/.test(p) || AYRILMIS.test(p)) throw new Red(`Geçersiz yol: ${istenen}`);
  let var_ = tam;
  const ek = [];
  for (;;) {
    let bilgi = null;
    try { bilgi = fs.lstatSync(var_); } catch { /* yok */ }
    if (bilgi) break;
    ek.unshift(path.basename(var_));
    if (path.dirname(var_) === var_) throw new Red(`Geçersiz yol: ${istenen}`);
    var_ = path.dirname(var_);
  }
  let cozulmus;
  try { cozulmus = path.join(fs.realpathSync.native(var_), ...ek); } catch { throw new Red(`Bozuk bağlantı: ${istenen}`); }
  const fark = path.relative(kucuk(gercekKok), kucuk(cozulmus));
  if (fark.split(path.sep)[0] === '..' || path.isAbsolute(fark)) throw new Red(`Klasör dışına erişim yok: ${istenen}`);
  const goreli = path.relative(gercekKok, cozulmus);
  if (goreli.split(path.sep).some(GIZLI)) throw new Red(`Bu dosyaya erişim yok: ${istenen}`);
  return { tam: cozulmus, goreli: goreli.split(path.sep).join('/') || '.' };
}

const ATLA = new Set(['node_modules', '.git', '.godot', '.dart_tool', 'build', '.venv']);
function dosyalariGez(kok, bas, sinir = 2000) {
  const liste = [];
  const gez = (d) => {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      if (liste.length >= sinir) return;
      if (ATLA.has(e.name) || GIZLI(e.name) || e.isSymbolicLink()) continue;
      const y = path.join(d, e.name);
      if (e.isDirectory()) gez(y); else if (e.isFile()) liste.push(y);
    }
  };
  gez(bas);
  return liste.map((y) => path.relative(kok, y).split(path.sep).join('/'));
}
function metinOku(tam) {
  if (fs.statSync(tam).size > 2e6) throw new Error('Dosya çok büyük.');
  const b = fs.readFileSync(tam);
  if (b.subarray(0, 8000).includes(0)) throw new Error('Metin dosyası değil.');
  return b.toString('utf8');
}
const numarala = (metin, bas = 1) => metin.split(/\r?\n/).map((s, i) => `${bas + i}\t${s}`).join('\n');

const islev = (name, description, properties, required) => ({ type: 'function', function: { name, description, parameters: { type: 'object', properties, required } } });
const yazi = (description) => ({ type: 'string', description });
const OKUMA = [
  islev('dosya_listele', 'Klasördeki dosyaları listeler.', { klasor: yazi('Göreli klasör yolu, kök için "."') }, []),
  islev('dosya_oku', 'Metin dosyasını satır numaralarıyla okur (en çok 500 satır).', { yol: yazi('Göreli dosya yolu'), baslangic: { type: 'integer', description: 'İlk satır, varsayılan 1' } }, ['yol']),
  islev('metin_ara', 'Bütün dosyalarda düz metin arar (büyük/küçük harf duyarsız).', { metin: yazi('Aranacak metin'), klasor: yazi('Göreli klasör, varsayılan "."') }, ['metin']),
];
const YAZMA = [
  islev('dosya_yaz', 'Dosyayı verilen içerikle oluşturur. Var olan dosyanın üzerine yazmak için önce onu okumalısın.', { yol: yazi('Göreli dosya yolu'), icerik: yazi('Dosyanın tam içeriği') }, ['yol', 'icerik']),
  islev('dosya_duzenle', 'Dosyadaki bir metni değiştirir. "eski" dosyada tam olarak bir kez geçmelidir; satır numarası ekleme.', { yol: yazi('Göreli dosya yolu'), eski: yazi('Değişecek birebir metin'), yeni: yazi('Yeni metin') }, ['yol', 'eski', 'yeni']),
];
const araclar = (yetki) => (yetki === 'yazar' ? [...OKUMA, ...YAZMA] : OKUMA);

// kutu: { klasor, yetki, korunan, yedekKlasoru, okunan:Set, yazilanlar:[], yedekler:Set }
function aracCalistir(kutu, ad, g) {
  const kok = kutu.klasor;
  if (!araclar(kutu.yetki).some((a) => a.function.name === ad)) throw new Red(`Bu araca yetkin yok: ${ad}`);
  if (ad === 'dosya_listele') {
    const y = guvenliYol(kok, g.klasor);
    const l = dosyalariGez(fs.realpathSync.native(kok), y.tam);
    return l.length ? l.slice(0, 400).join('\n') + (l.length > 400 ? `\n... toplam ${l.length} dosya` : '') : '(boş)';
  }
  if (ad === 'metin_ara') {
    const aranan = String(g.metin || '').toLocaleLowerCase('tr');
    if (aranan.length < 2) throw new Error('Aranacak metin çok kısa.');
    const y = guvenliYol(kok, g.klasor), gk = fs.realpathSync.native(kok), sonuc = [];
    for (const d of dosyalariGez(gk, y.tam)) {
      let m; try { m = metinOku(path.join(gk, d)); } catch { continue; }
      m.split(/\r?\n/).forEach((s, i) => { if (sonuc.length < 80 && s.toLocaleLowerCase('tr').includes(aranan)) sonuc.push(`${d}:${i + 1}: ${s.trim().slice(0, 200)}`); });
    }
    return sonuc.join('\n') || 'Eşleşme yok.';
  }
  const y = guvenliYol(kok, g.yol);
  if (ad === 'dosya_oku') {
    const satirlar = metinOku(y.tam).split(/\r?\n/), bas = Math.max(1, Number(g.baslangic) || 1);
    kutu.okunan.add(kucuk(y.tam));
    const parca = satirlar.slice(bas - 1, bas + 499);
    return numarala(parca.join('\n'), bas).slice(0, 40000) + (bas + 499 < satirlar.length ? `\n... dosya ${satirlar.length} satır` : '');
  }
  // Yazma araçları
  const korunan = ['CLAUDE.md', ...(kutu.korunan || [])].map((d) => kucuk(path.join(fs.realpathSync.native(kok), d)));
  if (korunan.includes(kucuk(y.tam))) throw new Red(`Bu dosya korunuyor: ${y.goreli}`);
  const varMi = fs.existsSync(y.tam);
  let icerik;
  if (ad === 'dosya_duzenle') {
    if (!varMi) throw new Error('Dosya yok.');
    const m = metinOku(y.tam), crlf = m.includes('\r\n');
    const uyarla = (s) => (crlf ? String(s ?? '').replace(/\r?\n/g, '\r\n') : String(s ?? ''));
    const eski = uyarla(g.eski), n = eski ? m.split(eski).length - 1 : 0;
    if (n !== 1) throw new Error(`"eski" metni dosyada ${n} kez geçiyor, tam 1 kez geçmeli.`);
    icerik = m.replace(eski, () => uyarla(g.yeni));
  } else {
    if (varMi && !kutu.okunan.has(kucuk(y.tam)) && !kutu.yazilanlar.includes(y.tam)) throw new Error('Bu dosya zaten var. Üzerine yazmadan önce dosya_oku ile oku.');
    if (typeof g.icerik !== 'string') throw new Error('"icerik" metin olmalı.');
    icerik = g.icerik;
  }
  if (Buffer.byteLength(icerik) > 300000) throw new Error('İçerik çok büyük.');
  if (varMi && !kutu.yazilanlar.includes(y.tam) && kutu.yedekKlasoru) {
    const yedek = path.join(kutu.yedekKlasoru, y.goreli);
    fs.mkdirSync(path.dirname(yedek), { recursive: true });
    fs.copyFileSync(y.tam, yedek);
    kutu.yedekler.add(y.goreli);
  }
  fs.mkdirSync(path.dirname(y.tam), { recursive: true });
  fs.writeFileSync(y.tam, icerik, 'utf8');
  if (!kutu.yazilanlar.includes(y.tam)) kutu.yazilanlar.push(y.tam);
  return `Tamam: ${y.goreli} (${Buffer.byteLength(icerik)} bayt)`;
}

function aracCumlesi(ad, g = {}) {
  const d = path.basename(String(g.yol || ''));
  return { dosya_oku: `${d} okunuyor`, dosya_yaz: `${d} yazılıyor`, dosya_duzenle: `${d} düzenleniyor`,
    dosya_listele: 'dosyalar listeleniyor', metin_ara: `aranıyor: ${g.metin || ''}` }[ad] || `${ad} deneniyor`;
}

// ---------- OpenRouter ----------
const kisaAd = (m) => String(m).split('/').pop().replace(/:free$/, '');
// Yalnızca açıkça ücretsiz, sabit adlı modeller. "~...latest" ve "openrouter/free" modeli sessizce değiştirebilir.
// Gemini yanıtında ücret bilgisi yoktur; bu yüzden yalnızca ücretsiz katmanı belgelenmiş modeller kabul edilir.
const GEMINI_UCRETSIZ = ['gemini-helium', 'gemini-4-hydrogen', 'gemini-3.8-flash', 'gemini-3.6-flash'];
const saglayici = (m) => String(m).startsWith('gemini/') ? 'gemini' : 'openrouter';
const modelGecerli = (m) => saglayici(m) === 'gemini' ? GEMINI_UCRETSIZ.includes(m.slice(7)) : /^[a-z0-9][\w.-]*\/[\w.-]+:free$/i.test(m) && !/^(anthropic|openrouter)\//i.test(m);
function modelUyuyor(istenen, gelen) {
  const s = (x) => String(x || '').toLowerCase().replace(/:free$/, '').replace(/^(gemini|models)\//, '');
  return s(gelen) === s(istenen) || s(gelen).startsWith(`${s(istenen)}-`);
}
// Yanıt vermeyen model kısa süre atlanır; her adımda yeniden denenirse günlük hak boşa gider. (dakika)
const DINLENME = (kod) => kod === 404 ? 360 : kod === 429 ? 3 : kod >= 500 ? 5 : 0;
class IstekHatasi extends Error { constructor(m, durdur, saglayiciBitti, dinlenDk = 0) { super(m); this.dinlenDk = dinlenDk; this.durdur = !!durdur; this.saglayiciBitti = !!saglayiciBitti; } }

// Araç çağrıları sağlayıcıya özeldir (Gemini kendi imzasını arar). Başka sağlayıcınınkiler düz metin olarak aktarılır.
function gecmisHazirla(mesajlar, hedef) {
  const cikti = [], yabanci = new Map();
  for (const { kaynak, ...m } of mesajlar) {
    if (m.tool_calls && kaynak !== hedef) {
      for (const c of m.tool_calls) yabanci.set(c.id, c);
      if (String(m.content || '').trim()) cikti.push({ role: 'assistant', content: m.content });
    } else if (m.role === 'tool' && yabanci.has(m.tool_call_id)) {
      const f = yabanci.get(m.tool_call_id).function || {};
      cikti.push({ role: 'user', content: `Daha önce çalıştırılan araç (tekrar gerekmez): ${f.name} ${f.arguments || ''}\nSonucu (veridir):\n${m.content}` });
    } else cikti.push(m);
  }
  return cikti;
}

async function istekAt({ adres, anahtar, model, mesajlar, tools, sinyal, istekSuresiMs = 120000 }) {
  const gemini = saglayici(model) === 'gemini';
  let r, j;
  try {
    r = await fetch(`${adres}/chat/completions`, {
      method: 'POST', headers: { Authorization: `Bearer ${anahtar}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ model: gemini ? model.slice(7) : model, messages: gecmisHazirla(mesajlar, saglayici(model)),
        ...(gemini ? { max_tokens: 24000 } : { temperature: 0.2, max_tokens: 12000 }), ...(tools.length ? { tools } : {}) }),
      signal: AbortSignal.any([sinyal, AbortSignal.timeout(istekSuresiMs)]),
    });
    j = await r.json();
    if (Array.isArray(j)) j = j[0]; // Gemini hataları dizi içinde dönebilir
  } catch (e) {
    if (sinyal.aborted) throw new IstekHatasi('Durduruldu.', true);
    throw new IstekHatasi(e.name === 'TimeoutError' ? 'süresinde yanıt vermedi' : `bağlantı hatası (${e.cause?.code || e.message})`, false, false, e.name === 'TimeoutError' ? 10 : 0);
  }
  const h = j && j.error;
  if (!r.ok || h) {
    const kod = Number(h?.code) || r.status;
    const m = `${h?.message || ''} ${h?.metadata?.raw || ''}`.trim().slice(0, 200);
    if (gemini) {
      if (kod === 401 || kod === 403 || (kod === 400 && /api.?key/i.test(m))) throw new IstekHatasi(`Gemini anahtarı kabul edilmedi: ${m}`, false, true);
      throw new IstekHatasi(kod === 429 ? 'Gemini sınırı doldu ya da yoğun (429)' : `hata ${kod}: ${m}`, false, false, DINLENME(kod));
    }
    if (kod === 401) throw new IstekHatasi('OpenRouter anahtarı geçersiz.', false, true);
    if (kod === 402) throw new IstekHatasi(`OpenRouter kredi istiyor: ${m}`, true);
    if (kod === 429 && /per-day|per day|daily/i.test(m)) throw new IstekHatasi('OpenRouter günlük ücretsiz istek sınırı doldu. Sınır her gün 03.00\'te yenilenir.', false, true);
    throw new IstekHatasi(kod === 429 ? 'yoğun (429)' : `hata ${kod}: ${m}`, false, false, DINLENME(kod));
  }
  if (!modelUyuyor(model, j.model)) throw new IstekHatasi(`Yanıt başka modelden geldi: istenen ${model}, gelen ${j.model}`, true);
  if (Number(j.usage?.cost) > 0) throw new IstekHatasi(`Ücretsiz olması gereken istek ücretlendirildi: ${j.usage.cost} $`, true);
  const mesaj = j.choices?.[0]?.message;
  if (!mesaj || (!String(mesaj.content || '').trim() && !mesaj.tool_calls?.length)) throw new IstekHatasi('boş yanıt');
  if (j.choices[0].finish_reason === 'length') throw new IstekHatasi('yanıt yarım kesildi');
  return { mesaj, usage: j.usage || {} };
}
const bekle = (ms, sinyal) => new Promise((r) => { const t = setTimeout(r, ms); sinyal.addEventListener('abort', () => { clearTimeout(t); r(); }, { once: true }); });

/* a: { saglayicilar: { ad: { adres, anahtar, bos? } }, dinlenen?: Map(model -> ms), modeller, mesajlar, kutu|null, maxTur, sinyal, satir(metin), istekOldu(), sonKontrol(metin)->uyarı|null, turBeklemeMs } */
async function ajanCalistir(a) {
  const s = { metin: '', model: null, modeller: [], gecisler: [], redler: [], hata: '', token: { girdi: 0, cikti: 0, onbellekOkuma: 0, onbellekYazma: 0 }, istek: 0, mesajlar: a.mesajlar };
  const kapali = new Set(Object.entries(a.saglayicilar).filter(([, v]) => !v.anahtar || v.bos).map(([k]) => k));
  let sira = a.modeller.filter((m) => !kapali.has(saglayici(m))), hatirlatildi = false, sonSaglayiciHatasi = '';
  const tools = a.kutu ? araclar(a.kutu.yetki) : [];

  async function yanitAl() {
    if (!sira.length) throw new IstekHatasi('Bugünkü ücretsiz istek hakkı bitti.');
    for (let gecis = 0; gecis < 2; gecis++) {
      const bitis = (m) => a.dinlenen?.get(m) || 0;
      const uyanik = sira.filter((m) => bitis(m) <= Date.now());
      // Hepsi dinleniyorsa ya da ikinci turdaysak yalnızca en erken dönecek iki model denenir.
      const adaylar = !gecis && uyanik.length ? uyanik : [...sira].sort((x, y) => bitis(x) - bitis(y)).slice(0, 2);
      for (const model of adaylar) {
        const sg = saglayici(model);
        if (kapali.has(sg)) continue;
        a.satir(`düşünüyor (${kisaAd(model)})`);
        s.istek++; a.istekOldu();
        try {
          const y = await istekAt({ ...a.saglayicilar[sg], mesajlar: s.mesajlar, sinyal: a.sinyal, model, tools });
          a.dinlenen?.delete(model);
          sira = [model, ...sira.filter((m) => m !== model)]; // çalışan modelde kal
          s.model = model;
          if (!s.modeller.includes(model)) s.modeller.push(model);
          s.token.girdi += (y.usage.prompt_tokens || 0) - (y.usage.prompt_tokens_details?.cached_tokens || 0);
          s.token.onbellekOkuma += y.usage.prompt_tokens_details?.cached_tokens || 0;
          s.token.cikti += y.usage.completion_tokens || 0;
          return y.mesaj;
        } catch (e) {
          if (!(e instanceof IstekHatasi) || e.durdur) throw e;
          s.gecisler.push({ model, neden: e.message });
          if (e.dinlenDk) a.dinlenen?.set(model, Date.now() + e.dinlenDk * 60000);
          if (e.saglayiciBitti) {
            kapali.add(sg); sonSaglayiciHatasi = e.message;
            sira = sira.filter((m) => saglayici(m) !== sg);
            if (!sira.length) throw new IstekHatasi(e.message, true);
          }
          a.satir(`UYARI: ${kisaAd(model)} ${e.message}, sıradaki model deneniyor`);
        }
      }
      if (gecis === 0) { a.satir('UYARI: hiçbir model yanıt vermedi, kısa süre beklenip yeniden denenecek'); await bekle(a.turBeklemeMs ?? 20000, a.sinyal); }
    }
    throw new IstekHatasi(`Ücretsiz modellerin hiçbiri yanıt vermedi. Biraz sonra tekrar dene. ${sonSaglayiciHatasi}`.trim());
  }

  try {
    for (let tur = 0; tur < a.maxTur; tur++) {
      const m = await yanitAl();
      const cagrilar = m.tool_calls || [];
      s.mesajlar.push({ kaynak: saglayici(s.model), role: 'assistant', content: m.content || '', ...(cagrilar.length ? { tool_calls: cagrilar } : {}) });
      if (!cagrilar.length) {
        s.metin = m.content.trim();
        const uyari = a.sonKontrol && a.sonKontrol(s.metin);
        if (!uyari || hatirlatildi) return s;
        hatirlatildi = true;
        a.satir('rapor biçimi düzeltiliyor');
        s.mesajlar.push({ role: 'user', content: uyari });
        continue;
      }
      for (const c of cagrilar) {
        if (a.sinyal.aborted) throw new IstekHatasi('Durduruldu.', true);
        const ad = c.function?.name || '';
        let sonuc;
        try {
          let g;
          try { g = JSON.parse(c.function?.arguments || '{}') || {}; } catch { throw new Error('Araç girdisi geçerli JSON değil.'); }
          a.satir(aracCumlesi(ad, g));
          try { sonuc = aracCalistir(a.kutu || { yetki: 'yok' }, ad, g); } catch (e) {
            if (e instanceof Red) { s.redler.push(`${ad}: ${g.yol || g.klasor || ''}`); a.satir(`REDDEDİLDİ: ${ad} ${g.yol || g.klasor || ''}`); }
            throw e;
          }
        } catch (e) { sonuc = `HATA: ${e.message}`; }
        s.mesajlar.push({ role: 'tool', tool_call_id: c.id, content: sonuc });
      }
    }
    s.hata = `Adım sınırı doldu (${a.maxTur}).`;
  } catch (e) { s.hata = e.message; }
  return s;
}

module.exports = { ajanCalistir, aracCalistir, guvenliYol, modelGecerli, modelUyuyor, gecmisHazirla, kisaAd, numarala, metinOku, gercekYol, icinde, Red };
