# Görev panosu (indeks)

Geliştirme **sıralı aşamalarla** ilerler (divide and conquer). Her aşamanın süreçleri
`.claude/stages/` altında ayrı dosyada. **Sadece aktif aşamanın dosyasını oku**, diğerlerine
ancak bağımlılık gerekiyorsa bak. Süreç bitince aşama dosyasında kutuyu işaretle ve buradaki
sayacı güncelle.

Teslim tarihi kesin değil (tahminen 1-2 hafta, başlangıç 9 Aralık 2026).

| # | Aşama | Durum | Biten | Dosya |
|---|---|---|---|---|
| 0 | Kurulum | bitti | 5/5 | `stages/00-kurulum.md` |
| 1 | Temel asset'ler ve dünya | aktif | 11/13 | `stages/01-asset-dunya.md` |
| 2 | Shader ve görsel katman | bekliyor | 0/8 | `stages/02-shader.md` |
| 3 | Temel component'ler ve altyapı | bitti | 8/8 | `stages/03-componentler.md` |
| 4 | Oyuncu mekanikleri | aktif | 7/15 | `stages/04-oyuncu.md` |
| 5 | Düşman NPC'ler | bitti | 10/10 | `stages/05-dusmanlar.md` |
| 6 | Bizim NPC'ler | aktif | 2/5 | `stages/06-npcler.md` |
| 7 | İlerleme ve görevler | aktif | 5/7 | `stages/07-ilerleme.md` |
| 8 | Oyun döngüsü ve UI | aktif | 0/5 | `stages/08-oyun-dongusu.md` |
| 9 | Hikaye, intro ve boss | aktif | 4/6 | `stages/09-hikaye-boss.md` |
| 10 | Ses | bitti | 3/3 | `stages/10-ses.md` |
| 11 | Cila, test ve teslim | bekliyor | 0/7 | `stages/11-teslim.md` |
| 12 | Öğretici CS bölümleri | aktif | 10/22 | `stages/12-ogretici.md` |

1.7 açık: Memory + Network (y) bitti, Storage + Core (x) kaldı. Aşama 1 sayacı bu yüzden 11/13.
Core giydirmesi 9.4 ile geldi (16 Ara, x, `x/virus-boss`); 1.7 Storage'ın açık küçük işleri kapanınca biter.

**Etiketler:** Boyut **S** ≈ 1-2 saat, **M** ≈ yarım gün, **L** ≈ 1 gün+ · **[P]** sunum dosyası
gerekir · **[K]** kesilebilir · **R:** rubrik kriteri · **Sahip:** `x`, `y` veya `?` (atanmadı)

## İş bölümü ve sıra — ONAYLI (x, 11 Ara 2026; Sahip alanlarına işlendi, 7.7 hâlâ açık)
Alana göre bölüm. Boyut puanı S=1, M=2, L=4; kalan iş ~125, kişi başı ~62. Öncelik rubriğe göre:
AI 25, oyuncu+kamera 15, level 10, core loop 10. Shader cilası sonraya.

- **x: görsel + oyuncu + müttefikler + boss + UI:** 1.7 (Storage, Core), 1.8 · 2.1-2.8 ·
  3.1, 3.2, 3.3, 3.4, 3.5 · 4.1-4.15 · 6.2 Helper, 6.3 Guide · 12.x öğretici CS bölümleri (bölüm sahipleri aşama dosyasında) · 8.1-8.5 · 9.3-9.6 · 11.4
- **y: dünya + düşmanlar + ilerleme + ses:** 1.3, 1.6, 1.7 (Memory, Network), 1.9-1.11, 1.13 (tasarım x ile) ·
  3.6, 3.7, 3.8 · 5.1-5.10 · 6.1, 6.4, 6.5 · 7.1-7.6 · 9.1, 9.2 · 10.1-10.3 · 11.3, 11.5
- **Birlikte:** 11.1, 11.2, 11.6, 11.7
- AI demosu bölünür: x Helper + boss, y Bug + Worm (+ Trojan).

| Dönem | x | y |
|---|---|---|
| 10-12 Ara | 3.1 → 3.3 → 3.4 → 3.5 → 3.2 → 4.1 kontrolcü, 4.2 kamera (test sahnesinde) | 1.6 greybox → 1.9 → 1.10 → 1.11, araya 1.3 |
| 13-15 Ara | 4.3-4.6 animasyon ve dövüş, 2.1 + 2.2 shader, 1.8 ışık | 3.7, 5.1 Perception, 5.2 Nav, 5.4 Bug, 1.7 (Memory, Network) |
| 16-18 Ara | 6.2 Helper, 6.3 Guide, 2.6 setler, 1.7 (Storage, Core), 4.7-4.9 | 5.3 alarm, 5.5 Worm, 5.7-5.9, 6.1, 3.6, 7.1 |
| 19-21 Ara | 9.3 boss, 9.4, 8.1-8.4, 2.3-2.5, 2.7 | 7.2-7.6, 5.10, 9.1, 9.2, 10.x |
| 22-23 Ara | 11.1, 11.2, 11.6, 11.7 birlikte | aynı |

Aşama 12 (17 Ara, x): her CS konusu ayrı bölüm; y'nin bölgelerine düşenler y'nin onayıyla. Ayrıntı: `docs/learning-design.md`.
Teslim öncesi plan (18 Ara, x, 20 karar hepsi a): sıra 9.5 boss adaleti (bitti) → 9.6 → 4.15 → 12.1 → 12.6-12.8 → 12.2 →
12.19 → 12.20-12.22 → 12.16 → 12.3, 12.17. Kararlar ve kesme sırası: `stages/12-ogretici.md`, `04-oyuncu.md` 4.15, `09-hikaye-boss.md`.

Darboğaz: 1.6 → 1.13 → 1.9 → 1.10 gelmeden 5.x başlayamaz (1.13 harita genişletmesi
10 Ara'da eklendi). 7.7 yan görevler henüz atanmadı. 3.5 `StateMachine` ve 3.3 Health erken
biter ki y'nin düşmanları hazır altyapıya otursun.

## Kesme sırası (zaman yetmezse)
1. 2.6 düşmana özel karakter setleri
2. 5.6 Trojan
3. [x] 7.4 combo açılımları (bitti)
4. 7.3'te üçüncü skill
5. 9.2 intro'yu tek ekran metne indir
6. Aşama 12'nin kendi kesme sırası (`stages/12-ogretici.md`): sondan başa doğru

**Kesilmez:** 5.4 Bug + 6.2 Helper (2 NPC tipi = AI kriteri), 8.1 menü/game over/restart,
11.4 build, 11.5 README, 11.6 video.
