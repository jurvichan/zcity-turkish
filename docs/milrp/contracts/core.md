# Sözleşme: MRP çekirdeği (kayıt ve karakter)

Bu belge, Aşama 2'de paralel çalışan iş kollarının birbirine karşı kodladığı arayüzdür. Uygulayan taraf imzaları değiştiremez; eksik bulursa ekler ve PR'da belirtir. Tüm adlar `hg.MRP` altında.

## 1. Kayıt (registry) — `lua/homigrad/milrp/core/`, paylaşımlı (sunucu + istemci)

Tümü veriyle tanımlanır; kimlikler küçük harf ASCII `snake_case` metinlerdir ve veritabanında bu kimlikler saklanır.

```lua
hg.MRP.Factions.Register(id, def)        -- def: { nameKey, shortKey, branches = { id, ... }, color }
hg.MRP.Factions.Get(id) -> def | nil
hg.MRP.Factions.GetAll() -> { [id] = def }

hg.MRP.Branches.Register(factionId, id, def)   -- kuvvet: { nameKey, shortKey, rankLadder = ladderId, specialties = { id, ... } }
hg.MRP.Branches.Get(factionId, id) -> def | nil
hg.MRP.Branches.GetAll(factionId) -> { [id] = def }

hg.MRP.Ranks.RegisterLadder(ladderId, { { id, nameKey, shortKey, class, order }, ... })
    -- class: "er" | "uzman" | "astsubay" | "subay" | "general"; order: 1 = en düşük, artan tam sayı
hg.MRP.Ranks.Get(ladderId, rankId) -> def | nil
hg.MRP.Ranks.GetLadder(ladderId) -> sıralı dizi
hg.MRP.Ranks.Compare(ladderId, a, b) -> -1 | 0 | 1        -- a < b ise -1
hg.MRP.Ranks.Next(ladderId, rankId) / Prev(ladderId, rankId) -> rankId | nil

hg.MRP.Specialties.Register(id, def)     -- branş: { nameKey, shortKey, profession = "doctor" | nil, isMedic = bool, ... }
hg.MRP.Specialties.Get(id) -> def | nil

hg.MRP.Units.Register(factionId, branchId, id, def)   -- birlik: { nameKey, parent = unitId | nil, kind = "manga" | "takim" | "bolum" | ... }
hg.MRP.Units.Get(factionId, id) -> def | nil
```

Yetki soruları (salt hesap; kim olduğuna karakter kaydından bakılır):

```lua
hg.MRP.Permissions.CanPromote(actorChar, targetChar, newRankId) -> bool, reasonKey
hg.MRP.Permissions.CanAssignUnit(actorChar, targetChar, unitId) -> bool, reasonKey
hg.MRP.Permissions.CanGrantSpecialty(actorChar, targetChar, specialtyId) -> bool, reasonKey
```

Varsayılan kural: terfiyi yalnızca üst düzey subaylar verir. Eşik, sunucu ayarı `hg_mrp_promote_min_rank` ile belirlenir (varsayılan `albay`); terfi veren, hedefi kendi rütbesinin en fazla bir altına kadar yükseltebilir ve yalnızca kendi kuvveti içinde. Yetkililer (superadmin) her zaman yetkilidir; bu kontrol çağıran tarafta yapılır, `Permissions` yalnızca karakter kuralını söyler.

## 2. Karakter — `lua/homigrad/milrp/character/`

Karakter kaydı (sunucuda tablo; istemciye yalnızca gerekli alanlar gider):

```lua
char = {
  id = number,            -- veritabanı kimliği
  steamid64 = string,
  slot = number,          -- 1..hg_mrp_char_slots
  name = string,          -- oyun içi ad (ad soyad)
  faction = string, branch = string, unit = string | nil,
  rank = string,          -- rankId (branch'in rankLadder'ında)
  specialties = { [id] = true },
  status = "active" | "kia" | "discharged",
  createdAt = number, lastSeenAt = number,
}
```

Sunucu:

```lua
hg.MRP.Characters.GetActive(ply) -> char | nil
hg.MRP.Characters.GetAll(ply) -> { char, ... }           -- yüklendiyse
hg.MRP.Characters.IsLoaded(ply) -> bool
hg.MRP.Characters.Create(ply, { name, faction, branch }, cb(ok, charOrReasonKey))
hg.MRP.Characters.Select(ply, charId, cb(ok, reasonKey))
hg.MRP.Characters.SetRank(charId, rankId, actor, cb)      -- actor: Player | "console"
hg.MRP.Characters.SetUnit(charId, unitId, actor, cb)
hg.MRP.Characters.GrantSpecialty(charId, id, actor, cb) / RevokeSpecialty(...)
hg.MRP.Characters.FindByName(pattern, cb(list))           -- yetkili araçları için, çevrimdışı dahil
```

Kancalar (sunucu):

```lua
hook.Run("HG_MRP_CharacterLoaded", ply, char)       -- aktif karakter seçildi/yüklendi
hook.Run("HG_MRP_CharacterChanged", ply, char, field, old, new)   -- rank, unit, specialties, name
hook.Run("HG_MRP_CharacterUnloaded", ply, char)
```

Ağa yansıyan, herkesin okuyabildiği alanlar (oyuncu varlığında NW değişkenleri):
`mrp_char_name` (string), `mrp_faction`, `mrp_branch`, `mrp_rank`, `mrp_unit` (string). İstemcide okuma: `hg.MRP.Characters.GetPublic(ply) -> { name, faction, branch, rank, unit }`.

Karakter oluşturma/seçme ekranı görünüm katmanıdır (`lua/homigrad/milrp/character/view/`, ayrı ajan). Mantık tarafı ekran için yalnızca şunu sağlar: `hg.MRP.Characters.GetViewState()` (istemci: kendi karakter listesi, seçilebilir kuvvetler, hata/bekleme durumu) ve istek fonksiyonları `RequestCreate(data)`, `RequestSelect(charId)`; ayrıntısı `docs/milrp/contracts/character.md` içinde yazılır.

## 3. Veritabanı

Tablolar `mrp_` önekiyle, `lua/homigrad/libraries/sv_database_migrations.lua` üzerinden sıralı göçlerle oluşturulur (bkz. `docs/milrp/database.md`). Her yazma parametreli sorgu ya da işlem (transaction) kullanır. Terfi, birlik ataması, branş verme ve karakter oluşturma/silme `mrp_audit_log` ile `mrp_service_record` tablolarına işlenir.
