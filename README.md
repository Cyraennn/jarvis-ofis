# Jarvis Ofis

> **GitHub sürümü hakkında:** Bu depoda yapay zekâ API anahtarları (`.openrouter_anahtar`, `.gemini_anahtar`), görev geçmişi (`veri/`), çalışan çıktıları ve derlenmiş `JarvisOfis.exe` yoktur.
> Kurulum: depoyu `C:\JarvisOfis` klasörüne kopyala (ya da `ofis.config.json` içindeki `klasor` yollarını kendi tam yolunla değiştir), kendi OpenRouter anahtarını `.openrouter_anahtar` dosyasına koy ve `baslat.bat` ile aç. Anahtar olmadan yalnızca **Demo** çalışır.

Proje klasörlerini "çalışan"a dönüştüren yerel ajan ofisi. Yalnızca bu bilgisayardan açılır. Bütün çalışanlar OpenRouter'daki **ücretsiz** modelleri kullanır; Claude kullanılmaz.

## Başlatma
**Uygulama:** Masaüstündeki **Jarvis Ofis** kısayoluna (ya da `JarvisOfis.exe`) çift tıkla. Sunucuyu gizli açar, 3D odayı gösterir; pencere kapanınca sunucu da kapanır. Üstteki **Tarayıcı** düğmesi görev geçmişini tarayıcıda açar. Node.js kurulu olmalı ve exe bu klasörde kalmalıdır.

**Uygulamada neler var**
- **Görevler:** geçmiş listesi. Göreve tıklayınca rapor ve üretilen dosyalar uygulamanın içinde okunur.
- **Dosya ekle:** PDF, Word, PowerPoint ya da metin (en fazla 5 dosya, dosya başına 20 MB). Pencereye sürüklenebilir. Yalnızca yazısı `veri/ekler` altına kaydedilir ve modele gider; bir görevde toplam ilk 80.000 karakter kullanılır. Taranmış sayfa ve fotoğraf okunmaz.
- **Hızlı:** Veronica denetlemez, daha az istek harcar.
- **Düzelttir:** aynı çalışan önceki işin üstüne devam eder. **Kabul et:** onay bekleyen işi kapatır.
- Görev bitince bildirim çıkar. Gece/gündüz, FPS ve Hızlı seçimi hatırlanır.
- Yanıt vermeyen model bir süre atlanır (yoğun: 3 dk, sunucu hatası: 5 dk, zaman aşımı: 10 dk, bulunamadı: 6 saat).

**Şirket katı**
- Altı departmanın yanında toplantı salonu, lobi, kafe, sunucu odası, baskı ve arşiv, dinlenme alanı vardır. Bunlar ortak alandır, çalışanı yoktur.
- Üstteki listeden bir bölüm seçince kamera oraya gider. Sol tuşla sürükle: döndür, sağ tuşla sürükle: kaydır, tekerlek: yakınlaş, çift tıkla: oraya git.
- Lobideki pano ve toplantı ekranı gerçek görev sayılarını, saat gerçek saati gösterir. Sunucu ışıkları görev sürerken hızlanır, "YAYINDA" YouTube bölümü çalışırken yanar. Duvar tahtalarındaki yazılar süstür.
- Boştaki çalışanlar ara sıra kafeye ya da dinlenme alanına gider; görev gelince masaya döner.
- Genel görünümde boştakilerin adı gizlidir; üzerine gelince ya da bölüme yaklaşınca görünür.

Odanın kodu değişirse exe yeniden derlenir:
`& "..\..\Godot_v4.8-stable_win64.exe" --headless --path oda3d --export-release "Windows" ../JarvisOfis.exe`

**Eski yol (siyah pencereyle):** `baslat.bat` dosyasına çift tıkla. Panel http://127.0.0.1:4747 adresinde açılır. Siyah pencereyi kapatınca ofis de çalışan görevler de kapanır.

**Anahtar:** OpenRouter anahtarını bu klasördeki `.openrouter_anahtar` dosyasına tek satır olarak koy. Anahtar git'e girmez, panele gönderilmez.

Önce **Demo** kutusunu işaretleyip dene: hiçbir modele istek atılmaz.

## 3D oda
Paneldeki **3D odayı aç** düğmesi Godot odasını açar. Oda aynı ofise bağlıdır; görev oradan da verilir.

- Sürükle: döndür. Tekerlek: yakınlaş. Karaktere tıkla: modelleri, son görevi ve raporu gör, görevi durdur.
- Yazan karakter çalışıyordur, dosya taşıyan denetime gidiyordur, el kaldıran onay bekliyordur, kırmızı ışık hatadır.
- Yeni çalışan eklenince masası kendiliğinden gelir. Görünüşü ayardaki `karakter` alanı belirler (`male-a`...`male-g`, `female-a`...`female-f`).
- Karakter ve mobilyalar: Kenney (kenney.nl), CC0 lisansı.

## Ücretsiz modellerin sınırı
- OpenRouter hesabına toplamda 10 dolardan az kredi yüklendiyse günde 50, en az 10 dolar yüklendiyse günde 1000 ücretsiz istek vardır (dakikada 20). Kalan hak panelin üstünde yazar. Bu hak aynı hesabı kullanan diğer uygulamalarınla **ortaktır**. Bir teklif görevi en az 4 istek harcar (Jarvis 1, çalışan 2, Veronica 1); iki departmanlı iş en az 7.
- **Tek anahtar yeter.** Sınır hesaba göredir, ek anahtar hak kazandırmaz. Sınırı aşmak için birden çok hesap açmak OpenRouter şartlarına aykırıdır. Dosyada birden çok satır varsa yalnızca ilki kullanılır.
- **İkinci sağlayıcı (Gemini):** Hakkı OpenRouter'dan ayrıdır. Jarvis, kod ve hesap işlerinde önce Gemini, metin işlerinde önce OpenRouter denenir; biri yanıt vermezse öbürüne geçilir. Anahtarı aistudio.google.com/apikey sayfasından al, `.gemini_anahtar` dosyasına tek satır koy. **Faturalandırması açık olmayan bir proje seç**; açıksa Google istekleri ücretlendirir ve ofis bunu göremez.
- Model sırası 2026-12-21 ölçümüne göredir: yanıt veren ve soruları doğru çözen modeller başta, o gün yanıt vermeyenler sonda. Her çalışanın kendi listesi `ofis.config.json` içindeki `modeller` alanındadır.
- Model yoğunsa listedeki sıradaki model denenir. Geçiş gizlenmez, görev kartında yazar.
- Yalnızca adı `:free` ile biten sabit modeller kabul edilir. Yanıt başka modelden ya da ücretli gelirse görev durur.
- Ücretsiz sağlayıcılar gönderilen metni saklayabilir veya eğitimde kullanabilir. Göreve şifre ve özel bilgi yazma.

## Kadro
| Departman | Çalışan | İşi |
|---|---|---|
| Yönetim | Jarvis | Görevi doğru çalışana verir |
| Yönetim | Planlamacı | Haftalık çalışma planı, iş sıralaması ve büyük bir işi adımlara bölme. İşin kendisini yapmaz. |
| Yönetim | Veronica | Çalışanların çıktısını denetler. |
| Yönetim | Özetçi | Uzun metni, yazışmayı ya da eklenen belgeyi özetler; yapılacakları, tarihleri ve kararları çıkarır. Ders notu ve konu anlatımı yazmaz. |
| Yönetim | Karar Danışmanı | İki ya da daha çok seçeneği karşılaştırır, artı ve eksileri yazar, öneri sunar ("hangisini seçeyim"). Haftalık plan ve iş ilanı incelemesi yapmaz. |
| Kazanç | Teklif Yazarı | Yapıştırılan iş ilanına (yazılım, okul/matematik, YouTube) teklif taslağı, süre ve fiyat önerisi yazar. İşin kendisini yapmaz. |
| Kazanç | İlan Analisti | Yapıştırılan iş ilanını inceler: gerçek iş yükü, riskler, dolandırıcılık belirtileri, girilir mi girilmez mi. Teklif metni yazmaz. |
| Kazanç | Müşteri Temsilcisi | Müşteriyle yazışma için mesaj ve yanıt taslağı yazar: soru yanıtı, gecikme, fiyat itirazı, teslim ve ödeme hatırlatması. İlana teklif yazmaz, mesaj göndermez. |
| Kazanç | Tanıtım Yazarı | XLICEYN yazılım şirketi için hizmet tanıtımı, web sitesi metni ve sosyal medya paylaşımı yazar. İlana teklif, YouTube metni ve kod yazmaz. |
| Oyun | Oyun Geliştirici | Zaman Kaçkını adlı Godot oyununda GDScript ve sahne üzerinde hata düzeltir, küçük özellik ekler, kodu açıklar. |
| Oyun | Oyun Tasarımcısı | Zaman Kaçkını için bölüm, bulmaca, görev, denge ve mekanik fikri yazar. Kod yazmaz, oyun dosyalarını değiştirmez. |
| Oyun | Hikâye Yazarı | Zaman Kaçkını için diyalog, karakter konuşması, not ve hafıza parçası metni önerir. Bölüm ve bulmaca tasarlamaz, kod yazmaz, oyun dosyalarını değiştirmez. |
| Oyun | Oyun Testçisi | Zaman Kaçkını'nın kodunu okuyup hata arar, elle denenecek test planı ve hata raporu verir. Oyun dosyasını değiştirmez, hatayı düzeltmez. |
| Yazılım | Yazılımcı | Sıfırdan küçük program, betik, bot ya da kod parçası yazar (Python, JavaScript, C#). Web sayfası, mobil uygulama ve Godot oyunu yapmaz. |
| Yazılım | Hata Avcısı | Yapıştırılan kodu ya da önceki adımın kodunu inceler: hata, güvenlik açığı, eksik durum. Test senaryosu yazar. Yeni özellik yazmaz. |
| Yazılım | Web Tasarımcısı | HTML, CSS ve JavaScript ile web sayfası, açılış sayfası ve arayüz yazar. Python betiği, bot ve mobil uygulama yazmaz. |
| Yazılım | Mobil Geliştirici | Flutter ve Android için ekran, widget ve uygulama kodu yazar, Flutter hatasını açıklar. Web sayfası ve masaüstü betiği yazmaz. |
| YouTube | Senarist | YouTube uzun video senaryosu, giriş cümlesi ve çekim listesi yazar. Shorts metni, başlık ve açıklama yazmaz. |
| YouTube | Başlık ve SEO | YouTube başlığı, küçük resim yazısı, açıklama, etiket ve bölüm zamanları hazırlar. Senaryo yazmaz, video yüklemez. |
| YouTube | Shorts Yazarı | YouTube Shorts ve Reels için en fazla 60 saniyelik dikey video metni ve çekim akışı yazar. Uzun video senaryosu ve başlık yazmaz. |
| YouTube | Kanal Analisti | Yapıştırılan YouTube istatistiklerini yorumlar, video fikirlerini puanlayıp sıralar, içerik takvimi önerir. Senaryo ve başlık yazmaz. |
| Okul | Ders Asistanı | Matematik dışındaki ders konularını anlatır, ders notu özetler, sınava çalışma planı hazırlar. Sunum ve matematik çözümü yapmaz; ödevi Sezai yerine yapmaz. |
| Okul | Soru Yazarı | Matematik ve diğer dersler için çözümlü soru, test, çalışma kâğıdı ve etkinlik hazırlar. Konu anlatmaz. |
| Okul | Matematik Öğretmeni | Matematik konusunu anlatır ve verilen matematik sorusunu adım adım çözer. Yeni soru ya da test hazırlamaz, matematik dışındaki dersi anlatmaz. |
| Okul | Sunum Hazırlayıcı | Sunum için slayt slayt metin, konuşma notu ve görsel önerisi yazar. Ders notu, konu anlatımı ve web sayfası yazmaz. |

Kanal, okul ve oyun bilgileri ilgili çalışanın `bilgi.md` dosyasındadır; değişirse oradan güncelle. Bu dosyaların içeriği her görevde modele gönderilir.

**Departmanlar arası iş:** Görev açıkça iki işi istiyorsa (ör. "ilanı incele, uygunsa teklif yaz") Jarvis en fazla 3 çalışanı sıraya koyar. Sonraki çalışan öncekinin dosyalarını görür. Adımlardan biri "Bitti" olmazsa zincir durur.

## Görev verme
- **Otomatik:** Jarvis uygun çalışanı seçer. Emin olamazsa seçimi sana bırakır.
- **Çalışan adı:** Jarvis devreye girmez, daha az token harcanır.

| Durum | Anlamı |
|---|---|
| Bitti | Kod kontrolü geçti; denetim açıksa Veronica da GEÇTİ dedi |
| Onay bekliyor | Çalışan onay istiyor, Veronica geçirmedi ya da Jarvis seçemedi. Raporu oku |
| Hata | Süreç, model veya dosya kontrolü tutmadı. Neden görev kartında yazar |

Çalışan var olan bir dosyayı değiştirirse önceki hali `veri/yedek/<görev no>/` altında durur.

## Yeni çalışan ekleme
1. Çalışanın klasörüne en fazla 60 satırlık `CLAUDE.md` yaz: Kimsin / İşin / Nasıl çalışırsın / YAPMA / Önce sor / Rapor biçimi.
2. `ofis.config.json` içindeki `calisanlar` listesine satır ekle:

```json
{
  "id": "youtube", "ad": "YouTube Araştırmacısı", "ekip": "icerik",
  "klasor": "C:\\TAM\\YOL", "aciklama": "Jarvis seçimini bu cümleye bakarak yapar.",
  "yetki": "yazar", "denetim": true, "karakter": "female-f",
  "kaynaklar": ["notlar.md"], "takmaAd": ""
}
```
3. Ekip yeniyse `ekipler` listesine de ekle. Ofisi kapatıp aç.

| Alan | Açıklama |
|---|---|
| `yetki` | `okur` ya da `yazar`. `okur` sonucu yalnızca raporda verir |
| `tanimKlasoru` | Aynı klasörü iki çalışan paylaşıyorsa ikincinin `CLAUDE.md` dosyasının yeri (ör. Oyun Testçisi) |
| `karakter`, `renk` | 3D karakter ve kıyafet rengi (0-1). Bu ikili herkeste farklı olmalı |
| `kaynaklar` | Her görevde baştan verilen dosyalar; istek sayısını azaltır |
| `denetim` | `false` ise Veronica bakmaz, istek azalır |
| `korunan` | Çalışanın değiştiremeyeceği dosyalar. `CLAUDE.md`, `.claude` ve `.git` hep korunur |
| `kod` | `true` ise görevden önce git durumu için uyarır |
| `modeller`, `maxTur`, `zamanAsimiDk` | İsteğe bağlı, yoksa `varsayilan` geçerlidir |
| `kelimeler` | Açık işte çalışanı modele sormadan seçen öbekler (ör. `"shorts yaz"`). Öbeğin bütün sözcükleri istek cümlesinde geçmeli. Birden çok çalışan uyarsa Jarvis karar verir |
| `takmaAd` | Doluysa panelde bu ad görünür |

`komutlar`, `mcp`, `rutinler` ve web araması bu sürümde kapalıdır.

## Sık hatalar
| Mesaj | Çözüm |
|---|---|
| Port 4747 dolu | Ofis zaten açık olabilir. Değilse `port` değerini değiştir |
| OpenRouter anahtarı yok / geçersiz | `.openrouter_anahtar` dosyasını kontrol et |
| Artık ücretsiz olmayan model | openrouter.ai/models sayfasından yeni bir `:free` model seçip ayara yaz |
| Ücretsiz modellerin hiçbiri yanıt vermedi | Biraz sonra tekrar dene |
| Klasör yasaklı alanla çakışıyor | Klasör `yasakKlasorler` içinde ya da onu içeriyor. Bilerek engellenir |
| Yanıt başka modelden geldi | Model sessizce değişmiş. Görev bilerek HATA sayılır, tekrar dene |
| Raporda geçen dosya yok | Çalışan yapmadığı dosyayı bildirmiş. Çıktıya güvenme |
| Anahtar yok ya da yanlış | Sunucu yeniden başlamış, sayfayı yenile |
| Günlük ücretsiz istek sınırı doldu | Her gün 03.00'te yenilenir |

## Dosyalar
- `server.js`: sunucu, kuyruk, kod kontrolü, Jarvis ve Veronica akışı
- `ajan.js`: OpenRouter istemcisi ve dosya araçları; klasör sınırı burada uygulanır
- `oda3d/`: Godot 4.8 projesi
- `public/index.html`: panel
- `ofis-kurallari.md`: her göreve eklenen kurallar
- `calisanlar/`: Oyun Geliştirici dışındaki çalışanların klasörleri. Teklif Yazarı becerilerini `calisanlar/teklif/profil.md` dosyasından alır
- `veri/`: görev kayıtları, git'e girmez

## Testler
`node --test test/ofis.test.js` komutu yerel sahte bir OpenRouter kullanır, istek harcamaz.
