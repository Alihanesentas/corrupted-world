## Aşama 6 — Bizim NPC'ler

- [ ] **6.1** Diyalog sistemi: veri tabanlı (Resource), görev durumuna göre değişen metin, diyalog paneli. **M** · [P] · Sahip: y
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
- [ ] **6.3** Guide NPC: tutorial akışı, kontrollerin oyunda anlatılması, hedef göstergesi. **M** · R: Kontrol, Level · Sahip: x
- [ ] **6.4** Bölge sakinleri: tamir öncesi/sonrası görünüm ve diyalog. **S** · Sahip: y
- [x] **6.5** Etkileşim prompt'u ("E: Konuş"), world-space. **S** · R: UI · Sahip: y
  > Kararlar (y, 15 Ara): `components/interact_prompt.gd` (`InteractPrompt`, Node3D, prompt noktası). Metin İngilizce
  > `[E] Use`: tuş `ControlsList.action_keys(&"interact")`'ten (TakedownPrompt gibi), fiil Interactable'ın `action_text`'i
  > (NPC için "Talk"). ASCII'de okunsun diye 2D Label + `unproject_position`, koyu outline, kendi CanvasLayer'ı **16**
  > (can barı 15 üstü, envanter 20 altı). İlk odakta kurulur, gizliyken `_process` kapalı, kamera arkasındaysa gizli.
  > `Interactable`'ın `prompt`'u boşsa çocuk InteractPrompt'u ya da `prompt_height`'ta varsayılanı kullanılır; bir
  > nesneye özel görünüm için altına elle InteractPrompt konur. Mantık ve test: 3.6 notu. Sunum: `pres/17-etkilesim`.
