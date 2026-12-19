# Tura bağlı alt sistemler: kalıcı modda karma, AFK, başarım, XP, RTV

Bu sistemlerin görünümü (HUD/menü) yok; bu belge sunucu tarafındaki arayüzü anlatır.
Hepsi `zb_persistent 0` (varsayılan) iken eskisi gibi çalışır. Kalıcı mod kontrolü her yerde
`(zb and zb.IsPersistent and zb.IsPersistent())` ile yapılır.

## Convar'lar (sunucu, FCVAR_ARCHIVE; yalnızca `zb_persistent 1` iken etkili)

| Convar | Varsayılan | Anlamı |
|---|---|---|
| `zb_mrp_karma_save_interval` | `60` | Değişen karmanın kaç saniyede bir yazıldığı (10–3600). |
| `zb_mrp_karma_autoban` | `0` | `1`: eski otomatik karma ve takım hasarı banları çalışır. `0`: ban/atma yok; ServerLog satırı ve `ZB_MRP_KarmaThreshold` kancası. |
| `zb_mrp_harm_forget` | `600` | İki oyuncu arasındaki hasar kaydının kaç saniye sonra unutulduğu (30–86400). |
| `zb_mrp_afk_spectate` | `0` | Kaç saniye AFK kalınca izleyicilere atılır; `0` = asla. |
| `zb_mrp_afk_kick` | `0` | Kaç saniye AFK kalınca atılır; `0` = asla. |
| `zb_mrp_achievements_save_interval` | `60` | Değişen başarımların kaç saniyede bir yazıldığı (10–3600). |

## Kanca: `ZB_MRP_KarmaThreshold(ply, karma, reason)` (sunucu)

Otomatik ban kapalıyken (`zb_persistent 1`, `zb_mrp_karma_autoban 0`) banın yerine çalışır.
Aynı anda `ServerLog` ile `[MRP] Karma threshold (...)` satırı yazılır.

| Alan | Tip | Anlamı |
|---|---|---|
| `ply` | Player | İlgili oyuncu (geçerli). |
| `karma` | number | O anki karma (`-60`..`zb.MaxKarma`). |
| `reason` | string | `"karma_low"`: karma 0 ya da altına indi (her düşüşte bir kez). `"join_negative"`: kayıtlı karması eksiyle bağlandı. `"team_damage"`: modun `GuiltCheck`'i takım hasarı banı istedi ve suçluluk 100'e ulaştı (doğuşa kadar bir kez). |

Dönüş değeri kullanılmaz. Yetkili bildirimi (sohbet, panel) ileride bu kancaya bağlanacak.

## Kayıt davranışı

- Karma: oyuncunun satırı okunmadan yazılmaz (`guilt_SetValue` `false` döner). Kalıcı modda kayıtlı değerden farklıysa aralıkla, ayrıca bağlantı kesilince ve `ShutDown`'da yazılır.
- Hasar tabloları (`zb.HarmDone`, `zb.HarmDoneKarma`, `zb.HarmDoneDetailed`, `zb.HarmAttacked`, `zb.GuiltTable`): kalıcı modda 30 sn'de bir süpürülür. Oyuncu yeniden doğunca (yerden kalkma hariç) aldığı hasar sıfırlanır; tur modlarında bu her tur başında oluyordu.
- Başarımlar: `hg.achievements.Dirty[steamID64]` değişeni işaretler; kalıcı modda aralıkla ve `ShutDown`'da yazılır.
- XP/istatistik: her değişiklik anında yazılıyor; değişiklik gerekmedi. Tur sonu XP ödemeleri kalıcı modda gelmez (ilerleme sonraki aşamada).
- RTV: `!rtv` yerelleştirilmiş ret mesajı (`milrp.rtv_disabled`) verir; `zb.StartRTV(time, bForce)` yalnızca `bForce` ile başlar (`!forcertv` yetkili komutu).
