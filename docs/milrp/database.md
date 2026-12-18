# Veritabanı: sarmalayıcı, yedeğe düşme ve migration

İlgili dosyalar:

- `lua/homigrad/libraries/core/sv_mysql.lua`: `mysql` sarmalayıcısı (MIT, Alex Grist; Z-City eklemeleri dosyanın başında anlatılıyor).
- `lua/homigrad/libraries/sv_database.lua`: bağlantı, convar'lar, `hg.db` API'si, `hg_db_status`.
- `lua/homigrad/libraries/sv_database_migrations.lua`: migration çalıştırıcısı ve migration listesi.

## Yapılandırma: `data/zbattle/sql.json`

Dosya repoda değil, sunucunun `garrysmod/data/zbattle/` klasöründedir. Yoksa ilk açılışta sqlite ayarıyla oluşturulur.
İçinde parola bulunur: hiçbir yere yapıştırmayın, commit etmeyin. Kod bu dosyayı hiçbir zaman konsola yazmaz.

| Alan | Anlamı |
|---|---|
| `dbmodule` | `sqlite` veya `mysqloo` |
| `hostname` | MySQL sunucusunun adresi |
| `username` | MySQL kullanıcı adı |
| `password` | MySQL parolası |
| `database` | Veritabanı (şema) adı |
| `port` | MySQL portu (sayı) |

`sqlite` seçiliyken yalnızca `dbmodule` okunur; veriler `garrysmod/sv.db` dosyasına yazılır.

## Arka ucu değiştirme

1. `sql.json` içinde `dbmodule` değerini `sqlite` ya da `mysqloo` yapın. `mysqloo` için ikili modül (`gmsv_mysqloo_*.dll/.so`) `garrysmod/lua/bin/` altında olmalı.
2. Sunucuyu yeniden başlatın (bağlantı `InitPostEntity` sırasında kurulur).
3. Konsolda `hg_db_status` ile `backend`, `connected` ve `fell back to sqlite` değerlerine bakın.

Veriler iki arka uç arasında **taşınmaz**: sqlite'tan MySQL'e geçince tablolar MySQL'de boş başlar.

## Convar'lar (sunucu, FCVAR_ARCHIVE)

| Convar | Varsayılan | Anlamı |
|---|---|---|
| `hg_db_fallback_sqlite` | `1` | Yapılandırılan arka uç bağlanamazsa (mysqloo yok, MySQL kapalı, yanlış parola, bilinmeyen `dbmodule`) sqlite'a geçer ve konsola açık bir uyarı yazar. `0`: hiçbir şey kaydedilmez (eski davranış). |
| `hg_db_queue_interval` | `0.5` | Sorgu kuyruğunun kaç saniyede bir çalıştığı. |
| `hg_db_queue_batch` | `1` | Her çalışmada kuyruktan kaç sorgu yürütüleceği. |

Kuyruğu bugün hiçbir mevcut kod kullanmıyor; varsayılanlar eski davranışla aynıdır.

## Yeni kod için API: `hg.db`

Değerler **her zaman** parametre olarak verilir, sorgu metnine yazılmaz. Her `?` için bir değer:

```lua
hg.db.Query("SELECT `rank` FROM `mrp_characters` WHERE `steamid` = ?", {ply:SteamID64()}, function(rows)
    -- sqlite boş sonuçta nil döndürür: rows = rows or {}
end, function(errorText) end)

hg.db.Transaction(function(tx)
    tx:Query("UPDATE `mrp_armory_stock` SET `count` = `count` - 1 WHERE `item` = ?", {item})
    tx:Query("INSERT INTO `mrp_audit_log` (`steamid`, `action`) VALUES (?, ?)", {sid, "checkout"})
end, function(bSuccess, errorText, results) end)
```

- mysqloo'da gerçek hazırlanmış sorgu (prepared statement), sqlite'ta güvenli kaçışlı değişmez değer kullanılır.
- Desteklenen değerler: string, sonlu sayı, boolean (1/0), `mysql.NULL`. Sayı/tip uyuşmazlığında sorgu hiç çalışmaz, hata yazılır.
- Sorgu metnindeki tırnak içindeki `?` yer tutucu sayılmaz. Ters eğik çizgi kaçışı anlaşılmaz: değerleri metne yazmayın.
- Hiçbir şey `error()` fırlatmaz: hatalar `ErrorNoHalt` ile, kategori başına 10 saniyede en fazla bir kez yazılır; `onError` çağrılır.
- `hg.db.QueueQuery(...)`: aynı imza, kuyruktan çalışır.
- `hg.db.GetBackend()` → `"sqlite"` / `"mysqloo"`, `hg.db.IsConnected()`.
- Eski `mysql:Select/Insert/Update...` kurucuları aynen çalışır.

## Oyuncu verisi: "yüklendi" bayrağı

Pointshop, deneyim (XP) ve başarımlar aynı deseni kullanır; yeni kalıcı veri de bunu izlemelidir:

1. Oyuncunun satırı okunana kadar o oyuncu için **hiçbir yazma yapılmaz**; "yüklenmedi" asla "boş" sayılmaz.
2. Yüklemeden önce kazanılanlar (puan, XP, eşya) bekletilir ve yüklemeden sonra kayıtlı değerin üstüne eklenir.
3. Satır gelmeden oyuncu çıktıysa hiçbir şey eklenmez ya da üzerine yazılmaz.
4. Veritabanı oyunculardan sonra bağlanırsa (yavaş MySQL, sqlite'a düşme) `DatabaseConnected` sunucudaki oyuncuları yükler.

## Migration ekleme

`sv_database_migrations.lua` dosyasının sonuna, bir öncekinden büyük bir sürüm numarasıyla:

```lua
hg.db.RegisterMigration(2, "create mrp_characters", {
    "CREATE TABLE IF NOT EXISTS `mrp_characters` (`id` INTEGER NOT NULL PRIMARY KEY, `steamid` VARCHAR(20) NOT NULL)",
})

-- arka uçlar farklı SQL istiyorsa:
hg.db.RegisterMigration(3, "create mrp_audit_log", {
    sqlite = {"CREATE TABLE IF NOT EXISTS `mrp_audit_log` (`id` INTEGER PRIMARY KEY AUTOINCREMENT, `action` TEXT NOT NULL)"},
    mysqloo = {"CREATE TABLE IF NOT EXISTS `mrp_audit_log` (`id` INTEGER NOT NULL AUTO_INCREMENT PRIMARY KEY, `action` TEXT NOT NULL)"},
})
```

Kurallar:

- Yayınlanmış bir migration'ı asla değiştirmeyin ya da numarasını değiştirmeyin; yenisini ekleyin.
- Bağlantı kurulunca bekleyen migration'lar sırayla çalışır. Her biri, `mrp_schema_version` satırıyla birlikte tek bir işlemde (transaction) yürür; başarısız olan ve ondan sonrakiler kaydedilmez, bir sonraki açılışta yeniden denenir.
- MySQL, DDL komutlarını (CREATE/ALTER) kendiliğinden onaylar; yarım kalan bir MySQL migration'ı geri alınmaz. Bu yüzden komutları tekrar çalıştırılabilir yazın (`IF NOT EXISTS`).
- İki arka uçta da geçerli tipler: `INTEGER`, `VARCHAR(n)`, `TEXT`, `FLOAT`. `AUTO_INCREMENT` yalnız MySQL'dedir; gerekiyorsa `sqlite`/`mysqloo` ayrımını kullanın.
- Bittiğinde `HG_DatabaseMigrated(sürüm)`, hata olursa `HG_DatabaseMigrationFailed(sürüm, hata)` kancası çalışır; `hg.db.SchemaVersion` güncel sürümdür.

`mrp_schema_version` tablosu: `version` (birincil anahtar), `name`, `applied_at` (Unix zamanı). Şu an tek migration, hiçbir tablo oluşturmayan `1 baseline`'dır.

## Oyunda doğrulama

- `hg_db_status`: arka uç, bağlantı, yedeğe düşme, şema sürümü, kuyruk uzunluğu.
- sqlite'ta sorgu: `lua_run print(sql.QueryValue("SELECT MAX(version) FROM mrp_schema_version"))` → `1`.
