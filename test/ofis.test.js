'use strict';
// OpenRouter yerine yerel sahte bir sunucu kullanılır; ağa çıkılmaz, istek harcanmaz.
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const http = require('node:http');
const S = require('../server.js');
const A = require('../ajan.js');

const gecici = fs.mkdtempSync(path.join(os.tmpdir(), 'ofis-ğü-'));
const klasor = (ad) => { const k = path.join(gecici, ad); fs.mkdirSync(k, { recursive: true }); fs.writeFileSync(path.join(k, 'CLAUDE.md'), `# ${ad}`); return k; };
const ayar = {
  ofis: { ad: 'T', port: 0, ayniAndaGorev: 1, demoGecikmeMs: 5 }, openrouter: { adres: '', anahtarDosyasi: '.yok', turBeklemeMs: 10, dinlenme: false },
  gemini: { adres: '', anahtarDosyasi: '.yok', modeller: ['gemini/gemini-helium'] },
  genelMudur: { ad: 'Jarvis', modeller: ['t/jarvis:free'] }, varsayilan: { modeller: ['t/bir:free', 't/iki:free'], maxTur: 6, zamanAsimiDk: 1 }, ekipler: [],
  calisanlar: [
    { id: 'a', ad: 'A', ekip: 'x', klasor: klasor('işçi'), yetki: 'yazar', denetim: true },
    { id: 'b', ad: 'İşçi Bir', ekip: 'x', klasor: klasor('b'), yetki: 'yazar', denetim: false },
    { id: 'v', ad: 'V', ekip: 'x', rol: 'denetci', klasor: klasor('v'), yetki: 'okur', modeller: ['t/bir:free', 't/denetci:free'] }],
  yasakKlasorler: [path.join(gecici, 'yasak')],
};
const { metinCikar } = require('../ekler.js');
const veriKlasoru = path.join(gecici, 'veri');

const cagrilar = [];
const rapor = (d) => `## Ne yaptım\niş\n## Dosyalar\n${d}\n## Emin olmadıklarım\nyok\n## Onay bekleyenler\nyok`;
const arac = (ad, g) => ({ content: '', tool_calls: [{ id: 'c1', type: 'function', function: { name: ad, arguments: JSON.stringify(g) } }] });
// Senaryoyu görev metnindeki [etiket] belirler.
function senaryo(b) {
  const sistem = b.messages[0].content, ilk = b.messages[1].content, son = b.messages.at(-1);
  if (sistem.startsWith("Sen Jarvis'sin")) {
    if (ilk.includes('[jarvis-bozuk]')) return { content: 'tahminim teklif' };
    if (ilk.includes('[jarvis-uydurma]')) return { content: '{"ozet":"x","adimlar":[{"calisan":"friday","gorev":"y"}]}' };
    if (ilk.includes('[jarvis-ad]')) return { content: '{"ozet":"x","adimlar":[{"calisan":"İşçi Bir","gorev":"y"}]}' };
    if (ilk.includes('[jarvis-yok]')) return { content: '{"ozet":"kimsenin işi değil","adimlar":[]}' };
    if (ilk.includes('[zincir]')) return { content: '{"ozet":"iki iş","adimlar":[{"calisan":"a","gorev":"yaz"},{"calisan":"b","gorev":"sürdür"}]}' };
    return { content: '```json\n{"ozet":"tamam","adimlar":[{"calisan":"a","gorev":"yaz"}]}\n```' };
  }
  if (sistem.startsWith('# v')) {
    const k = (karar, kanitlar) => ({ content: JSON.stringify({ karar, ozet: 'öz', bulgular: ['b'], kanitlar }) });
    if (ilk.includes('[v-kanitsiz]')) return k('GEÇTİ', []);
    if (ilk.includes('[v-uydurma]')) return k('GEÇTİ', [{ dosya: 'cikti.txt', satir: 1, alinti: 'dosyada olmayan söz' }]);
    if (ilk.includes('[v-duzelt]')) return k('DÜZELT', []);
    if (ilk.includes('[v-coker]')) return { kod: 500 };
    return k('GEÇTİ', [{ dosya: 'cikti.txt', satir: 1, alinti: 'ğüşıöç İ' }]);
  }
  if (ilk.includes('[bekle]')) return { bekle: 30000 };
  if (ilk.includes('[baska-model]')) return { content: rapor('yok'), model: 'baska/model' };
  if (ilk.includes('[ucretli]')) return { content: rapor('yok'), cost: 0.01 };
  if (ilk.includes('[ortada-biter]') && b.model !== 'gemini-helium' && son.role !== 'user') return { kod: 429, mesaj: 'free-models-per-day' };
  if (ilk.includes('[gunluk]') && b.model !== 'gemini-helium') return { kod: 429, mesaj: 'Rate limit exceeded: free-models-per-day' };
  if (ilk.includes('[yogun]') && b.model === 't/bir:free') return { kod: 429, mesaj: 'upstream busy' };
  if (ilk.includes('[hep-yogun]')) return { kod: 429, mesaj: 'busy' };
  if (ilk.includes('[yok-dosya]')) return { content: rapor('- `hayali.txt`') };
  if (ilk.includes('[kacak]') && son.role === 'user') return arac('dosya_yaz', { yol: '../kacak.txt', icerik: 'x' });
  if (ilk.includes('[kacak]')) return { content: rapor('yok') };
  if (son.role === 'user' && !son.content.startsWith('Daha önce çalıştırılan araç')) {
    // Var olan dosya okunmadan yazılamaz; sahte model de gerçek çalışan gibi önce okur.
    const oku = arac('dosya_oku', { yol: 'cikti.txt' }), yaz = arac('dosya_yaz', { yol: 'cikti.txt', icerik: 'ğüşıöç İ\n' });
    yaz.tool_calls[0].id += '-yaz';
    return ilk.includes('[okumadan]') ? yaz : { ...yaz, tool_calls: [...oku.tool_calls, ...yaz.tool_calls] };
  }
  return { content: rapor('- `cikti.txt`') };
}
const sahte = http.createServer((req, res) => {
  if (req.url === '/key') return res.end(JSON.stringify({ data: { free_model_daily_requests: { used: 8, limit: 50, remaining: 42 } } }));
  let d = '';
  req.setEncoding('utf8').on('data', (p) => { d += p; }).on('end', () => {
    const b = JSON.parse(d);
    cagrilar.push({ ...b, yetki: req.headers.authorization, yol: req.url });
    const s = senaryo(b);
    const yaz = () => { res.writeHead(s.kod || 200, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(s.kod ? { error: { code: s.kod, message: s.mesaj || 'x' } }
      : { model: s.model || b.model, choices: [{ finish_reason: 'stop', message: { role: 'assistant', content: s.content, tool_calls: s.tool_calls } }], usage: { prompt_tokens: 10, completion_tokens: 5, cost: s.cost || 0 } })); };
    if (s.bekle) { const t = setTimeout(yaz, s.bekle); res.on('close', () => { clearTimeout(t); koptu++; }); } else yaz();
  });
});
let o, port, koptu = 0, anahtar = 'deneme-anahtari', gemAnahtar = '';
before(async () => {
  await new Promise((r) => sahte.listen(0, '127.0.0.1', r));
  ayar.openrouter.adres = `http://127.0.0.1:${sahte.address().port}`;
  ayar.gemini.adres = `${ayar.openrouter.adres}/gem`;
  o = S.ofisOlustur({ ayar, veriKlasoru, anahtarOku: (ad) => ad === 'gemini' ? gemAnahtar : anahtar });
  await new Promise((r) => o.sunucu.listen(0, '127.0.0.1', r));
  port = o.sunucu.address().port;
});
after(async () => { o.kapat(); sahte.close(); sahte.closeAllConnections(); await o.kayitBekle(); fs.rmSync(gecici, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 }); });

const bekleBit = async (id, kosul = (g) => g.bitis) => {
  for (let i = 0; i < 400; i++) { const g = o.gorevler().find((x) => x.id === id); if (kosul(g)) return g; await new Promise((r) => setTimeout(r, 25)); }
  throw new Error('görev bitmedi');
};
const ver = (metin, hedef = 'a', demo = false) => bekleBit(o.gorevEkle({ metin, hedef, demo }).id);
const istek = (yontem, yol, basliklar = {}, govde) => new Promise((r, x) => {
  const q = http.request({ host: '127.0.0.1', port, method: yontem, path: yol, headers: basliklar }, (y) => { let d = ''; y.on('data', (p) => { d += p; }); y.on('end', () => r({ kod: y.statusCode, d })); });
  q.on('error', x); q.end(govde);
});

test('istek güvenliği: anahtar, Origin, Host', async () => {
  const g = JSON.stringify({ metin: 'x', hedef: 'b', demo: true });
  assert.equal((await istek('POST', '/api/gorev', {}, g)).kod, 403);
  assert.equal((await istek('POST', '/api/oda', {}, '')).kod, 403);
  assert.equal((await istek('POST', '/api/gorev', { 'X-Ofis-Anahtar': 'yanlis' }, g)).kod, 403);
  assert.equal((await istek('POST', '/api/gorev', { 'X-Ofis-Anahtar': o.anahtar, Origin: 'https://kotu.example' }, g)).kod, 403);
  assert.equal((await istek('GET', '/', { Host: 'kotu.example' })).kod, 403);
  assert.equal((await istek('GET', '/api/durum', { Host: 'kotu.example' })).kod, 403);
  assert.equal((await istek('POST', '/api/gorev', { 'X-Ofis-Anahtar': o.anahtar }, 'bozuk')).kod, 400);
  assert.equal((await istek('POST', '/api/gorev', { 'X-Ofis-Anahtar': o.anahtar, Origin: `http://127.0.0.1:${port}` }, g)).kod, 201);
  assert.equal(o.sunucu.address().address, '127.0.0.1');
});
test('demo modele istek atmaz ve kaydedilmez', async () => {
  const once = cagrilar.length;
  assert.equal((await ver('demo işi', 'otomatik', true)).durum, 'bitti');
  assert.equal(cagrilar.length, once);
  await o.kayitBekle();
  const y = path.join(veriKlasoru, 'gorevler.json');
  assert.ok(!fs.existsSync(y) || !fs.readFileSync(y, 'utf8').includes('demo işi'));
});
test('tam akış: araç, Türkçe, farklı denetçi modeli, kayıt; anahtar hiçbir yere sızmaz', async () => {
  const once = cagrilar.length;
  const g = await ver('Türkçe "tırnak" ğüşıöç İ');
  assert.equal(g.durum, 'bitti', g.hata);
  assert.equal(g.adimlar[0].denetim.karar, 'GEÇTİ');
  assert.equal(fs.readFileSync(path.join(ayar.calisanlar[0].klasor, 'cikti.txt'), 'utf8'), 'ğüşıöç İ\n');
  const y = cagrilar.slice(once);
  assert.deepEqual(y.map((c) => c.model), ['t/bir:free', 't/bir:free', 't/denetci:free']);
  assert.ok(y[0].messages[1].content.includes('Türkçe "tırnak" ğüşıöç İ'));
  assert.equal(y[0].yetki, `Bearer ${anahtar}`);
  assert.equal(g.istek, 3);
  assert.equal(g.token.girdi, 30);
  await o.kayitBekle();
  const kayit = fs.readFileSync(path.join(veriKlasoru, 'gorevler.json'), 'utf8');
  assert.equal(JSON.parse(kayit).find((x) => x.id === g.id).durum, 'bitti');
  assert.ok(!kayit.includes(anahtar) && !JSON.stringify(o.durumVer()).includes(anahtar));
});
test('yoğun modelden geçiş yapılır ve gizlenmez', async () => {
  const g = await ver('[yogun]', 'b');
  assert.equal(g.durum, 'bitti', g.hata);
  assert.deepEqual(g.adimlar[0].modeller, ['t/iki:free']);
  assert.match(g.adimlar[0].uyarilar.join(), /Model geçişi: bir \(yoğun \(429\)\)/);
  assert.equal((await ver('[hep-yogun]', 'b')).durum, 'hata');
});
test('başka model, ücretli istek ve günlük sınır görevi hemen durdurur', async () => {
  for (const [m, beklenen] of [['[baska-model]', /başka modelden/], ['[ucretli]', /ücretlendirildi/], ['[gunluk]', /günlük ücretsiz/]]) {
    const once = cagrilar.length;
    const g = await ver(m);
    assert.equal(g.durum, 'hata');
    assert.match(g.hata, beklenen);
    assert.equal(cagrilar.length, once + 1);
  }
});
test('hayali dosya: bir uyarı, sonra HATA; Veronica çağrılmaz', async () => {
  const once = cagrilar.length;
  const g = await ver('[yok-dosya]');
  assert.equal(g.durum, 'hata');
  assert.match(g.hata, /dosya yok: hayali/);
  assert.equal(cagrilar.length, once + 2);
});
test('klasör dışına yazma reddedilir ve kayda geçer', async () => {
  const g = await ver('[kacak]', 'b');
  assert.equal(g.adimlar[0].redler.length, 1);
  assert.ok(!fs.existsSync(path.join(gecici, 'kacak.txt')));
});
test('dosya araçları: sınır, korunan dosyalar, bağlantı, yedek', () => {
  const k = klasor('kutu');
  fs.writeFileSync(path.join(k, 'profil.md'), 'p'); fs.writeFileSync(path.join(k, '.env'), 'GIZLI=1'); fs.writeFileSync(path.join(k, 'kod.gd'), 'bir\r\niki\r\n');
  fs.symlinkSync(gecici, path.join(k, 'bag'), 'junction');
  const kutu = { klasor: k, yetki: 'yazar', korunan: ['profil.md'], yedekKlasoru: path.join(gecici, 'yedek'), okunan: new Set(), yazilanlar: [], yedekler: new Set() };
  const red = (ad, g, n = kutu) => assert.throws(() => A.aracCalistir(n, ad, g), A.Red, `${ad} ${JSON.stringify(g)}`);
  for (const yol of ['../b/CLAUDE.md', path.join(gecici, 'b', 'CLAUDE.md'), 'bag/b/CLAUDE.md', 'bag/yeni.txt', '.env', '.env::$DATA', '.git/config', 'x/../../b/CLAUDE.md', 'NUL', 'profil.md.']) {
    red('dosya_oku', { yol }); red('dosya_yaz', { yol, icerik: 'x' });
  }
  for (const yol of ['CLAUDE.md', 'claude.md', 'profil.md', 'PROFIL.MD', './x/../profil.md', 'profil.md:x']) red('dosya_yaz', { yol, icerik: 'x' });
  red('dosya_yaz', { yol: 'a.txt', icerik: 'x' }, { ...kutu, yetki: 'okur' });
  red('komut', { komut: 'dir' });
  assert.ok(!A.aracCalistir(kutu, 'dosya_listele', {}).includes('.env'));
  assert.throws(() => A.aracCalistir(kutu, 'dosya_yaz', { yol: 'kod.gd', icerik: 'x' }), /önce dosya_oku/);
  assert.throws(() => A.aracCalistir(kutu, 'dosya_duzenle', { yol: 'kod.gd', eski: 'yok', yeni: 'x' }), /0 kez/);
  A.aracCalistir(kutu, 'dosya_duzenle', { yol: 'kod.gd', eski: 'bir\niki', yeni: '$& üç' });
  assert.equal(fs.readFileSync(path.join(k, 'kod.gd'), 'utf8'), '$& üç\r\n');
  assert.equal(fs.readFileSync(path.join(gecici, 'yedek', 'kod.gd'), 'utf8'), 'bir\r\niki\r\n');
});
test('dosya kontrolü: boş, eski, klasör dışı ve okunamayan satır', () => {
  const k = klasor('dosya');
  fs.writeFileSync(path.join(k, 'bos.txt'), '');
  fs.writeFileSync(path.join(k, 'eski.txt'), 'x');
  fs.utimesSync(path.join(k, 'eski.txt'), 1000, 1000);
  const h = (s) => S.dosyaKontrolu(`## Dosyalar\n${s}\n## Emin olmadıklarım`, k, Date.now()).hatalar.length;
  for (const s of ['- `bos.txt`', '- `eski.txt`', '- `../b/CLAUDE.md`', '- bir dosya yazdım']) assert.equal(h(s), 1, s);
  assert.equal(h('yok'), 0);
  assert.equal(S.dosyaKontrolu('başlıksız', k, 0).hatalar.length, 1);
});
test('Veronica: kanıtsız ya da uydurma kanıtlı GEÇTİ kabul edilmez', async () => {
  for (const m of ['[v-kanitsiz]', '[v-uydurma]', '[v-coker]']) {
    const g = await ver(m);
    assert.equal(g.durum, 'onay');
    assert.equal(g.adimlar[0].denetim.karar, 'DENETLENEMEDİ');
  }
});
test('az önceki görevin dosyası bu görevde yazılmış sayılmaz', async () => {
  assert.equal((await ver('iş', 'b')).durum, 'bitti');
  const g = await ver('[okumadan]', 'b');
  assert.equal(g.durum, 'hata');
  assert.match(g.hata || g.adimlar[0].hata, /bu görevde değişmemiş/);
});
test('DÜZELT en fazla bir kez geri döner', async () => {
  const once = cagrilar.length;
  const g = await ver('[v-duzelt]');
  assert.equal(g.durum, 'onay');
  assert.equal(cagrilar.slice(once).filter((c) => c.messages[0].content.startsWith('# v')).length, 2);
});
test('Jarvis: geçerli yönlendirme, geçersizde bir tekrar sonra kullanıcıya', async () => {
  const g = await ver('iş', 'otomatik');
  assert.equal(g.durum, 'bitti', g.hata);
  assert.equal(g.adimlar[0].calisan, 'a');
  for (const [m, n] of [['[jarvis-bozuk]', 2], ['[jarvis-uydurma]', 2], ['[jarvis-yok]', 1]]) {
    const once = cagrilar.length;
    const x = await ver(m, 'otomatik');
    assert.equal(x.durum, 'onay');
    assert.equal(x.adimlar.length, 0);
    assert.equal(cagrilar.length, once + n);
  }
});
test('kuyruk tek tek ilerler, durdurma isteği gerçekten keser', async () => {
  const g1 = o.gorevEkle({ metin: '[bekle]', hedef: 'b' });
  const g2 = o.gorevEkle({ metin: 'ikinci', hedef: 'b' });
  const g3 = o.gorevEkle({ metin: 'üçüncü', hedef: 'b' });
  await bekleBit(g1.id, () => cagrilar.at(-1).messages[1].content.includes('[bekle]'));
  assert.equal(g2.durum, 'sirada');
  const once = koptu;
  assert.equal((await istek('POST', `/api/gorev/${g3.id}/durdur`, { 'X-Ofis-Anahtar': o.anahtar })).kod, 200);
  assert.equal((await istek('POST', `/api/gorev/${g1.id}/durdur`, { 'X-Ofis-Anahtar': o.anahtar })).kod, 200);
  await bekleBit(g1.id);
  assert.equal(g1.durum, 'durduruldu');
  await bekleBit(g2.id);
  assert.equal(koptu, once + 1);
  assert.equal(g2.durum, 'bitti');
  assert.equal(g3.durum, 'durduruldu');
});
test('anahtar yoksa gerçek görev kabul edilmez, demo edilir', async () => {
  const eski = anahtar; anahtar = '';
  try {
    assert.throws(() => o.gorevEkle({ metin: 'x', hedef: 'b' }), /anahtarı yok/);
    assert.equal((await ver('x', 'b', true)).durum, 'bitti');
  } finally { anahtar = eski; }
});
test('yasak klasör: içi, üstü, büyük harf ve bağlantı', () => {
  const y = path.join(gecici, 'yasak');
  const ic = path.join(y, 'alt');
  fs.mkdirSync(ic, { recursive: true });
  const bag = path.join(gecici, 'baglanti');
  fs.symlinkSync(y, bag, 'junction');
  for (const k of [y, ic, gecici, bag, ...(process.platform === 'win32' ? [y.toUpperCase()] : [])]) assert.ok(S.yasakEslesmesi(k, [y]), k);
  assert.equal(S.yasakEslesmesi(path.join(gecici, 'yasak2'), [y]), null);
  fs.writeFileSync(path.join(ic, 'CLAUDE.md'), 'x');
  assert.throws(() => S.ofisOlustur({ veriKlasoru, ayar: { ...ayar, calisanlar: [{ ...ayar.calisanlar[0], klasor: ic }] } }), /yasaklı/);
});
test('yalnızca sabit adlı ücretsiz modeller kabul edilir', () => {
  for (const m of ['z-ai/glm-5.3', 'anthropic/claude-x:free', 'openrouter/free', '~z-ai/glm-latest:free', 'sonnet']) assert.ok(!A.modelGecerli(m), m);
  assert.ok(A.modelGecerli('z-ai/glm-5.3:free'));
});
test('gerçek ayar dosyası geçerli', () => {
  assert.deepEqual(S.ayarDogrula(JSON.parse(fs.readFileSync(path.join(__dirname, '../ofis.config.json'), 'utf8'))), []);
});
test('kalan günlük hak OpenRouter yanıtından okunur, anahtar dışarı çıkmaz', async () => {
  await o.hakOku();
  await new Promise((r) => setTimeout(r, 50));
  const { d } = await istek('GET', '/api/durum');
  assert.deepEqual(JSON.parse(d).hak, { kalan: 42, sinir: 50 });
  assert.ok(!d.includes(anahtar));
});
test('OpenRouter hakkı bitince Gemini devralır, geçiş görünür, anahtarlar karışmaz', async () => {
  gemAnahtar = 'gem-anahtari';
  try {
    fs.rmSync(path.join(ayar.calisanlar[1].klasor, 'cikti.txt'), { force: true });
    const n = cagrilar.length;
    const g = await ver('[gunluk]', 'b');
    assert.equal(g.durum, 'bitti', g.hata);
    assert.deepEqual(g.adimlar[0].modeller, ['gemini/gemini-helium']);
    assert.match(g.adimlar[0].uyarilar.join(), /günlük ücretsiz/);
    const yeni = cagrilar.slice(n);
    assert.equal(yeni.filter((c) => !c.yol.startsWith('/gem')).length, 1);
    for (const c of yeni) assert.equal(c.yetki, c.yol.startsWith('/gem') ? 'Bearer gem-anahtari' : 'Bearer deneme-anahtari');
    fs.rmSync(path.join(ayar.calisanlar[1].klasor, 'cikti.txt'), { force: true });
    const x = await ver('[ortada-biter]', 'b'); // araç çağrısından sonra sağlayıcı değişir
    assert.equal(x.durum, 'bitti', x.hata);
    const gem = cagrilar.at(-1);
    assert.ok(gem.yol.startsWith('/gem'));
    assert.ok(!gem.messages.some((m) => m.role === 'tool' || m.tool_calls || m.kaynak));
    assert.match(gem.messages.at(-1).content, /dosya_yaz[\s\S]*Tamam/);
  } finally { gemAnahtar = ''; }
});
test('Gemini: yalnızca ücretsiz katmandaki modeller, kendi imzası korunur', () => {
  for (const m of ['gemini/gemini-4-carbon', 'gemini/gemini-4-neon', 'gemini/gemini-flash-latest']) assert.ok(!A.modelGecerli(m), m);
  assert.ok(A.modelGecerli('gemini/gemini-helium'));
  const c = { id: '1', type: 'function', function: { name: 'dosya_oku', arguments: '{}' }, extra_content: { google: { thought_signature: 'imza' } } };
  const m = [{ kaynak: 'gemini', role: 'assistant', content: '', tool_calls: [c] }, { role: 'tool', tool_call_id: '1', content: 'x' }];
  assert.equal(A.gecmisHazirla(m, 'gemini')[0].tool_calls[0].extra_content.google.thought_signature, 'imza');
  assert.ok(!JSON.stringify(A.gecmisHazirla(m, 'openrouter')).includes('imza'));
});
const post = (yol, g) => istek('POST', yol, { 'X-Ofis-Anahtar': o.anahtar }, JSON.stringify(g || {}));
test('yoğun ya da kalkmış model dinlendirilir, sonraki istekte atlanır', async () => {
  const dinlenen = new Map();
  const cagir = () => A.ajanCalistir({ saglayicilar: { openrouter: { adres: ayar.openrouter.adres, anahtar: 'x' } }, dinlenen, modeller: ['t/bir:free', 't/iki:free'], kutu: null, maxTur: 2,
    mesajlar: [{ role: 'system', content: 's' }, { role: 'user', content: '[yogun] [yok-dosya]' }], sinyal: new AbortController().signal, satir() {}, istekOldu() {}, turBeklemeMs: 5 });
  assert.equal((await cagir()).istek, 2);
  assert.equal((await cagir()).istek, 1);
  assert.ok(dinlenen.has('t/bir:free') && !dinlenen.has('t/iki:free'));
  dinlenen.set('t/iki:free', Date.now() + 1000); // hepsi dinleniyorsa yine de denenir
  assert.equal((await cagir()).hata, '');
});
test('hızlı görevde Veronica çağrılmaz', async () => {
  fs.rmSync(path.join(ayar.calisanlar[0].klasor, 'cikti.txt'), { force: true });
  const n = cagrilar.length;
  const g = await bekleBit(o.gorevEkle({ metin: 'x', hedef: 'a', hizli: true }).id);
  assert.equal(g.durum, 'bitti', g.hata);
  assert.ok(!cagrilar.slice(n).some((c) => c.messages[0].content.startsWith('# v')));
});
test('ek belge çalışana gider; dosya okuma, düzelttirme ve kabul çalışır', async () => {
  const icerik = Buffer.from('Ders notu: Wilson ilkeleri 14 maddedir, ğüşıöç.').toString('base64');
  assert.equal((await istek('POST', '/api/ek', {}, '{}')).kod, 403);
  assert.equal((await post('/api/ek', { ad: 'x.exe', icerik })).kod, 400);
  const e = JSON.parse((await post('/api/ek', { ad: '..\\..\\not.txt', icerik })).d);
  assert.equal(e.ad, 'not.txt');
  assert.equal((await post('/api/gorev', { metin: 'x', hedef: 'a', ekler: [{ id: '../../gorevler' }] })).kod, 400);
  fs.rmSync(path.join(ayar.calisanlar[0].klasor, 'cikti.txt'), { force: true });
  let n = cagrilar.length;
  const g = await bekleBit(JSON.parse((await post('/api/gorev', { metin: '[v-kanitsiz]', hedef: 'a', ekler: [e] })).d).id);
  assert.match(cagrilar[n].messages[1].content, /Wilson ilkeleri 14 maddedir/);
  assert.equal(g.durum, 'onay');
  const yol = `/api/gorev/${g.id}/dosya/0/0`;
  assert.equal((await istek('GET', yol)).kod, 403);
  assert.deepEqual(JSON.parse((await istek('GET', yol, { 'X-Ofis-Anahtar': o.anahtar })).d), { ad: 'cikti.txt', metin: 'ğüşıöç İ\n' });
  assert.equal((await istek('GET', `/api/gorev/${g.id}/dosya/0/7`, { 'X-Ofis-Anahtar': o.anahtar })).kod, 404);
  await post(`/api/gorev/${g.id}/kabul`);
  assert.equal(g.durum, 'bitti');
  assert.equal(o.durumVer().calisanlar.find((c) => c.id === 'a').durum, 'bosta');
  n = cagrilar.length;
  fs.rmSync(path.join(ayar.calisanlar[0].klasor, 'cikti.txt'), { force: true });
  const h = o.gorevEkle({ metin: 'daha kısa yaz', devam: g.id });
  assert.equal(h.hedef, 'a');
  await bekleBit(h.id);
  assert.match(cagrilar[n].messages[1].content, /<onceki_rapor>[\s\S]*Wilson ilkeleri/);
});
test('ekler: Türkçe eski kodlama ve yazısız dosya', async () => {
  assert.equal(await metinCikar('a.txt', Buffer.from([0xfe, 0x69, 0xf0, 0xfd, ...Buffer.from(' Turkce eski dosya metni')])), 'şiğı Turkce eski dosya metni');
  await assert.rejects(metinCikar('a.txt', Buffer.from('  ')), /yazı bulunamadı/);
  await assert.rejects(metinCikar('a.docx', Buffer.from('zip değil, bozuk bir dosya içeriği')), /bozuk/);
});
test('Jarvis kimlik yerine tam adı yazarsa kabul edilir', async () => {
  const n = cagrilar.length;
  const g = await bekleBit(o.gorevEkle({ metin: '[jarvis-ad]', hedef: 'otomatik' }).id);
  assert.equal(g.adimlar[0].calisan, 'b', g.hata);
  assert.equal(cagrilar.slice(n).filter((c) => c.messages[0].content.startsWith("Sen Jarvis'sin")).length, 1);
});
test('okur yetkili çalışan ayrı tanımla çalışır ama dosya yazamaz', async () => {
  const w = ayar.calisanlar.find((c) => c.id === 'b'), eski = { ...w };
  const tanim = path.join(gecici, 'tanim'); fs.mkdirSync(tanim); fs.writeFileSync(path.join(tanim, 'CLAUDE.md'), '# ayrı tanım');
  Object.assign(w, { klasor: ayar.calisanlar[0].klasor, tanimKlasoru: tanim, yetki: 'okur' });
  try {
    fs.rmSync(path.join(w.klasor, 'cikti.txt'), { force: true });
    const n = cagrilar.length;
    const g = await bekleBit(o.gorevEkle({ metin: 'x', hedef: 'b' }).id);
    assert.match(cagrilar[n].messages[0].content, /# ayrı tanım/);
    assert.ok(!cagrilar[n].tools.some((t) => /yaz|duzenle/.test(t.function.name)));
    assert.equal(g.durum, 'hata');
    assert.ok(!fs.existsSync(path.join(w.klasor, 'cikti.txt')));
  } finally { delete w.tanimKlasoru; Object.assign(w, eski); }
});
test('onay ifadesi', () => {
  assert.ok(S.onayGerekiyor('**ONAY GEREKİYOR**: diyalog'));
  assert.ok(!S.onayGerekiyor('ONAY GEREKİYOR: yok'));
  assert.ok(!S.onayGerekiyor('yok'));
});

test('departmanlar arası: sonraki çalışan öncekinin dosya içeriğini görür', async () => {
  const n = cagrilar.length;
  // Önceki testlerden kalan dosyanın üstüne okunmadan yazılamaz.
  for (const c of ayar.calisanlar.slice(0, 2)) fs.rmSync(path.join(c.klasor, 'cikti.txt'), { force: true });
  const g = await ver('[zincir] iki departman', 'otomatik');
  assert.equal(g.durum, 'bitti');
  assert.deepEqual(g.adimlar.map((a) => a.calisan), ['a', 'b']);
  const b = cagrilar.slice(n).find((c) => c.messages[1].content.includes('sürdür'));
  assert.match(b.messages[1].content, /<onceki_rapor>/);
  assert.match(b.messages[1].content, /ğüşıöç İ/);
});

test('gerçek kadro geçerli: kimlik, klasör, ekip ve karakterler', () => {
  const k = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'ofis.config.json'), 'utf8'));
  assert.deepEqual(S.ayarDogrula(k), []);
  const ekipler = k.ekipler.map((e) => e.id);
  for (const c of k.calisanlar) {
    assert.ok(ekipler.includes(c.ekip), `${c.id}: ekip yok`);
    for (const d of c.kaynaklar || []) assert.ok(fs.existsSync(path.join(c.klasor, d)), `${c.id}: ${d} yok`);
    assert.ok(fs.readFileSync(path.join(c.tanimKlasoru || c.klasor, 'CLAUDE.md'), 'utf8').split('\n').length <= 61, `${c.id}: CLAUDE.md uzun`);
    assert.ok(fs.readFileSync(path.join(c.tanimKlasoru || c.klasor, 'CLAUDE.md'), 'utf8').startsWith(`# ${c.ad}`), `${c.id}: başka çalışanın tanımı`);
  }
  const yuz = [`${k.genelMudur.karakter}/0`, ...k.calisanlar.map((c) => `${c.karakter}/${c.renk || 0}`)];
  assert.equal(new Set(yuz).size, yuz.length);
  assert.equal(ekipler.length, 6);
  for (const e of ekipler) assert.ok(k.calisanlar.filter((c) => c.ekip === e).length >= 4, e);
});

test('açık işler kuralla doğru çalışana gider, kararsız iş Jarvis\'e kalır', () => {
  const k = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'ofis.config.json'), 'utf8')).calisanlar;
  const acik = { shorts: 'python hakkında 40 saniyelik reels metni yaz', web: 'bir kafe için tek sayfalık web sitesi yap', mobil: 'flutterda giriş ekranı kodu yaz',
    sunum: 'öğretim teknolojileri için 8 slaytlık sunum hazırla', matematik: 'x² - 5x + 6 = 0 denklemi nasıl çözülür', soru: '7. sınıf oran orantı için 10 soru hazırla',
    teklif: 'şu ilana teklif yaz: python bot, flutter ve sunum isteniyor', ozet: 'Şu yazışmayı özetle:\nweb sitesi yap dedi', senaryo: 'git hakkında youtube videosu senaryosu yaz',
    ders: 'kariyer planlama dersinden swot analizini anlat', karar: 'laptop ile masaüstünü karşılaştır', yazilim: 'dosyaları tarihe göre adlandıran python betiği yaz',
    ilan: 'bu ilanı incele: 500 TL web sitesi', yayin: 'son videom için başlık yaz', planlama: 'bana haftalık plan çıkar', musteri: 'müşteri pahalı dedi, cevap yaz' };
  for (const [id, m] of Object.entries(acik)) assert.equal(S.kuralSecimi(m, k), id, m);
  for (const m of ['shorts için başlık yaz', 'matematik testi hazırla', 'matematik dersinden kümeleri anlat', 'önce kodu yaz sonra hata ara', 'shorts yazma, uzun video senaryosu yaz',
    'sunum yapan bir python programı yaz', 'merhaba', 'bana yardım et', 'web sitesi için shorts metni yazma', 'oyundaki kodu incele', 'flutter ile react karşılaştır',
    'uzun yapıştırma '.repeat(20) + 'sunum hazırla']) assert.equal(S.kuralSecimi(m, k), null, m);
});
test('kuralla seçilen iş Jarvis modeline istek atmaz', async () => {
  ayar.calisanlar[1].kelimeler = ['açık iş'];
  const n = cagrilar.length;
  const g = await ver('bu açık bir iş', 'otomatik');
  delete ayar.calisanlar[1].kelimeler;
  assert.equal(g.adimlar[0].calisan, 'b', g.hata);
  assert.ok(!cagrilar.slice(n).some((c) => c.messages[0].content.startsWith("Sen Jarvis'sin")));
});
