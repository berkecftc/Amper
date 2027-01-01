<p align="center">
  <img src="docs/icon.png" width="128" alt="Amper ikonu">
</p>

<h1 align="center">Amper</h1>

<p align="center">
  Mac'iniz için şarj limiti, özel pil uyarıları, pil sağlığı takibi ve daha iyi bir menü çubuğu ikonu.<br>
  <sub>Charge limit, custom battery alerts, battery health tracking and a better menu bar icon for your Mac.</sub>
</p>

---

## Özellikler

### 🧃 Kartlı panel
<img src="docs/panel.png" width="320" align="right" alt="Amper paneli">

- Büyük şarj yüzdesi, **tam dolmasına / kalan süre**, parlayan şarj çubuğu ve üzerinde uyarı eşikleri
- **Şarj duraklatıldı** göstergesi → tıklayınca Amper'in Şarj ayarları
- Panelden **"Bir kere %100'e şarj et"** anahtarı (limit kapalıyken limiti açma kısayolu)
- Açılır kartlar: **Pil Bilgileri**, **Yoğun Enerji Kullanan Uygulamalar**, **Bağlı Cihazlar** (iPhone, AirPods, Logitech MX vb.), **Şarj Geçmişi**
- Alt menü: Ayarlar, Pil Ayarları, **Düşük Güç Modu** anahtarı, geri bildirim, çıkış

### 🎨 Özelleştirme
- Panel **vurgu rengi** (seviyeye göre veya 6 renk) ve **tema** (sistem / koyu / açık)
- Hangi bölümlerin görüneceği ve hangilerinin açık başlayacağı
- Menü çubuğu ikonu için stil, renk modu ve eşikler (aşağıda)

<br clear="right">

### 🔌 Şarj kontrolü — şarjı %80'de durdur
<img src="docs/settings-charging.png" width="460" align="right" alt="Şarj ayarları">

- Şarjı **%80, 85, 90, 95 veya 100**'de durdurur; şarjı donanım keser, Mac uykudayken ve Amper kapalıyken de geçerlidir
- **Bir kere %100'e şarj et:** limit geçici olarak askıya alınır, pil dolunca kendiliğinden geri açılır
- Yönetici parolası ya da yardımcı araç kurulumu gerekmez: macOS'un yerleşik **Şarj Limiti** özelliğini (Sistem Ayarları → Pil → Şarj) kullanır, ikisi her zaman aynı ayarı gösterir
- Limit devreye girince isteğe bağlı bildirim

<br clear="right">

### 🔋 Menü çubuğu: Mac pili + iPhone pili
![Menü çubuğunda iPhone ve Mac pili](docs/menubar-iphone.png)

- **iPhone pilini menü çubuğunda görün** (📱 78%): iPhone otomatik gösterilir, bağlı değilken son değer soluk görünür; isterseniz MX Master, AirPods gibi başka cihazları da seçin
- Cihaz simgesi aç/kapat, Mac pilinin **solunda veya sağında**; düşük cihaz pili turuncu/kırmızı olur
- **5 stil:** renkli dolu pil · yüzde pilin içinde · pil + yüzde · yalnızca pil · yalnızca yüzde
- **3 renk modu** (akıllı · her zaman renkli · tek renk) ve **8 vurgu rengi**
- **Yüzde biçimi:** `79%` · `%79` · `79`, kalın yazı seçeneği
- Şarj olurken şimşek, isteğe bağlı kalan süre (`1:25`), tam şarjda yüzdeyi gizleme, Mac pilini gizleyip yalnızca cihazları gösterme
- Düşük (turuncu) ve kritik (kırmızı) eşikleri ayarlanabilir; açık/koyu menü çubuğuna otomatik uyum

| Açık | Koyu |
|---|---|
| ![Açık menü çubuğu](docs/menubar-light.png) | ![Koyu menü çubuğu](docs/menubar-dark.png) |

### 🔔 Şarj bildirimleri ve özelleştirilebilir ekran uyarıları
Uyarılar Juicy'deki gibi gruplanır: **Düşük Pil** (ör. %20, %10, %5), **Şarj** (ör. %80), **Güç Kaynağı**, **Cihazlar ve Sağlık**. İstediğiniz kadar eşik ekleyin; her uyarının ⚙︎ düzenleyicisinde:
- **Ekran uyarısı konumu:** kapalı · ekranın ortası (büyük kart) · ekranın üstü · sağ üst köşe
- **Kenar parlaması:** tüm ekranların kenarları uyarı renginde nabız gibi parlar (tıklamaları engellemez)
- **Ekranda kalma süresi** (2–30 sn), **ses** (macOS sistem sesleri, dinleme düğmesiyle), **macOS bildirimi** aç/kapat
- **Tekrar:** durum sürdükçe 2–30 dakikada bir hatırlat
- **Önizle** düğmesiyle efektleri hemen görün; tek anahtarla tüm uyarıları kapatın

Uyarı türleri:
- Pil **%X altına düşünce** · Şarj **%X seviyesine ulaşınca**
- Şarj aleti **takılınca** (dolmasına kalan süre + adaptör gücüyle) / **çıkarılınca** (kalan süreyle)
- **Tamamen şarj olunca** · **Şarj limiti devreye girince**
- **Bağlı cihazın** (iPhone, AirPods, MX Master…) pili **%X altına düşünce**
- Pil **X °C üstüne ısınınca** · Pil **sağlığı %X altına düşünce**

| Uyarı ayarları | Uyarı düzenleyici | Ekran ortası uyarısı |
|---|---|---|
| ![Uyarılar](docs/settings-alerts.png) | ![Düzenleyici](docs/alert-editor.png) | ![Ekran uyarısı](docs/hud-center.png) |

### ⚙️ Ayarlar
Kenar çubuklu ayarlar penceresi: **Genel, Uyarılar, Menü Çubuğu, Şarj, Cihazlar, Panel**, İçgörüler altında **Uygulama Kullanımı** (enerji etkisi) ve **Pil** (sağlık geçmişi), ayrıca **Hakkında**.

### ❤️ Pil sağlığı takibi
- Azami kapasite (% ve mAh), tasarım kapasitesi, döngü sayısı (ör. `87 / 1000`), durum
- Sıcaklık, voltaj, anlık güç akışı (W) ve adaptör gücü
- **Günlük sağlık kaydı:** kapasite kaybını zaman içinde grafikte görün, CSV olarak dışa aktarın
- Son 3 saat / 24 saat / 7 günün şarj seviyesi grafiği

### Diğer
- Dock'ta yer kaplamaz, yalnızca menü çubuğunda yaşar
- Oturum açılışında otomatik başlatma
- Tüm veriler yerelde: `~/Library/Application Support/Amper/history.json`

## Kurulum

### Hazır sürüm
[Releases](../../releases) sayfasından `Amper.zip` dosyasını indirin, açın ve `Amper.app`'i **Uygulamalar** klasörüne taşıyın.

> Uygulama Apple Developer ID ile imzalıdır ancak henüz Apple noter onayından (notarization) geçmedi; bu yüzden ilk açılışta macOS uyarı verebilir.
> Uygulamaya sağ tıklayıp **Aç**'ı seçin veya şunu çalıştırın:
> ```bash
> xattr -dr com.apple.quarantine /Applications/Amper.app
> ```

### Kaynaktan derleme
Gereksinimler: macOS 15+, Xcode 16+ (Swift 6 araç zinciri).

```bash
git clone <bu-depo>
cd Amper
./scripts/build-app.sh          # build/Amper.app oluşturur
open build/Amper.app
```

`./scripts/build-app.sh --zip` ayrıca dağıtım için `build/Amper.zip` üretir.

Betik, anahtar zincirinde **Developer ID Application** sertifikası varsa uygulamayı onunla (hardened runtime ve zaman damgasıyla) imzalar, yoksa geçici imza kullanır. Noter onayı için bir kez `xcrun notarytool store-credentials <profil>` çalıştırın, sonra:

```bash
NOTARY_PROFILE=<profil> ./scripts/build-app.sh --zip
```

## Nasıl çalışır?

| Dosya | Görev |
|---|---|
| `Battery/BatteryMonitor.swift` | IOKit Power Sources API ve `AppleSmartBattery` kaydından pil verisini okur, değişiklikleri dinler |
| `Battery/HistoryStore.swift` | Şarj seviyesi örneklerini (7 gün) ve günlük sağlık kayıtlarını saklar |
| `System/ChargeLimitController.swift` | macOS Şarj Limitini `PowerUI.framework` üzerinden okur/ayarlar |
| `System/BLEBatteryReader.swift` | iPhone ve BLE aksesuarların pilini standart Bluetooth Pil Servisinden (0x180F) okur |
| `Alerts/AlertManager.swift` | Uyarı kurallarını değerlendirir, `UserNotifications` ile bildirim gönderir |
| `Alerts/AlertHUD.swift` | Ekran uyarıları (orta / üst / sağ üst) ve kenar parlaması |
| `MenuBar/MenuBarIconRenderer.swift` | Menü çubuğu ikonunu çizer: Mac pili stilleri ve bağlı cihaz pilleri |
| `Views/` | SwiftUI panel ve ayarlar penceresi (Swift Charts ile grafikler) |

Menü çubuğu ikon tablosunu yeniden üretmek için:

```bash
swift build && .build/debug/Amper --snapshot docs
```

## Bilinen sınırlamalar

- **Şarj limiti** macOS 26+ ve Apple Silicon gerektirir; yalnızca macOS'un izin verdiği %80–100 değerleri (5'er adım) seçilebilir. Bunun için Apple'ın belgelenmemiş `PowerUI.framework` arayüzü kullanılır (Sistem Ayarları'nın kullandığıyla aynı); gelecekteki bir macOS sürümünde değişebilir, desteklenmiyorsa Amper bunu Şarj sayfasında belirtir.
- **Bağlı cihazlar** üç kaynaktan okunur: Bluetooth Pil Servisi (iPhone, Logitech MX ve çoğu BLE fare/klavye), `system_profiler` (AirPods) ve IORegistry (Magic Mouse/Keyboard/Trackpad). İlk açılışta macOS **Bluetooth izni** ister. Pil servisi sunmayan cihazlar "pil bilgisi yok" olarak listelenir.
- **iPhone pili** yalnızca macOS iPhone'a Bluetooth ile bağlıyken okunabilir; iPhone bu bağlantıyı sık sık açıp kapatır. Amper pilini bir kez okuduğu cihazı hatırlar, menzile girince kendiliğinden yeniden bağlanır ve bağlı değilken son bilinen değeri soluk gösterir (24 saate kadar).
- Bazı Mac'ler pil sıcaklığını bildirmez; o durumda sıcaklık satırı ve uyarısı devre dışı kalır.
- **Düşük Güç Modu** anahtarı macOS'un yönetici parolası penceresini açar.

## Lisans

MIT
