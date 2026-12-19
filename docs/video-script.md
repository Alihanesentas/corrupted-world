# Oynanış videosu çekim senaryosu (11.6)

Hedef: 2:30-3:00. Rubrik kuralı: **videoda ya da demoda görünmeyen özellik notlanmaz.** Her sahne
bir ya da iki rubrik kriterini gösterir; sağ sütun hangisi olduğunu söyler. Ekranda kısa
alt yazı (OBS metin kaynağı) kriterin adını yazar: "AI: görüş konisi + duyma", "Fizik:
itilebilir kutu" gibi.

## Hazırlık
- Build: `tools/release/build_macos.sh` ile üretilen .app (editörden değil; Build kriteri
  standalone ister). Pencere 1920 × 1080, OBS 60 fps.
- Ses açık, müzik %60. İlk kayıttan önce `user://cinematics.cfg` silinir, intro tam oynar.
- Debug tuşları sadece editör/playtest sahnesinde: F1 AI durumu ve koni, F2 ASCII aç/kapa,
  F3 hitbox, F5 Bug, F6 Worm sürüsü, F7 Helper, F10 temizle (`game/playtest.tscn`). AI
  sahnesi editörde playtest ile çekilir, gerisi build'den.
- Profiler ekran görüntüsü (Build kriteri) ayrı alınır: Debugger → Monitors, FPS + frame time.

## Sahneler

| Süre | Sahne | Ne yapılır | Kriter |
|---|---|---|---|
| 0:00-0:12 | Ana menü → New process | Menü, ses kaydırıcısı bir kez oynatılır, Docker satırı görünür | Core loop, Ses (menüde ayar) |
| 0:12-0:25 | Intro sinematiği | İlk 10 sn, sonra Esc basılı tutup atla | Görsel geri bildirim, Core loop |
| 0:25-0:45 | Hub ve hareket | Yürü, koş, zıpla, rampa/eğim, dodge; kamera duvara girince kesilme | Oyuncu kontrolü ve kamera |
| 0:45-1:10 | Bug ve Worm dövüşü | F1 açık: Bug'ın görüş konisi, oyuncuyu görmesi, alarmla Worm sürüsünün gelmesi, sırayla saldırı; vuruş, hitstop, sarsıntı, kan, takedown | NPC AI (koni + raycast + duyma + alarm), Animasyon/VFX |
| 1:10-1:20 | Helper ve Guide | Helper yol gösterir, Guide konuşur (diyalog paneli) | NPC AI (müttefik), UI |
| 1:20-1:40 | Memory terminali | `ps aux`, `kill 1337` (işe yaramaz), `kill -9 1337`, `commit`; tercihen gerçek Linux | Etkileşim, öğretici bölüm |
| 1:40-1:55 | Storage kasası | Yarım toplayıcıyı kur: XOR + AND, Enter, tablo yeşil; şalter çekilir, kapı iner | Fizik/etkileşim (kapı, tetik), UI |
| 1:55-2:05 | İtilebilir kutu ve pickup | RigidBody kutuyu it, gizli şalter; XP/can pickup'ı | 3D fizik |
| 2:05-2:15 | Tab ekranı ve harita | Stat puanı ver, perk seç (1-2-3), M haritası | UI/HUD, karakter gelişimi |
| 2:15-2:45 | Core kapısı ve Virus | Kapıyı bağla (A AND B AND C), boss: hazırlık uyarısı, yerde tehlike alanı, faz geçişi, sendeleme | NPC AI (boss), Animasyon, Ses (3D) |
| 2:45-3:00 | Outro ve Victory | Outro'nun ilk saniyeleri, atla, Victory ekranı (süre, ölüm, öğrenilenler) | Core loop |

## Çekim ipuçları
- Her sahne ayrı kayıt; birleştirmede kesme yeri sahne sınırı. Kaydı uzun tut, kurguda kısalt.
- Boss için `debug_has_signature` gibi kestirmeler kapalı kalsın: videoda görülen her şey
  oyunun kendisinde de yapılabilir olmalı.
- Alt yazılar kısa ve aynı yerde (sol üst), oyun HUD'unu kapatmasın.
- Son kare: repo adresi ve "Godot 4.7.2 · 3D track · CSE 4213".
