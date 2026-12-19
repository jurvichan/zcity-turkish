# Kalıcı dünya (persistent mode) ve `milrp` modu

Durum: Aşama 1 iskeleti. Oyunda henüz denenmedi; aşağıdaki her şey kod okumasına dayanır.

Kalıcı dünyada tur yoktur. Sunucu tek bir modu (varsayılan `milrp`) hiç bitirmeden çalıştırır; oyuncu ölünce
bir süre bekler ve üste yeniden doğar. `zb_persistent 0` (varsayılan) iken hiçbir mevcut modun davranışı değişmez.

## Açma

Sunucu konsolunda (ya da `server.cfg` içinde):

```
zb_persistent 1
zb_persistent_mode milrp      // varsayılan zaten milrp
zb_milrp_respawn_delay 10     // isteğe bağlı, saniye
changelevel <harita>          // ya da sunucuyu yeniden başlat
```

Convar'lar `FCVAR_ARCHIVE` olduğu için kalıcıdır. Değeri oyun sırasında değiştirmek de çalışır (o anki tur bitirilip
kalıcı moda geçilir), ama temiz sonuç için haritayı yeniden yükleyin.

| Convar | Varsayılan | Ne yapar |
|---|---|---|
| `zb_persistent` | `0` | `1`: tek, bitmeyen oturum. Sunucu tarafı, istemcilere de kopyalanır (`FCVAR_REPLICATED`). |
| `zb_persistent_mode` | `milrp` | Sonsuza dek çalışacak modun anahtarı. Bilinmeyen bir değer verilirse konsola bir kez uyarı yazılır ve `milrp` kullanılır. |
| `zb_milrp_respawn_delay` | `10` | Ölümden yeniden doğmaya kadar geçen süre (saniye, 0–600). |

Kod içinden kontrol: `(zb and zb.IsPersistent and zb.IsPersistent())`. Sunucuda çalışan modun anahtarı:
`zb.GetPersistentMode()` (kalıcı dünya kapalıysa `nil`).

## Açıkken ne değişir

- Sunucu ilk kez düşündüğünde mod, bugün tek oyuncunun tetiklediği yolla (tur sonu → ara → tur başı) bir kez başlatılır.
  Oyuncu sayısı şartı yoktur: 0 ya da 1 oyuncuyla da başlar. Tek oyuncu için bot eklenmez.
- `milrp` için `ShouldRoundEnd` hep `false` döner: tur hiç bitmez, "sıkıcı tur" kesmesi de çalışmaz.
- Mod rotasyonu yoktur; bir sonraki mod hep aynı kalıcı moddur. 15 turdan sonraki zorunlu RTV ve oy sayısıyla tetiklenen
  RTV `sv_roundsystem.lua` içinden başlamaz.
- `trigger_changelevel` olan haritalarda zorunlu CO-OP'a geçiş yapılmaz.
- Lobi/tur sonu sırasındaki "herkes herkesi duyar" kuralı uygulanmaz.
- Sonradan katılan oyuncu izleyiciye atılmaz; modun normal doğma yolundan geçer ve üste doğar.
- Her doğuşta (ölüm sonrası, katılım) oyuncuyu mod yerleştirir. Ragdoll'dan kalkma bundan etkilenmez.
- Ölen oyuncu, süre dolunca **kendiliğinden** yeniden doğar (tuşa basmak gerekmez; izleyici tuşları kamera değiştirmeye
  devam eder). İzleyici takımındaki (`TEAM_SPECTATOR`) oyuncular doğmaz. `hg_norespawn 1` yine her doğuşu engeller.
- Yeniden doğma zamanı `mrp_respawn_at` ağ değişkeniyle istemciye gider; görünüm tarafı bunu
  `hg.MRP.Respawn.GetViewState()` ile okur (`docs/milrp/contracts/respawn.md`).

## `milrp` modu

- Rastgele seçilmez (`Chance = 0`); listede yalnızca kalıcı dünya açıkken başlatılabilir görünür.
- Harita yalnızca dünya ilk başladığında bir kez temizlenir; sonra hiç temizlenmez.
- Oyuncular T/CT'ye dağıtılmaz; şimdilik herkes takım 0'dadır. Ordu/birlik ayrımı karakter sistemiyle (Aşama 2) gelecek.
- Oyuncu silahsız doğar, yalnızca eller (`weapon_hands_sh`) verilir. Rastgele loot kapalıdır (`LootSpawn = false`).
- Karma (`GuiltDisabled`) bilerek ayarlanmadı; kalıcı dünyadaki karma kuralları sistemler iş kolunundur.
- Doğma noktası seçimi: `MRP_BASE_SPAWN` noktaları → yoksa `Spawnpoint` noktaları → o da yoksa haritanın
  `info_player_*` varlıkları. Noktalar arasından başka bir oyuncunun üstünde olmayanı seçilir; noktanın yönü varsa oyuncu
  o yöne bakar.

## Noktaları oyun içinde yerleştirme

Mevcut nokta komutları kullanılır (yetkili gerekir; sohbete yazılır). Nokta, oyuncunun durduğu yere ve baktığı yöne
(yalnızca yatay açı) kaydedilir; dosya `data/zbattle/mappoints/<harita>/<GRUP>.json` olur.

```
!pointnew MRP_BASE_SPAWN          // üs doğma noktası ekle (birden çok eklenebilir)
!pointremove MRP_BASE_SPAWN 3     // 3 numaralı noktayı sil
!pointremove MRP_BASE_SPAWN *     // gruptaki tüm noktaları sil
!pointnew MRP_HOSPITAL            // hastane
!pointnew MRP_ARMORY              // cephanelik
!pointnew MRP_FOB                 // ileri üs
```

Noktaları görmek için istemci konsolunda `zb_drawpoints 1` (yalnızca yetkili; adları gizlemek için
`zb_drawpoints_names 0`). Yeni nokta ekledikten sonra liste kendiliğinden güncellenir; gerekirse `zb_pointsupdate`.

Not: `MRP_HOSPITAL`, `MRP_ARMORY`, `MRP_FOB` şimdilik yalnızca kayıtlıdır; hiçbir davranışa bağlı değildir.
Bu PR ile `zb_drawpoints` çiziminin hiçbir grubu göstermemesine yol açan hata da düzeltildi.

## Bilinen sınırlar

- Oyunda denenmedi. Her değişiklik kod okumasına dayanıyor.
- Yetkilinin `!endround` komutu kalıcı dünyada bir "yumuşak sıfırlama"dır: herkes öldürülüp üste yeniden doğar
  (harita temizlenmez). Mod yine `milrp` olarak devam eder.
- Çekirdekte RTV yalnızca `zb:PreRound` içinden başlıyordu; kalıcı dünyada o kola hiç girilmez (15 tur sonrası
  zorunlu RTV dahil). Oyuncu `!rtv` oylarını `sv_rtv.lua` tarafında sistemler iş kolu (PR #65) reddeder. Yetkilinin
  `!forcertv` komutu bilerek açık bırakıldı.
- Oyuncu olmayan bir sunucu uykuya geçerse (`sv_hibernate_think 0`) mod ilk oyuncu girene kadar başlamaz; ilk oyuncu
  kısa bir ekran kararmasıyla üste taşınır.
- Kalıcı dünya kapalıyken bir yetkili `milrp`'yi elle başlatırsa tur bitmez ve ölenler kendiliğinden doğmaz
  (otomatik doğma yalnızca `zb_persistent 1` iken çalışır).
- Ölüm süresi motorun ölüm anından sayılır; organizmanın yerde yatma/kurtarma penceresi (canlıyken) bu süreye dahil değildir.
- Envanter, karakter ve zimmet kalıcı değildir; bunlar sonraki aşamalarda gelecek.
- `lua/homigrad/organism/tier_1/cl_main.lua` içindeki bayılma/ölüm ses efekti (`DSP 17`) yalnızca `zb.ROUND_STATE == 1`
  iken çalışır. `milrp` başladıktan sonra durum hep 1'de kalır; yalnızca açılıştaki birkaç saniyelik geçişte 0/3 olur.
