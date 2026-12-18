# Harita araştırması

Tarih: 2026-12-19. Kaynak: Steam Workshop'un herkese açık verileri (güncelleme tarihi, boyut, açıklama, yorumlar) ve güncel Military RP sunucu koleksiyonları. Hiçbir harita indirilmedi ya da yüklenmedi; "belirtilmemiş" yazan yerlerde dosyanın içeriği bilinmiyor.

## Adaylar

| Harita (Workshop kimliği) | Güncelleme | Boyut | Ortam ve içerik (sayfanın beyanı) | Yapay zekâ düğümü / navmesh | Kullanım koşulu |
|---|---|---|---|---|---|
| mrp_ultimate_warfare (3398566296) | 2025-01 | 542 MB | İsyancılar - ABD. İki şehir, kırsal, araç çatışmasına uygun yollar, büyük gökyüzü, yer altı üssü, tüneller | Düğüm var (beyan); navmesh yok | Kaynak dosya (VMF) istenirse veriliyor |
| rp_blackdesert (2883405677) | 2026-03 | 695 MB | Çöl, NATO - terör. NATO üssü, hava alanı, şehir, fabrika, mağara, gemi | Belirtilmemiş | Düzenleme izne bağlı |
| RP_Tabernas_Base (3623164305) | 2025-12 | 755 MB | Modern çöl üssü: karargâh, revir, cephanelik, lojistik hangarı, araç parkı, helikopter alanı, atış poligonu, eğitim alanı. Üs dışı zayıf | Belirtilmemiş | Belirtilmemiş |
| rp_icefuse_mrp_v14 (3528069646) | 2026-11 | 886 MB | İki üs, şehir, kırsal, iki eğitim evi | Belirtilmemiş | Belirtilmemiş; az kullanıcı |
| Afghan Border Military RP (1609629862) | 2019 (eski) | 92 MB | Üç kasaba, üs, hastane, poligon, helikopter pisti, uçak pisti, mağara | Navmesh var | Sunucuda kullanım serbest; düzenleme izne bağlı |
| RP_Highland (1685125362) | 2019 (eski) | 24 MB + içerik | Orman/kar. Tarafsız üsler, şehir, köy, sığınaklar, uçan araca uygun | Ayrı düzenlemede navmesh | Belirtilmemiş |
| RP_Highland_Midas (3365499893) | 2025-02 | 901 MB | Highland düzenlemesi, hava durumu desteği | Belirtilmemiş | Herkese açık kullanım |
| rp_zalissya_winter (3731981448) | 2026-09 | 694 MB | Sovyet tarzı kış. Uçak ve araç hangarları, köyler, liman. Üç "seviye" arasında ışınlanma | Belirtilmemiş | Belirtilmemiş |
| gm_2911_militarybase (3848323646) | 2026-12 | 459 MB | Soğuk Savaş radar üssü | Düğüm ve navmesh var; yorumlarda düşük kare hızı ve bina içinde düğüm eksikliği | Belirtilmemiş |

Türkiye temalı güncel bir Military RP haritası bulunamadı.

## Sunucular ne kullanıyor
İncelenen 14 güncel koleksiyonda en sık görülenler 2017–2020 arası klasikler (rp_highland, rp_desert_strike, rp_Desert_Conflict, Afghan Border), çoğu zaman ayrı navmesh eklentisiyle, ya da sunucuya özel haritalar. 2025–2026'da güncellenen herkese açık haritaların gerçek sunucularda kullanımı az.

## Motor kısıtları
- Ağa bağlı varlık sınırı 8192; büyük RP haritaları için yayımlanmış sayım yok, ölçülmesi gerekir.
- Yapay zekâ düğüm sınırı Temmuz 2025'te 8192'ye çıkarıldı.
- Harita boyutu eksen başına 32768 birim. "Sonsuz harita" eklentileri motor NPC'leriyle büyük olasılıkla uyumsuz; kullanılmamalı.
- Büyük haritada navmesh üretimi saatler sürebilir ya da çökebilir.

## İlk üç
1. **mrp_ultimate_warfare:** Modern ortamda yapay zekâ düğümü beyan eden tek aday; araç yolları ve helikopter için yüksek gökyüzü var; kaynak dosyası alınabildiği için ulusal bir üs eklenebilir. Eksik: navmesh yok, üs isyancı temalı.
2. **rp_blackdesert:** Modern NATO çölü, hava alanı var, 2026'da güncellendi. Eksik: düğüm belirtilmemiş, düzenleme izne bağlı.
3. **Afghan Border:** Hastane, helikopter ve uçak pisti, üç kasaba, navmesh hazır. Eksik: 2019'dan beri güncellenmedi.

İzlenecek: **RP_Tabernas_Base**. En inandırıcı modern üs (revir, cephanelik, araç parkı) burada; ama üs dışında operasyon alanı zayıf.

## Karar vermeden önce her aday için yapılacak sınama
- Boş sunucuda varlık sayısı.
- Düğüm dosyası yükleniyor mu, kaç düğüm var.
- Navmesh üretimi ve süresi.
- `trigger_changelevel` ve ışınlanma var mı.
- Oynanabilir alanın ölçüsü; helikopterle tavan yüksekliği.
- 30+ NPC ile kare hızı ve yol bulma.
- Düzenleme yapılacaksa yazardan yazılı izin.
