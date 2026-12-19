# Sözleşme: yaralı (casualty) verisi

Sahibi: mantık tarafı (`lua/homigrad/milrp/casualty/`). Görünüm: `lua/homigrad/milrp/casualty/view/` (ayrı ajan).
Görünüm yalnızca aşağıdaki fonksiyonu ve kancayı okur; ağ mesajı tanımlamaz, oyun durumunu değiştirmez.

## Ne zaman çalışır

Sunucuda `zb.IsPersistent()` doğruysa **ya da** `hg_mrp_casualty 1` ise. İkisi de kapalıysa hiçbir şey gönderilmez
ve istemcideki durum `down = false` kalır (açıkken kapatılırsa yerdeki oyunculara bir kez `down = false` gider).

## İstemci arayüzü

```lua
local st = hg.MRP.Casualty.GetViewState()
-- st.down             bool          yerel oyuncu yerde mi
-- st.medicDistance    number|nil    en yakın sıhhiyeciye mesafe, tam sayı metre (yoksa nil)
-- st.medicName        string|nil    sıhhiyecinin oyundaki adı (NW "PlayerName", boşsa Nick)
-- st.medicApproaching bool          son örnekte mesafe 0,25 m'den fazla azaldıysa true
-- st.timeLeft         number|nil    ölüme tahmini saniye (ondalıklı; aşağıya bakın)
```

- Her çağrı yeni bir tablo döndürür; saklayıp değiştirmek güvenlidir.
- `timeLeft`, iki sunucu güncellemesi arasında istemcide `CurTime()` ile geri sayar; her karede çağırmak yeterli.
- `down = false` iken diğer alanlar `nil`/`false`'tur.

Kanca (yalnızca sunucudan yeni veri gelince, en fazla saniyede 2 kez):

```lua
hook.Add("HG_MRP_CasualtyStateChanged", "view", function(new, old)
	-- new, old: GetViewState() biçiminde tablolar (old.timeLeft geri sayılmamış son değerdir)
end)
```

Hazır metinler (`lua/homigrad/lang/<dil>/milrp.lua`):

| Anahtar | en | Argümanlar |
|---|---|---|
| `milrp.casualty_medic` | `Nearest medic: %s (%d m)` | ad, metre |
| `milrp.casualty_medic_approaching` | `Nearest medic: %s (%d m, on the way)` | ad, metre |
| `milrp.casualty_no_medic` | `No medic nearby` | – |
| `milrp.casualty_time_left` | `Time left: %d:%02d` | dakika, saniye |

Örnek: `hg.L("milrp.casualty_medic", st.medicName, st.medicDistance)`.

## Güncelleme hızı ve ağ

- Sunucu her 0,5 sn'de bir bakar. Mesaj (`hg_mrp_casualty`) yalnızca yerdeki oyuncunun kendisine ve yalnızca
  gösterilen bir şey değiştiğinde gider: tam metre, isim, `medicApproaching`, `timeLeft`'in varlığı ya da
  istemcinin geri sayımından 2 sn'den fazla sapması.
- Biçim: `bool down`; down ise `bool hasMedic` [+ `uint16 metre`, `string ad`, `bool approaching`],
  `bool hasTime` [+ `uint16 saniye`].
- Maliyet: kimse yerde değilse her 0,5 sn'de bir oyuncu listesi taraması (64 ucuz kontrol). Yerde D oyuncu
  ve M sıhhiyeci varsa O(P + D·M) mesafe karşılaştırması / 0,5 sn; tik başına hiçbir şey yapılmaz.

## Tanımlar (sunucu)

**Yerde** (`hg.MRP.Casualty.IsDown(ply)`): oyuncu ve organizması canlı, ve şunlardan biri:
- `org.otrub` (bilinçsiz; `org.incapacitated` bunu zaten gerektirir),
- `org.heartstop` (kalp durması),
- ragdoll'da ve kalkamıyor: `org.canmove == false` (omurga), `org.critical` ya da `org.blood < 2700`
  (sv_organism.lua bu değerin altında ragdoll'u zorlar).

**Sıhhiyeci**: `hook.Run("HG_MRP_IsMedic", ply)` `true`/`false` döndürürse o geçerli; `nil` ise varsayılan:
`ply.Profession == "doctor"` ya da `hg.MRP.Casualty.MedicItems` içindeki bir silahı taşıyor (varsayılan yalnızca
`weapon_medkit_sh`; bandaj/turnike herkeste olabileceği için sayılmaz). Ayrıca canlı, bilinçli ve kendisi yerde değil.
Not: bu depoda `ply.Profession` hiçbir yerde atanmıyor (yalnızca okunuyor); rol sistemi kancayla ezecek.

**Görünürlük**: `hook.Run("HG_MRP_MedicVisibleTo", medic, patient)` `false` döndürürse o sıhhiyeci o hastaya
gösterilmez (ör. karşı taraf). Varsayılan: herkes görünür.

**Kalan süre** (`hg.organism.EstimateTimeToBrainDeath(org)`, `sv_lungs.lua`): yalnızca organizma şu an ölüme
gidiyorsa sayı verir: canlı, nefes alamıyor (`o2.curregen == 0`: kalp durması, akciğer/trakea işlemiyor, boğulma)
ve berserk değil. Hesap: o2'nin 0,25'in altına inme süresi + beynin 0,7'ye (ölüm) çıkma süresi, `sv_lungs.lua`'daki
oranlarla ve `hg_rescue_window_scale` ile. "Hiçbir şey değişmezse" tahminidir: kalp masajı, adrenalin, mannitol
onu uzatır. Nefes alıyor ama kan kaybediyorsa `nil` döner, çünkü o durumda ölüm anı bugünkü organizmada
kan kaybı hızına, pıhtılaşmaya ve rastgele olaylara bağlıdır ve dürüstçe hesaplanamaz; kalp durunca sayı başlar.

## Kurtarma penceresi

Sunucu convar'ı `hg_rescue_window_scale` (varsayılan `1`, 0,1–20). Yalnızca hipoksiden gelen beyin hasarı hızını
böler (`sv_lungs.lua`, module[2] sonu). Kanama, ağrı, nabız, o2 tükenme hızı, kafatası/beyin travması değişmez.

Kalp durması, tam o2 (30) ile, başka hiçbir şey olmadan (sunucu kodundan hesaplanmış, oyunda ölçülmedi):

| Ölçek | o2 tükenmesi | Beyin fazı (o2 < 0,25 → beyin 0,7) | Toplam |
|---|---|---|---|
| 1 | ~71 sn | ~144 sn (2,4 dk) | ~3,6 dk |
| 1,5 | ~71 sn | ~222 sn (3,7 dk) | ~4,9 dk |
| 2 | ~71 sn | ~303 sn (5,1 dk) | ~6,2 dk |
| 2,5 | ~71 sn | ~389 sn (6,5 dk) | ~7,7 dk |
