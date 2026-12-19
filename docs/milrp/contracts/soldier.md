# Sözleşme: asker (karakteri oyuncuya uygulama)

Durum: mantık tarafı yazıldı (p2-soldier), oyunda henüz denenmedi. Görünüm (üniforma parçalarını çizen kod) yazılmadı.
Kaynak: `lua/homigrad/milrp/soldier/` (`sh_soldier.lua` saf mantık, `sv_soldier.lua` sunucu, `cl_soldier.lua` istemci,
yalnızca veri), sınıf `lua/homigrad/playerclass/classes/sh_mrp_soldier.lua`, veri `lua/homigrad/milrp/data/tsk/sh_05_uniforms.lua`.
Karakter arayüzü: `core.md` bölüm 2 ve `character.md`.

**Her şey yalnızca kalıcı dünyada (`zb_persistent 1`) çalışır.** `zb_persistent 0` iken hiçbir kanca bir şey yapmaz;
tur modları eskisi gibidir.

## 1. Ne olur

| Olay | Sonuç |
|---|---|
| `HG_MRP_CharacterLoaded` (oyuncu canlı ve bekletilmiyorsa) | Oyuncu `mrp_soldier` sınıfını alır. Ölü/bekleyen oyuncuda yalnızca veri (ad, branş, üniforma anahtarı) hazırlanır; sınıf doğunca verilir. |
| Her doğuş (`PlayerSpawn`, bir kare sonra) | Aktif karakteri olan oyuncu sınıfı yeniden alır: model, ad, `Profession` tazelenir. Yerden kalkma (`OverrideSpawn`) dokunulmaz. |
| Ölüm | Sınıf **kalır** (`CLASS.KeepOnDeath`; `playerclass/sv_tier_0.lua` yalnızca kalıcı dünyada sıfırlamayı atlar). |
| `HG_MRP_CharacterChanged` (aktif karakter) | Ad ve `Profession` hemen güncellenir. Üniforma anahtarı değiştiyse (ör. rütbe sınıfına özel üniforma) sınıf yeniden uygulanır. |
| `HG_MRP_CharacterUnloaded` | Sınıf kaldırılır, `Profession` (bizim koyduğumuzsa) ve üniforma anahtarı temizlenir. |
| Ceset / sahte ragdoll (`Ragdoll_Create`) | `PlayerName` zaten `fake/sv_tier_0.lua` tarafından kopyalanır; ek olarak NW `mrp_uniform` kopyalanır. |

Silah verilmez: mod zaten yalnızca `weapon_hands_sh` verir.

## 2. Kimlik (oyun içi ad)

- NW `PlayerName` (isim etiketi, ceset, sohbet, `GetPlayerName()`) = `hg_mrp_name_format` biçimi.
- Convar `hg_mrp_name_format` (varsayılan `{rank} {name}`). Simgeler: `{rank}` kısa rütbe (`Çvş.`), `{rankfull}` tam rütbe,
  `{name}` karakter adı, `{unit}` birlik (kısa adı varsa o, yoksa tam adı). Boş kalan simge ve fazla boşluk silinir;
  sonuç boşsa yalnızca ad kullanılır. Değiştirince bütün askerlerin adı hemen yenilenir.
- Ad **sunucu dilinde** (`hg_language`) kurulur; `PlayerName` herkesin gördüğü tek bir metindir. Oyuncuya göre çevrilmiş
  rütbe için istemcide `GetPublicLabel` kullanılır.

## 3. Branşlar → `ply.Profession`

`ply.Profession` tek değerlidir. Karakterin branşlarının verdiği meslekler (`Specialties` tanımındaki `profession`)
içinden en yüksek öncelikli olan buraya yazılır: `hg.MRP.Soldier.ProfessionPriority` = `doctor, engineer, builder,
huntsman, cook` (listede olmayanlar sonra, ada göre). Bugün yalnızca `sihhiyeci → doctor` tanımlı.

```lua
hg.MRP.Soldier.HasProfession(ply, "doctor") -> bool
-- sunucu: karakterin bütün meslekleri; istemci: yalnızca LocalPlayer (karakter görünüm durumundan), başkası için false
```

**Sınırlama:** mevcut kod `ply.Profession == "x"` diye baktığı için iki meslek veren bir karakterde ikincisinin bonusu
çalışmaz (ör. ileride `istihkam → builder` eklenirse sıhhiyeci+istihkâm bir asker yalnızca `doctor` olur). Çözüm, aşağıdaki
kontrolleri `hg.MRP.Soldier.HasProfession` ile değiştirmektir (o dosyaların sahiplerinin işi). `Profession` yalnızca
sunucuda ayarlanır; istemcideki kontroller (homicide arayüzü) etkilenmez.

Bugünkü `Profession` kontrolleri:

| Dosya:satır | Meslek | Etki |
|---|---|---|
| `lua/homigrad/organism/tier_1/sv_organism.lua:902` | doctor | Kemik/eklem yerine oturtma başarısı |
| `lua/homigrad/organism/tier_1/sv_organism.lua:923` | doctor | Başarısızlıkta uzvu yaralama şansı yok |
| `lua/weapons/weapon_bandage_sh.lua:555, 556` | doctor | Mesaj metni, bandaj süresi ×0.2 |
| `lua/weapons/weapon_bandage_sh.lua:486` | doctor | (yorum satırı içinde, etkisiz) |
| `lua/weapons/weapon_bigbandage_sh.lua:60` | doctor | Büyük bandaj bonusu |
| `lua/weapons/weapon_hg_medicine_base.lua:394, 395` | doctor | Mesaj, süre ×0.2 (`:325` yorum içinde) |
| `lua/weapons/weapon_medkit_sh.lua:136` | doctor | İç kanama tedavisi ×0.5 tüketim |
| `lua/weapons/weapon_hands_sh.lua:1061, 1062, 1063, 1069` | doctor | Kalp masajı/suni solunum ×2 (`:1060` yorum içinde) |
| `lua/weapons/weapon_hg_coolhands/init.lua:370, 371, 372, 378` | doctor | Aynısı (`:369` yorum içinde) |
| `lua/homigrad/milrp/casualty/sv_casualty.lua:34` | doctor | Yaralı göstergesinde sıhhiyeci sayılma |
| `lua/weapons/weapon_hammer.lua:252, 322, 331, 332, 341` | builder | Barikat malzemesi, sağlamlık |
| `lua/weapons/weapon_traitor_poison3.lua:127` | cook | Zehir (homicide) |
| `gamemodes/zcity/gamemode/modes/homicide/sv_professions_abilities.lua:41, 52, 66, 75, 106` | huntsman, doctor, engineer | Yalnızca homicide modu |
| `gamemodes/zcity/gamemode/modes/homicide/cl_professions_abilities.lua:108, 163`, `cl_homicide.lua:380` | huntsman, engineer | İstemci, yalnızca homicide |
| `gamemodes/zcity/gamemode/libraries/sv_lootspawn.lua:227-230` | — | Yorum satırı |

## 4. Donanım bağlamı (gelecekteki cephanelik için)

```lua
hg.MRP.Soldier.GetLoadoutContext(ply)   -- sunucu
  -> { faction, branch, rank, rankClass, unit = id | nil, specialties = { [id] = true } } | nil   -- yeni tablo
```

## 5. Üniforma verisi

Kayıt paylaşımlıdır; veri dosyaları `data/<ordu>/` altında. `data/` klasörü `soldier/`'dan önce yüklendiği için veri dosyası
API yoksa `hg.MRP._uniformQueue` kuyruğuna ekler (bkz. `sh_05_uniforms.lua` içindeki `uniform()` yardımcısı).

```lua
hg.MRP.Uniforms.Register(factionId, branchId, def) -> bool   -- hatalı tanım: konsola yazar, false
hg.MRP.Uniforms.Get(factionId, branchId) -> def | nil
hg.MRP.Uniforms.Resolve(factionId, branchId, rankClass, rankId, specialtyId, variant) -> uniform | nil
hg.MRP.Uniforms.ResolveChar(char) -> uniform | nil
hg.MRP.Uniforms.ResolveKey(key) -> uniform | nil
```

```lua
def = {
  model = "models/x.mdl" | { "models/a.mdl", ... },  -- temel oyuncu modeli; liste ise karakter kimliğine göre sabit seçim
  skin = 0, bodygroups = { [ad | 0 tabanlı sıra] = alt model },
  submaterials = { [sıra] = "malzeme/yolu" }, playerColor = Color(...),
  parts = {                                           -- istemcide bonemerge ile çizilir (görünüm katmanı)
    top = part, legs = part, head = part, headgear = part, [başka_kimlik] = part,
  },
  placeholder = true, note = "...",                   -- yalnızca belge
  overrides = {                                       -- sırayla uygulanır, sonraki kazanır
    rankClass = { subay = layer, ... },               -- er | uzman | astsubay | subay | general
    rank = { yuzbasi = layer, ... },
    specialty = { sihhiyeci = layer, ... },           -- birden çoksa Soldier.UniformSpecialtyPriority sırası
  },
}
part = { model = "models/x.mdl", skin = 0, bodygroups = {...}, material = "yol" | nil, bonemerge = true }
layer = def'in alanları (overrides hariç); parts[slot] = false o parçayı kaldırır
```

Birleştirme: düz alanlar değişir; `bodygroups` ve `submaterials` anahtar anahtar birleşir; `parts` yuva yuva birleşir.

Çözülmüş üniforma (`uniform`): `{ model = string, skin, bodygroups, submaterials, playerColor, parts = { [slot] = part },
placeholder, faction, branch, rankClass, rank, specialty, variant, key }`. Eşleşen bir override'ı olmayan rütbe sınıfı,
rütbe ve branş `nil` olur; böylece anahtar yalnızca görünüm değişince değişir.

Anahtar: `"ordu|kuvvet|rütbeSınıfı|rütbe|branş|varyant"` (ör. `tsk|kara||||4`). Sunucu bunu NW `mrp_uniform`'a ve sınıf
verisine (`{ uniform = key }`) yazar; istemci aynı paylaşımlı veriden çözer. Ağda parça listesi değil, anahtar gider.

Sunucu yalnızca temel modeli, skin, bodygroup, submaterial ve oyuncu rengini uygular; serbest aksesuarları
(`Accessories` netvar) boşaltır. Model sunucuda yoksa konsola yazar ve mevcut modeli bırakır.

### Yer tutucu TSK verisi

Dört kuvvetin hepsi oyunun içeriğinde zaten olan `models/dejtriyev/enhancednatguard/male_01..09.mdl` modellerini kullanır
(`nationalguard` ve `commanderforces` sınıflarının modeli; eldeki en asker görünümlü model). Kuvvetler yalnızca oyuncu
rengiyle ayrılır. `placeholder = true`. Sahibinin hedefi: modüler ValveBiped kıyafet seti (temel gövde + ayrı üst, alt, kafa
modelleri bonemerge) ve özel TSK kamuflajı; bu geldiğinde yalnızca `sh_05_uniforms.lua` değişir (dosyada örnek var).
`nationalguard` sınıfı bodygroup 0'ı 14 yapıyor; anlamı bilinmediği için kopyalanmadı.

## 6. Görünüm katmanının yapacağı (istemci, `lua/homigrad/milrp/soldier/view/`)

Okunacak veri:

```lua
hg.MRP.Uniforms.GetFor(ent) -> uniform | nil   -- oyuncu ya da üniforma anahtarı taşıyan ragdoll (ceset, sahte ragdoll)
hg.MRP.Uniforms.GetKey(ent) -> key | nil       -- ucuz; önbellek anahtarı olarak kullanın
hook.Add("HG_MRP_UniformChanged", "...", function(ply, uniform) end)  -- uniform nil: üniforma çıktı
```

`HG_MRP_UniformChanged`, sınıf her uygulandığında önce `nil`, sonra yeni üniformayla gelebilir (sınıf Off + On). Ragdoll'lar
için olay yoktur: ragdoll'un NW `mrp_uniform` değerine bakın.

Yapılacaklar:

1. Anahtarı olan her oyuncu ve ragdoll için `uniform.parts` içindeki her parça için bir `ClientsideModel(part.model)`
   oluştur; `SetParent(ent)`, `AddEffects(EF_BONEMERGE)` (ve `EF_BONEMERGE_FASTCULL`), `part.skin`, `part.bodygroups`
   (ad ise `FindBodygroupByName`), `part.material` uygula. `bonemerge == false` olan parça için kemik/konum kararını
   görünüm katmanı verir.
2. Anahtar değişince, varlık silinince ya da uyuyunca (dormant) parçaları kaldır; anahtar başına önbellekle.
3. Oyuncu ragdoll'dayken (`ply.FakeRagdoll` / `hg.GetCurrentCharacter(ply) ~= ply`) oyuncu varlığı çizilmez; parçalar
   ragdoll üzerinde çizilmeli (ragdoll da anahtarı taşır). Ölü oyuncunun kendi varlığındaki parçaları gizle.
4. Birinci şahıs görünümünde kafa/başlık parçalarını gizle (homigrad'ın kendi gövde çizimiyle uyumlu olarak).
5. Oyun durumunu değiştirme, ağ mesajı tanımlama; parça çizimi tamamen istemcidedir.

## 7. Skor tablosu / isim etiketi verisi (istemci)

```lua
hg.MRP.Soldier.GetPublicLabel(ply) -> {
  name, rankShort, rankName, rankClass, unitShort, unitName, branchShort, branchName, factionShort,
  color,   -- kuvvetin rengi, yoksa ordunun rengi (Color)
} | nil    -- aktif karakteri olmayan oyuncu
```

İstemci dilinde çevrilir (`hg.L`). Birliklerin `shortKey`'i yoksa `unitShort` tam adı verir. Çizim yok.

## 8. Görünüm kilidi

Üniformalı oyuncu modelini ya da adını serbest menülerle değiştirmemeli. Sunucu `HG_CanChangeAppearance(ply)` kancasına
`false` döndürür (ve oyuncuya `milrp.soldier_appearance_locked` gösterir). **Bu kanca bugün çağrılmıyor**:
`new_appearance/sv_init.lua` (`ApplyAppearance`) ve `playermodel_selector/sv_init.lua` (`ZC_PMS_Apply`, `ZC_PMS_Reset`)
başka iş kolunun dosyaları; gereken tek satırlar issue #70'te yazılı:

```lua
if hook.Run("HG_CanChangeAppearance", Client) == false then return end   -- ApplyAppearance başı
if hook.Run("HG_CanChangeAppearance", ply) == false then return end      -- ZC_PMS_Apply ve ZC_PMS_Reset başı
```

O gelene kadar boşluk küçüktür: kalıcı dünyada doğuşta `ApplyAppearance` çağrılmaz (`milrp` modu `OverrideSpawn`),
`ZC_PMS_*` sandbox dışında yalnızca yöneticilere açık, `!respawn` gibi yönetici komutlarından sonra da sınıf bir kare sonra
üniformayı ve adı yeniden uygular. Oyuncunun görünüm menüsündeki seçim yalnızca önbelleğe alınır, uygulanmaz.

## 9. Convar'lar

| Ad | Varsayılan | Anlamı |
|---|---|---|
| `hg_mrp_name_format` | `{rank} {name}` | Oyun içi ad biçimi (bölüm 2). |

## 10. Test

- Saf Lua: `lua tools/milrp/test_soldier.lua` (ya da `python -m unittest discover -s tools`).
- Oyunda: PR açıklamasındaki betik.
