# Sözleşme: karakter oluşturma / seçme ekranı (istemci)

Durum: mantık tarafı yazıldı (p2-characters), oyunda henüz denenmedi. Ekran yazılmadı.
Kaynak: `lua/homigrad/milrp/character/cl_characters.lua` (istemci, yalnızca veri), sunucu tarafı aynı klasörde.
Genel arayüz (sunucu fonksiyonları, kancalar, NW değişkenleri): `docs/milrp/contracts/core.md` bölüm 2.

Ekran `lua/homigrad/milrp/character/view/` altında yaşar. Yalnızca aşağıdaki veriyi okur ve aşağıdaki istek
fonksiyonlarını çağırır; kendi ağ mesajını tanımlamaz, oyun durumunu değiştirmez. Bu belgeyi okuyan, kodu okumadan
ekranı yazabilmelidir.

## Ne zaman gösterilir

- Ekran yalnızca kalıcı dünyada anlamlıdır: `zb and zb.IsPersistent and zb.IsPersistent()`.
- Kalıcı dünyada **aktif karakteri olmayan oyuncu doğmaz**: sunucu onu izleyici takımında (`TEAM_SPECTATOR`) bekletir.
  Ekran bu durumda kendiliğinden açılmalıdır: `state.loaded and not state.active`.
- Oyuncu karakter seçince sunucu onu hemen doğurur. Ekran `HG_MRP_CharacterViewStateChanged` ile `state.active`
  dolduğunda kapanabilir.
- Karakter değiştirmek için ekran sonradan da açılabilir (tuş/menü görünüm tarafının kararı).

## Durum: `hg.MRP.Characters.GetViewState()`

Her çağrıda yeni bir tablo döner, asla `nil` değildir. Her karede çağrılabilir; yine de kancayla önbelleğe almak daha iyidir.

| Alan | Tip | Anlamı |
|---|---|---|
| `loaded` | bool | Sunucu bu oyuncunun karakterlerini veritabanından okudu mu. `false` iken liste **boş değil, bilinmiyor** demektir: "yükleniyor" göster, oluştur düğmesini kapat. |
| `ready` | bool | Veritabanı bağlı ve tablolar hazır. `false` ve `loaded == false` ise "veritabanına ulaşılamıyor" göster. |
| `slots` | number | Toplam karakter yuvası (`hg_mrp_char_slots`). |
| `freeSlots` | number | Boş yuva sayısı. `0` ise oluşturma kapalı. |
| `nameMin`, `nameMax` | number | Ad uzunluğu sınırı (karakter sayısı, UTF-8). Giriş kutusu için ipucu; asıl kontrol sunucudadır. |
| `characters` | dizi | Kendi canlı (silinmemiş) karakterleri, yuvaya göre sıralı. Alanları aşağıda. |
| `activeId` | number \| nil | Aktif karakterin kimliği. |
| `active` | tablo \| nil | `characters` içindeki aktif karakter (kısayol). |
| `switchReadyAt` | number | Başka karaktere geçişin serbest kalacağı `CurTime()`. Kalan süre: `math.max(0, state.switchReadyAt - CurTime())`. Yalnızca zaten aktif karakter varken anlamlıdır; yetkililer bundan muaftır. |
| `options` | dizi | Oluşturulabilecek ordu/kuvvet çiftleri (aşağıda). Sıra: ordu kimliği, sonra ordunun kendi kuvvet sırası. |
| `pending` | tablo \| nil | Cevap bekleyen istek: `{ op = "create" \| "select" \| "delete", since = CurTime() }`. Varken düğmeleri kapat. |
| `lastResult` | tablo \| nil | Son cevap: `{ op, ok = bool, reasonKey = string \| nil, charId = number \| nil, time = CurTime() }`. `reasonKey` her zaman bir `hg.L` anahtarıdır: `hg.L(state.lastResult.reasonKey)`. |

`characters[i]`:

| Alan | Tip | Anlamı |
|---|---|---|
| `id` | number | Veritabanı kimliği; `RequestSelect` / `RequestDelete` buna verilir. |
| `slot` | number | 1..`slots`. |
| `name` | string | Ad soyad (Türkçe harfler olabilir). |
| `faction`, `branch` | string | Kayıt kimlikleri (`tsk`, `kara`). Görünen ad: `hg.L(hg.MRP.Factions.Get(f).nameKey)`, `hg.L(hg.MRP.Branches.Get(f, b).nameKey)` (ve `shortKey`). |
| `rank` | string | Rütbe kimliği. Görünen ad: `hg.L(hg.MRP.Ranks.Get(hg.MRP.Branches.GetLadderId(f, b), rank).nameKey)`. |
| `unit` | string \| nil | Birlik kimliği; `hg.MRP.Units.Get(f, unit).nameKey`. |
| `specialties` | `{ [id] = true }` | Branşlar; `hg.MRP.Specialties.Get(id).nameKey`. |
| `status` | string | `"active"`, `"kia"` (şehit), `"discharged"` (terhis). Yalnızca `"active"` seçilebilir. Görünen ad: `hg.L("milrp.char_status_" .. status)`. |
| `createdAt`, `lastSeenAt` | number | Unix zamanı (`os.date` ile biçimlendirilebilir). |

`options[i]`:

| Alan | Tip | Anlamı |
|---|---|---|
| `faction`, `branch` | string | Kayıt kimlikleri. |
| `allowed` | bool | Bu oyuncu burada karakter oluşturabilir mi (beyaz liste dahil, sunucu hesaplar). |
| `whitelistOnly` | bool | Kuvvet beyaz listeye tabi mi (kilit simgesi için). |
| `reasonKey` | string \| nil | `allowed == false` ise nedeni (`hg.L` anahtarı), örn. `milrp.char_err_whitelist`. |

Kayıt (`hg.MRP.Factions` vb.) istemcide de yüklüdür; adlar, kısaltmalar, renk (`faction.color`) ve rütbe sınıfı
(`rank.class`: `er`, `uzman`, `astsubay`, `subay`, `general`) oradan okunur. Kayıt arayüzü: `core.md` bölüm 1.

## Olay

```lua
hook.Add("HG_MRP_CharacterViewStateChanged", "my_view", function(state) end)
```

Sunucudan yeni durum geldiğinde, bir isteğe cevap geldiğinde, istek gönderildiğinde (`pending` doldu) ve istek
zaman aşımına uğradığında (10 sn, `reasonKey = "milrp.char_err_timeout"`) çalışır. `state`, `GetViewState()` ile aynıdır;
salt okunur kabul edin.

## İstekler

```lua
hg.MRP.Characters.RequestCreate({ name = "Ad Soyad", faction = "tsk", branch = "kara" }) -> bool
hg.MRP.Characters.RequestSelect(charId) -> bool
hg.MRP.Characters.RequestDelete(charId) -> bool     -- yumuşak silme; onayı ekran sorar
hg.MRP.Characters.RequestSync()                     -- durumu yeniden iste (girişte kendiliğinden bir kez gider)
```

- `false` dönerse hiçbir şey gönderilmedi: başka bir istek cevap bekliyor ya da değerler tipsiz/çok uzun.
- Cevap `state.lastResult` ve olayla gelir; başarılıysa sunucu ayrıca güncel durumu yollar.
- Sunucu istekleri hız sınırına tabi tutar (oluşturma ~3 sn, seçme/silme ~2 sn); fazlası sessizce düşer ve istemcide
  10 sn sonra zaman aşımı görünür. Düğmeleri `pending` varken kapatmak bunu önler.
- Silme geri alınamaz (oyuncu açısından): ad ve yuva serbest kalır. Ekran mutlaka onay istemeli.

## Ad kuralları (sunucunun uyguladığı, ekranda ipucu olarak gösterilebilir)

- Baştaki/sondaki boşluklar silinir, art arda boşluklar teke iner.
- Uzunluk `nameMin`..`nameMax` karakter (en fazla 32).
- Yalnızca harf: A–Z, a–z, `ç ğ ı İ ö ş ü` ve `â î û` (büyük/küçük), tek boşluk, iki harf arasında `'` ya da `-`.
- 2–4 kelime (ad soyad), her kelime en az 2 harf.
- Aynı orduda aynı ad iki kez olamaz (Türkçe büyük/küçük harf ve şapkalı harfler eşit sayılır: `ALİ` = `Ali`,
  `Âdem` = `Adem`; `I`/`ı` ile `İ`/`i` ayrı harflerdir).

## Hata anahtarları (`reasonKey`)

| Anahtar | Ne zaman |
|---|---|
| `milrp.char_err_not_loaded` | Karakterler henüz yüklenmedi. |
| `milrp.char_err_db` | Veritabanı yok ya da yazma başarısız. |
| `milrp.char_err_busy` | Aynı karakterde/oyuncuda başka bir işlem sürüyor. |
| `milrp.char_err_timeout` | İstemci: 10 sn cevap gelmedi. |
| `milrp.char_err_registry`, `_faction`, `_branch`, `_no_ladder` | Kayıt eksik ya da kimlik bilinmiyor. |
| `milrp.char_err_whitelist` | Kuvvet beyaz listeye tabi ve oyuncu listede değil. |
| `milrp.char_err_slots_full` | Boş yuva yok. |
| `milrp.char_err_name_length`, `_name_chars`, `_name_words`, `_name_taken` | Ad kuralları. |
| `milrp.char_err_not_found`, `_not_active` | Karakter yok / görevde değil. |
| `milrp.char_err_cooldown` | Karakter değiştirme bekleme süresi dolmadı. |
| `milrp.char_ok_created`, `_ok_selected`, `_ok_deleted` | Başarı. |

## Herkesin karakteri (isim etiketi, skor tablosu)

```lua
hg.MRP.Characters.GetPublic(ply) -> { name, faction, branch, rank, unit } | nil
```

Paylaşımlı; NW değişkenlerinden (`mrp_char_name`, `mrp_faction`, `mrp_branch`, `mrp_rank`, `mrp_unit`) okur.
Aktif karakteri olmayan oyuncu için `nil`; `unit` yoksa `nil`.

## Test için konsol komutları (ekran gelene kadar)

İstemci konsolunda, aynı istekleri kullanır:

```
mrp_char_list                                   // karakterler, yuvalar, açık/kilitli kuvvetler
mrp_char_create "Ad Soyad" <ordu> <kuvvet>      // örn. mrp_char_create "Mehmet Yılmaz" tsk kara
mrp_char_select <yuva>
mrp_char_delete <yuva> confirm
```

## Sunucu tarafında ekranın bilmesi gerekmeyenler (bilgi için)

- Convar'lar: `hg_mrp_char_slots` (2), `hg_mrp_char_name_min` (5), `hg_mrp_char_name_max` (32),
  `hg_mrp_char_switch_cooldown` (60 sn), `hg_mrp_char_autoselect` (0), `hg_mrp_whitelist_all` (0),
  `hg_mrp_whitelist_branches` ("", örn. `"tsk/ozel_kuvvetler"`).
- Beyaz liste: kayıt tanımında `whitelist = true` (ordu ya da kuvvet), `hg_mrp_whitelist_branches` ya da
  `hg_mrp_whitelist_all 1`. Superadmin her zaman geçer.
- Yetkili komutları (sunucu): `mrp_char_setrank`, `mrp_char_setunit`, `mrp_char_specialty`, `mrp_whitelist`, `mrp_char_find`.
- Ek sunucu kancası: `HG_MRP_CharactersLoaded(ply, list)`: bir oyuncunun karakter listesi yüklendi (aktif seçimden önce).
