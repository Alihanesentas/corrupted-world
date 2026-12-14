# Düşman yürüme haritası (NavMesh, 1.10)

Sahibi: y. Düşmanların yol bulduğu harita. 9 bölgenin hepsini, gizli odaları ve üst katları kapsar.

| Dosya | Ne |
|---|---|
| `nav_settings.tres` | Bütün ayarlar (ajan 0,4 / 1,8 m, tırmanma 0,25 m, eğim 40°, hücre 0,1 / 0,05 m, kopuk ada sınırı 25). Inspector'dan değişir, sonra yeniden hesapla. |
| `bake_navmesh.gd` | Hesap betiği. Kapı listesi (`DOORS`) da burada. |
| `world_navmesh.res`, `doors/*.res` | Betiğin ürettiği haritalar. Elle düzenlenmez. |
| `world_navigation.tscn` | Betiğin kurduğu sahne: `Main` + `Doors/<parça>` (hepsi başta kapalı). Elle düzenlenmez. |
| `world_navigation.gd` | `set_door_open(kapı, açık)`: 7.1 kapı açınca bunu çağırır. |

## Harita nasıl yeniden hesaplanır

Repo kökünden tek komut (yaklaşık 1 saniye):

```sh
"$GODOT" --headless --path . --script world/navigation/bake_navmesh.gd
```

Sonra testi çalıştır, `0 failed` görmelisin:

```sh
"$GODOT" --headless --path . --script tools/tests/test_navmesh.gd
```

**Ne zaman gerekir:** `world/regions/` altında zemin, duvar, rampa, platform, köprü ya da kapı kesiği değişince.
Özellikle **1.7 giydirmeden sonra** (yeni prop'lar katman 1'de çarpışma ekliyorsa yürüme alanı değişir) ve bir bölge
`world.tscn` içinde taşınınca. Yeni bir kapı eklenince önce `bake_navmesh.gd` içindeki `DOORS` tablosuna satır ekle.
Değişen `.res` dosyalarını ve `world_navigation.tscn`'i commit'le.

> **Editördeki "Bake NavigationMesh" düğmesine BASMA.** `Main` ya da bir kapı parçası seçiliyken üstte çıkan bu düğme
> haritayı bu betikle değil, o node'un altındaki geometriden hesaplar. Altında geometri olmadığı için haritayı **boşaltır**
> ve `.res` dosyasının üstüne yazar. `world.tscn`'deki `Navigation` node'unda da basma: ikinci, kapısız bir harita oluşur.
> Haritayı sadece yukarıdaki komut günceller.

Hesap sırasında Godot "had to parse RenderingServer meshes at runtime" uyarısı verir. Bu uyarı Godot'un CSG okuyucusundan
geliyor, ayar "sadece çarpışma şekilleri" olsa da çıkıyor. Sadece hesap betiğinde görünür, oyunda görünmez. Zararsız.

## Düşmanlar haritayı nasıl kullanır

Düşmanlar bu haritada `ai/navigation.gd` (`EnemyNavigation`, 5.2) ile yürür. Kapalı bir kapının arkasındaki hedef
için `path_not_found` sinyali gelir ve düşman durur; kapı `set_door_open()` ile açılınca aynı hedefe yol bulunur.
Test: `tools/tests/test_navigation.gd`.

## Kapılar

Ana harita bütün kapılar **kapalıymış** gibi hesaplanır: her kapı ağzına hesap sırasında görünmez bir engel konur,
haritada orada boşluk kalır. Her kapı için ayrı küçük bir **kapı parçası** hesaplanır. Parça o boşluğu tam doldurur
ve başta kapalıdır (`enabled = false`). Kapalı kapıdan düşman yol bulmaya çalışmaz, takılmaz.

| Parça | Kapılar |
|---|---|
| `HubCoreGate` | Core kapısı |
| `StorageVaultDoor` | Storage kasası |
| `MemoryHiddenWall`, `QuarantineShortcutDoor` | Karantina odasının giriş ve çıkışı |
| `NetworkHiddenWall` | Dead link gizli girişi |
| `DeadLinkReturnPassage` | `NetworkHiddenExitDoor` + `DeadLinkCorridorExitDoor` (ikisi de açılınca açılır) |
| `StorageHiddenWall` | Recycle bin gizli girişi |
| `RecycleBinCorridorExitDoor`, `CorridorsHiddenExitDoor` | Recycle bin çıkış geçidinin iki ucu |

Dead link dönüş geçidi tek parça: iki kapısı arası sadece 3 m. Kapılar kapalıyken aradaki parça ana haritada küçük bir
kopuk ada olarak silinirdi.

## Godot'ta bakmak

1. `world/walk_test/walk_test.tscn` → kök `WalkTest` → Inspector'da **Show Navmesh** işaretle → F6.
   Ya da üst menü **Debug → Visible Navigation**.
2. Yürüme haritası zeminde mavi görünür. Kapı ağızlarında boşluk olmalı (kapılar kapalı).
3. Bir parçayı görmek için editörde `world_navigation.tscn`'i aç, `Doors/<parça>` → **Enabled** işaretle (kaydetmeden geri al).
