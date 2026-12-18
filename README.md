# Z-City Türkçe

[Kurulum](#kurulum) · [Dil seçimi](#dil-seçimi) · [Katkı rehberi](CONTRIBUTING.md) · [English summary](#english-summary)

Z-City, Garry’s Mod’da karakterlerin nasıl hasar aldığını ve nasıl kontrol edildiğini değiştiren bir eklentidir. Kendi silah altyapısını ve tur tabanlı **ZCity** oyun modunu içerir.

Bu depo, [uzelezz123/Z-City](https://github.com/uzelezz123/Z-City) projesinin Türkçe çatalıdır. Hedefimiz tüm oyuncu metinlerini Türkçeye çevirmek, oyunun kararlılığını, performansını ve güvenliğini iyileştirmek. Çeviriler aşamalı olarak ekleniyor.

## Kurulum

### Gerekli içerikler

Bu depoda oyun kodu bulunur. Model, ses ve doku paketlerini ayrıca kurun. [Özgün Z-City Workshop sayfası](https://steamcommunity.com/sharedfiles/filedetails/?id=3657285193) şu dört bağımlılığı listeler.

| Paket | İşlev |
| --- | --- |
| [Z-City Content](https://steamcommunity.com/sharedfiles/filedetails/?id=3657294321) | Ana içerik paketi |
| [Zcity appearance content](https://steamcommunity.com/sharedfiles/filedetails/?id=3257937532) | Karakter görünümleri |
| [ULib](https://steamcommunity.com/sharedfiles/filedetails/?id=557962238) | ULX kitaplığı |
| [ULX](https://steamcommunity.com/sharedfiles/filedetails/?id=557962280) | Sunucu yönetimi |

**Aynı anda tek bir Z-City kopyası kullanın.** Türkçe sürümü kurarken özgün Workshop eklentisini devre dışı bırakın. Yukarıdaki bağımlılıklar etkin kalsın.

### Sunucu yöneticileri

1. Sunucuyu durdurun. Sunucunun `garrysmod/addons` dizininde şu komutu çalıştırın.

   ```sh
   git clone https://github.com/jurvichan/zcity-turkish.git zcity-turkish
   ```

   ZIP kullanıyorsanız dizini açtıktan sonra `addons/zcity-turkish/lua/autorun/loader.lua` ve `addons/zcity-turkish/gamemodes/zcity/zcity.txt` yollarını kontrol edin.

2. Dört bağımlılığı ve kullanacağınız haritayı bir [sunucu Workshop koleksiyonuna](https://wiki.facepunch.com/gmod/Workshop_for_Dedicated_Servers) ekleyin. Aşağıdaki başlangıç parametrelerinde `KOLEKSIYON_ID` ve `HARITA_ADI` değerlerini değiştirin. Harita adını `.bsp` uzantısı olmadan yazın.

   ```text
   +host_workshop_collection KOLEKSIYON_ID +gamemode zcity +map HARITA_ADI
   ```

3. Ses efektleri için [8bit](https://github.com/uzelezz123/8bit_zcity) kullanacaksanız depodaki `lua/bin` dizininden sunucunuzun işletim sistemine ve mimarisine uygun `gmsv_eightbit_*.dll` dosyasını sunucunun `garrysmod/lua/bin` dizinine kopyalayın.
4. Sunucuyu başlatın. Konsolda `Loaded zcity` satırını arayın. Bir istemciyle bağlanıp ZCity oyun modunun açıldığını ve modellerin göründüğünü kontrol edin.

[Otomatik içerik indirme](lua/autorun/loader.lua) varsayılan olarak açıktır (`hg_loadcontent 1`). Değişikliğin etkili olması için sunucuyu yeniden başlatın. [resource.AddWorkshop](https://wiki.facepunch.com/gmod/resource.AddWorkshop) paketi istemciye indirir. Sunucuya kurulum için yukarıdaki koleksiyonu kullanın.

> **Eksik model veya doku görüyorsanız** yukarıdaki paketleri kontrol edin. Yükleyici, ana içerik için Workshop listesindeki `3657294321` yerine `3657897364` kimliğini istiyor. Fark [#12](https://github.com/jurvichan/zcity-turkish/issues/12) üzerinden izleniyor.

### Oyuncular

- **Bir sunucuya katılmak için** Garry’s Mod’da sunucuya bağlanın ve içerik indirmelerinin bitmesini bekleyin. Otomatik indirme kapalıysa gerekli paketlere ve sunucunun haritasına Workshop üzerinden abone olun.
- **Yerel oyun için** dört bağımlılığa ve uyumlu bir haritaya abone olun. Sunucu kurulumunun ilk adımını bilgisayarınızdaki `GarrysMod/garrysmod/addons` dizininde uygulayın. Oyunu yeniden başlatın, ana menüden **ZCity** modunu seçin ve haritayı açın.
- [Steam Rich Presence](https://github.com/YuRaNnNzZZ/gmcl_steamrichpresencer/releases/tag/2023.07.20) ve [Discord Rich Presence](https://github.com/fluffy-servers/gmod-discord-rpc/releases/tag/1.2.1) isteğe bağlı istemci modülleridir.

## Dil seçimi

[Dil altyapısı çalışması](https://github.com/jurvichan/zcity-turkish/issues/1) kapsamında sunucu varsayılanı Türkçe (`tr`) olarak planlandı. Dil seçeneğini içeren sürümlerde ayarlardan Türkçe (`tr`), İngilizce (`en`) veya sunucunun dilini izleyen `auto` seçeneğini kullanın. Bu seçenek henüz menünüzde yoksa kurduğunuz sürümü kontrol edin. Bir çeviri eksikse önce İngilizce metin, o da yoksa çeviri anahtarı gösterilir.

[Hata veya çeviri sorunu bildirin](https://github.com/jurvichan/zcity-turkish/issues/new/choose) · [Katkıda bulunun](CONTRIBUTING.md)

## Emeği geçenler ve lisans

Özgün oyun modu ve eklenti [uzelezz123 ve Z-City katkıcılarına](https://github.com/uzelezz123/Z-City/graphs/contributors) aittir. [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3657285193) ekibine (useless, salatis, MrPointlezz, Deka, Mannytko ve Zac90), topluluğa, etkinlik düzenleyenlere, yöneticilere ve erken erişim oyuncularına teşekkürler.

- Özgün projenin teşekkür listesinde VFire, Glide, Glide Helicopters, wOS, Real Sonar, SurgeryHead ve SentryTurbo yer alır. Afişler hillaro, anapa, maestro, pekma ve huxzo tarafından hazırlandı.
- Modüller için uzelezz123 (8bit), YuRaNnNzZZ (Steam Rich Presence) ve fluffy-servers (Discord Rich Presence) ekiplerine teşekkürler.

Bu çatal, [özgün Z-City](https://github.com/uzelezz123/Z-City) gibi [GNU Affero Genel Kamu Lisansı sürüm 3 (AGPL-3.0)](LICENSE) kapsamında dağıtılır.

<details>
<summary>Özgün projenin sürüm bilgisi ve destek bağlantıları</summary>

Yükleyicideki sürüm `1.4.2`. Özgün projenin `A.B.cc` düzeninde A büyük güncellemeleri, B yeni mekanikleri ve oynanış değişikliklerini, cc düzeltmeleri ve küçük iyileştirmeleri belirtir.

Özgün geliştiricilere [YooMoney](https://yoomoney.ru/fundraise/17GFEQH326Q.250101) veya [Boosty](https://boosty.to/sadsalat/donate) üzerinden destek olabilirsiniz.

| Para birimi | Özgün projenin adresi |
| --- | --- |
| USDT (TRC20) | `TYgpaZgHQr6qEgemhHzVvV7AQESiyhHpZD` |
| BTC | `bc1qa8pk9ag6xa5yav2mvlxkra8xk25lg3htgfqh5w` |
| ETH (ERC20) | `0x72AdCCcCEB4E323C64bCF0955A779DD9298E9483` |

</details>

## English summary

Z-City is a Garry’s Mod addon and gamemode with custom character damage, controls and weapons. This [AGPL-3.0](LICENSE) fork of [uzelezz123/Z-City](https://github.com/uzelezz123/Z-City) aims to provide full Turkish localization and improve stability, performance and security.

For local play or hosting, clone this repository into `garrysmod/addons/zcity-turkish`, install the [Workshop dependencies](#gerekli-içerikler) and a compatible map, and select `zcity`. Disable the original Workshop code addon to avoid duplicate scripts. The Turkish translation is a work in progress.
