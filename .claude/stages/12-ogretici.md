## Aşama 12 — Öğretici CS bölümleri

Bilgisayar bilgisi isteyen ve öğreten bulmacalar ve terminal görevleri. Araştırma, konu eşlemesi ve
gerekçeler: `docs/learning-design.md`. Oyuncuya görünen özet: `docs/design.md` → "Teaching puzzles".

> **Karar (x, 17 Ara 2026), bulmaca paketi (7 soru, hepsi önerilen):**
> 1. Hub ilk kapı, Storage toplayıcı kilidi, Core kapı mantığı, Memory bit plakaları.
> 2. Ana yolda zorunlu; her bulmacada `man` sayfası ve kademeli ipucu.
> 3. Yanlış denemede ceza yok: sıfırlanır, 2 yanlıştan sonra daha açık ipucu.
> 4. Mantık devreleri ekrandaki ASCII terminal panelinde; Memory bitleri dünyada plaka.
> 5. Kablolar sabit, oyuncu boş yuvaya kapı türü seçer (AND, OR, XOR, NOT, gerekirse NAND).
> 6. "Test" tüm doğruluk tablosunu dener; hepsi doğruysa açılır.
> 7. Panel açıkken oyun durur.
>
> **Karar (x, 17 Ara 2026), terminal ve CS dersleri (`docs/learning-design.md` §8):**
> - **3 (x'in seçimi): tablodaki her CS konusu oyunda kendi ayrı bölümünü alır** (12.2-12.15, 14 bölüm).
> - Diğerleri x'in sözüyle ("diğerleri senin kararın") önerilen seçenek:
>   1 komut yazılan sahte shell (Tab, ↑ geçmiş), devre paneli onun bir modu · 2 tamir terminalinde 7 sn basılı
>   tutmadan önce kısa shell görevi (y'nin onayıyla) · 4 sistem olayları + bilgi anahtarlı kilitler, isteğe bağlı,
>   ödül XP · 5 harita genişletmesi yok, bölümler mevcut alanlara · 6 `man`, kademeli ipucu, çözünce tek satır,
>   Victory'de "öğrenilenler" · 7 ~~dış asset yok~~ → **değişti, aşağıda** · 8 terminal metni İngilizce.
>   - 9 (kapsam) 3'e göre ayarlandı: **bütün bölümler plana girer**; iş aşağıdaki sırayla yapılır, zaman yetmezse
>     kesme sondan başa doğrudur (12.16 → 12.15 → 12.14 ...). 12.1-12.8 ve 12.17 çekirdek, kesilmez.
>
> **Karar değişikliği (x, 17 Ara 2026), 7 Asset:** x "yeni CS bulmacalarında asset çekebilirsin" dedi.
> 7 artık **b**: bölümlere uyan dış asset serbest. Şartlar: sadece CC0 (ya da OFL gibi projeye uygun açık
> lisans), sadece kullanılan dosyalar repoya girer, her dosya `assets/CREDITS.md`'de satır alır. Seçilen
> dosyalar ve ihtiyaç listesi: `docs/learning-design.md` §6. Kendi ürettiğimiz sesler (`make_sfx.gd`) yedek.
>
> **"Bölüm" ne demek:** her konunun haritada kendi istasyonu (terminal ya da dünyada düzenek) vardır. Terminal
> açılınca başlık `CHAPTER NN // TITLE` görünür; `man` sayfası, 1-3 adım, çözünce tek satır özet, XP ve Victory'deki
> "öğrenilenler" listesine bir satır. Bölümler veri (`TerminalScenario` / `CircuitPuzzle` .tres) olarak eklenir;
> yeni bölüm çoğunlukla kod değil veri işidir. Bölüm sırası serbest: oyuncu bölgeyi istediği sırada gezer.
>
> **Sahiplik kuralı:** motor, panel ve veri x'te. y'nin sahnesine (bölgeler, gizli odalar, `RepairTerminal`,
> `storage_interactions.tscn`) yerleşim y'nin onayıyla: y yerleştirir ya da x'e izin verir.
>
> **Teslim riski:** toplam ~28 boyut puanı (S=1, M=2, L=4), tek kişiyle ~6-7 iş günü. Teslim 22-23 Ara.
> x'in 8.x, aşama 2 ve 11.x işleriyle birlikte hepsi yetişmeyebilir: sıra ve kesme sırası bu yüzden var.

> **Karar (x, 18 Ara 2026), öğretici terminal, rehber ve oyun süresi (önerilen seçeneklerin hepsi, C/D/E a):**
> - **C1 tamir:** basılı tutarak tamir (7 sn hold) tamamen kalkar; shell görevini bitirip `commit` yazmak tamiri bitirir.
> - **C2 doğrulama:** komutlar sanal sistemin durumunu (dosyalar, process'ler, route'lar) değiştirir; görev bu durumu
>   kontrol eden bir denetleyiciyle biter. Doğru sonuca giden her yol kabul (tek doğru komut dizisi yok).
> - **C3 komutlar:** her komutun gerçek hayattaki 2-3 yaygın yazımı çalışır (`kill -9 42`, `kill -KILL 42`), hatalar gerçekçi
>   (`kill: (99) - No such process`).
> - **C4 görünüm:** shell, y'nin #90 monitör/klavye panelinin içinde çalışır; sahte yazma animasyonunun yerine geçer, basılan
>   tuş klavyede yanar. (x'in izni: `RepairTerminal`, `HoldInteract` ve #90 paneline x dokunabilir; PR'da ayrıca yazılır.)
> - **D1 rehber:** Helper yol arkadaşı rehber olur, Guide hub'da tutorial için kalır.
> - **D2 gösterim:** `ObjectiveTracker`'a "uzman" hedef türü; HUD oku ve M haritası gösterir, Helper önden yürür.
> - **D3 uzmanlar:** 3 uzman NPC: Memory (mantık kapıları + binary), Network (ağ), Storage (dosya ve izinler). x'in izni:
>   uzmanlar `game.tscn`'e marker ile konur.
> - **D4 ders:** y'nin diyalog sistemiyle (6.1) 3-5 satır anlatım, sonra devre panelinde (12.1) mini alıştırma; çözünce
>   bölgenin kilidi için ipucu verir.
> - **E1 süre hedefi:** hızlı oyun 15-20 dk, normal oyun 25-30 dk (ölçüm 18 Ara: yürüme ~2 dk, hızlı oyun şu an ~10-12 dk).
> - **E2 süre nereden:** 3 uzman görevi, ilk 2 sistem olayı (12.16) ve 1 bilgi anahtarlı kilit.
>
> **İş sırası (x, 18 Ara 2026):** `x/terminal-engine` (12.1 shell, C2-C4) → `x/repair-chapters` (12.6, 12.7, 12.8 + C1) →
> `x/circuit-panel` (12.1 devre modu + 12.2) → `x/helper-guide` (12.19) → `x/logic-expert` (12.20, sonra 12.21, 12.22) →
> `x/system-events` (12.16 + E2) → 12.3, 12.17. Boss (9.5, 9.6) ve dövüş okunurluğu (4.15) araya girer.
>
> **Kesme sırası (18 Ara, ilk kesilen önce):** ikinci sistem olayı ve bilgi anahtarlı kilit → Network ve Storage uzmanları
> (12.21, 12.22) → 12.8 Storage tamiri → 9.6 boss zorluk testi → 4.15'teki karşı vuruş combo'su. **Kesilmez:** shell motoru +
> Memory bölümü (12.1, 12.6), Helper rehber + bir uzman (12.19, 12.20), boss uyarıları (9.5).

**Sıra = öncelik.** Boyut **S** ≈ 1-2 saat, **M** ≈ yarım gün, **L** ≈ 1 gün+.

- [x] **12.1** Terminal motoru: sahte shell (komut seti: help, man, ls, cd, cat, ps, kill, top, ping, traceroute, route, chmod, ./, sha256sum, grep, sqlite-benzeri `select`, clear, exit; Tab, ↑, "command not found" + öneri), devre paneli modu (`circuit`: sabit kablo, yuvaya kapı seçimi, Test tüm tabloyu dener), `TerminalScenario` ve `CircuitPuzzle` Resource'ları, kademeli ipucu, açıkken oyun durur, terminal sesleri (`make_sfx.gd`). **L** · R: UI, Kod mimarisi · Sahip: x
  > **Durum (18 Ara, x/terminal-engine):** shell bitti: `world/terminal/` (VirtualSystem, TerminalScenario, TerminalGoal, Shell, ShellCompletion, ShellManual, ShellScreen), komutlar ls/cd/pwd/cat/chmod/rm/sha256sum/./sh, ps/top/kill/pkill, ping/traceroute/route/ip route, grep/echo/whoami/hostname, borular, help/man/hint/history/commit (C2 hedef kontrolü, C3 gerçek yazımlar ve hatalar). #90 panelinde `open_shell()` ile açılır (C4), oyunu durdurur, basılan tuş yanar. Testler: `test_shell` 52, `test_shell_panel` 10. Kalan: devre modu ve `CircuitPuzzle` (x/circuit-panel), `select`, terminal sesleri; oyunda terminale bağlama x/repair-chapters'ta.
  > **Devre modu (18 Ara, x/circuit-panel):** `CircuitPuzzle` (sabit kablo, yuva, istenen tablo), `Circuit`, `CircuitScreen`. Panelde `open_circuit()` ya da shell'de `circuit` (hedef `solved:circuit`). ←/→ yuva, ↑/↓ kapı, Enter tüm tabloyu dener, H ipucu. Test: `test_circuit` 17. Kalan: `select`, terminal sesleri.
  > **Sesler (18 Ara, x/terminal-sounds):** `TerminalSounds` sonuçlara ses bağlar (UiSfx gen takımı): shell hatası ve reddedilen commit `error`, doğrulanan commit `ok`, cevap alan ping `ping`, düz çıktı sessiz; devrede kapı değişimi `toggle`, başarısız test `error`, geçen test `ok`; panel shell/devre açılış-kapanışında `open`/`close`. Tuş tıkları zaten klavyede. Test: `test_terminal_sounds` 9.
  > **sqlite3 (18 Ara, x/sqlite-select):** `sqlite3 <db> "SELECT ..."` (`db_commands.gd`): SELECT sütunlar FROM tablo, tek WHERE (=, !=, <, >, LIKE %), ORDER BY (DESC), LIMIT; `.tables`, `.schema`; liste modu `a|b`. Tablolar `TerminalScenario.databases`'ten. Disk dolu olayında `records.db` bir yazma günlüğü tutar (pid 666'nın dosyaları), isteğe bağlı kontrol. Test: `test_sqlite` 10. 12.1'in shell kısmında kalan iş yok.
  > **Gerçek Linux gibi shell (19 Ara, x/real-shell, kullanıcı: "Shell gerçek Shell olsun linux olsun"):** `ShellParser`: `;`, `&&`, `||`, `>`, `>>`, tırnaklar (tek tırnak düz, çift tırnak değişken açar), `~`, `$VAR`, `${VAR}`, `$?`, `*`/`?` glob. `export`, `env`, `unset`, `true`, `false`. Linux düzeni: `/bin`, `/etc` (hostname, hosts, passwd, os-release), `/proc` (PID klasörleri, meminfo; her komuttan önce yenilenir), `/usr/bin` (komutlar), `/tmp`; sistem dosyaları root'un. `coreutils_commands.gd`: head, tail, wc, sort, uniq, find, mkdir, touch, cp, mv, tee, which, uname, date, basename, dirname, less, more. Çıkış durumu hata yazısından okunur (`Shell.failed`). Test: `test_real_shell` 19.
  > **Gömülü gerçek Linux (19 Ara, x/linux-backend, kullanıcı yol a'yı seçti):** Docker varsa Memory ve Storage tamiri gerçek Alpine container'da açılır, `commit` gerçek makineyi kontrol eder; yoksa simüle shell. Ayrıntı: architecture.md "Gerçek Linux terminali". Test: `test_linux_backend` 12. Docker otomatik kurulumu için karar bekleniyor.
- [x] **12.2** Bölüm 01 · Mantık kapıları — Hub ilk kapı (Guide'ın yanında): tek yuva, NOT / AND, doğruluk tablosu. **S** · Sahip: x (Hub'a yerleşim y'nin onayıyla)
  > **Durum (18 Ara):** bulmacalar hazır: `world/terminal/circuits/logic_not.tres`, `logic_and.tres`. Oyuna giriş noktası Memory uzmanı (12.20, D4): konuşmadan sonra devre paneli NOT ve AND'i açar. Hub kapısı istenirse y'nin onayıyla sonra.
- [x] **12.3** Bölüm 02 · Kapıları zincirleme — Core kapı mantığı: bölge lambaları A, B, C; kapı sadece 111'de açılır, (A ? B) ? C. Core kapısının (1.7) üstüne. **S** · Sahip: x
  - 18 Ara (x/core-gate-chain): Hub→Core geçidinde kapı, A/B/C lambaları, devre panelinde (A AND B) AND C; bağlanınca ve 111 olunca açılır.
- [x] **12.4** Bölüm 03 · İkili toplama — Storage toplayıcı kilidi: kasa kapısı half adder (2 yuva), sonra full adder (5 yuva); `man adder`. **M** · Sahip: x · y'nin onayı: kasa şalterinin yerine geçer
  - 19 Ara (x/adder-build): oyuncu devreyi seçmeden kendisi kurar (x'in isteği). `BuildPuzzle` + `BuildCircuit`: boş kapılar; her kapının türü ve iki teli, her çıkışın kaynağı ←/→ ile seçilip ↑/↓ ile değişir, Enter tabloyu her çıkış için test eder. `CircuitLock` kasa şalterine (`VaultSwitch`) bağlı: [E] Wire the lock önce yarım toplayıcıyı (2 kapı), sonra tam toplayıcıyı (5 kapı) açar; ikisi geçip panel kapanınca şalter kendisi çekilir. y'nin `storage_interactions.tscn` ve `wall_switch.gd` (`circuit_lock` export'u) dosyalarına x'in onayıyla eklendi. `man adder`. Test: `test_adder_build` 12, `test_storage_interactions` 27.
- [ ] **12.5** Bölüm 04 · Binary ve hex — Memory bit plakaları: duvarda `0x2A` gibi hedef, yerde bit 7..0 için 8 plaka, değer canlı hex. **M** · R: Fizik · Sahip: ? (y yapar ya da y'nin onayıyla x)
- [x] **12.6** Bölüm 05 · Process'ler (OS) — Memory tamiri: `ps` ile virüs process'ini bul, `kill -9 <pid>`, sonra `commit` (C1: basılı tutma kalktı). **S** · Sahip: x · y'nin onayı: `RepairTerminal`
  > **Bitti (18 Ara, x/repair-chapters):** `world/terminal/scenarios/memory.tres`: virusd (pid 1337) RAM'i yiyor, düz `kill` (SIGTERM) etkisiz, `kill -9` + `commit` tamir eder. Terminal [E] Open terminal ile açılır, basılı tutma kalktı (C1). Test: `test_memory_interactions` 48.
- [x] **12.7** Bölüm 06 · Ağlar — Network tamiri: `ping` başarısız, `traceroute` ile kopuk hop, `route add`. **M** · Sahip: x · y'nin onayı: `RepairTerminal`
  > **Bitti (18 Ara, x/network-shell, x'in seçimi: kablolardan sonra shell):** üçüncü kablo PC'yi açar, fanlar döner, sonra `world/terminal/scenarios/network.tres` shell'i gelir. `ping core` başarısız, `traceroute core` relay-a'dan sonra `* * *`, `route -n` 10.0.2.0/24'ün ölü relay-a'dan geçtiğini gösterir. `route del` + `route add ... gw 10.0.0.1` ya da `ip route replace`, sonra `commit` bölgeyi tamir eder. y'nin `network_pc_case.gd/.tscn` dosyalarına eklendi. Test: `test_network_interactions` 47.
- [x] **12.8** Bölüm 07 · Dosya sistemi ve izinler — Storage tamiri (kasa içi): `ls -l`, `cd`, `cat`, `chmod +x repair.sh`, `./repair.sh`. **S** · Sahip: x · y'nin onayı: `RepairTerminal`
  > **Bitti (18 Ara, x/repair-chapters):** `world/terminal/scenarios/storage.tres`: `/srv/archive/tools/repair.sh` +x olmadan `Permission denied`; `chmod +x`, `./repair.sh`, `commit` (hedef: exec + ran). Test: `test_storage_interactions` 26.
- [ ] **12.9** Bölüm 08 · Hash ve bütünlük (güvenlik) — Geri Dönüşüm Kutusu: 3 gerçek dosyanın `sha256sum`'u imza listesiyle eşleşir, sahte dosyanınki eşleşmez. **S** · Sahip: x · y'nin onayı: oda y'nin
- [ ] **12.10** Bölüm 09 · İkili arama (algoritma) — Storage labirent köşesi: bozuk sektör 0-127 arasında, terminal "higher/lower" der, 7 denemede bulunur (log2 128). **S** · Sahip: x · yer y'nin onayıyla
- [ ] **12.11** Bölüm 10 · Regex (diller ve otomatlar) — Hub → Core koridorunda log terminali: `grep -E` ile virüsün izini filtrele, sonuç Core'da bir ipucu verir. **S** · Sahip: x · yer y'nin onayıyla
- [ ] **12.12** Bölüm 11 · Veritabanı (SQL) — Storage arşiv kulesi (`ArchiveSpire`) dibinde terminal: `SELECT ... WHERE` ile virüsün giriş kaydını bul. **M** · Sahip: x
- [ ] **12.13** Bölüm 12 · Stack ve pointer (veri yapıları) — Memory slab'leri adres etiketi taşır; terminal `*(*0x10)` sorar, oyuncu adresten adrese gider. **M** · Sahip: x · yer y'nin onayıyla
- [ ] **12.14** Bölüm 13 · Deadlock (paralel hesaplama) — Network alt katında iki process birbirini bekler; panelde kilit sırasını değiştirip çöz. **M** · Sahip: x · yer y'nin onayıyla
- [ ] **12.15** Bölüm 14 · Sıralama ve parçalanma — Storage'da bir çıkmazda "defrag": dağınık dosya bloklarını (itilebilir kutu, 4.8 `PropPusher`) sıraya diz. Geri Dönüşüm Kutusu girişindeki kutu değil, başka bir çıkmaz. **M** · R: Fizik · Sahip: x · yer y'nin onayıyla
- [ ] **12.16** Sistem olayları ve bilgi anahtarlı kilitler: her yeni tamirden sonra en eski tamir edilen bölgede olay (memory leak, paket kaybı, disk dolu), 1-2 düşman geri gelir, ödül XP; bir bölgedeki kilit başka bölümde öğrenilen bilgiyle açılır. **M** · R: Core loop, Level · Sahip: x (düşman doğuşu y ile)
  - 18 Ara (x/system-events): sistem olayları bitti (Memory leak, paket kaybı, disk dolu; en çok 2; `du`/`df`). Kalan: bilgi anahtarlı kilit.
- [x] **12.17** Victory ekranında "öğrenilenler": çözülen bölümlerin listesi, her biri tek satır. **S** · R: UI · Sahip: x
  > **Durum (18 Ara, x/victory-learned):** `LearnedLog` (statik, autoload yok): `TerminalScenario` ve `CircuitPuzzle`'da `chapter` + `learned`; shell `commit` ve çözülen devre bölüm satırını ekler, aynı bölüm satırını yeniler. `VictoryScreen` listeyi gösterir, boşsa blok gizli; yeni koşu (`reset_run_stats`) listeyi siler. Test: `test_learned_log` 10.
> **Karar (x, 19 Ara 2026): ipucunu NPC'ler verir.** 1a: shell'de `hint` boş başlar, her NPC görevi bir ipucu
> kartı (`ClueBook`) açar; kart yoksa `hint` kimin bildiğini söyler. 2c: her bölgeye ayrı küçük görev. 3a: ipucu parça
> parça (önce komut, sonra bayrak/hedef), oyuncu `man` ile birleştirir. 4a: `help` ve `man` açık kalır. Görevlerin
> kapsamı ve git gibi kayıt (commit, push, PR, merge) için kararlar soruldu.
> **Karar (x, 19 Ara 2026, hepsi a):** her bölgede uzman tek görev verir: Bug'ların koruduğu 3 veri parçası
> (`QuestShard`, `ShardQuest`, bölgenin BugSpawn işaretlerinde). Parçalar komut kartını (`<bölge>_cmd`), devre
> bulmacası hedef kartını (`<bölge>_target`) açar; tamir terminalinin `hint`'i bunlara bağlı. Kayıt: checkpoint
> `git commit`, çıkış `git push`, Continue ve Saves ekranı; tamir PR açar, uzman onaylar; düşmanlar sıfırlanır.
> **Kayıt yapıldı (19 Ara, x/git-save):** `SaveRepo`, `SaveController`, Continue, Saves, tamir PR'ı. Test: `test_git_save` 11.

- [x] **12.19** Helper rehber: Helper sıradaki uzmana ya da bölüm istasyonuna götürür; `ObjectiveTracker`'da "uzman" hedef
  türü, HUD oku ve M haritası. **M** · R: AI, UI · Sahip: x
  > **Durum (18 Ara, x/helper-guide, kararlar H1a, H2a):** `ObjectiveTracker` bitmemiş uzmanı (`expert` grubu) bölgenin ilk hedefi
  yapar, `Events.expert_finished` ile tamire geçer; HUD oku ve M haritası aynı hedefi gösterir. Helper `game.tscn`'de oyuncunun
  yanında başlar; oyuncu ~3 sn durunca tracker'ın hedefine önden yürür, geride kalınca bekler, hedef değişince yenisine döner.
  Test: `test_helper_objective` 8, `test_game_goal` 5.
- [x] **12.20** Memory uzmanı: mantık kapıları + binary; diyalog (6.1) 3-5 satır, devre panelinde mini alıştırma, bölge kilidi için
  ipucu. Yer: `game.tscn` marker. **M** · R: AI, Core loop · Sahip: x (diyalog sistemi y'nin, kullanım x'in izniyle)
  > **Durum (18 Ara, x/logic-expert, kararlar U1a, U2a):** `ExpertNPC` + `memory_expert.tscn`, Memory kapısının içinde. 8 m'de oyuncuya döner, "!"
  gösterir; [E] Talk → 4 satır (bitler, NOT, AND, panel tuşları) → devre paneli (NOT, AND) → 50 XP, `expert_finished`, ipucu (`ps aux`,
  `kill -9`, `commit`); sonra kısa özet. Çözülmeden kapanırsa bir satırlık tekrar, sonra panel. Test: `test_logic_expert` 12.
- [x] **12.21** Network uzmanı: ağlar (ping, route) üstüne aynı kalıp. **S** · [K] · Sahip: x
  > **Durum (18 Ara, x/logic-expert):** `network_expert.tscn` Network kapısının içinde (dünya (45, 0, 3.5)): yedek bağlantı = OR
  (`network_or.tres`), ipucu `traceroute` ve `ip route replace`.
- [x] **12.22** Storage uzmanı: dosyalar ve izinler üstüne aynı kalıp. **S** · [K] · Sahip: x
  > **Durum (18 Ara, x/logic-expert):** `storage_expert.tscn` Storage girişinde (dünya (-45, 0, 3.5)): RAID parity = XOR
  (`storage_xor.tres`), ipucu `ls -l`, `chmod +x`, `./repair.sh`.
- [ ] **12.18** Bölüm sesleri: iki takım, aynı 8 rol (`audio/ui_sfx.gd`). Kendi takımımız `audio/sfx/ui/gen/` hazır; Kenney CC0 takımı `audio/sfx/ui/kenney/`'e x ekleyince gelir (CREDITS satırıyla). Oyunda karşılaştırılıp biri seçilir, sonra terminal ve devre paneline bağlanır. **S** · R: Ses/UI · Sahip: x

**Kesme sırası (zaman yetmezse, önce kesilen):** 12.16'da bilgi anahtarlı kilitler ve ilk olaydan sonraki olaylar → 12.15 → 12.14 → 12.13 →
12.12 → 12.11 → 12.10 → 12.9. 12.1-12.8 ve 12.17 kesilmez.
