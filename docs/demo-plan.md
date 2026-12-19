# Canlı demo ve sunum planı (11.7)

Hoca demoda kod soruyor ve **açıklanamayan özellik 0 puan**. Bu plan, 8-10 dakikalık demoda
neyin hangi sırayla gösterileceğini ve kimin anlatacağını yazar. Her sistemin slaytları
`pres/NN-*/index.html` içinde; indeks `pres/README.md`.

## Akış (yaklaşık 9 dk)
1. **Açılış (30 sn):** oyunun fikri, ASCII stil, track. README'deki rubrik tablosu ekranda.
2. **Oynanış (3 dk):** video senaryosundaki rota, build'den. Bir ölüm göster (PROCESS
   TERMINATED → checkpoint).
3. **AI (2 dk):** editörde `game/playtest.tscn`, F1 açık. State machine (`components/state_machine.gd`),
   `ai/perception.gd` (koni + raycast + duyma), `ai/enemy_alarm.gd`, `ai/combat_director.gd`.
   Slayt: `pres/03-state-machine`, `pres/07-algilama`, `pres/10-alarm`, `pres/11-worm`,
   `pres/18-helper`, `pres/20-virus-boss`, `pres/22-boss-adaleti`.
4. **Mimari (1 dk):** `Events` sinyal otobüsü, `.tres` veri (EnemyData, AttackData,
   TerminalScenario, Cutscene, PerkSet), küçük component'ler; `tools/tests/` (100+ headless test).
5. **Öğretici terminal (1 dk):** bir bölge terminali; gerçek Linux (Docker) ve yedek simüle shell.
6. **Build ve performans (30 sn):** .app'i aç, profiler ekran görüntüsü.
7. **Sorular.**

## Kim ne anlatır
Kural: herkes diğerinin sistemini de anlatabilmeli. Aşağıdaki "yedek" sütunu, o konuyu ikinci
anlatacak kişidir; demodan önce birbirinize bir kez anlatın.

| Konu | Anlatan | Yedek |
|---|---|---|
| Oyuncu, kamera, dövüş, takedown | x | y |
| Bug, Worm, Trojan, algılama, alarm, düşman animasyonu | y | x |
| Helper, Guide, uzmanlar, Virus boss | x | y |
| Bölgeler, etkileşimler, Network kasası, diyalog, XP/skill/Tab ekranı | y | x |
| Terminal (shell, gerçek Linux), devreler, kayıt, sinematik, perkler | x | y |
| Ses ve müzik araçları | x | y |

## Olası sorular ve kısa cevaplar
- **State machine nasıl kuruldu?** `StateMachine` node'u, her state ayrı `State` node'u;
  `enter/exit/update`, geçişler state'lerin içinde, `state_changed` sinyali animasyonu sürer.
- **NPC oyuncuyu nasıl görüyor?** `Perception`: önce mesafe ve koni açısı, sonra göz
  hizasından `intersect_ray` ile duvar kontrolü; duyma `Events.noise_emitted` ile.
- **NavMesh dinamik kapıları nasıl biliyor?** Ana harita kapılar kapalıyken, her kapı ayrı
  parça olarak bake ediliyor; kapı açılınca o parça açılıyor (`world/navigation/`).
- **Boss neyi öğreniyor?** `VirusHabits` oyuncunun silah ve dodge alışkanlığını sayar, boss
  o silaha direnç kazanır ve dodge yönünü okur; antivirüs terminali sıfırlar.
- **Hazır kit kullandınız mı?** Hayır. Üçüncü parti sadece model, animasyon ve font
  (`assets/CREDITS.md`); müzik ve sesler kendi üretim araçlarımızla.
- **Kayıt nasıl çalışıyor?** `SaveRepo`: checkpoint'te commit, çıkışta push; Continue bir
  commit'i checkout eder.

## Demodan önce kontrol listesi
- [ ] Build son main'den alındı, `build_macos.sh` "no errors" dedi.
- [ ] `user://` temizlendi (kayıt ve sinematik bayrakları), intro tam oynuyor.
- [ ] Docker açık (gerçek Linux için) ya da kapalıyken simüle shell denendi.
- [ ] Ses seviyesi, ekran çözünürlüğü, sunum sekmeleri (`pres/`) açık.
- [ ] Profiler ekran görüntüsü masaüstünde.
