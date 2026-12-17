<p align="center">
  <img src="docs/icon.png" width="128" alt="Amper ikonu">
</p>

<h1 align="center">Amper</h1>

<p align="center">
  Mac'iniz için özel pil uyarıları, pil sağlığı takibi ve daha iyi bir menü çubuğu ikonu.<br>
  <sub>Custom battery alerts, battery health tracking and a better menu bar icon for your Mac.</sub>
</p>

---

## Özellikler

### 🧃 Kartlı panel
<img src="docs/panel.png" width="320" align="right" alt="Amper paneli">

- Büyük şarj yüzdesi, **tam dolmasına / kalan süre**, parlayan şarj çubuğu ve üzerinde uyarı eşikleri
- **Şarj duraklatıldı** algısı (macOS şarj limiti / optimize şarj) → tıklayınca macOS Pil ayarları
- Panelden açılıp kapatılan **şarj limiti hatırlatıcısı** (%60–95)
- Açılır kartlar: **Pil Bilgileri**, **Yoğun Enerji Kullanan Uygulamalar**, **Bağlı Cihazlar** (iPhone, AirPods, Logitech MX vb.), **Şarj Geçmişi**
- Alt menü: Ayarlar, Pil Ayarları, **Düşük Güç Modu** anahtarı, geri bildirim, çıkış

### 🎨 Özelleştirme
- Panel **vurgu rengi** (seviyeye göre veya 6 renk) ve **tema** (sistem / koyu / açık)
- Hangi bölümlerin görüneceği ve hangilerinin açık başlayacağı
- Menü çubuğu ikonu için stil, renk modu ve eşikler (aşağıda)

<br clear="right">

### 🔋 Daha iyi bir menü çubuğu ikonu
- **4 stil:** yüzde pilin içinde · pil + yüzde · yalnızca pil · yalnızca yüzde
- **3 renk modu:** akıllı (yalnızca düşük seviyede ve şarjda renkli) · her zaman renkli · tek renk
- Şarj olurken şimşek, isteğe bağlı kalan süre (`1:25`), tam şarjda yüzdeyi gizleme
- Düşük (turuncu) ve kritik (kırmızı) eşikleri ayarlanabilir
- Açık/koyu menü çubuğuna otomatik uyum

| Açık | Koyu |
|---|---|
| ![Açık menü çubuğu](docs/menubar-light.png) | ![Koyu menü çubuğu](docs/menubar-dark.png) |

### 🔔 Şarj bildirimleri ve uyarılar
İstediğiniz kadar kural ekleyin. Her kural için:
- **Ses** (macOS sistem sesleri veya sessiz)
- **Stil:** bildirim, ekranın üstünde büyük uyarı kartı ya da ikisi
- **Tekrar:** durum sürdükçe 2–30 dakikada bir hatırlat

Uyarı türleri:
- Pil **%X altına düşünce** · Şarj **%X limitine ulaşınca**
- Şarj aleti **takılınca** (dolmasına kalan süre + adaptör gücüyle) / **çıkarılınca** (kalan süreyle)
- **Tamamen şarj olunca** · **Şarj duraklatılınca**
- **Bağlı cihazın** (AirPods, Magic Mouse/Keyboard…) pili **%X altına düşünce**
- Pil **X °C üstüne ısınınca** · Pil **sağlığı %X altına düşünce**

| Uyarı ayarları | Ekran uyarısı |
|---|---|
| ![Uyarılar](docs/alerts.png) | ![Ekran uyarısı](docs/hud.png) |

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

> Uygulama Apple Developer ID ile imzalı olmadığı için ilk açılışta macOS uyarı verebilir.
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

## Nasıl çalışır?

| Dosya | Görev |
|---|---|
| `Battery/BatteryMonitor.swift` | IOKit Power Sources API ve `AppleSmartBattery` kaydından pil verisini okur, değişiklikleri dinler |
| `Battery/HistoryStore.swift` | Şarj seviyesi örneklerini (7 gün) ve günlük sağlık kayıtlarını saklar |
| `System/BLEBatteryReader.swift` | iPhone ve BLE aksesuarların pilini standart Bluetooth Pil Servisinden (0x180F) okur |
| `Alerts/AlertManager.swift` | Uyarı kurallarını değerlendirir, `UserNotifications` ile bildirim gönderir |
| `MenuBar/MenuBarIconRenderer.swift` | Menü çubuğu ikonunu çizer (metin, dolu kısımda oyularak gösterilir) |
| `Views/` | SwiftUI panel ve ayarlar penceresi (Swift Charts ile grafikler) |

Menü çubuğu ikon tablosunu yeniden üretmek için:

```bash
swift build && .build/debug/Amper --snapshot docs
```

## Bilinen sınırlamalar

- **Şarjı durdurma / "bir kerelik %100'e şarj et"** gibi şarj kontrolü için SMC'ye yönetici yetkisiyle yazmak gerekir; Amper şarjı kendisi durdurmaz. macOS'un kendi şarj limitini (Sistem Ayarları → Pil) algılar ve gösterir.
- **Bağlı cihazlar** üç kaynaktan okunur: Bluetooth Pil Servisi (iPhone, Logitech MX ve çoğu BLE fare/klavye), `system_profiler` (AirPods) ve IORegistry (Magic Mouse/Keyboard/Trackpad). İlk açılışta macOS **Bluetooth izni** ister. Pil servisi sunmayan cihazlar "pil bilgisi yok" olarak listelenir.
- Bazı Mac'ler pil sıcaklığını bildirmez; o durumda sıcaklık satırı ve uyarısı devre dışı kalır.
- **Düşük Güç Modu** anahtarı macOS'un yönetici parolası penceresini açar.

## Lisans

MIT
