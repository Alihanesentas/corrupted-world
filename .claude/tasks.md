# Görev panosu (indeks)

Geliştirme **sıralı aşamalarla** ilerler (divide and conquer). Her aşamanın süreçleri
`.claude/stages/` altında ayrı dosyada. **Sadece aktif aşamanın dosyasını oku**, diğerlerine
ancak bağımlılık gerekiyorsa bak. Süreç bitince aşama dosyasında kutuyu işaretle ve buradaki
sayacı güncelle.

Teslim tarihi kesin değil (tahminen 1-2 hafta, başlangıç 9 Aralık 2026).

| # | Aşama | Durum | Biten | Dosya |
|---|---|---|---|---|
| 0 | Kurulum | bitti (0.4 y'de) | 4/5 | `stages/00-kurulum.md` |
| 1 | Temel asset'ler ve dünya | aktif | 5/12 | `stages/01-asset-dunya.md` |
| 2 | Shader ve görsel katman | bekliyor | 0/7 | `stages/02-shader.md` |
| 3 | Temel component'ler ve altyapı | bekliyor | 0/8 | `stages/03-componentler.md` |
| 4 | Oyuncu mekanikleri | bekliyor | 0/10 | `stages/04-oyuncu.md` |
| 5 | Düşman NPC'ler | bekliyor | 0/10 | `stages/05-dusmanlar.md` |
| 6 | Bizim NPC'ler | bekliyor | 0/5 | `stages/06-npcler.md` |
| 7 | İlerleme ve görevler | bekliyor | 0/6 | `stages/07-ilerleme.md` |
| 8 | Oyun döngüsü ve UI | bekliyor | 0/4 | `stages/08-oyun-dongusu.md` |
| 9 | Hikaye, intro ve boss | bekliyor | 0/4 | `stages/09-hikaye-boss.md` |
| 10 | Ses | bekliyor | 0/3 | `stages/10-ses.md` |
| 11 | Cila, test ve teslim | bekliyor | 0/7 | `stages/11-teslim.md` |

**Etiketler:** Boyut **S** ≈ 1-2 saat, **M** ≈ yarım gün, **L** ≈ 1 gün+ · **[P]** sunum dosyası
gerekir · **[K]** kesilebilir · **R:** rubrik kriteri · **Sahip:** `x`, `y` veya `?` (atanmadı)

## Kesme sırası (zaman yetmezse)
1. 2.6 düşmana özel karakter setleri
2. 5.6 Trojan
3. 7.4 combo açılımları
4. 7.3'te üçüncü skill
5. 9.2 intro'yu tek ekran metne indir

**Kesilmez:** 5.4 Bug + 6.2 Helper (2 NPC tipi = AI kriteri), 8.1 menü/game over/restart,
11.4 build, 11.5 README, 11.6 video.
