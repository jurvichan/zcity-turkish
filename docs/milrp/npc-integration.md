# NPC'ler Z-City sistemleriyle nerede çakışıyor

Tarih: 2026-12-19. İki salt-okunur kod incelemesinin özeti (NPC'ler "kurban" ve "aktör" olarak). Hiçbir şey oyunda çalıştırılmadı. Satır numaraları yaklaşık; aynı dosyalar Aşama 0'da değişti.

## Bugünkü durum

### Hasar ve medikal
- Organizma yalnızca `npc_metropolice`, `npc_combine_s`, `npc_citizen` üzerinde (`lua/homigrad/sv_npcstuff.lua:5-74`). Diğer her şey düz motor canı kullanır.
- **Bayılan NPC anında öldürülüyor** (`organism/tier_1/sv_organism.lua:521-526`): bacak kopması, kan < 2700, bilinç < 0,4, tek sert darbe (şok) → 10000 hasar, saldıran olarak kendisi yazılır. Öldüren bilgisi kaybolur.
- NPC'de kırık bacak, kırık kol, çıkık hiçbir şeyi değiştirmiyor; yürümeye ve ateş etmeye devam ediyor (etkiler yalnızca oyuncuya yazılmış, `modules_input/sv_bone.lua:92,180`).
- NPC uzuvları oyuncuya göre ~3 kat kolay kopuyor (`sv_input.lua` ×3 yığın çarpanı); motor canı da hasarın %15'i kadar ayrıca düşüyor.
- Tıbbi malzeme NPC'de bozuk: `NPCHeal` motor canını %200+ doldurur, malzemeyi yok eder, organizma tedavisini de bir kez uygular (`weapon_bandage_sh.lua:1138-1155`). Canlı NPC'ye kalp masajı yapılamaz.
- Ceset: organizma kopyalanır, yağmalanabilir, sürüklenebilir, muayene edilebilir. Envanteri NPC'nin gerçek teçhizatından değil sabit bir listeden gelir.
- Organ ve zırh kutuları **ValveBiped** kemik adlarına bağlı (`organism/tier_0/sh_hitboxorgans_manual.lua`). Farklı iskeletli modelde hasar kancası büyük olasılıkla hata verir (nil kemik koruması yok).

### Ateş etme
- NPC için fişek yatağı, atış hızı sınırı ve `CanUse` atlanıyor (`homigrad_base/shared.lua:370, 564, 581`). Sürgülü ve pompalı silahlar mekanizma kurmadan ateş eder.
- Geri tepme yok, organizma durumu nişanı etkilemiyor; saçılma yalnızca mermi türünün saçılması × 3. Makineli tüfekler neredeyse lazer gibi (M249 dinlenme süresi 0,3 sn).
- Sınırsız yedek mermi.
- Tüfek, hafif makineli, tabanca, makineli, pompalı çalışır. Roketatar büyük olasılıkla bir atıştan sonra kilitlenir. Z-City el bombası NPC sahibinde çöker (`weapon_hg_grenade_tpik.lua:346` `owner:KeyDown`).
- NPC'ler arası dost ateşi filtresi yok.

### Algı
- **NPC'ler Z-City silah seslerine sağır.** Atışlar yapay zekâ ses ipucu yaymıyor (`sound.EmitHint` hiç kullanılmıyor); yalnızca el bombaları yayıyor (`hg.EmitAISound`, `sv_util.lua:366-377`).
- Mermi isabetine, ölen arkadaşa, sis bombasına, flaş bombasına, karanlığa tepki yok. Oyuncular bastırılıyor, NPC'ler bastırılmıyor.

### Hedef alma
- Oyuncunun başında bir `npc_bullseye` var; yere düşünce ragdoll'a yenisi takılıyor (`sh_utility.lua:535-562`, `fake/sv_tier_0.lua:115-156`). Düşmanlık bir kez kopyalanıyor, sınıf/taraf değişince güncellenmiyor.
- NPC'ler baygın ve yerdeki oyuncuya ölene kadar ateş ediyor; taşınan yaralıyı da hedef alıyor.
- Ölü oyuncu hedef alınmıyor (doğru çalışıyor).
- Araçta yere düşmüş oyuncunun gizli gövdesi harita merkezine taşınıyor; NPC'ler oraya nişan alıyor.

### Diğer
- Taraf kavramı yok; düşmanlık oyuncu sınıflarının içinde elle ayarlanıyor.
- Yol bulma motorun nodegraph'ı; navmesh yalnızca defense'te doğma noktası seçmek için.
- NPC'ler Glide araçlarına binemez, süremez, silahını kullanamaz.
- Coop'taki "ele geçirme" gerçek NPC kontrolü değil: ölü oyuncu NPC'nin yerinde doğar, NPC silinir. Yetkilinin düşmanı oynaması için fikir olarak kullanılabilir; gereken şey taraf/rol sistemi.

## NPC'lere öğretilecekler

Boyut: K = bir günden az, O = günler, B = bir hafta ve üstü.

### İlk devriye/garnizon denemesinden önce şart
| İş | Boyut | Risk |
|---|---|---|
| Silah sesi için yapay zekâ ipucu (susturuculuda küçük yarıçap) | K | düşük |
| Merkezi düşmanlık yenileme (`hg.npc.RefreshDisposition`), bullseye'ları da güncelleyerek; taraf kavramı | K | düşük |
| Baygın/yerdeki oyuncuyu hedef almama ya da düşük önceliğe alma | K | orta (oynanış) |
| NPC isabet modeli: mesafe, hareket ve beceriye göre gerçek saçılma; makineli atış temposu sınırı | K–O | orta (denge) |
| Oyuncuya özel çağrıları koruma (bomba, roketatar); NPC'ye uygun silah listesi | K | düşük |
| Ölümü döngü dışına alma ve öldüreni doğru yazma | K | düşük |
| Nil kemik korumaları, `NPCHeal` düzeltmesi, ceset adlandırma ve diğer küçük hatalar | K | düşük |

### Sonra
| İş | Boyut | Risk |
|---|---|---|
| Ortak yardımcı `hg.IsCombatant` / `hg.IsHGSoldier` ve veriyle tanımlı asker kaydı (sabit tabloların yerine) | O | orta (sıcak hasar yolu) |
| Yara etkileri: bacakta topallama, kolda silah düşürme, acı/kan kaybında isabet düşüşü | O | orta |
| Yerde ama canlı: anında ölüm yerine yaralı ragdoll; kan kaybı; oyuncunun sürükleyip tedavi etmesi | B | yüksek |
| NPC'lerin bastırılması, mermi isabetine tepki | O | orta |
| NPC dost ateşi filtresi / atış hattı kontrolü | O | orta |
| NPC sıhhiyeci, teslim olma, esir alma | B | orta |
| Flaş, sis ve karanlığın NPC görüşüne etkisi | O–B | yüksek |
| Glide araçlarında NPC mürettebat | B | yüksek |

## Model kısıtı
Gerçek ordu modelleri **ValveBiped iskeletinde** olmalı. Organ kutuları, zırh kutuları, yara konumları ve eller silahının kemik adları buna bağlı. Modelleme aşamasında bu bir ön koşuldur.

## Denge kararları (sahibine)
- NPC uzuvlarının 3 kat kolay kopması kalsın mı?
- NPC'lerde motor canı ile organizmanın birlikte işlemesi kalsın mı, yalnızca organizma mı?
- NPC'ler baygın oyuncuya ateşi kessin mi, yoksa düşük öncelikle sürdürsün mü?
