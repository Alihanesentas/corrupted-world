# Bekleyen kararlar (x için, 16 Ara 2026 gece yazıldı)

Gece x yokken yapılan işlerde varsayılan değerler kullanıldı; aşağıdakiler **x'in kararı**.
Her maddede önerim **kalın**. Karar verilince ilgili aşama dosyasına "Karar (x, tarih)" olarak
işlenir ve bu dosyadan satır silinir.

## A. AI tasarımı (rubrik: "AI mantığı öğrencinin kendi işi", kodu yazmadan önce x seçer)

### 6.2 Helper process (müttefik), Follow → Guide → Hide → Assist
1. **Tehlikeyi nasıl anlıyor?**
   a) **Düşmanların alarmını dinler** (`EnemyAlarm`/`Perception.is_alerted`, mevcut altyapı) + yakın düşman sayısı.
   b) Kendi `Perception`'ı (görüş konisi) ile düşman görür. c) Oyuncunun canı düşünce.
   Öneri: **a + b**. Kendi algısı olunca rubrikteki "algılama" Helper için de sayılır.
2. **Hide ne demek?** a) **En yakın "saklanma noktası" marker'ına koşar** (level'a `HideSpot` konur, NavMesh ile gider).
   b) Düşmandan uzağa doğru kaçış noktası hesaplar (marker yok). c) Oyuncunun arkasına geçer.
   Öneri: **b, yakında marker varsa a**. Marker'sız da çalışır, y'nin haritasına bağımlı değil.
3. **Assist ne yapar?** a) Düşmanı kısa süre yavaşlatır/sersemletir (bug'ı "dondurur").
   b) Oyuncuyu iyileştirir (can paketi bırakır). c) Düşmanın yerini işaretler (ping).
   Öneri: **a**. Dövüşte görünür; demoda açıklaması kolay.
4. **Guide:** oyuncu duraksayınca bir sonraki hedefe birkaç metre önden yürür, oyuncu yaklaşınca bekler. Hedef =
   7.1 görev bayraklarından "sıradaki bölge". Öneri: **evet, 7.1'den hedef okur; yoksa hub'daki marker**.
5. **Kaç tane?** a) **Tek Helper, hikâyede kurtarılan süreç** (dead_link'teki atılmış süreç, design.md 127).
   b) Her bölgede bir tane.

### 9.3 Virus boss: fazlar + "oyuncunun alışkanlığını öğrenip karşı koyar"
1. **Ne öğreniyor?** a) **Hangi silahla/hangi slotla vurulduğunu sayar** (blade mi kablo mu), çoğunluğa karşı direnç ya da
   karşı hareket. b) Oyuncunun dodge yönünü sayar, o tarafa saldırır. c) Oyuncunun mesafesini (yakın/uzak) ölçer.
   Öneri: **a + b**, ikisi de sayaçla basit, HUD'da/sunumda gösterilebilir ("virus learned: CABLE").
2. **Fazlar:** a) **3 faz, can %66 ve %33'te**: 1) yakın dövüş + Bug çağırma, 2) arenada glitch alanları (bozulma
   shader'ı 2.4 ile), 3) öğrendiği karşı hareketler sıklaşır. b) 2 faz.
3. **Antivirus imzası (design.md 158) ne yapar?** a) **Boss'un öğrendiği direnci bir kez sıfırlar** (interact ile).
   b) Faz 3'te ekstra hasar. c) Boss'un çağırdığı Bug'ları anında siler.
4. **Model:** primitive/prosedürel ASCII yığını mı, asset mi? (karakter asset kararı 2.x sonrası, combat-feel notu)

## B. Gece yapılan işlerdeki varsayılanlar (oyunda deneyip söyle)
| İş | Değer | Nerede değişir |
|---|---|---|
| 4.7 hitstop | normal 0,05 sn, ağır 0,08, bitiriş 0,06; öldüren ×1,8 | `AttackData` Feel grubu, `GameTime` |
| 4.7 sarsıntı | 0,2 / 0,35 / 0,3, oyuncu vurulunca ×1,8; ASCII glifleri sarsıntıda kayıyor, rahatsız mı? | `AttackData`, `CameraRig` Shake |
| 4.7 oyuncu itilmesi | ~0,5 m | `Player` Knockback |
| 4.9 respawn | 2,5 sn bekleme, 1,5 sn dokunulmazlık; checkpoint can doldurmuyor; düşmanlar sıfırlanmıyor; ceza yok | `GameState.RESPAWN_DELAY`, `PlayerLife`, `Checkpoint.heal_on_touch` |
| 4.13 kill cam | 10 m yarıçap, 0,9 sn, %25 hız, kamera 7 m | `Player/KillCam` |
| 8.2 HUD | İngilizce terminal metinleri ("INTEGRITY", "PROCESS TERMINATED") — Türkçe mi? | `ui/hud/hud.tscn` |
| 8.3 menü | başlık şimdilik proje adı; ses ayarı kaydedilmiyor | `ui/menus/main_menu.tscn` |
| 4.8 kutu | 20 kg blok 2,5 m/s, 200 kg 0,5 m/s | `Player/PropPusher` |

## C. Performans (2.7)
- M1'de 1080p'de ASCII açık Forward+ **48 fps**, Mobile renderer **81 fps** (ayrıntı: `.claude/stages/02-shader.md` 2.7).
  Öneri: **Mobile'a geç** (`project.godot` → Rendering → Renderer), görüntüyü bir kez karşılaştır.
  Denemek için: `"$GODOT" --path . --rendering-method mobile` (proje ayarı değişmeden).

## D. y ile konuşulacak
- y'nin `bug_test`/`worm_test` sahneleri ölümde canı kendileri dolduruyor; artık gerek yok (`PlayerLife` yapıyor). Kalsa da
  bozmuyor (oyuncu olduğu yerde kalkıyor).
- `test_navigation` bir kontrolde kırık ("path goes to the asked target", 18 m sapma), gece değişikliklerinden önce de kırıktı.
- Ana sahne artık ana menü; y kendi sahnelerini F6 ile açar.
- Checkpoint'lerin haritadaki yerleri (y'nin bölgeleri): `world/interactables/checkpoint/checkpoint.tscn` instance edilir.
- 4.8 `interact` için 3.6 `Interactable` bekleniyor.
- **Takedown (4.14) Bug/Worm'a bağlanacak (y'nin sahneleri, y'nin onayı lazım):** düşman sahnesine `TakedownTarget`
  (`combat/takedown/takedown_target.gd`) çocuk olarak eklenir, göğüs hizasına konur; `health` = HealthComponent,
  `freeze_nodes` = StateMachine (+ varsa AnimationPlayer/EnemyNavigation), `visual` = model, `body_size`/`body_color`
  düşmana göre. Düşmanın ölüm mantığı `died` sinyalinde çalışmaya devam eder (takedown `health.kill()` ile öldürür).
  Kod tarafında y'nin dosyalarına başka değişiklik gerekmez.
- **Storage giydirmesi (1.7, x):** kule (`Dress/ArchiveSpire`, vault'un kuzeybatı köşesi) yeni çarpışma ekledi; kayıtlı
  `world_navmesh.res` bir sonraki bake'te onu içerir (labirent rafları eski duvar iziyle aynı, değişiklik yok).
  `test_navmesh.gd` `world.tscn`'i `preload` ettiği için kulenin script'i (`Events`'e bağlanıyor) derleme anında
  "Identifier not found: Events" yazıyor; kontroller yine geçiyor (58/58). architecture.md kuralı: `_run` içinde `load()`.
