# Düşman yapay zekâsı: çerçeve incelemesi ve öneri

Tarih: 2026-12-19. Kaynak: herkese açık belgeler, depolar ve Workshop sayfaları ile yerel kodun okunması. Hiçbir şey oyunda çalıştırılmadı; performans bilgileri forum anlatılarına dayanır, ölçüm değildir.

## Karşılaştırma

| Çerçeve | Türü | Bizim silahlar ve organizma ile uyum | Lisans | Değerlendirme |
|---|---|---|---|---|
| Standart HL2 NPC'leri (bugünkü) | Motor NPC'si, nodegraph | Tam: silahlar ve organizma zaten bağlı | Motor | Devriye, garnizon mantığı yok |
| ZBase | Motor NPC'leri üstüne Lua katmanı | Kısmen: kendi hasar ölçekleme ve can yenilemesi organizmayla çakışır | MIT benzeri, bakımlı | Bastırma, nöbet, denetleyici var; isteğe bağlı kullanılabilir |
| VJ Base | Kendi betikli NPC tabanı | Zayıf: kendi silah tabanını ve hasar aşamalarını bekler | Lisans yok (kod kopyalanamaz) | Davranış fikirleri en zengin: doldurmadan önce sipere girme, el bombasını geri atma, nöbet, sıhhiyeci, yardım çağırma |
| DrGBase | NextBot, navmesh | Doğrulanmadı | Lisans yok | Canavar odaklı |
| Terminator / termhunter | NextBot, navmesh | Büyük olasılıkla iyi (gerçek SWEP tutar) | GPL-3.0 | Durmaksızın kovalayan avcı; asker davranışı değil |
| IV04 | NextBot | — | Bilinmiyor | Bozulma şikâyetleri çok |
| ANPlus, Lambda Players | Yardımcı kütüphane / oyuncu taklidi | — | Bilinmiyor | Taktik asker yapay zekâsı değil |

## Yerel kodda görülenler

- Organizma yalnızca üç NPC sınıfına takılıyor (`lua/homigrad/sv_npcstuff.lua:5-24,52-74`). Üçüncü parti NPC'ler organizma almıyor.
- Hasar girişi `EntityTakeDamage "homigrad-damage"` (`organism/tier_1/sv_input.lua:432`); NPC'lere özel dallar `IsNPC()` ile ayrılıyor (`:203, :944, :964, :1130`, `sv_organism.lua:521-526`). NextBot'ta `IsNPC()` yanlış döner; bu dalların ortak bir yardımcıya taşınması gerekir.
- Üçüncü parti bağlantısı yalnızca defense modunda (`sv_defense_waves.lua:22-43, 361-378`). `npc_vj_` öneki eşleşmiyor (`:366`).
- Hata: `lua/homigrad/fake/sv_tier_0.lua:16` bir tabloyu metinle karşılaştırıyor; koşul hep yanlış.

## Öneri: melez, önce motor NPC'leri üstüne kendi katmanımız

1. **Birinci adım (günler):** `hg.soldier` denetleyicisi, standart motor NPC'leri üstünde.
   - Veriyle tanımlı asker kaydı: taraf, model, üniforma, teçhizat, zırh.
   - En küçük davranış seti: yetkilinin koyduğu noktalardan devriye, mevzi tutma (çıkış yarıçapıyla), silah sesine tepki (ucuz bir olay yolu), motor mangaları, doldurmadan önce siper, bastırma, el bombası.
   - Yetkili araçları: doğurma, gruplama, emir verme (tut / devriye / saldır), grup bazında hedef almama.
   - NPC başına düşünme aralığı yaklaşık 0,4 sn.
2. **ZBase / VJ:** bağımlılık değil; etkinlikler için aynı arayüzün arkasında isteğe bağlı doğurma türü.
3. **İkinci adım (bir hafta ve üstü), yalnızca gerekirse:** hedef haritada nodegraph yetersiz kalırsa NextBot asker. Organizma kodundaki `IsNPC()` kontrolleri `IsHGCombatant(ent)` yardımcısına taşınır.

Reddedilenler: VJ'yi bağımlılık yapmak (silah ve hasar uyumsuz, lisans yok); termhunter'ı doğrudan almak (asker davranışı değil, GPL yükümlülüğü).

## Riskler

- Büyük haritada nodegraph kapsamı ve düğüm sınırı; NextBot'a geçilirse navmesh üretim süresi ve kalitesi.
- 30–60 NextBot'un yol hesaplama maliyeti.
- Motor NPC'lerinin Lua izli mermilerle isabet/dağılım dengesi.
- NPC'lerde motor canı ile organizmanın birlikte işlemesi (denge kararı gerekir).

## Doğrulanamayanlar

Nodegraph düğüm sınırı, ZBase'in `GetClass()` davranışı, NextBot'ların `EntityTakeDamage` ile aynı şekilde hasar alması, herhangi bir çerçeve için ölçülmüş sunucu maliyeti.
