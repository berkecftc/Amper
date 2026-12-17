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

### 🔋 Daha iyi bir menü çubuğu ikonu
- **4 stil:** yüzde pilin içinde · pil + yüzde · yalnızca pil · yalnızca yüzde
- **3 renk modu:** akıllı (yalnızca düşük seviyede ve şarjda renkli) · her zaman renkli · tek renk
- Şarj olurken şimşek, isteğe bağlı kalan süre (`1:25`), tam şarjda yüzdeyi gizleme
- Düşük (turuncu) ve kritik (kırmızı) eşikleri ayarlanabilir
- Açık/koyu menü çubuğuna otomatik uyum

| Açık | Koyu |
|---|---|
| ![Açık menü çubuğu](docs/menubar-light.png) | ![Koyu menü çubuğu](docs/menubar-dark.png) |

### 🔔 Özel pil uyarıları
İstediğiniz kadar kural ekleyin, her biri için sesi açıp kapatın:
- Pil **%X'in altına düşünce** (ör. %20 ve %10)
- Şarj **%X'e ulaşınca** (ör. pil ömrü için %80'de şarj aletini çıkarın)
- Şarj aleti **takılınca / çıkarılınca**
- **Tamamen şarj olunca**

Seviye uyarıları her eşik geçişinde yalnızca bir kez gelir; durum düzelince yeniden kurulur.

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
| `Alerts/AlertManager.swift` | Uyarı kurallarını değerlendirir, `UserNotifications` ile bildirim gönderir |
| `MenuBar/MenuBarIconRenderer.swift` | Menü çubuğu ikonunu çizer (metin, dolu kısımda oyularak gösterilir) |
| `Views/` | SwiftUI panel ve ayarlar penceresi (Swift Charts ile grafikler) |

Menü çubuğu ikon tablosunu yeniden üretmek için:

```bash
swift build && .build/debug/Amper --snapshot docs
```

## Lisans

MIT
