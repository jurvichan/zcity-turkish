# Z-City Türkçe’ye katkı

Bir sorun bildirmek için [uygun şablonu seçin](https://github.com/jurvichan/zcity-turkish/issues/new/choose). Kod değişikliği için önce [AGENTS.md](AGENTS.md) dosyasını ve ilgili iş kaydını okuyun. Çalışmanız yalnızca size ayrılan dizinleri kapsasın. Başka bir alanda düzeltme gerekiyorsa ayrı bir kayıt açın.

## Değişikliği hazırlama

1. Güncel `main` dalından kısa ömürlü bir dal açın. Size bir çalışma dalı atanmışsa o dalı kullanın.
2. Her commit tek bir değişikliği kapsasın. Başlığı İngilizce emir kipinde yazın. Örneğin `Fix missing Turkish round hint`.
3. Mevcut dosyanın yazım biçimini, lisansını ve katkıcı bilgilerini koruyun. [AGENTS.md](AGENTS.md) içinde listelenen üçüncü taraf kodlarına ve `*_source.txt` dosyalarında adı geçen kaynaklara dokunmayın.
4. Kontrolleri çalıştırın. Dalı gönderin ve `main` hedefli bir PR açın. İlgili kaydı bağlayın, neyi neden değiştirdiğinizi ve oyun içinde neleri sınayamadığınızı yazın. Birleştirmeyi incelemeyi yapan sorumluya bırakın.

## GLua değişiklikleri

- `sv_` sunucuda, `cl_` istemcide, `sh_` iki tarafta çalışır. İstemciye gereken dosyaların `AddCSLuaFile` ile gönderildiğini kontrol edin.
- Sunucudaki her `net.Receive` çağrısında göndereni, veri türlerini, değer aralıklarını ve istek sıklığını doğrulayın.
- Oyun dengesini, ağ iletisi adlarını, dışarıdan çağrılan işlevleri ve kanca adlarını koruyun. Lua dosyalarında satır sonu LF olmalıdır.

## Çeviri ekleme

Her alanın aynı adlı iki dosyası vardır. Örneğin `core` alanında aşağıdaki iki kayıt birlikte değişir.

`lua/homigrad/lang/en/core.lua`

```lua
hg.Lang.Add("en", {
    ["core.damage_taken"] = "%s took %d damage.",
})
```

`lua/homigrad/lang/tr/core.lua`

```lua
hg.Lang.Add("tr", {
    ["core.damage_taken"] = "%s, %d hasar aldı.",
})
```

Metni gösterirken `hg.L("core.damage_taken", name, damage)` kullanın.

- Yalnızca kendi alanınızın dosyalarını düzenleyin. Anahtarın ilk kısmı dosya adıyla aynı olmalı. Örneğin `player-ui.lua` için `player-ui.health_label` kullanın.
- İngilizce metni aynen koruyun. Türkçe metni oyuncunun kullandığı dille yazın. Dosyaları BOM olmadan UTF-8 olarak kaydedin.
- `string.format` belirteçlerinin sırasını, türünü, genişliğini ve hassasiyetini koruyun. `%%` bir yüzde işareti gösterir ve bağımsız değişken tüketmez.
- Menü, HUD, sohbet, ipucu ve görünen adları çevirin. Komut, ConVar, sınıf, ağ iletisi ve kanca adları ile günlükleri ve kodun karşılaştırdığı sabitleri koruyun.
- Dil kitaplığından önce çalışabilen kodda `(hg and hg.L and hg.L("core.ready")) or "Ready"` biçiminde İngilizce yedek metin verin. Sunucudan istemciye mümkünse anahtar ve değerleri gönderin. Sunucu dilinde metin göndermek gerekiyorsa PR açıklamasında belirtin.

## Yerel kontroller

Depo kökünde [GLuaFixer 1.30.0](https://github.com/FPtje/GLuaFixer/releases/tag/1.30.0) ve Python 3 ile çalıştırın. İlk komutu değiştirdiğiniz her Lua dosyası için tekrarlayın.

```sh
glualint lint lua/autorun/loader.lua
python tools/check_lang.py
python -m unittest discover -s tools
git diff --check
```

[Lint](.github/workflows/lint.yml) her PR’da ve `main` dalına yapılan gönderimlerde çalışır. PR için ortak atadan, gönderim için önceki commit’ten bu yana değişen Lua dosyalarını tarar. Sözdizimi hataları kontrolü durdurur. Biçim uyarıları geçişi engellemez. Ayrı bir iş tüm İngilizce ve Türkçe dosya çiftlerini denetler. Dil dizini henüz yoksa sıfır çiftle başarılı olur.

Oyunda deneyebiliyorsanız hem sunucuyu hem istemciyi kontrol edin. İki dilde de metnin ekrana sığdığını ve değişkenlerin doğru yerde göründüğünü doğrulayın.

## Bakım sorumluları için ana depoyla eşitleme

[Upstream sync](.github/workflows/upstream-sync.yml) pazartesi günleri 04.17 UTC’de çalışır. Elle çalıştırmak için **Actions → Upstream sync → Run workflow** yolunu izleyin ve `main` dalını seçin.

- Depo sahibi **Settings → Actions → General → Workflow permissions** altında [Allow GitHub Actions to create and approve pull requests](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository#preventing-github-actions-from-creating-or-approving-pull-requests) seçeneğini açmalıdır. İş akışı yalnızca PR açar. Onay ve birleştirme inceleyiciye aittir.
- Otomatik `GITHUB_TOKEN` için iş akışında `contents: write` ve `pull-requests: write` tanımlıdır. Ek bir gizli anahtar gerekmez. Dal kuralları `sync/upstream-main` dalına yazmaya izin vermelidir.
- `uzelezz123/Z-City` deposunun `main` dalında yerel `main` geçmişinde bulunmayan commit varsa iş akışı `sync/upstream-main` dalını oluşturur veya ileri taşır. Açık PR varsa günceller. Yoksa `main` hedefli bir PR açar. Doğrudan `main` dalına yazmaz.
- Dal geçmişleri ayrışırsa gönderim durur. Zorla gönderim yapmayın. Çakışmaları, çevirileri ve CI sonuçlarını kontrol edin. Sonraki eşitlemelerde aynı commit’lerin yeniden önerilmemesi için **Create a merge commit** ile birleştirin.
