## Aşama 0 — Kurulum
Herkesin aynı temelde çalışması için. Kısa ama her şey buna bağlı.

- [x] **0.1** Godot proje iskeleti: klasör yapısı, renderer seçimi (Forward+ ve M1'de performans kontrolü), `.gitignore`. **S** · Sahip: x
- [x] **0.2** `project.godot` ortak ayarları: Input Map action'ları, physics layer isimleri, autoload stub'ları (`Events`, `GameState`). **S** · Sahip: x
- [x] **0.3** Level metrikleri: oyuncu boyu, yürüme/koşma hızı, zıplama yüksekliği, max eğim açısı, adım yüksekliği, koridor genişliği, kamera mesafeleri. `docs/level-metrics.md`. **S** · Sahip: x
  > Dünya mekaniklerden önce kurulduğu için bu şart: harita bu ölçülere göre yapılır, sonradan bozulmaz.
- [x] **0.4** y'nin Godot 4.7.2 kurulumu, `.claude/scripts/check.sh` çalıştırıp `OK` görmesi (Godot'yu bulamazsa `GODOT` ortam değişkenini ayarla). **S** · Sahip: y
  > Sonuç: Windows 11, Godot 4.7.2 console exe, `GODOT` kullanıcı ortam değişkeni ile `check.sh` → `OK`.
- [x] **0.5** Erken export denemesi: macOS export template'leri, `export_presets.cfg`, boş projeden build alıp açma. **S** · R: Build · Sahip: x
  > Build yoksa Build kriteri 0. Export sorunları son güne kalmasın diye en başta deneniyor.
  > Sonuç: `build/macos/SystemOfADown.zip`, universal (Intel + Apple Silicon), ad-hoc imzalı, hatasız açılıyor.
  > Export komutu: `"$GODOT" --headless --path . --export-release "macOS" build/macos/SystemOfADown.zip`
