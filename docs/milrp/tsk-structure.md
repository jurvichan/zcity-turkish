# TSK yapısı: kayıtta nasıl tanımlandı

Durum: Aşama 2, kayıt (registry) iş kolu. Oyunda denenmedi. Kod: `lua/homigrad/milrp/core/` (API ve yetki kuralları),
`lua/homigrad/milrp/data/tsk/` (yalnızca veri). Arayüz: `docs/milrp/contracts/core.md`, bölüm 1.

Bu belge, kayıtta ne olduğunu ve neden öyle olduğunu anlatır. Her iddianın yanında kaynağı vardır. Kaynak bulunamayan ya
da kaynakların çeliştiği yerler **[sadeleştirme]** ya da **[doğrulanmadı]** olarak işaretlidir.

## 1. Ordu ve kuvvetler

Tek ordu: `tsk` (Türk Silahlı Kuvvetleri). Sahibinin kararıyla Deniz Kuvvetleri yok. Dört kuvvet:

| Kimlik | Ad | Rütbe merdiveni | Gerçekte kime bağlı |
|---|---|---|---|
| `kara` | Kara Kuvvetleri Komutanlığı | `tsk_standard` | Millî Savunma Bakanına bağlı ve sorumlu (1 sayılı Cumhurbaşkanlığı Kararnamesi md. 338, 2018; önce 669 sayılı KHK, 2016) [1][2][4] |
| `hava` | Hava Kuvvetleri Komutanlığı | `tsk_standard` | Aynı şekilde Millî Savunma Bakanına bağlı [1][2] |
| `jandarma` | Jandarma Genel Komutanlığı | `tsk_jandarma` | İçişleri Bakanlığına bağlı (2803 sayılı Kanun md. 4). Seferberlik ve savaşta, Cumhurbaşkanı kararıyla belirlenen bölümleri Kuvvet Komutanlıklarının emrine girer, kalanı normal görevine devam eder (md. 8) [3] |
| `ozel_kuvvetler` | Özel Kuvvetler Komutanlığı (Bordo Bereliler) | `tsk_standard` | Doğrudan Genelkurmay Başkanlığına bağlı; 1992'de Özel Harp Dairesinin yerine kuruldu, 2006'da kolordu seviyesine çıkarıldı [5][6] |

Notlar:

- Genelkurmay Başkanı da 2018'den beri Millî Savunma Bakanına bağlıdır; Genelkurmay Başkanı ile kuvvet komutanları Bakana
  ayrı ayrı bağlı ve sorumludur [1]. Oyunda Genelkurmay ayrı bir kuvvet olarak tanımlanmadı **[sadeleştirme]**.
- Jandarma bugün TSK'nın kuvvet komutanlıklarından biri değildir, İçişleri Bakanlığına bağlıdır [3]; rütbe adları
  TSK ile aynıdır. Sahibinin kararıyla oyunda TSK'nın bir kuvveti olarak durur **[sadeleştirme]**.
- Özel Kuvvetler personeli büyük ölçüde Kara Kuvvetleri kökenlidir ve aynı rütbe adlarını kullanır; bu yüzden
  `tsk_standard` merdivenini kullanır.

## 2. Rütbe merdivenleri

Sözleşmeye göre her merdiven sıralı bir dizidir (`order` 1 = en düşük). Kimlikler veritabanında saklanır; değiştirmeyin.

### 2.1 `tsk_standard` (Kara, Hava, Özel Kuvvetler)

| order | Kimlik | Ad (tr) | Kısaltma | İngilizce (NATO benzeri) | Sınıf |
|---|---|---|---|---|---|
| 1 | `er` | Er | Er | Private | `er` |
| 2 | `onbasi` | Onbaşı | Onb. | Corporal | `er` |
| 3 | `cavus` | Çavuş | Çvş. | Sergeant | `er` |
| 4 | `uzman_onbasi` | Uzman Onbaşı | Uzm.Onb. | Specialist Corporal | `uzman` |
| 5 | `uzman_cavus` | Uzman Çavuş | Uzm.Çvş. | Specialist Sergeant | `uzman` |
| 6 | `astsubay_cavus` | Astsubay Çavuş | Astsb.Çvş. | Sergeant (NCO) | `astsubay` |
| 7 | `astsubay_kidemli_cavus` | Astsubay Kıdemli Çavuş | Astsb.Kd.Çvş. | Staff Sergeant | `astsubay` |
| 8 | `astsubay_ustcavus` | Astsubay Üstçavuş | Astsb.Üçvş. | Sergeant First Class | `astsubay` |
| 9 | `astsubay_kidemli_ustcavus` | Astsubay Kıdemli Üstçavuş | Astsb.Kd.Üçvş. | Master Sergeant | `astsubay` |
| 10 | `astsubay_bascavus` | Astsubay Başçavuş | Astsb.Bçvş. | Sergeant Major | `astsubay` |
| 11 | `astsubay_kidemli_bascavus` | Astsubay Kıdemli Başçavuş | Astsb.Kd.Bçvş. | Command Sergeant Major | `astsubay` |
| 12 | `astegmen` | Asteğmen | Asteğm. | Acting Second Lieutenant | `subay` |
| 13 | `tegmen` | Teğmen | Tğm. | Second Lieutenant | `subay` |
| 14 | `ustegmen` | Üsteğmen | Ütğm. | First Lieutenant | `subay` |
| 15 | `yuzbasi` | Yüzbaşı | Yzb. | Captain | `subay` |
| 16 | `binbasi` | Binbaşı | Bnb. | Major | `subay` |
| 17 | `yarbay` | Yarbay | Yb. | Lieutenant Colonel | `subay` |
| 18 | `albay` | Albay | Alb. | Colonel | `subay` |
| 19 | `tuggeneral` | Tuğgeneral | Tuğg. | Brigadier General | `general` |
| 20 | `tumgeneral` | Tümgeneral | Tümg. | Major General | `general` |
| 21 | `korgeneral` | Korgeneral | Korg. | Lieutenant General | `general` |
| 22 | `orgeneral` | Orgeneral | Org. | General | `general` |

Kaynaklar:

- Subay ve general rütbeleri ve sırası: 926 sayılı TSK Personel Kanunu [7]; "Military ranks of Turkey" [8]. Hava
  Kuvvetleri general rütbeleri de aynı adları kullanır (Tuğgeneral … Orgeneral) [8].
- Astsubay rütbeleri altı basamaktır: çavuş, kıdemli çavuş, üstçavuş, kıdemli üstçavuş, başçavuş, kıdemli başçavuş;
  926 sayılı Kanunun bekleme süreleriyle terfi edilir [7][9][10].
- Uzman erbaşlar yalnızca uzman onbaşı ve uzman çavuş rütbesini taşır; uzman onbaşılıktan uzman çavuşluğa terfi vardır
  (3269 sayılı Uzman Erbaş Kanunu, md. 9) [11]. 2026'da 7588 sayılı Kanunla sicil sistemi değişti, rütbe adları
  değişmedi [12].
- Er, onbaşı, çavuş: yükümlü (er/erbaş) rütbeleri [8].
- Kısaltmalar: resmî bir kısaltma cetveli bulunamadı. Tğm., Ütğm., Bnb., Yb., Alb., Tuğg., Tümg., Korg. biçimleri resmî
  kaynaklı personel listelerinde böyle geçer [13]; Yzb., Org., Asteğm., Onb., Çvş., Uzm., Astsb., Kd., Üçvş., Bçvş. yaygın
  kullanımdır **[doğrulanmadı: resmî cetvel yok]**.
- İngilizce adlar NATO'daki yaygın karşılıklardır [8]; astsubay basamaklarının İngilizce adları ABD karşılıklarına göre
  seçildi **[sadeleştirme]**.

### 2.2 `tsk_jandarma` (Jandarma)

`tsk_standard` ile aynı, tek fark: `uzman_cavus` (5) ile `astsubay_cavus` arasına `uzman_jandarma_cavus` (Uzman Jandarma
Çavuş, Uzm.J.Çvş., sınıf `uzman`) girer; toplam 23 basamak, generaller yine Tuğgeneral … Orgeneral (Jandarma Genel
Komutanı orgeneraldir).

- 3466 sayılı Uzman Jandarma Kanunu md. 10: uzman jandarma rütbeleri Uzman Jandarma Çavuştan Uzman Jandarma Sekizinci
  Kademeli Çavuşa kadardır (dokuz basamak) [14][15].
- **[sadeleştirme]** Dokuz kademe tek basamakta (`uzman_jandarma_cavus`) toplandı. Kademeler kıdem ve aylık basamağıdır,
  komuta yetkisi farkı yaratmaz; oyunda bir anlamı olmaz. Gerekirse merdivene "Uzman Jandarma Birinci Kademeli Çavuş" vb.
  basamaklar eklenebilir (gerçek adlarıyla).
- **[sadeleştirme]** Uzman jandarmanın uzman erbaşların üstünde, astsubayların altında durması, oyun içi kıdem sıralaması
  içindir; kanunda bu iki statü arasında bir terfi yolu tanımlı değildir.

### 2.3 Tek merdiven, paralel kariyer yolları **[sadeleştirme]**

Gerçekte er/erbaş, uzman erbaş, astsubay ve subay ayrı kariyer yollarıdır: bir uzman çavuş bir basamak terfiyle
astsubay çavuş olmaz (astsubaylığa geçiş ayrı bir sınav ve eğitim sürecidir [12]); asteğmen de yedek subay rütbesidir.
Oyunda hepsi tek bir kıdem sırasına dizildi; çünkü sözleşme tek `order` ister ve "kim kimden kıdemli" sorusunun cevabı
gerçekte de bu sıradır (her subay her astsubaydan, her astsubay her uzman erbaştan kıdemlidir). Rütbe atlatma kuralları
(ör. "uzman çavuştan astsubaylığa yalnızca eğitimle") gerekirse yetki katmanına veri olarak eklenebilir.

## 3. Branşlar (sınıf / uzmanlık)

Kaynak: Kara Harp Okulu sınıfları (piyade, topçu, zırhlı, ulaştırma, sıhhiye, istihkâm) ve subay alım ilanlarındaki
sınıflar (piyade/komando, tankçı, hava savunma, istihkâm, muhabere, topçu, kara pilot, İHA) [16]; Jandarma komando, asayiş
ve havacılık birlikleri [17]. Oyun için silah/görev odaklı bir liste seçildi; gerçek "sınıf" ile "branş/uzmanlık" ayrımı
(ör. sıhhiyecinin bir sınıf değil görev olması) **[sadeleştirme]**.

| Kimlik | Ad | Kara | Hava | Jandarma | ÖKK | Not |
|---|---|:-:|:-:|:-:|:-:|---|
| `piyade` | Piyade | ✓ | | ✓ | ✓ | |
| `komando` | Komando | ✓ | | ✓ | ✓ | |
| `ozel_kuvvetler` | Özel Kuvvetler (Bordo Bere) | | | | ✓ | |
| `sihhiyeci` | Sıhhiyeci | ✓ | ✓ | ✓ | ✓ | `profession = "doctor"`, `isMedic = true` |
| `keskin_nisanci` | Keskin Nişancı | ✓ | | ✓ | ✓ | |
| `surucu` | Sürücü | ✓ | ✓ | ✓ | ✓ | |
| `topcu` | Topçu | ✓ | | | | |
| `havanci` | Havancı | ✓ | | ✓ | ✓ | |
| `zirhli` | Zırhlı (Tankçı) | ✓ | | | | |
| `istihkam` | İstihkâm | ✓ | | | | |
| `muhabere` | Muhabere | ✓ | ✓ | ✓ | ✓ | |
| `hava_savunma` | Hava Savunma | ✓ | ✓ | | | |
| `pilot` | Pilot | ✓ | ✓ | ✓ | | Kara Havacılık, Jandarma Havacılık |
| `iha_operatoru` | İHA Operatörü | ✓ | ✓ | ✓ | | |
| `ucak_bakim` | Uçak Bakım Teknisyeni | | ✓ | | | |
| `asayis` | Asayiş | | | ✓ | | |

Sınıf kısıtı (ör. pilotun yalnızca subay ya da astsubay olabilmesi) tanımlanmadı **[sadeleştirme]**.

## 4. Başlangıç birlik ağacı

Gerçek birlik türü adları kullanıldı: manga < takım < bölük < tabur; Hava'da üs ve filo; Jandarma'da karakol; ÖKK'da grup
ve tim [17][18]. Birlik adları örnektir ve sahibi tarafından değiştirilebilir. `111. Filo`, 1. Ana Jet Üs'te konuşlu gerçek
bir filonun adıdır **[doğrulanmadı]**; istenirse genel bir adla değiştirilebilir.

```
kara:      kara_1_tabur (1. Piyade Taburu)
             └ kara_1_boluk (1. Piyade Bölüğü)
                 ├ kara_1_takim ─ kara_1_1_manga, kara_1_2_manga
                 ├ kara_2_takim ─ kara_2_1_manga, kara_2_2_manga
                 └ kara_destek_takim (Destek (Havan) Takımı)
hava:      hava_1_us (1. Ana Jet Üs Komutanlığı)
             ├ hava_1_filo (111. Filo)
             └ hava_koruma_boluk ─ hava_koruma_takim ─ hava_koruma_1_manga, hava_koruma_2_manga
jandarma:  jandarma_komando_tabur ─ jandarma_komando_boluk
             ├ jandarma_1_takim ─ jandarma_1_1_manga, jandarma_1_2_manga
             └ jandarma_2_takim ─ jandarma_2_1_manga, jandarma_2_2_manga
           jandarma_karakol (Jandarma Karakol Komutanlığı)
ozel_kuvvetler: okk_1_grup ─ okk_1_tabur ─ okk_1_boluk ─ okk_1_tim, okk_2_tim
```

ÖKK'nın gerçek iç yapısı ayrıntılı olarak kamuya açık değil; grup > tabur > bölük > tim zinciri **[sadeleştirme]**.

## 5. Yetki kuralları

Saf fonksiyonlar (`hg.MRP.Permissions`, paylaşımlı). Hepsi `ok, reasonKey` döndürür; `reasonKey` bir `milrp.perm_*`
ifadesidir. Yetkili (superadmin) geçişi çağıran tarafın işidir.

Her işlemde ortak kurallar: iki karakter de geçerli ve `active`; kendine uygulanamaz; aynı ordu ve aynı kuvvet; işlemi
yapanın rütbesi ilgili ayardaki rütbe ya da üstü; hedefin rütbesi işlemi yapanınkinden düşük.

| Fonksiyon | Ek kural | Ayar (convar) | Varsayılan |
|---|---|---|---|
| `CanPromote(actor, target, newRankId)` | Yeni rütbe hedefin kuvvetinin merdiveninde olmalı, mevcut rütbeden farklı ve işlemi yapanın en az bir altında olmalı. Rütbe indirme de aynı kuralla. | `hg_mrp_promote_min_rank` | `albay` |
| `CanAssignUnit(actor, target, unitId)` | Birlik hedefin kuvvetine ait olmalı; `nil` birlikten çıkarır. | `hg_mrp_assign_unit_min_rank` | `yuzbasi` |
| `CanGrantSpecialty(actor, target, id)` | Branş, hedefin kuvvetinde açık olmalı; hedefte olmamalı. | `hg_mrp_grant_specialty_min_rank` | `yuzbasi` |
| `CanRevokeSpecialty(...)` (eklendi) | Aynı; hedefte olmalı. | `hg_mrp_grant_specialty_min_rank` | `yuzbasi` |

Ayar değeri işlemi yapanın merdiveninde bir rütbe değilse kimse yetkili olmaz (`milrp.perm_config`).

`HG_MRP_IsMedic(ply)` (sunucu): aktif karakter varsa, branşlarından birinde `isMedic` varsa `true`, yoksa `false`; aktif
karakter yoksa ya da karakter iş kolu yüklü değilse `nil` (yaralı sisteminin varsayılanı geçerli olur).

## 6. Başka bir ordu eklemek (TSK'yı kopyalayarak)

Kodda TSK'ya özel hiçbir şey yok; her şey `data/<ordu>/` altındaki veridir.

1. `lua/homigrad/milrp/data/tsk/` klasörünü `data/<yeni_kimlik>/` olarak kopyalayın (ör. `data/bundeswehr/`). Klasör adı
   `core`'dan sonra gelmeli (alfabetik; `data/` zaten öyle).
2. `sh_01_ranks.lua`: merdiven kimliklerini değiştirin (ör. `bw_heer`) ve rütbeleri o ordunun gerçek sırasıyla yazın.
   Rütbe kimlikleri merdiven içinde benzersiz olmalı; farklı ordular aynı kimliği (`albay` gibi) kullanabilir ama ifade
   anahtarları çakışmasın diye ön ek verin (ör. `milrp.rank_bw_oberst`).
3. `sh_02_specialties.lua`: branşlar ordular arasında paylaşılır. Var olanı yeniden kullanın ya da yeni kimlikle ekleyin.
4. `sh_03_faction.lua`: ordu kimliğini (`tsk` yerine) ve kuvvetleri değiştirin; her kuvvette `rankLadder` ve izin verilen
   branşlar.
5. `sh_04_units.lua`: birlik kimlikleri ordu içinde benzersiz olmalı; ebeveyn çocuktan önce yazılmalı.
6. Kullanılan her `nameKey`/`shortKey` için `lua/homigrad/lang/en/milrp.lua` ve `tr/milrp.lua` dosyalarına ifade ekleyin,
   sonra `python tools/check_lang.py` ve `lua tools/milrp/test_core.lua` çalıştırın (test yalnızca TSK'yı denetler;
   yeni ordu için aynı kontroller kopyalanabilir).
7. Yetki eşikleri rütbe kimliğiyle verilir: yeni ordunun merdiveninde `albay` yoksa `hg_mrp_promote_min_rank` o ordu için
   eşleşmez ve kimse terfi veremez. Çok ordulu sunucuda eşik ayarları orduya göre ayrılmalı (bkz. "Açık konular").

Hatalı bir tanım oyunu bozmaz: kayıt fonksiyonu konsola `[hg.MRP] ... not registered: <neden>` yazar ve `false` döner.

## 7. Açık konular

- Eşik convar'ları tek değerlidir; ikinci bir ordu farklı rütbe kimlikleri kullanırsa orduya göre eşik gerekir
  (ör. ordu tanımına `promoteMinRank` alanı). Şimdilik tek ordu olduğu için eklenmedi.
- Rütbe adlarının resmî kısaltma cetveli bulunamadı.

## Kaynaklar

1. TRT Haber, "Genelkurmay Başkanlığı Milli Savunma Bakanına bağlandı" (1 sayılı CBK md. 338 değişikliği, 2018): https://www.trthaber.com/haber/gundem/genelkurmay-baskanligi-milli-savunma-bakanina-baglandi-375364.html
2. TRT Haber, "Kuvvet komutanlıkları Milli Savunma Bakanına bağlandı" (669 sayılı KHK, 2016): https://www.trthaber.com/haber/gundem/kuvvet-komutanliklari-milli-savunma-bakanina-baglandi-263675.html
3. 2803 sayılı Jandarma Teşkilat, Görev ve Yetkileri Kanunu: https://www.lexpera.com.tr/mevzuat/kanunlar/jandarma-teskilat-gorev-ve-yetkileri-kanunu-2803
4. Resmî Gazete, 31 Temmuz 2016 (669 sayılı KHK): https://www.resmigazete.gov.tr/eskiler/2016/07/20160731-5.htm
5. Milliyet, Özel Kuvvetler Komutanlığı haberi (Genelkurmay Başkanlığına bağlılık): https://www.milliyet.com.tr/gundem/bordo-bereliler-olarak-bilinen-ozel-kuvvetler-komutanligi-kapilarini-milliyete-acti-ogulbey-kahramanlari-7330971
6. bianet, "Özel Kuvvetler Komutanlığı Nedir?" (1992 kuruluş, 2006 kolordu seviyesi): https://bianet.org/haber/ozel-kuvvetler-komutanligi-nedir-119150
7. 926 sayılı Türk Silahlı Kuvvetleri Personel Kanunu: https://www.lexpera.com.tr/mevzuat/kanunlar/turk-silahli-kuvvetleri-personel-kanunu-926/167 ve https://sg.gov.tr/kurumlar/sg.gov.tr/mevzuatlar/kanun/turksilahlikuvvetler.pdf
8. Wikipedia, "Military ranks of Turkey": https://en.wikipedia.org/wiki/Military_ranks_of_Turkey
9. CNN Türk, "Astsubay rütbeleri nelerdir?": https://www.cnnturk.com/egitim/astsubay-rutbeleri-nelerdir-astsubay-rutbe-sureleri-ne-kadar
10. Astsubay Sicil Yönetmeliği: https://www.lexpera.com.tr/mevzuat/yonetmelikler/astsubay-sicil-yonetmeligi-5809
11. 3269 sayılı Uzman Erbaş Kanunu: https://www.lexpera.com.tr/mevzuat/kanunlar/uzman-erbas-kanunu-3269
12. "TSK askerî rütbeler sırasıyla" (7588 sayılı Kanun sonrası rütbe adları değişmedi): https://ayboga.av.tr/tsk-askeri-rutbeler-sirasiyla/ ; Resmî Gazete 11 Temmuz 2026: https://resmigazete.gov.tr/eskiler/2026/07/20260711-5.htm
13. Memurlar.net, KHK ile görevine son verilen personel listesi (rütbe kısaltmalarının kullanımı): https://www.memurlar.net/haber/599516/
14. 3466 sayılı Uzman Jandarma Kanunu: https://www.lexpera.com.tr/mevzuat/kanunlar/uzman-jandarma-kanunu-3466
15. 3466 sayılı Kanun md. 7: https://www.lexpera.com.tr/mevzuat/kanunlar/uzman-jandarma-kanunu-3466/madde-7
16. Memurlar.net, Kara Kuvvetleri Komutanlığı muvazzaf/sözleşmeli subay alım ilanı: https://ilan.memurlar.net/ilan/7899/kara-kuvvetleri-komutanligi-muvazzaf-sozlesmeli-subay-alim-ilani.html
17. Jandarma Teşkilat, Görev ve Yetkileri Yönetmeliği (2016): https://www.lexpera.com.tr/mevzuat/yonetmelikler/jandarma-teskilat-gorev-ve-yetkileri-yonetmeligi-2016-9741
18. Wikipedia, "Turkish Land Forces" (birlik kademeleri): https://en.wikipedia.org/wiki/Turkish_Army
