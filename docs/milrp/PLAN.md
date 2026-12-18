# Z-City Military RP: yapılabilirlik ve yol haritası

Durum: **taslak, sahibinin onayını bekliyor.** Tarih: 2026-12-19.
Kaynak: yedi salt-okunur kod araştırması (çekirdek, organizma, silah/zırh/araç, envanter/loot/veritabanı, kimlik/iletişim/admin, operasyon/yapay zekâ, performans). Hiçbiri oyunu çalıştırmadı; performans rakamları ölçüm değil, kod okumaya dayalı tahmindir.

## 1. Hedef

Tur bazlı "mod seç, çatış" oyunu yerine, Z-City'nin organizma (medikal), silah ve loot sistemleri üzerine kurulu, kesintisiz akan, gerçekçi bir **Military RP** sunucusu.

Sahibinin verdiği kararlar:

| Konu | Karar |
|---|---|
| Dönem | Günümüz |
| Düşman | Genellikle yapay zekâ; bazen iki oyuncu tarafı karşı karşıya |
| Ölçek | Her zaman 64 oyuncu varmış gibi tasarla ve optimize et |
| Ölüm | Organizmanın yaralı davranışına dokunulmaz; yalnızca kurtarma penceresi uzatılır (şu an ~2 dk, örnek hedef 5 dk). Süre dolarsa oyuncu ölür ve aynı karakterle kendi doğma noktasında doğar |
| Yaralı göstergesi | Yerdeyken sağ altta en yakın sıhhiyeci ve mesafesi (yaklaştıkça azalan), yalnızca yazı |
| Branşlar | Sıhhiyeci, piyade, keskin nişancı, sürücü, topçu, havancı, pilot vb. |
| Silah | Varsayılan olarak üzerinde silah yok. Silah yalnızca cephanelikten, rütbeye ve verilmiş emre göre alınır (yüksek rütbe ya da operasyon) |
| Düşman yapay zekâsı | Üçüncü parti eklenti mümkün ama tercih değil; önce mevcut eklentiler incelenir, büyük olasılıkla kendi yapay zekâmız yazılır. Etkinliklerde düşmanı yetkililer oynayabilir; NPC yönetim sistemi kurulacak |
| Ordular | Gerçek ordular, kurgusal yok (örnek: TSK). Üniforma, rütbe işareti yerleşimi ve branşa göre kamuflaj modelleme aşamasında derinlemesine araştırılacak |
| Araçlar | Workshop'taki mevcut araçlar |
| Ton | Gerçekçi |

## 2. Sonuç: yapılabilir mi?

**Evet, ve çekirdeği baştan yazmadan.** Üç ana bulgu:

1. **Çekirdek değişmeden kalabilir.** Mod altyapısı, hiç bitmeyen bir modu zaten destekliyor: bir mod `ShouldRoundEnd` için `false` döndürürse tur bitmez (`libraries/sv_roundsystem.lua:143-161`). Event modu bunu bugün yapıyor (`modes/eventhandler/sv_event.lua:75-95`). Yeni bir `milrp` modu + çekirdekte birkaç küçük yama yeterli.
2. **Organizma, silah ve zırh sistemleri hazır ve güçlü.** Organ/kemik bazlı hasar, atardamar kanaması, turnike, kan grubu uyumlu nakil, kalp masajı, zırh delme hesabı, 76 kalibre, yaklaşık 60 askeri kullanıma uygun silah mevcut.
3. **RP katmanının tamamı eksik ve sıfırdan yazılacak.** Karakter, ordu, birlik, rütbe, branş, beyaz liste, kalıcı envanter, görev sistemi, emir-komuta araçları yok. Ayrıca oyun, her tur başında haritayı sıfırlamaya güvendiği için sürekli sunucuda saatler içinde bozulur; bu, RP sistemlerinden **önce** çözülmeli.

En büyük üç risk:

- **Kalıcı envanter (yüksek):** Envanter her doğuşta sıfırlanıyor (`lua/homigrad/sv_inventory.lua:121-127`), ölünce cesede geçiyor. Kopyalama ve kaybolma hatalarına çok açık bir alan.
- **64 oyuncuda performans (yüksek):** Ceset ve loot birikimi, herkese yayınlanan yara verisi, yere düşen oyuncuların fizik yükü. Ölçülmeden bilinemez.
- **Düşman yapay zekâsı (orta-yüksek):** Düşmanlar standart Half-Life 2 NPC'leri; devriye, mevzi, siper, araç kullanımı yok.

## 3. Mimari kararlar

### 3.1 Mod yerleşimi
- Yeni mod: `gamemodes/zcity/gamemode/modes/milrp/`. `ShouldRoundEnd → false`, `OverrideSpawn`, `OverrideBalance`, `CanSpawn`, `GuiltCheck` kullanır.
- Çekirdek yaması: `zb_persistent` convar'ı. Açıkken RTV, mod rotasyonu, "en az 2 oyuncu" şartı, tek oyuncu botu ve tur bazlı "herkes herkesi duyar" kuralı devre dışı kalır.
- Eski modlar silinmez; RP sunucusunda kapalı durur. (Öneri; upstream güncellemelerini almayı kolaylaştırır.)

### 3.2 RP katmanı: `hg.MRP`
Yeni, paylaşımlı ve bildirimsel (veriyle tanımlanan) bir kayıt sistemi: ordular, birlikler, rütbeler, branşlar, donanım setleri. Kod yolu: `lua/homigrad/milrp/`.

### 3.3 Mantık / görünüm ayrımı (iş bölümü kuralı)
Her özellik iki parçaya bölünür:

| Parça | Kim yazar | İçerik |
|---|---|---|
| Mantık | Claude | Sunucu kuralları, veritabanı, ağ, durum; `sv_*.lua`, `sh_*.lua` |
| Görünüm | Codex (Astra 6.3) | Tasarım, animasyon, model, shader, efekt ve bunları çizen kod; yalnızca `lua/homigrad/milrp/<sistem>/view/` altı |

Kurallar:
- Mantık tarafı, görünümün okuyacağı veriyi tek bir yazılı arayüzle verir: örn. `hg.MRP.Radio.GetViewState(ply)` → `{ on, freq, signal, transmitting }` ve olay kancaları (`HG_MRP_RadioStateChanged`).
- Görünüm tarafı yalnızca kendi klasörüne dokunur, oyun durumunu değiştirmez, ağ mesajı tanımlamaz.
- Her sistem için arayüz, Codex görevi verilmeden önce `docs/milrp/contracts/<sistem>.md` dosyasına yazılır.
- Codex bütçesi dar olduğu için görevler az, iyi tanımlı ve tek seferde bitecek boyutta verilir.

### 3.4 Veri
- Mevcut sarmalayıcı (`lua/homigrad/libraries/core/sv_mysql.lua`, `libraries/sv_database.lua`) kullanılır ama önce onarılır: hazırlanmış sorgu, işlem (transaction), yükleme bitmeden yazmayı engelleme. Test sunucusu şu an **sqlite** kullanıyor.
- Geliştirmede sqlite, canlıda MySQL (öneri).
- Tablolar (ad ve anahtar sütunlar): `mrp_schema_version`, `mrp_characters`, `mrp_char_quals`, `mrp_whitelists`, `mrp_items`, `mrp_armory_stock`, `mrp_requisitions`, `mrp_service_record`, `mrp_audit_log`.
- Kayıt: değişen veri işaretlenir, 30–60 sn sonra yazılır; ayrıca bağlantı kesilince, ölümde, karakter değişiminde ve sunucu kapanırken.

## 4. Mevcut kodda neye yaslanıyoruz

| İhtiyaç | Durum | Üzerine kurulacak kod |
|---|---|---|
| Bitmeyen oturum | Var | Event modu, `ShouldRoundEnd → false` |
| Doğma noktaları | Var | Harita noktaları, oyun içi `!pointnew` (`libraries/mappoints/sv_points.lua`) |
| Üniforma/donanım zorlama | Var | Oyuncu sınıfı `On` + `GiveEquipment` (`lua/homigrad/playerclass/`) |
| Branş bonusu | Kısmen | `ply.Profession == "doctor"` kontrolleri (6 yer) |
| Silah durumunu kaydetme | Var | `SWEP:GetInfo/SetInfo` (`homigrad_base/shared.lua:796-806`) |
| Donanımı kaydedip geri yükleme | Prototip | `modes/coop/sv_cooppersistence.lua` |
| Zırh kısıtlama | Var | `hg.SetArmorRestrictions`, `CanEquipArmor` |
| Telsiz | Kısmen | `weapon_walkie_talkie` (frekanslı, şifresiz) |
| Mesafeli sohbet/ses + organizma etkisi | Var | `lua/homigrad/sv_comunication.lua` |
| Yaralı durumları | Var | `org.incapacitated`, `org.critical` (hesaplanıp gönderiliyor) |
| Düşman dalgası üretme | Var (moda gömülü) | Defense `SpawnWave` |
| Havadan ikmal, takviye | Var (moda gömülü) | Defense airdrop, `RespawnDeadPlayers` |
| Helikopter indirme, tahliye bölgesi, brifing | Var (moda gömülü) | Pathowogen |
| Donanım seçme ekranı, yasak bölge | Var (moda gömülü) | Criresp |
| Araçlar | Var (kurgusal GTA V modelleri) | Glide (üçüncü parti) |

Hiç olmayanlar: karakter/ordu/birlik/rütbe, beyaz liste, kap (çanta/dolap), cephanelik stoku, görev sistemi, bölge ele geçirme, harita işaretleri, manga HUD'ı, canlı sahne kurma aracı, şarjör, atış seçici, tutukluk, havan/topçu, denetim kaydı, anti-hile.

## 5. Yol haritası

Boyutlar: K = bir günden az, O = günler, B = bir hafta ve üstü (ajan çalışması). Her aşamanın sonunda sahibi oyunda dener; onay gelmeden sonraki aşamaya geçilmez.

### Aşama 0: Temel sağlamlaştırma
Amaç: sürekli sunucunun saatlerce ayakta kalması ve veri kaybetmemesi.

| İş | Boyut | Risk |
|---|---|---|
| Ceset ömrü: sınır, zamanla silme, ölü organizmayı döngüden çıkarma (`organism/tier_0/sv_tier_0.lua:61-81`) | K | düşük |
| Loot için genel sınır ve bayat nesne temizliği; kalıcı dünya temizleyicisi | O | düşük |
| Mermi delmede tüm varlık listesini kullanmayı bırakma (`sh_luabullets.lua:1161-1215`) | K | düşük |
| Her karede tüm varlıkları dolaşan NPC düşme takibi (`sv_npcstuff.lua:359-361`) | K | düşük |
| Netvar: değişmeyeni gönderme, yara verisini yalnızca görenlere gönderme, katılımda toplu gönderim (`libraries/core/sh_networking.lua`) | O | orta |
| Organizma gönderimlerini `WriteTable` yerine tipli/farklı (delta) hale getirme | O | orta |
| Kan/atış efektlerini görüş alanına kısıtlama | K | düşük |
| İstemci: ceset listesini önbelleğe alma, uzak oyuncuda seyreltme (`cl_utility.lua:419-445, 587`) | K | orta |
| Organizma için uzaklığa/etkinliğe göre seyreltme | O | orta |
| Yere düşen oyuncuların fizik kontrolünü seyreltme (`fake/sv_control.lua:139`) | O | yüksek |
| Veritabanı sarmalayıcısı: hazırlanmış sorgu, işlem, yedeğe düşme, erken yazma koruması | O | orta |
| Mevcut kayıt hataları: pointshop'un sqlite'ta kaydetmemesi, XP/başarım yükleme yarışı | K | düşük |
| Sınıf bilgisinin sonradan girenlere gitmemesi (`playerclass/sv_tier_0.lua:34-43`) | K | düşük |
| Defense'teki hatalı `CurTime() % 5` koşulları | K | düşük |

Çıkış ölçütü: botlarla dolu sunucuda birkaç saatlik koşuda varlık sayısı ve ağ yükü sabit kalıyor.

### Aşama 1: Kalıcı dünya iskeleti
| İş | Boyut | Risk |
|---|---|---|
| `milrp` modu ve `zb_persistent` yaması | O | orta |
| Yeni nokta grupları (ordu üssü, hastane, cephanelik, ileri üs) ve doğma seçici | K | düşük |
| Sonradan katılanın izleyiciye atılmak yerine üste doğması (`init.lua:221-226`) | K | orta |
| Karma: tur bazlı kayıt yerine periyodik kayıt; eksi karmada ban/atma kapalı | K | düşük |
| AFK kuralını RP'ye göre gevşetme | K | düşük |
| Tur sayacı ve durumunu HUD'dan kaldırma | O | düşük |

Çıkış ölçütü: sunucu açılır, tek oyuncu girer, ölür, üste doğar; tur hiç bitmez.

### Aşama 2: Karakter ve kimlik
| İş | Boyut | Risk |
|---|---|---|
| `hg.MRP` ordu/birlik/rütbe/branş kaydı | O | orta |
| Karakter tablosu, oluşturma/seçme akışı (ekran: Codex) | B | orta |
| Karakteri uygulayan genel `mrp_soldier` sınıfı; ölümde sınıfın sıfırlanmasını engelleme | O | orta |
| Branşları `Profession` üzerine oturtma (çok değerli hale getirme) | K | düşük |
| Beyaz liste ve yetkili komutları (terfi, birlik atama, karakter görüntüleme) | O | düşük |
| Skor tablosu ve isim etiketi: karakter adı, rütbe, birlik | K–O | düşük |
| Kalıcı denetim kaydı | K | düşük |

### Aşama 3: Donanım ve lojistik
| İş | Boyut | Risk |
|---|---|---|
| Askeri olmayan silahları eleme | K | düşük |
| Rol/rütbeye göre donanım seti kaydı | K | düşük |
| Silah, zırh, araç kısıtlamaları | K | düşük |
| Karakter başına kalıcı envanter ve zırh | O | **yüksek** |
| Dolap/depo (kap kavramı) | O | orta |
| Cephanelik stoku, zimmet defteri, talep | B | orta |
| İkmal sandığı (stoklu, orduya kilitli) | K | düşük |
| Loot: sabit noktalar ve yeniden dolma | O | orta |

### Aşama 4: Sıhhiye
| İş | Boyut | Risk |
|---|---|---|
| Sıhhiyeci seviyeleri (doktor kontrollerinin yerine) | K | düşük |
| Tedavi süresi ve `CanTreat` (şu an tedavi anlık) | O | orta |
| Yaralı sınıflandırma ekranı (ekran: Codex) | O | düşük |
| Yaralı akışı: yerde → kan kaybı süresi → şehit → üste dönüş | O | orta |
| Yeni malzemeler: serum, atel, göğüs bandı, otoenjektör | K (her biri) | düşük |
| Sedye / taşıma | O | orta |
| Sahra hastanesi ve ameliyat | O | orta |
| Uzun süreli yaralar (kırık iyileşmesi, enfeksiyon) | O | düşük |
| Yaraların karaktere kaydı | B | yüksek |

### Aşama 5: İletişim ve komuta
| İş | Boyut | Risk |
|---|---|---|
| Sohbet kanalları: yerel/fısıltı/bağırma, `/me`, OOC, birlik, yetkili | O | düşük |
| Telsiz: ağlar, şifreleme, kılıftayken bas-konuş, parazit (elde görünüm, model, ekran: Codex) | O | orta |
| Manga sistemi, manga HUD'ı, işaret ve emirler | B | orta |
| Görev başı / görev dışı | O | orta |

### Aşama 6: Operasyonlar
| İş | Boyut | Risk |
|---|---|---|
| Dalga üretici, ikmal ve takviyeyi moddan bağımsız `zb.Ops` kütüphanesine çıkarma | O | orta |
| Görev sistemi: hedefler, aşamalar, başarı/başarısızlık, görev sonu raporu | B | orta |
| Bölge tutma/ele geçirme | O | düşük |
| Harita işaretleri ağı | O | düşük |
| Yetkili için canlı sahne kurma aracı, haritaya göre kayıtlı hazır sahneler | B | yüksek |
| Düşman orduları: ilişki tabloları, devriye ve garnizon, NPC sınırı | B | yüksek |
| Tahliye (medevac) görevi | O | orta |
| İki oyuncu ordusu için karşılıklı operasyon kuralları | O | orta |

### Aşama 7: Derinlik (sonraya)
Gerçek şarjör (B, yüksek), atış seçici (O), plaka aşınması (K), fizikli mermi (K, yüksek: performans), araç kazasında yolcu travması (O), araç parkı (O).
Sanat gerektirenler (Codex): sabit ağır makineli mevzisi, havan/topçu, basınçlı mayın, tutukluk giderme animasyonu, gerçekçi askeri araç modelleri, yeni zırh modelleri.

## 6. Çalışma şekli

- Kod işleri Claude ajanlarında (Opus 5.5, orta efor; yalnızca çok kritik işlerde en yüksek efor). Görsel işler Codex'te, az ve iyi tanımlı.
- Her iş ayrı dalda, PR ile; birleştirme yalnızca CI yeşilken.
- `glualint` anlam hatalarını yakalamıyor. Bu yüzden her aşama sonunda sunucuda yükleme testi ve sahibinin oyun içi denemesi zorunlu.
- Büyük arayüz değişiklikleri görülmeden birleştirilmez.
- Üçüncü parti klasörlere (`lua/glide/`, `lua/wos/` vb.) dokunulmaz.

## 7. Bilinmeyenler

- Gerçek sunucu kare süresi, ağ yükü ve 64 oyuncuda davranış: ölçülmedi.
- Fizikli merminin performansı.
- Kullanılmayan yeni zırh sisteminin (`equipment_system`) çalışıp çalışmadığı.
- Glide helikopterlerinin pilotsuz uçup uçamadığı.
- Motor dışı HP sıfırlanınca oyuncunun organizmadan bağımsız ölüp ölmediği.

## 8. Açık kararlar

Sahibinin 2026-12-19'da verdiği kararlar bölüm 1'deki tabloya işlendi. Kalanlar:

1. **Şarjör:** Öneri: şimdilik mermi havuzu kalır; cephanelik mermiyi şarjör katları halinde verir ve zimmete yazar. Gerçek şarjör Aşama 7'de.
2. **Harita:** Öneri: tek sabit harita ile başlanır; adaylar navmesh, boş haldeki varlık sayısı ve üs yerleşimine göre sınanır.
3. **Veritabanı:** Öneri: geliştirmede sqlite, canlıda MySQL; kod ikisinde de çalışacak şekilde yazılır.
4. **Hangi ordular:** TSK örnek verildi; karşı taraf(lar) belirlenecek.
5. **Düşman yapay zekâsı:** Üçüncü parti çerçevelerin incelemesi sürüyor; sonuç `docs/milrp/` altına eklenecek.

## 9. Kararların plana etkisi

- **Kalıcı envanter riski küçülüyor.** Silah oyuncuda kalıcı durmadığı, cephanelikten zimmetle alındığı için karakter başına kaydedilecek şey silahın kendisi değil, zimmet kaydıdır. Aşama 3'teki "kalıcı envanter" kalemi "cephanelik + zimmet defteri"ne dönüşür; ölümde cesette kalan silah zimmetten düşülür ya da geri toplanır.
- **Yaralı akışı sadeleşiyor.** Yeni bir "yaralı durumu" yazılmayacak; organizmanın mevcut akışı korunur. Yapılacaklar: kurtarma penceresini ayarlanabilir yapmak, en yakın sıhhiyeci göstergesi, süre dolunca üste doğma.
- **Yapay zekâ ayrı bir iş kolu oluyor.** Aşama 6'daki "düşman orduları" kalemi, inceleme sonucuna göre kendi başına bir aşamaya dönüşebilir.
