---
paths:
  - "**/*.gd"
  - "**/*.gdshader"
---

# GDScript kuralları (rubrikte Kod mimarisi kriteri bunlara bakıyor)

- Küçük, tek işi olan component'ler. God class yok. Bir script ~200 satırı geçiyorsa böl.
- Tipli GDScript: değişkenlere ve fonksiyonlara tip yaz (`var speed: float`, `-> void`).
- Ayarlanabilir her değer `@export`. Düşman, skill ve stat verileri `Resource` (`.tres`) içinde.
- Sistemler arası iletişim sinyallerle (`Events` autoload veya node sinyalleri).
  `_process`/`_physics_process` içinde `get_node`, `find_child` veya `get_tree().get_nodes_in_group` yok.
  Referansları `@onready` ile al.
- HUD her karede değil, sinyal geldiğinde güncellenir.
- Tuşlar her zaman Input Map action'ı, kodda sabit tuş yok.
- Kod içi yorumlar kısa ve İngilizce. Dosya başında `##` ile bir satırlık açıklama.
- Ölçü ve hızlar `docs/level-metrics.md`'ye uyar.
