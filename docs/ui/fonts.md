# Z-City yazı tipleri

Bu envanter `3107bdd` tabanı ile ui-fonts değişikliklerini kapsar. 130 farklı ad için 135 kayıt var. 58 kayıtta `extended = true` kullanılıyor. Kalan 77 kayıtta seçenek kapalı veya belirtilmemiş. Aynı adı farklı dosyalar tanımladığında her kaydı ayrı gösterdik. Özellikle `ZB_ScrappersMedium` için iki tanımın ayarları farklı.

**Kontrol** — Sohbette, telsizde, bildirimlerde ve açık menülerde `ğ ü ş ı ö ç İ Ğ Ü Ş Ö Ç` karakterlerini deneyin. `extended` açık olsa bile seçilen fontun karakterleri içermesi gerekir. `Ari-W9500`, `Who asks Satan` ve kullanıcı tarafından seçilen fontların gliflerini oyun içinde doğrulayın. `fontello` simgeler içindir.

Boyut sütununda `size`, `zchat_fontsize` değerini (varsayılan 7), `h` ekran yüksekliğini gösterir. `hg_font` ve `zchat_font` varsayılan olarak Bahnschrift kullanır. Sahip sütununda kaynak dizin yer alır. Glide, StyledTheme ve wOS üçüncü taraf kodudur.

## Adı belli kayıtlar

| Ad | Dosya ve satır | Yazı tipi | Boyut | extended | Sahip dizin |
| --- | --- | --- | --- | --- | --- |
| `ZB_InterfaceSmall` | `gamemodes/zcity/gamemode/cl_init.lua:332` | hg_font | `ScreenScale(6)` | no | `gamemodes/zcity/gamemode/` |
| `ZB_InterfaceMedium` | `gamemodes/zcity/gamemode/cl_init.lua:339` | hg_font | `ScreenScale(10)` | no | `gamemodes/zcity/gamemode/` |
| `ZB_ScrappersMedium` | `gamemodes/zcity/gamemode/cl_init.lua:346` | hg_font | `ScreenScale(10)` | no | `gamemodes/zcity/gamemode/` |
| `ZB_InterfaceMediumLarge` | `gamemodes/zcity/gamemode/cl_init.lua:353` | hg_font | `35` | no | `gamemodes/zcity/gamemode/` |
| `ZB_InterfaceLarge` | `gamemodes/zcity/gamemode/cl_init.lua:360` | hg_font | `ScreenScale(20)` | no | `gamemodes/zcity/gamemode/` |
| `ZB_InterfaceHumongous` | `gamemodes/zcity/gamemode/cl_init.lua:367` | hg_font | `200` | no | `gamemodes/zcity/gamemode/` |
| `ZB_QM_Title` | `gamemodes/zcity/gamemode/libraries/cl_modeselect_menu.lua:34` | Bahnschrift | `26` | no | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_QM_Category` | `gamemodes/zcity/gamemode/libraries/cl_modeselect_menu.lua:35` | Bahnschrift | `21` | no | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_QM_Item` | `gamemodes/zcity/gamemode/libraries/cl_modeselect_menu.lua:36` | Bahnschrift | `19` | no | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_QM_Small` | `gamemodes/zcity/gamemode/libraries/cl_modeselect_menu.lua:37` | Bahnschrift | `14` | no | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_QM_Btn` | `gamemodes/zcity/gamemode/libraries/cl_modeselect_menu.lua:38` | Bahnschrift | `16` | no | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_ScrappersSmall` | `gamemodes/zcity/gamemode/libraries/cl_scrappersfonts.lua:1` | Bahnschrift | `ScreenScale(4)` | yes | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_ScrappersMedium` | `gamemodes/zcity/gamemode/libraries/cl_scrappersfonts.lua:9` | Bahnschrift | `ScreenScale(10)` | yes | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_ScrappersMediumLarge` | `gamemodes/zcity/gamemode/libraries/cl_scrappersfonts.lua:17` | Bahnschrift | `ScreenScale(20)` | yes | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_ScrappersLarge` | `gamemodes/zcity/gamemode/libraries/cl_scrappersfonts.lua:25` | Bahnschrift | `ScreenScale(30)` | yes | `gamemodes/zcity/gamemode/libraries/` |
| `ZB_ScrappersHumongous` | `gamemodes/zcity/gamemode/libraries/cl_scrappersfonts.lua:33` | Bahnschrift | `255` | yes | `gamemodes/zcity/gamemode/libraries/` |
| `CRI_Huge` | `gamemodes/zcity/gamemode/modes/criresp/cl_criresp.lua:8` | Ethnocentric | `ScreenScale(30)` | no | `gamemodes/zcity/gamemode/modes/criresp/` |
| `CRI_Title` | `gamemodes/zcity/gamemode/modes/criresp/cl_criresp.lua:9` | Ethnocentric | `ScreenScale(20)` | no | `gamemodes/zcity/gamemode/modes/criresp/` |
| `CRI_MenuItem` | `gamemodes/zcity/gamemode/modes/criresp/cl_criresp.lua:10` | Ethnocentric | `ScreenScale(16)` | no | `gamemodes/zcity/gamemode/modes/criresp/` |
| `CRI_Btn` | `gamemodes/zcity/gamemode/modes/criresp/cl_criresp.lua:11` | Ethnocentric | `ScreenScale(10)` | no | `gamemodes/zcity/gamemode/modes/criresp/` |
| `CRI_Med` | `gamemodes/zcity/gamemode/modes/criresp/cl_criresp.lua:12` | Ethnocentric | `ScreenScale(8)` | no | `gamemodes/zcity/gamemode/modes/criresp/` |
| `CRI_Small` | `gamemodes/zcity/gamemode/modes/criresp/cl_criresp.lua:13` | Ethnocentric | `ScreenScale(6)` | no | `gamemodes/zcity/gamemode/modes/criresp/` |
| `CRI_Tiny` | `gamemodes/zcity/gamemode/modes/criresp/cl_criresp.lua:14` | Ethnocentric | `ScreenScale(4.5)` | no | `gamemodes/zcity/gamemode/modes/criresp/` |
| `Defense_Title` | `gamemodes/zcity/gamemode/modes/defense/cl_defense.lua:409` | Roboto | `32` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_Subtitle` | `gamemodes/zcity/gamemode/modes/defense/cl_defense.lua:417` | Roboto | `22` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_Button` | `gamemodes/zcity/gamemode/modes/defense/cl_defense.lua:424` | Roboto | `24` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_Description` | `gamemodes/zcity/gamemode/modes/defense/cl_defense.lua:431` | Roboto | `18` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_SmallText` | `gamemodes/zcity/gamemode/modes/defense/cl_defense.lua:438` | Roboto | `16` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_Stats` | `gamemodes/zcity/gamemode/modes/defense/cl_defense.lua:445` | Roboto | `16` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_Timer` | `gamemodes/zcity/gamemode/modes/defense/cl_defense.lua:452` | Roboto | `26` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_AdminTitle` | `gamemodes/zcity/gamemode/modes/defense/cl_defense_admin.lua:23` | Roboto | `24` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_AdminText` | `gamemodes/zcity/gamemode/modes/defense/cl_defense_admin.lua:31` | Roboto | `18` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `Defense_AdminInfo` | `gamemodes/zcity/gamemode/modes/defense/cl_defense_admin.lua:38` | Roboto | `16` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `CommanderTitle` | `gamemodes/zcity/gamemode/modes/defense/cl_defense_commander.lua:160` | Roboto | `24` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `CommanderCategory` | `gamemodes/zcity/gamemode/modes/defense/cl_defense_commander.lua:168` | Roboto | `20` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `CommanderText` | `gamemodes/zcity/gamemode/modes/defense/cl_defense_commander.lua:175` | Roboto | `18` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `CommanderSmall` | `gamemodes/zcity/gamemode/modes/defense/cl_defense_commander.lua:182` | Roboto | `16` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `CommanderHintText` | `gamemodes/zcity/gamemode/modes/defense/cl_defense_commander.lua:190` | Roboto | `19` | no | `gamemodes/zcity/gamemode/modes/defense/` |
| `timer_Font2` | `gamemodes/zcity/gamemode/modes/gwars/cl_gwars.lua:67` | Bahnschrift | `ScreenScale(12)` | yes | `gamemodes/zcity/gamemode/modes/gwars/` |
| `ZB_TraitorSelectionFont` | `gamemodes/zcity/gamemode/modes/homicide/cl_derma_new.lua:35` | Bahnschrift | `ScreenScale(6)` | yes | `gamemodes/zcity/gamemode/modes/homicide/` |
| `ZB_HomicideSmall` | `gamemodes/zcity/gamemode/modes/homicide/cl_homicide.lua:111` | hg_font | `ScreenScale(15)` | no | `gamemodes/zcity/gamemode/modes/homicide/` |
| `ZB_HomicideMedium` | `gamemodes/zcity/gamemode/modes/homicide/cl_homicide.lua:118` | hg_font | `ScreenScale(15)` | no | `gamemodes/zcity/gamemode/modes/homicide/` |
| `ZB_HomicideMediumLarge` | `gamemodes/zcity/gamemode/modes/homicide/cl_homicide.lua:125` | hg_font | `ScreenScale(25)` | no | `gamemodes/zcity/gamemode/modes/homicide/` |
| `ZB_HomicideLarge` | `gamemodes/zcity/gamemode/modes/homicide/cl_homicide.lua:132` | hg_font | `ScreenScale(30)` | no | `gamemodes/zcity/gamemode/modes/homicide/` |
| `ZB_HomicideHumongous` | `gamemodes/zcity/gamemode/modes/homicide/cl_homicide.lua:139` | hg_font | `255` | no | `gamemodes/zcity/gamemode/modes/homicide/` |
| `TraitorPanelTitle` | `gamemodes/zcity/gamemode/modes/homicide/cl_hud.lua:157` | coolvetica | `22` | no | `gamemodes/zcity/gamemode/modes/homicide/` |
| `TraitorPanelText` | `gamemodes/zcity/gamemode/modes/homicide/cl_hud.lua:164` | coolvetica | `19` | no | `gamemodes/zcity/gamemode/modes/homicide/` |
| `TraitorPanelWords` | `gamemodes/zcity/gamemode/modes/homicide/cl_hud.lua:171` | coolvetica | `24` | no | `gamemodes/zcity/gamemode/modes/homicide/` |
| `ZB_PathowogenDialogue` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_dialogue.lua:9` | Bahnschrift | `ScreenScale(6)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_PathowogenDialogueTitle` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_dialogue.lua:18` | Bahnschrift | `ScreenScale(10)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_PathowogenDialogue` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_dialoguefur.lua:9` | Bahnschrift | `ScreenScale(6)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_PathowogenDialogueTitle` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_dialoguefur.lua:18` | Bahnschrift | `ScreenScale(10)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_PathowogenDialogue` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_dialoguetraitor.lua:9` | Bahnschrift | `ScreenScale(6)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_PathowogenDialogueTitle` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_dialoguetraitor.lua:18` | Bahnschrift | `ScreenScale(10)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_UWUEnd1` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_roundend.lua:7` | Ari-W9500 | `ScreenScale(10)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_UWUEnd2` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_roundend.lua:15` | Bahnschrift | `ScreenScale(10)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_UWUEnd3` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_roundend.lua:23` | Ari-W9500 | `ScreenScale(20)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_UWUEnd4` | `gamemodes/zcity/gamemode/modes/pathowogen/derma/cl_roundend.lua:31` | Bahnschrift | `ScreenScale(50)` | yes | `gamemodes/zcity/gamemode/modes/pathowogen/derma/` |
| `ZB_TDM_MENU` | `gamemodes/zcity/gamemode/modes/tdm/cl_tdm.lua:250` | Bahnschrift | `ScreenScale(12)` | yes | `gamemodes/zcity/gamemode/modes/tdm/` |
| `ZB_TDM_DESC` | `gamemodes/zcity/gamemode/modes/tdm/cl_tdm.lua:257` | Bahnschrift | `ScreenScale(7)` | yes | `gamemodes/zcity/gamemode/modes/tdm/` |
| `ZB_TDM_CATEGORY` | `gamemodes/zcity/gamemode/modes/tdm/cl_tdm.lua:265` | Bahnschrift | `ScreenScale(6)` | yes | `gamemodes/zcity/gamemode/modes/tdm/` |
| `ZB_TDM_DESCSMALL` | `gamemodes/zcity/gamemode/modes/tdm/cl_tdm.lua:273` | Bahnschrift | `ScreenScale(5)` | yes | `gamemodes/zcity/gamemode/modes/tdm/` |
| `GlideSelectedWeapon` | `lua/autorun/sh_glide.lua:340` | Roboto | `floor(ScrH() * 0.018)` | yes | `lua/autorun/` |
| `GlideNotification` | `lua/autorun/sh_glide.lua:345` | Roboto | `floor(ScrH() * 0.022)` | yes | `lua/autorun/` |
| `GlideHUD` | `lua/autorun/sh_glide.lua:350` | Roboto | `floor(ScrH() * 0.022)` | yes | `lua/autorun/` |
| `timer_Font` | `lua/homigrad/admintools/sh_init.lua:34` | Bahnschrift | `68` | yes | `lua/homigrad/admintools/` |
| `timer_Font1` | `lua/homigrad/admintools/sh_init.lua:43` | Bahnschrift | `72/3` | yes | `lua/homigrad/admintools/` |
| `BODYCAMFONT` | `lua/homigrad/cl_camera.lua:254` | Bahnschrift | `ScreenScale(16)` | no | `lua/homigrad/` |
| `HomigradFont` | `lua/homigrad/cl_hud.lua:89` | hg_font | `ScreenScale(10)` | no | `lua/homigrad/` |
| `ScoreboardPlayer` | `lua/homigrad/cl_hud.lua:96` | hg_font | `ScreenScale(7)` | no | `lua/homigrad/` |
| `HomigradFontBig` | `lua/homigrad/cl_hud.lua:103` | hg_font | `ScreenScale(12)` | no | `lua/homigrad/` |
| `HomigradFontMedium` | `lua/homigrad/cl_hud.lua:111` | hg_font | `ScreenScale(8)` | no | `lua/homigrad/` |
| `HomigradFontLarge` | `lua/homigrad/cl_hud.lua:118` | hg_font | `ScreenScale(15)` | no | `lua/homigrad/` |
| `HomigradFontGigantoNormous` | `lua/homigrad/cl_hud.lua:125` | hg_font | `ScreenScale(25)` | no | `lua/homigrad/` |
| `HomigradFontSmall` | `lua/homigrad/cl_hud.lua:133` | hg_font | `17` | no | `lua/homigrad/` |
| `HomigradFontVSmall` | `lua/homigrad/cl_hud.lua:140` | hg_font | `12` | no | `lua/homigrad/` |
| `HG_font` | `lua/homigrad/cl_hud.lua:587` | Arial | `50` | no | `lua/homigrad/` |
| `DefaultFixedDropShadowBig` | `lua/homigrad/organism/tier_1/cl_statistics.lua:611` | DefaultFixedDropShadow | `ScreenScale(12)` | yes | `lua/homigrad/organism/tier_1/` |
| `ZB_ProotOSLarge` | `lua/homigrad/pathowogen/derma/cl_loading.lua:8` | Ari-W9500 | `ScreenScale(500)` | yes | `lua/homigrad/pathowogen/derma/` |
| `ZB_ProotOSMedium` | `lua/homigrad/pathowogen/derma/cl_loading.lua:15` | Ari-W9500 | `ScreenScale(10)` | yes | `lua/homigrad/pathowogen/derma/` |
| `ZB_ProotOSSmall` | `lua/homigrad/pathowogen/derma/cl_loading.lua:22` | Ari-W9500 | `ScreenScale(5)` | yes | `lua/homigrad/pathowogen/derma/` |
| `ZB_ProotOSAssimilation` | `lua/homigrad/pathowogen/derma/cl_loading.lua:29` | Blue Screen Personal Use | `ScreenScale(20)` | yes | `lua/homigrad/pathowogen/derma/` |
| `ZB_ProotOSMatrix` | `lua/homigrad/pathowogen/derma/cl_loading.lua:37` | Ari-W9500 | `ScreenScale(10)` | yes | `lua/homigrad/pathowogen/derma/` |
| `ZB_ProotOSMatrix2` | `lua/homigrad/pathowogen/derma/cl_loading.lua:44` | Ari-W9500 | `ScreenScale(5)` | yes | `lua/homigrad/pathowogen/derma/` |
| `ZB_ProotOSHUD` | `lua/homigrad/pathowogen/sh_uwu.lua:39` | Ari-W9500 | `ScreenScale(25)` | yes | `lua/homigrad/pathowogen/` |
| `ZB_ProotLarge` | `lua/homigrad/playerclass/classes/furry/sh_furry.lua:230` | Bahnschrift | `ScreenScale(8)` | yes | `lua/homigrad/playerclass/classes/furry/` |
| `ZB_ProotLarge2` | `lua/homigrad/playerclass/classes/furry/sh_furry.lua:238` | Bahnschrift | `ScreenScale(8)` | yes | `lua/homigrad/playerclass/classes/furry/` |
| `CMBFontDefault` | `lua/homigrad/playerclass/classes/sh_combine.lua:437` | Roboto Light | `ScreenScale(24)` | yes | `lua/homigrad/playerclass/classes/` |
| `CMBFontSmall` | `lua/homigrad/playerclass/classes/sh_combine.lua:446` | Roboto Light | `ScreenScale(7.5)` | yes | `lua/homigrad/playerclass/classes/` |
| `CMBFontSmallBG` | `lua/homigrad/playerclass/classes/sh_combine.lua:455` | Roboto Light | `ScreenScale(7.5)` | yes | `lua/homigrad/playerclass/classes/` |
| `CMBFontDefaultBG` | `lua/homigrad/playerclass/classes/sh_combine.lua:465` | Roboto Light | `ScreenScale(24.5)` | yes | `lua/homigrad/playerclass/classes/` |
| `HEVFontDefault` | `lua/homigrad/playerclass/classes/sh_gordon.lua:359` | Bahnschrift | `ScreenScale(24)` | yes | `lua/homigrad/playerclass/classes/` |
| `HEVFontSmall` | `lua/homigrad/playerclass/classes/sh_gordon.lua:369` | Bahnschrift | `ScreenScale(7.5)` | yes | `lua/homigrad/playerclass/classes/` |
| `HEVFontSmallBG` | `lua/homigrad/playerclass/classes/sh_gordon.lua:379` | Bahnschrift | `ScreenScale(7.5)` | yes | `lua/homigrad/playerclass/classes/` |
| `HEVFontDefaultBG` | `lua/homigrad/playerclass/classes/sh_gordon.lua:389` | Bahnschrift | `ScreenScale(24.5)` | yes | `lua/homigrad/playerclass/classes/` |
| `ZB_PMS_Title` | `lua/homigrad/playermodel_selector/cl_init.lua:24` | Bahnschrift | `26` | no | `lua/homigrad/playermodel_selector/` |
| `ZB_PMS_Category` | `lua/homigrad/playermodel_selector/cl_init.lua:24` | Bahnschrift | `21` | no | `lua/homigrad/playermodel_selector/` |
| `ZB_PMS_Item` | `lua/homigrad/playermodel_selector/cl_init.lua:24` | Bahnschrift | `19` | no | `lua/homigrad/playermodel_selector/` |
| `ZB_PMS_Small` | `lua/homigrad/playermodel_selector/cl_init.lua:24` | Bahnschrift | `14` | no | `lua/homigrad/playermodel_selector/` |
| `ZB_PMS_Btn` | `lua/homigrad/playermodel_selector/cl_init.lua:24` | Bahnschrift | `16` | no | `lua/homigrad/playermodel_selector/` |
| `BerserkFont` | `lua/homigrad/sh_notification.lua:87` | Who asks Satan | `ScreenScale(25)` | yes | `lua/homigrad/` |
| `HuyFont` | `lua/homigrad/sh_notification.lua:95` | BudgetLabel | `ScreenScale(9)` | yes | `lua/homigrad/` |
| `SmallHuyFont` | `lua/homigrad/sh_notification.lua:108` | BudgetLabel | `ScreenScale(7)` | yes | `lua/homigrad/` |
| `zChatFont` | `lua/homigrad/zchat/sh_chat.lua:122` | zchat_font | `ScreenScale(size)` | yes | `lua/homigrad/zchat/` |
| `zChatFontSmall` | `lua/homigrad/zchat/sh_chat.lua:130` | zchat_font | `ScreenScale(4)` | yes | `lua/homigrad/zchat/` |
| `ZB_ProotOSChat` | `lua/homigrad/zchat/sh_chat.lua:138` | Ari-W9500 | `ScreenScale(size)` | yes | `lua/homigrad/zchat/` |
| `BerserkChatFont` | `lua/homigrad/zchat/sh_chat.lua:146` | Who asks Satan | `ScreenScale(size + 3)` | yes | `lua/homigrad/zchat/` |
| `StyledTheme_Small` | `lua/includes/modules/styled_theme.lua:82` | Roboto | `floor(ScrH() * 0.018)` | yes | `lua/includes/modules/` |
| `StyledTheme_Tiny` | `lua/includes/modules/styled_theme.lua:86` | Roboto | `floor(ScrH() * 0.013)` | yes | `lua/includes/modules/` |
| `ZCity_VerySuperTiny` | `lua/initpost/cl_derma_skin.lua:33` | hg_font | `ScreenScale(5)` | no | `lua/initpost/` |
| `ZCity_SuperTiny` | `lua/initpost/cl_derma_skin.lua:39` | hg_font | `ScreenScale(6)` | no | `lua/initpost/` |
| `ZCity_Fixed_SuperTiny` | `lua/initpost/cl_derma_skin.lua:45` | hg_font | `18` | no | `lua/initpost/` |
| `ZCity_Tiny` | `lua/initpost/cl_derma_skin.lua:51` | hg_font | `ScreenScale(8)` | no | `lua/initpost/` |
| `ZCity_Fixed_Tiny` | `lua/initpost/cl_derma_skin.lua:57` | hg_font | `25` | no | `lua/initpost/` |
| `ZCity_Small` | `lua/initpost/cl_derma_skin.lua:63` | hg_font | `ScreenScale(15)` | no | `lua/initpost/` |
| `ZCity_Medium` | `lua/initpost/cl_derma_skin.lua:69` | hg_font | `ScreenScale(25)` | no | `lua/initpost/` |
| `ZCity_Fixed_Medium` | `lua/initpost/cl_derma_skin.lua:75` | hg_font | `55` | no | `lua/initpost/` |
| `ZCity_Big` | `lua/initpost/cl_derma_skin.lua:81` | hg_font | `ScreenScale(35)` | no | `lua/initpost/` |
| `ZCity_Fixed_Big` | `lua/initpost/cl_derma_skin.lua:87` | hg_font | `300` | no | `lua/initpost/` |
| `ZCity_Fixed_Medium_Light` | `lua/initpost/cl_derma_skin.lua:93` | hg_font | `25` | no | `lua/initpost/` |
| `ZCity_Fixed_Medium_Light_Blur` | `lua/initpost/cl_derma_skin.lua:99` | hg_font | `25` | no | `lua/initpost/` |
| `ZCity_Fixed_Icons_Small` | `lua/initpost/cl_derma_skin.lua:106` | fontello | `22` | no | `lua/initpost/` |
| `ZCity_setiings_tiny` | `lua/initpost/menu-n-derma/derma/cl_menu_options.lua:31` | hg_font | `ScreenScale(7)` | no | `lua/initpost/menu-n-derma/derma/` |
| `ZCity_setiings_fine` | `lua/initpost/menu-n-derma/derma/cl_menu_options.lua:37` | hg_font | `ScreenScale(10)` | no | `lua/initpost/menu-n-derma/derma/` |
| `ZCity_setiings_category` | `lua/initpost/menu-n-derma/derma/cl_menu_options.lua:43` | hg_font | `ScreenScale(15)` | no | `lua/initpost/menu-n-derma/derma/` |
| `ZC_MM_Title` | `lua/initpost/menu-n-derma/derma/cl_menu_panel.lua:102` | Bahnschrift | `ScreenScale(40)` | no | `lua/initpost/menu-n-derma/derma/` |
| `AttachFONT` | `lua/weapons/homigrad_base/sh_attachment.lua:690` | Bahnschrift | `ScreenScale(5)` | yes | `lua/weapons/homigrad_base/` |
| `AmmoFont` | `lua/weapons/homigrad_base/shared.lua:821` | Bahnschrift | `ScreenScale(16)` | yes | `lua/weapons/homigrad_base/` |
| `DescFont` | `lua/weapons/homigrad_base/shared.lua:829` | Bahnschrift | `ScreenScale(8)` | yes | `lua/weapons/homigrad_base/` |
| `Walkie-Talkie_Fixed-Font` | `lua/weapons/weapon_walkie_talkie.lua:201` | Ari-W9500 | `64` | yes | `lua/weapons/` |
| `Walkie-Talkie_Fixed-SmallFont` | `lua/weapons/weapon_walkie_talkie.lua:209` | Ari-W9500 | `50` | yes | `lua/weapons/` |
| `wOS.DynaBase.TitleFont` | `lua/wos/dynabase/core/cl_config_menu.lua:15` | Roboto Cn | `24*(h/1200)` | no | `lua/wos/dynabase/core/` |
| `wOS.DynaBase.QuestionFont` | `lua/wos/dynabase/core/cl_config_menu.lua:33` | Roboto Cn | `108*(h/1200)` | no | `lua/wos/dynabase/core/` |
| `wOS.DynaBase.DescFont` | `lua/wos/dynabase/core/cl_config_menu.lua:51` | Roboto Cn | `18*(h/1200)` | no | `lua/wos/dynabase/core/` |
| `wOS.DynaBase.URLFont` | `lua/wos/dynabase/core/cl_config_menu.lua:69` | Roboto Cn | `12*(h/1200)` | no | `lua/wos/dynabase/core/` |

## Çalışma anında üretilen adlar

StyledTheme kayıtları yukarıda çağrıldıkları satırda gösterilir. `lua/includes/modules/styled_theme.lua:76` genişletilmiş karakterleri açar ve aynı dosyanın 93. satırı çözünürlük değiştiğinde kayıtları oluşturur.

`lua/homigrad/sh_!pointshandystuff.lua:23` gelen font ayarlarını saklar. `draw.GlowingText` ilk çizimde aynı yüzü, boyutu ve `extended` değerini kullanan iki bulanık kopya üretir. Aşağıda çağrılarda görülen temel adların kopyaları yer alır. Dışarıdan geçirilen başka bir ad da aynı kurala uyar.

| Ad | Dosya ve satır | Yazı tipi | Boyut | extended | Sahip dizin |
| --- | --- | --- | --- | --- | --- |
| `glow_text_ZB_PathowogenDialogueTitle` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Bahnschrift | `ScreenScale(10)` | yes | `lua/homigrad/` |
| `glow_text_ZB_PathowogenDialogueTitle2` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Bahnschrift | `ScreenScale(10)` | yes | `lua/homigrad/` |
| `glow_text_ZB_UWUEnd2` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Bahnschrift | `ScreenScale(10)` | yes | `lua/homigrad/` |
| `glow_text_ZB_UWUEnd22` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Bahnschrift | `ScreenScale(10)` | yes | `lua/homigrad/` |
| `glow_text_ZB_UWUEnd4` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Bahnschrift | `ScreenScale(50)` | yes | `lua/homigrad/` |
| `glow_text_ZB_UWUEnd42` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Bahnschrift | `ScreenScale(50)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSMatrix` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Ari-W9500 | `ScreenScale(10)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSMatrix2` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Ari-W9500 | `ScreenScale(10)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSMatrix2` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Ari-W9500 | `ScreenScale(5)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSMatrix22` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Ari-W9500 | `ScreenScale(5)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSLarge` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Ari-W9500 | `ScreenScale(500)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSLarge2` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Ari-W9500 | `ScreenScale(500)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSMedium` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Ari-W9500 | `ScreenScale(10)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSMedium2` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Ari-W9500 | `ScreenScale(10)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSSmall` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Ari-W9500 | `ScreenScale(5)` | yes | `lua/homigrad/` |
| `glow_text_ZB_ProotOSSmall2` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Ari-W9500 | `ScreenScale(5)` | yes | `lua/homigrad/` |
| `glow_text_HEVFontDefault` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Bahnschrift | `ScreenScale(24)` | yes | `lua/homigrad/` |
| `glow_text_HEVFontDefault2` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Bahnschrift | `ScreenScale(24)` | yes | `lua/homigrad/` |
| `glow_text_HuyFont` | `lua/homigrad/sh_!pointshandystuff.lua:45` | BudgetLabel | `ScreenScale(9)` | yes | `lua/homigrad/` |
| `glow_text_HuyFont2` | `lua/homigrad/sh_!pointshandystuff.lua:47` | BudgetLabel | `ScreenScale(9)` | yes | `lua/homigrad/` |
| `glow_text_BerserkFont` | `lua/homigrad/sh_!pointshandystuff.lua:45` | Who asks Satan | `ScreenScale(25)` | yes | `lua/homigrad/` |
| `glow_text_BerserkFont2` | `lua/homigrad/sh_!pointshandystuff.lua:47` | Who asks Satan | `ScreenScale(25)` | yes | `lua/homigrad/` |

`glow_text_ZB_ProotOSMatrix2` iki farklı yoldan üretilebilir. `ZB_ProotOSMatrix` için ikinci kopya ile `ZB_ProotOSMatrix2` için ilk kopya aynı adı paylaşır.

## Bakım

Yeni bir kayıt eklendiğinde `git grep -n -E "CreateFont|StyledTheme.RegisterFont|draw.GlowingText" -- "*.lua"` çıktısını karşılaştırın. Yorumdaki örnekler ve motorun hazır yazı tipleri tabloya dahil değildir. Satır numaraları bu değişikliğin anlık görüntüsüdür.
