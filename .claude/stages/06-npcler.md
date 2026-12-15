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
- [ ] **6.3** Guide NPC: tutorial akışı, kontrollerin oyunda anlatılması, hedef göstergesi. **M** · R: Kontrol, Level · Sahip: x
- [ ] **6.4** Bölge sakinleri: tamir öncesi/sonrası görünüm ve diyalog. **S** · Sahip: y
- [ ] **6.5** Etkileşim prompt'u ("E: Konuş"), world-space. **S** · R: UI · Sahip: y
