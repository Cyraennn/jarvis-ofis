'use strict';
// Göreve eklenen dosyaların yazısını çıkarır: düz metin, PDF (pdftotext), Word ve PowerPoint. Dış paket yok.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const crypto = require('node:crypto');
const { execFile } = require('node:child_process');

const METIN = /\.(txt|md|csv|json|js|ts|py|cs|gd|java|c|cpp|h|html|css|xml|yml|yaml|sql|srt)$/i;
const hata = (m) => Object.assign(new Error(m), { kod: 400 });

// Zip merkez dizininden istenen dosyaları okur (docx ve pptx birer zip'tir).
function zipOku(b, uygun) {
  let e = b.length - 22;
  while (e >= 0 && b.readUInt32LE(e) !== 0x06054b50) e--;
  if (e < 0) throw hata('Dosya bozuk ya da desteklenmiyor.');
  const cikti = [];
  let p = b.readUInt32LE(e + 16), toplam = 0;
  for (let i = 0, n = b.readUInt16LE(e + 10); i < n && b.readUInt32LE(p) === 0x02014b50; i++) {
    const yontem = b.readUInt16LE(p + 10), boy = b.readUInt32LE(p + 20), adBoy = b.readUInt16LE(p + 28), yer = b.readUInt32LE(p + 42);
    const ad = b.toString('utf8', p + 46, p + 46 + adBoy);
    p += 46 + adBoy + b.readUInt16LE(p + 30) + b.readUInt16LE(p + 32);
    if (!uygun(ad)) continue;
    const bas = yer + 30 + b.readUInt16LE(yer + 26) + b.readUInt16LE(yer + 28), ham = b.subarray(bas, bas + boy);
    const d = yontem === 0 ? ham : zlib.inflateRawSync(ham, { maxOutputLength: 30e6 });
    if ((toplam += d.length) > 60e6) throw hata('Dosyanın içeriği çok büyük.');
    cikti.push({ ad, metin: d.toString('utf8') });
  }
  return cikti;
}
const cozXml = (s) => s.replace(/<[^>]+>/g, '').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n)).replace(/&amp;/g, '&');
const paragraflar = (x, p) => x.replace(new RegExp(`</${p}>`, 'g'), '\n').replace(/<(w:tab|w:br|a:br)\b[^>]*>/g, ' ');

function pdfOku(b) {
  const adaylar = ['pdftotext', path.join(process.env.ProgramFiles || '', 'Git', 'mingw64', 'bin', 'pdftotext.exe')];
  const gecici = path.join(os.tmpdir(), `ofis-${crypto.randomBytes(8).toString('hex')}.pdf`);
  fs.writeFileSync(gecici, b);
  const dene = (i) => new Promise((r, x) => execFile(adaylar[i], ['-enc', 'UTF-8', '-layout', gecici, '-'], { windowsHide: true, timeout: 30000, maxBuffer: 30e6 }, (e, o) => {
    if (!e) return r(o);
    if (e.code === 'ENOENT') return i + 1 < adaylar.length ? dene(i + 1).then(r, x) : x(hata('PDF okuyucu (pdftotext) bulunamadı. Git for Windows ile birlikte gelir.'));
    x(hata('PDF okunamadı. Bozuk ya da şifreli olabilir.'));
  }));
  return dene(0).finally(() => fs.rmSync(gecici, { force: true }));
}

async function metinCikar(ad, b) {
  let m;
  if (/\.pdf$/i.test(ad)) m = await pdfOku(b);
  else if (/\.docx$/i.test(ad)) m = zipOku(b, (n) => n === 'word/document.xml').map((x) => cozXml(paragraflar(x.metin, 'w:p'))).join('\n');
  else if (/\.pptx$/i.test(ad)) {
    m = zipOku(b, (n) => /^ppt\/slides\/slide\d+\.xml$/.test(n)).sort((x, y) => x.ad.match(/\d+/)[0] - y.ad.match(/\d+/)[0])
      .map((x, i) => `--- Slayt ${i + 1} ---\n${cozXml(paragraflar(x.metin, 'a:p'))}`).join('\n');
  } else if (METIN.test(ad)) {
    m = new TextDecoder('utf-8').decode(b);
    if (m.includes('\uFFFD')) m = new TextDecoder('windows-1254').decode(b); // eski Türkçe metin dosyaları
  } else throw hata('Bu dosya türü okunamıyor. PDF, Word (docx), PowerPoint (pptx) ya da metin dosyası ekle.');
  m = m.replace(/\r/g, '').replace(/[^\S\n]{3,}/g, '  ').replace(/\n\s*\n\s*\n+/g, '\n\n').trim();
  if (m.replace(/--- Slayt \d+ ---|\s/g, '').length < 20) throw hata('Dosyada yazı bulunamadı. Taranmış sayfa ya da fotoğraf olabilir; bunlar okunamıyor.');
  return m;
}
module.exports = { metinCikar };
