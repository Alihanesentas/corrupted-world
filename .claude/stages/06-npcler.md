## Aşama 6 — Bizim NPC'ler

- [ ] **6.1** Diyalog sistemi: veri tabanlı (Resource), görev durumuna göre değişen metin, diyalog paneli. **M** · [P] · Sahip: y
- [ ] **6.2** Helper process (müttefik): Follow → Guide → Hide (tehlikede kaçar) → Assist. Rubrikteki "tehlikeye tepki veren müttefik". **L** · [P] · R: AI · Sahip: x
- [ ] **6.3** Guide NPC: tutorial akışı, kontrollerin oyunda anlatılması, hedef göstergesi. **M** · R: Kontrol, Level · Sahip: x
- [ ] **6.4** Bölge sakinleri: tamir öncesi/sonrası görünüm ve diyalog. **S** · Sahip: y
- [x] **6.5** Etkileşim prompt'u ("E: Konuş"), world-space. **S** · R: UI · Sahip: y
  > Kararlar (y, 15 Ara): `components/interact_prompt.gd` (`InteractPrompt`, Node3D, prompt noktası). Metin İngilizce
  > `[E] Use`: tuş `ControlsList.action_keys(&"interact")`'ten (TakedownPrompt gibi), fiil Interactable'ın `action_text`'i
  > (NPC için "Talk"). ASCII'de okunsun diye 2D Label + `unproject_position`, koyu outline, kendi CanvasLayer'ı **16**
  > (can barı 15 üstü, envanter 20 altı). İlk odakta kurulur, gizliyken `_process` kapalı, kamera arkasındaysa gizli.
  > `Interactable`'ın `prompt`'u boşsa çocuk InteractPrompt'u ya da `prompt_height`'ta varsayılanı kullanılır; bir
  > nesneye özel görünüm için altına elle InteractPrompt konur. Mantık ve test: 3.6 notu. Sunum: `pres/17-etkilesim`.
