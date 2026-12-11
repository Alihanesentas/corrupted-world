## Aşama 7 — İlerleme ve görevler

- [ ] **7.1** Görev/bölge durumu: repair terminalleri, bölge tamir bayrakları, Core kapısı. **M** · R: Core loop, Fizik · Sahip: y
  > 10 Ara 2026 (x): Core (boss) kapısı son aşamada açılır: ana görevler (üç bölge tamiri) bitince. Boss son görevdir.
  > 11 Ara 2026 (y): Memory → Network gizli yolunun gizli duvarı (`HiddenWall`), şalteri (`HiddenWallSwitch`) ve karantina
  > odasının çıkış kapısı (`ShortcutDoor`, 3 veri parçası toplanınca açılır, sonra iki yönlü) da bu görevde yapılır. Greybox'ta açık bırakıldı (1.13).
  > 11 Ara 2026 (y): ölü bağlantı odası (`dead_link.tscn`): Network'teki şalter (`HiddenWallSwitch`), gizli duvar (`HiddenWall`),
  > çıkış kapısı (oda tarafı `CorridorExitDoor`, Network tarafı `HiddenExitDoor`; dışarıdan duvar gibi görünür) ve 3 router'ın
  > sırayla çalışması (`LinkRouter1-3`: < = >, yanlış sırada hepsi söner, baştan başlar) da bu görevde yapılır.
- [ ] **7.2** XP, level, stat puanı (`StatBlock`: Integrity, Power, Clock). **M** · [P] · Sahip: y
  > 11 Ara 2026 (y): ölü bağlantı odasının ödülü (`RewardClock`) kalıcı Clock +1 ("bant genişliği yükseltmesi"), yanında XP.
- [ ] **7.3** Skill'ler: Cache Dash, Ping, Defrag Slash (bölge tamiriyle açılır). **L** · Sahip: ?
- [ ] **7.4** Combo açılımları (level'e bağlı). **S** · [K] · Sahip: ?
- [ ] **7.5** Progression ekranı (Tab): stat dağıtma, skill listesi. **M** · R: UI · Sahip: ?
- [ ] **7.6** Pickup'lar: data (XP), heal. **S** · R: Fizik · Sahip: ?
- [ ] **7.7** Yan görevler: ana yoldan sapınca bulunan isteğe bağlı görevler (ör. kayıp veri toplama, gizli terminal, bir NPC'nin isteği). Ödül XP, skill ya da kestirme. Görev listesi HUD'da. **M** · R: Core loop, Level · Sahip: ?
  > 10 Ara 2026 (x): açık dünya keşfini ödüllendirmek için. Yerleri 1.13 harita tasarımıyla birlikte seçilir.
  > 11 Ara 2026 (y): ilk yan görev yeri karantina odası (`world/regions/quarantine.tscn`): 3 veri parçası, Worm sürüsü alarmı,
  > isteğe bağlı kayıt terminali, ödül XP + can. Akış `docs/design.md` → "Hidden path". Sahip hâlâ atanmadı.
  > 11 Ara 2026 (y): ikinci yan görev yeri ölü bağlantı odası (`world/regions/dead_link.tscn`): Bug + tek Worm, < = > router
  > sırası, ipucu kuzey duvarında, ödül Clock +1 + XP. Akış `docs/design.md` → "Hidden room: dead link". Sahip hâlâ atanmadı.
