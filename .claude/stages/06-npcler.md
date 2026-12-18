## Aşama 6 — Bizim NPC'ler

- [x] **6.1** Diyalog sistemi: veri tabanlı (Resource), görev durumuna göre değişen metin, diyalog paneli. **M** · [P] · Sahip: y
  > Kararlar (y, 17 Ara 2026, `y/dialogue`): veri `Dialogue` → `DialogueBranch` (şart + satırlar) → `DialogueLine`
  > (konuşan + metin); şartı tutan **ilk dal** seçilir, son dal şartsız yedek. Şart `DialogueCondition` (tamir edilmiş /
  > edilmemiş bölgeler, üç bölge, en düşük level), durumu sadece o okur. Panel altta ortada, CanvasLayer 17, başlık
  > `NAME.exe`, daktilo 40 harf/sn: ilk E metni tamamlar, ikinci E sonraki satır, son satırda kapatır. **Hareket
  > kilitlenmez:** oyuncu `leave_radius` (6 m) dışına çıkınca ya da ölünce konuşma kapanır (Guide gibi). F2: panel 2D
  > katman, ASCII 3D kare olduğu için glyph'e dönmez; panel sadece `interact`'i yer, `toggle_ascii` geçer.
  > `DialogueTalker` NPC'nin Interactable'ına bağlanır, `Events.dialogue_started/finished` yayar. Ayrıntı:
  > architecture.md "Diyalog (6.1)". Deneme `npcs/dialogue/dialogue_test.tscn`, test `test_dialogue.gd`.
  > Sunum: `pres/21-diyalog`.
- [ ] **6.2** Helper process (müttefik): Follow → Guide → Hide (tehlikede kaçar) → Assist. Rubrikteki "tehlikeye tepki veren müttefik". **L** · [P] · R: AI · Sahip: x
  > **Karar (x, 15 Ara 2026):** tek Helper, **Memory'de** Bug'ların arasında sıkışmış; bölge temizlenip yanına gidince (E)
  > katılır, oyun sonuna kadar takip eder. **Algılama:** kendi `Perception`'ı (görüş konisi + görüş hattı) + yakındaki
  > düşmanların alarmı. **Hide:** düşmanlardan uzağa aday noktalar dener, NavMesh'te ulaşılabilir ve düşmanın görmediği
  > en iyisini seçer; yakında `HideSpot` marker'ı varsa onu tercih eder. **Assist:** güvendeyken oyuncunun dövüştüğü
  > düşmana kısa dondurma/yavaşlatma atışı (bekleme süreli). **Öncelik mesafeye göre:** düşman yakınsa (~6 m) ya da onu
  > hedef aldıysa saklanır, güvendeyse yardım eder. **Guide:** oyuncu birkaç saniye duraksayınca sıradaki hedefe
  > (7.1 görev bayrakları; yoksa en yakın tamir edilmemiş bölge) birkaç metre önden yürür, oyuncu yaklaşınca bekler.
  > **Karar (x, 16 Ara 2026), Assist:** etki `LagEffect` (AI önce ~1 sn donar, sonra 2,5 sn takılır; takedown'a yer açar).
  > **Hedef:** oyuncunun en son vurduğu düşman (`Events.hit_landed`). **Atış:** görünür ASCII mermi, duvara çarparsa boşa
  > gider. **Konum:** yer değiştirmez; bulunduğu güvenli yerden hedefi görüyorsa atar, görmüyorsa bekler. **Cooldown:** 6 sn.
  > **Yapı:** ayrı `Assist` state'i: Follow/Hide → Assist (~0,4 sn nişan, sonra atış) → geldiği state'e döner.
  > **16 Ara (Claude, x AFK) — Assist yapıldı:** `AssistTracker` (Helper altında, göz hizası) `Events.hit_landed`'i dinler;
  > vuran oyuncu, vurulan düşmansa o düşmanı 5 sn hedef tutar, 6 sn cooldown'u tutar, `shootable_target()` menzil + duvar
  > ışınıyla "şimdi atılabilir mi" der. Follow her karede, Hide yerine varınca ve güvendeyken bunu sorar → `Assist`: durur,
  > 0,4 sn hedefe döner, ışın hâlâ açıksa `LagBolt` atar (her karede ışınla ilerler, duvara çarparsa söner, düşmana
  > `LagEffect` koyar), cooldown başlar, geldiği state'e `resume` ile döner (Hide aynı saklanma yerine). Nişanda düşman
  > yaklaşırsa atmadan Hide. Test: `test_helper_assist.gd` (12 kontrol).
  > **16 Ara (Claude, x AFK) — Guide yapıldı:** 7.1 yok, o yüzden hedefler `GuideWaypoint` işaretleri (bölge tamir
  > edilince kapanır). Follow'da oyuncu 4 sn durursa (kavga yokken) → `Guide`: oyuncuya en yakın açık işarete yürür,
  > oyuncu 6 m geride kalınca durup ona döner, 3,5 m'ye gelince devam eder; üstünde "> MEMORY" yazar. Oyuncu hedefe
  > varınca, 15 m uzaklaşınca ya da kavga çıkınca Follow; düşman yakınsa Hide. Test: `test_helper_guide.gd` (11 kontrol).
  > Varsayılan sayılar `docs/pending-decisions.md` B'de.
  > **16 Ara (Claude, x AFK) — kurtarma yapıldı:** Helper'da `starts_trapped` açıksa ilk state `Trapped`: yerinden
  > kıpırdamaz, en yakın düşmana bakar, üstünde "[ HELP ]" yazar. 0,3 sn'de bir ThreatSense küresinde (12 m) canlı düşman
  > sayar; sıfırsa y'nin `Interactable`'ı (`JoinInteract`, "[E] Free", tek kullanımlık) açılır. Kullanılınca `joined`
  > sinyali + Follow. Ortak "hedefe dön" kodu `HelperState.turn_toward`'a taşındı (4 state'te tekrar ediyordu).
  > Test: `test_helper_trapped.gd` (9 kontrol). **Kalan:** Helper'ı Memory'ye koymak + `GuideWaypoint`'ler (y'nin
  > sahneleri, bkz. pending-decisions D). Sunum: `pres/18-helper/`. **Kutu x oyunda deneyince işaretlenir.**
- [ ] **6.3** Guide NPC: tutorial akışı, kontrollerin oyunda anlatılması, hedef göstergesi. **M** · R: Kontrol, Level · Sahip: x
  > **Karar (x, 17 Ara 2026):** 1) Tutorial: hub'daki Guide ile konuşunca (E) adım adım kısa tutorial; her adım
  > (yürü, zıpla, dodge, hafif/ağır vuruş, etkileşim) o hareket yapılınca geçer. 2) Guide hub'da yerinde durur, oyuncu
  > yaklaşınca ona döner ve el sallar (takip/yol gösterme Helper'da). 3) Hedef göstergesi: HUD'da sağ üstte hedef satırı
  > ("> Repair MEMORY") + ekran kenarında hedefi gösteren ASCII ok; bölge tamir edilince güncellenir, üç bölge bitince
  > "> Enter the CORE". 4) Hedef sırası sabit: Memory → Network → Storage → Core. 5) Metinler Guide'ın kendi terminal
  > panelinde, satırlar Resource'ta (6.1 diyalog sistemi gelince ona bağlanır).
  > Varsayılanlar (Claude): metinler İngilizce (HUD gibi); oyuncu uzaklaşırsa tutorial biter, tekrar konuşunca baştan
  > başlar; hedef göstergesi tutorial'dan bağımsız çalışır; Guide x'in `game.tscn`'ine hub'daki `GuideSpot` noktasına konur.
  > **17 Ara (Claude, branch `x/guide-npc`):** Yapıldı. `Guide` (Idle → Greet → Teach), `Tutorial`/`TutorialStep`
  > Resource'ları (6 adım: yürü, zıpla, dodge, sol tık, sağ tık, E; tuş adları Input Map'ten), `TutorialRunner`,
  > `GuidePanel` (CanvasLayer 6). `ObjectiveTracker` (`game.tscn/Objectives`) + yeni sinyal `Events.objective_changed`;
  > HUD'da `ObjectiveIndicator` (hedef satırı + ASCII ok). Ayrıntı: architecture.md "Guide NPC ve hedef göstergesi".
  > Testler: `test_guide.gd` (19), `test_objectives.gd` (14), `test_objective_indicator.gd` (13), `test_game_goal.gd` (4).
  > **x oyunda deneyecek:** tutorial metinleri, el sallama klibi (`Interact`; istenirse `Spell_Simple_Enter`), panel
  > yeri/boyu, okun rengi ve boyu (ASCII filtresinin üstünde, CanvasLayer 5). **Açık:** `GuideWaypoint`'ler bölgelere
  > konmadı (y'nin sahneleri); hedef şimdilik tamir terminali. Kutu x oyunda deneyince işaretlenir.
  > **Ek karar (x, 18 Ara 2026, D1 a):** Helper oyuncunun yol arkadaşı rehberi olur (12.19): bölgelerdeki uzman NPC'lere
  > götürür. Guide hub'da tutorial için kalır.
- [ ] **6.4** Bölge sakinleri: tamir öncesi/sonrası görünüm ve diyalog. **S** · Sahip: y
- [x] **6.5** Etkileşim prompt'u ("E: Konuş"), world-space. **S** · R: UI · Sahip: y
  > Kararlar (y, 15 Ara): `components/interact_prompt.gd` (`InteractPrompt`, Node3D, prompt noktası). Metin İngilizce
  > `[E] Use`: tuş `ControlsList.action_keys(&"interact")`'ten (TakedownPrompt gibi), fiil Interactable'ın `action_text`'i
  > (NPC için "Talk"). ASCII'de okunsun diye 2D Label + `unproject_position`, koyu outline, kendi CanvasLayer'ı **16**
  > (can barı 15 üstü, envanter 20 altı). İlk odakta kurulur, gizliyken `_process` kapalı, kamera arkasındaysa gizli.
  > `Interactable`'ın `prompt`'u boşsa çocuk InteractPrompt'u ya da `prompt_height`'ta varsayılanı kullanılır; bir
  > nesneye özel görünüm için altına elle InteractPrompt konur. Mantık ve test: 3.6 notu. Sunum: `pres/17-etkilesim`.
