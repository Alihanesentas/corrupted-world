---
paths:
  - "**/*.tscn"
  - "**/*.tres"
  - "project.godot"
---

# Godot dosya kuralları

- Her `.tscn` sahnesinin tek sahibi var (aşama dosyasındaki "Sahip"). Başkasının sahnesini
  değiştirme, gerekiyorsa sahibine sor ya da kendi sahnende instance et.
- Büyük `.tscn`/`.tres` dosyalarını baştan sona okuma: `grep -n` ile ilgili node'u bul,
  sadece o aralığı oku.
- `project.godot` değişikliğini (input, autoload, layer) commit mesajında belirt.
- `autoload/events.gd`: sadece ekleme yapılır, mevcut sinyal adı/imzası değişmez.
- Ortak isimler (layer, sinyal, action, klasör) için: `.claude/architecture.md`.
- `.uid` ve `.import` dosyaları commit edilir. `.godot/` edilmez.
