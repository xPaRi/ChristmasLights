# ChristmasLights – vánoční světelný řetěz

Programovatelný vánoční řetěz na ESP32 se dvěma pásky adresovatelných LED (WS2812B), OLED displejem a rotačním enkodérem s tlačítkem. Software je napsaný v Lua a běží na firmwaru **Whitecat Lua RTOS**.

Obsah:

1. [Hardware](#1-hardware)

2. [Zapojení](#2-zapojen%C3%AD)

3. [Firmware](#3-firmware-whitecat-lua-rtos)

4. [Software](#4-software)

5. [Ovládání](#5-ovl%C3%A1d%C3%A1n%C3%AD)

6. [Efekty](#6-efekty)

7. [Jak přidat nový efekt](#7-jak-p%C5%99idat-nov%C3%BD-efekt)

8. [Nástroje a nahrávání skriptů](#8-n%C3%A1stroje-a-nahr%C3%A1v%C3%A1n%C3%AD-skript%C5%AF)

9. [Zálohy a obnova](#9-z%C3%A1lohy-a-obnova)

10. [Známé problémy a omezení](#10-zn%C3%A1m%C3%A9-probl%C3%A9my-a-omezen%C3%AD)

11. [Struktura repozitáře](#11-struktura-repozit%C3%A1%C5%99e)

12. [Testovací deska s .NET nanoFramework](#12-testovac%C3%AD-deska-s-net-nanoframework)

13. [3D tisk: hvězdičky a ovládací skříňka](#13-3d-tisk-hv%C4%9Bzdi%C4%8Dky-a-ovl%C3%A1dac%C3%AD-sk%C5%99%C3%AD%C5%88ka)

***

## 1. Hardware

| Díl           | Typ                                                                          | Poznámka                                                        |
| ------------- | ---------------------------------------------------------------------------- | --------------------------------------------------------------- |
| Řídicí deska  | WEMOS ESP32 s OLED a držákem baterie 18650 („WiFi & Bluetooth Battery OLED“) | Firmware ji hlásí jako `WEMOS-ESP32-OLED`                       |
| Čip           | ESP32-D0WDQ6, revize 1.0, 2 jádra, 240 MHz, 40 MHz krystal                   | MAC `3c:71:bf:59:34:f0`                                         |
| Flash         | 4 MB                                                                         |                                                                 |
| USB převodník | Silicon Labs CP2102                                                          | Ovladač „CP210x VCP“ od Silicon Labs, na tomto PC port **COM7** |
| Displej       | OLED SSD1306, 128 × 64 bodů, I2C adresa `0x3C`                               | Připájený přímo na desce                                        |
| Ovládání      | Rotační enkodér s tlačítkem                                                  | Na pinech 34/35/32                                              |
| LED pásek 1   | 20 × WS2812B                                                                 | Hlavní řetěz (hvězdy)                                           |
| LED pásek 2   | 3 × WS2812B                                                                  | Doplňkový pásek                                                 |
| Napájení      | Adaptér 13,3 V DC / 3 A → step-down (buck) měnič na 5 V                      | Viz níže                                                        |

### Spotřeba

Jedna LED WS2812B bere při plném bílém svitu až 60 mA.

- Pásek 1: 20 × 60 mA = **1,2 A** (teoreticky, plná bílá na 100 % jasu)

- Pásek 2: 3 × 60 mA = 0,18 A

- ESP32 s displejem: zhruba 0,1–0,25 A (s Wi-Fi víc, Wi-Fi se ale nepoužívá)

Barevné efekty a jas pod 100 % berou výrazně méně. Výchozí jas v software je 60 %. USB port počítače dává typicky 0,5–0,9 A, takže pro provoz pásků je potřeba externí zdroj.

### Napájecí adaptér

Používá se adaptér **13,3 V DC / 3 A**. Napětí 5 V pro LED a desku z něj dělá **step-down (buck) měnič**. Ty obvykle snesou 20 V i víc, takže 13,3 V je v pořádku. Výkon adaptéru (asi 40 W) bohatě pokrývá maximální odběr řetězu (asi 7 W při 5 V).

### Napájení z USB a externího zdroje současně

V praxi se obojí současně používá a funguje, ale nebylo ověřeno, jestli je USB napájení od externího zdroje oddělené diodou. Než se připojí obojí zároveň, je dobré to změřit: s odpojeným USB a zapnutým externím zdrojem změřit napětí na pinu VBUS micro-USB konektoru proti GND. Pokud je kolem 0 V, je současné zapojení bezpečné. Pokud je tam kolem 5 V, externí zdroj by tlačil proud do počítače a obojí současně se zapojovat nesmí.

***

## 2. Zapojení

Piny ověřené z kódu, z běžícího firmwaru (`i2c.pins()`, `os.board()`) a vizuálně na desce.

| Funkce                   | GPIO       | Směr   | Poznámka                                                                                |
| ------------------------ | ---------- | ------ | --------------------------------------------------------------------------------------- |
| LED pásek 1 – data (DIN) | **GPIO12** | výstup | ⚠ strapping pin, viz [známé problémy](#10-zn%C3%A1m%C3%A9-probl%C3%A9my-a-omezen%C3%AD) |
| LED pásek 2 – data (DIN) | **GPIO14** | výstup |                                                                                         |
| Enkodér – kanál A        | **GPIO34** | vstup  | Jen vstup, bez vnitřního pull-upu                                                       |
| Enkodér – kanál B        | **GPIO35** | vstup  | Jen vstup, bez vnitřního pull-upu                                                       |
| Enkodér – tlačítko (SW)  | **GPIO32** | vstup  |                                                                                         |
| OLED – SDA               | **GPIO5**  | I2C    | Na desce, sběrnice I2C1 v Lua RTOS                                                      |
| OLED – SCL               | **GPIO4**  | I2C    | Na desce, sběrnice I2C1 v Lua RTOS                                                      |

```plaintext
                 WEMOS ESP32 OLED
               +------------------+
   Pásek 1 <---| GPIO12           |
   Pásek 2 <---| GPIO14           |
               |                  |
   Enkodér A ->| GPIO34      GPIO5|--- SDA \
   Enkodér B ->| GPIO35      GPIO4|--- SCL  > OLED SSD1306 (0x3C, na desce)
   Enkodér SW->| GPIO32           |        /
               |              USB |--- CP2102 -> PC (COM7)
               +------------------+
```

Poznámky k zapojení:

- **GPIO34 a GPIO35** jsou na ESP32 pouze vstupy a nemají vnitřní pull-up rezistory. Enkodér proto musí mít pull-upy vlastní (moduly enkodérů je obvykle mají osazené).

- **Konektory:** pásky se ke skříňce připojují přes dva panelové konektory **DIN 5** (zásuvky na skříňce) a napájení přes vlastní napájecí konektor (viz [kapitola 13](#13-3d-tisk-hv%C4%9Bzdi%C4%8Dky-a-ovl%C3%A1dac%C3%AD-sk%C5%99%C3%AD%C5%88ka)).

- **Mikropájivé pole** ve skříňce nese rezistory a kondenzátory, nejspíš pull-upy a RC filtry enkodéru (neověřeno).

- **Společná zem:** zem LED pásků, externího zdroje a ESP32 musí být propojená.

### Konektory LED pásků (DIN 5)

Oba konektory jsou zapojené stejně, z pěti pinů se používají tři sousední:

| Vodič   | Funkce           | Kam vede                               |
| ------- | ---------------- | -------------------------------------- |
| červený | + 5 V            | výstup step-down měniče                |
| bílý    | data (DIN pásku) | GPIO12 (pásek 1) nebo GPIO14 (pásek 2) |
| černý   | GND              | společná zem                           |

Na fotkách je bílý vodič na prostředním z trojice pinů a červený s černým po stranách. Čísla pinů podle normy DIN z fotek s jistotou určit nejde, při výrobě nového kabelu je proto dobré zapojení ověřit měřákem.

Fotky zapojení: `3dprinting/PXL_20261211_113151062.jpg` (zezadu, pájení) a `3dprinting/PXL_20261211_113155791.jpg` (zvenku).

![Zapojení konektorů DIN 5](3dprinting/PXL_20261211_113151062.jpg)

- **Úrovně signálu:** ESP32 dává na datovém pinu 3,3 V. WS2812B napájené z 5 V to většinou zvládne, ale není to zaručené. U delšího kabelu k prvnímu pásku pomáhá rezistor 220–470 Ω do datového vodiče.

- Obrázek s rozložením pinů desky je v katalogu součástek: `C:\dev\KatalogSoucastek\ESP-WROOM-32\ESP32 pinout OLED.jpg`.

***

## 3. Firmware: Whitecat Lua RTOS

|                  |                                                                   |
| ---------------- | ----------------------------------------------------------------- |
| Firmware         | Lua RTOS beta 0.1 (Whitecat), build 1554361894, commit `eb2cf93a` |
| Lua              | 5.3.4                                                             |
| Souborový systém | SPIFFS 512 kB od adresy `0xF000`                                  |
| Oddíly flash     | `nvs`, `storage` (SPIFFS se skripty), `factory` (firmware)        |

**Stav projektu Whitecat:** projekt už není udržovaný. Poslední commit na [github.com/whitecatboard/Lua-RTOS-ESP32](https://github.com/whitecatboard/Lua-RTOS-ESP32) je z roku 2022, nemá žádné releasy a servery `downloads.whitecatboard.org` a `ide.whitecatboard.org` neodpovídají. Firmware proto **nelze znovu stáhnout** (`wcc -f` nefunguje). Jediná cesta k obnově je kompletní obraz flash, viz [Zálohy a obnova](#9-z%C3%A1lohy-a-obnova).

Používané moduly Lua RTOS: `thread`, `neopixel`, `gdisplay`, `encoder`, `pio`, `nvs`, `tmr`.

Pořadí spouštění po startu:

1. `system.lua` – systémová konfigurace (needitovat), načte `config.lua`

2. `autorun.lua` – spustí `_run.lua`

3. `_run.lua` – spustí `xmas.lua`

***

## 4. Software

### Soubory na desce

| Soubor                                                                 | Účel                                                           |
| ---------------------------------------------------------------------- | -------------------------------------------------------------- |
| `xmas.lua`                                                             | Hlavní program: pásky, smyčka efektů, menu, ukládání nastavení |
| `menu.lua`                                                             | Obecné menu pro OLED a enkodér                                 |
| `fx_*.lua`                                                             | Jednotlivé efekty (jeden soubor = jeden efekt)                 |
| `wifi.lua`                                                             | Wifi ChristmasLights a webová stránka pro ovládání z mobilu    |
| `_run.lua`                                                             | Spouští `xmas.lua`; soubory načítá bez ladicích informací (`STRIP`) |
| `autorun.lua`, `system.lua`, `config.lua`, `_info.lua`, `lib/`, `www/` | Systémové soubory Lua RTOS, neměnit                            |

### Architektura `xmas.lua`

```plaintext
 start ─┬─ wifi.lua: Start()    otevřená wifi + webový server (musí být první, potřebuje ~40 kB)
        ├─ LoadCfg()            načte nastavení z NVS
        ├─ require menu.lua
        ├─ NewStrip(GPIO12, 20) pásek 1 (neopixel.attach)
        ├─ NewStrip(GPIO14, 3)  pásek 2
        ├─ Menu.Init(...)       displej + enkodér
        └─ jedno vlákno, každý snímek (20 ms):
             Step(Strip1), Step(Strip2)   kreslení
             Web.Poll()                   nejvýše jeden webový požadavek, bez čekání
             SaveCfg()                    3 s po poslední změně
```

Klíčová pravidla návrhu:

- **Jedno vlákno kreslí oba pásky, obsluhuje web i ukládání.** Každých 20 ms (`FRAME_MS`) zavolá `Frame` efektu každého pásku a `neo:update()`, vyřídí webový požadavek a dospí zbytek snímku. Dává to asi 49 snímků za sekundu. Původní tři vlákna se kvůli wifi nevešla do paměti.

- **Přepnutí efektu nezastavuje vlákno.** Menu jen zapíše požadavek do `Strip.Pending`. Vlákno pásku si na začátku dalšího snímku vytvoří nový objekt efektu. Efekt se přitom teprve načte ze souboru (v paměti jsou jen efekty, které pásky právě používají) a to až 0,4 s po posledním pohybu enkodéru. Díky tomu nejsou potřeba `thread.stop` ani mutexy, na kterých se původní verze zasekávala.

- **Chyba v efektu nesloží celý program.** `Frame` se volá přes `pcall`. Při chybě se na konzoli vypíše „Chyba efektu …“ a pásek zhasne.

- **Práce s flash jen v bezpečných chvílích.** Nastavení a menu se načtou před spuštěním pásků. Efekty se načítají a nastavení ukládá jen v hlavní smyčce mezi snímky, kdy neopixel nevysílá, a až chvíli po posledním pohybu enkodéru. Důvod je popsaný ve [známých problémech](#10-zn%C3%A1m%C3%A9-probl%C3%A9my-a-omezen%C3%AD).

### Objekt pásku

| Pole                          | Význam                                                                   |
| ----------------------------- | ------------------------------------------------------------------------ |
| `K`                           | číslo pásku (1 nebo 2)                                                   |
| `Count`                       | počet LED, na které efekt kreslí (neopixel je připojený vždy na `MAX_LEDS`) |
| `Neo`                         | objekt `neopixel`                                                        |
| `Px(i, r, g, b)`              | nastaví LED `i` (0 až Count−1); hodnoty přepočte jasem a ořízne na 0–255 |
| `Bright`                      | jas 1–100 %                                                              |
| `Speed`                       | rychlost efektu `dt` 0,1–10 (hodnota z menu 1–100 děleno 10)             |
| `T`                           | čas efektu, každý snímek se zvětší o `Speed`                             |
| `Frames`                      | počet vykreslených snímků                                                |
| `Fx`, `FxName`                | aktuální efekt a jeho název                                              |
| `Pending`                     | požadavek na změnu efektu (nastavuje menu)                               |
| `PendingCount`                | požadavek na změnu počtu LED (nastavuje menu Konfig)                     |
| `Auto`, `AutoIdx`, `AutoNext` | stav režimu Auto                                                         |

### Konfigurace v `xmas.lua`

| Konstanta     | Výchozí                            | Význam                                                   |
| ------------- | ---------------------------------- | -------------------------------------------------------- |
| `FRAME_MS`    | 20                                 | pauza mezi snímky v ms                                   |
| `AUTO_FRAMES` | 1500                               | po kolika snímcích přepne režim Auto efekt (asi 30–40 s) |
| `FX_NAMES`    |                                    | seznam efektů v menu (pořadí = pořadí v menu)            |
| `AUTO_LIST`   |                                    | efekty, které střídá režim Auto                          |
| `MAX_LEDS`    | 60                                 | největší nastavitelný počet LED na pásku                 |
| `DEF_BRIGHT`  | 60                                 | výchozí jas efektu, dokud se pro něj nic neuloží         |
| `DEF_SPEED`   | 30                                 | výchozí rychlost efektu, dokud se pro ni nic neuloží     |
| `Cfg`         | Trpyt / Svicka, 20 / 3 LED         | výchozí nastavení, pokud v NVS nic není                  |

### Ukládání nastavení

**Jas a rychlost se pamatují zvlášť pro každý pásek a každý efekt.** Když na pásku 1
nastavíš Oheň na jas 30 a rychlost 2 a pak přepneš na Třpyt, Třpyt si vezme své
vlastní uložené hodnoty. Po návratu na Oheň se vrátí 30 a 2. Režim Auto má vlastní
jas a rychlost, které platí pro všechny efekty, jež střídá.

Nastavení se ukládá do NVS do jmenného prostoru `xmas`:

| Klíč                         | Obsah                                   |
| ---------------------------- | --------------------------------------- |
| `fx1`, `fx2`                 | vybraný efekt pásku                     |
| `c1`, `c2`                   | počet LED pásku                         |
| `wifi`                       | wifi zapnutá (1) nebo vypnutá (0)       |
| `wfTry`                      | pomocný příznak proti opakovanému pádu při startu wifi |
| `b1_<efekt>`, `b2_<efekt>`   | jas efektu na pásku (např. `b1_Ohen`)   |
| `r1_<efekt>`, `r2_<efekt>`   | rychlost efektu na pásku 1–100 (např. `r2_Duha`) |

Ukládají se jen změněné hodnoty, a to po potvrzení tlačítkem, až 3 s po posledním
pohybu enkodéru (nebo změně z webu), mezi snímky. Po zapnutí se vše načte zpět.

### `menu.lua`

Obecné menu pro displej SSD1306 a enkodér. Položka menu je tabulka:

```lua
{ Text = "Jas 1",            -- popisek vlevo
  SelIndex = 6,              -- index vybrané hodnoty
  Values = {10, 20, 30},     -- možné hodnoty
  ValueChange = fn(i, v),    -- volá se při každém otočení v režimu editace
  ValueChanged = fn(i, v) }  -- volá se po potvrzení tlačítkem

{ Text = "Konfig",           -- akční položka (např. vstup do podmenu)
  Values = {">"}, SelIndex = 1,
  Action = fn() }            -- stisk tlačítka zavolá Action místo editace

-- volitelně u každé položky:
--   EditStart = fn(i, v)     -- začátek editace hodnoty (stisk tlačítka)
--   EditEnd   = fn(i, v)     -- konec editace (potvrzení tlačítkem)
```

Funkce pro podmenu:

| Funkce                     | Význam                                                       |
| -------------------------- | ------------------------------------------------------------ |
| `Menu.SetList(list, pos)`  | přepne na jiný seznam položek a postaví kurzor na řádek `pos` |
| `Menu.RefreshRow(row)`     | překreslí řádek, jehož hodnota se změnila zvenku             |

Zobrazují se 4 řádky najednou (`PAGE_HEIGHT`), popisek má šířku 72 px a hodnota 50 px.

***

## 5. Ovládání

Hlavní menu má sedm řádků:

| Řádek   | Hodnoty                                                                        | Význam                                     |
| ------- | ------------------------------------------------------------------------------ | ------------------------------------------ |
| Pasek 1 | Auto, Trpyt, Duha, Svicka, Dech, CerZel, Meteor, Honic, Ohen, Snih, Hvezdy, Pruhy, Vlna, Zarovka, Kometa, Ples, Polar, Zima, Stopa, Tepla, Vyp | efekt pásku 1                           |
| Jas 1   | 1–100                                                                          | jas vybraného efektu na pásku 1 v %        |
| Rychl 1 | 1–100                                                                          | rychlost vybraného efektu na pásku 1       |
| Pasek 2 | stejné jako u pásku 1                                                          | efekt pásku 2                              |
| Jas 2   | 1–100                                                                          | jas vybraného efektu na pásku 2            |
| Rychl 2 | 1–100                                                                          | rychlost vybraného efektu na pásku 2       |
| Konfig  | `>`                                                                            | stisk otevře podmenu Konfigurace           |

Jas i rychlost se nastavují celými čísly 1–100 po 1 (displej neumí desetinná čísla).
Rychlost 10 je základní tempo efektu, 1 je desetkrát pomalejší a 100
desetkrát rychlejší. Výchozí rychlost je 30.

**Zrychlení enkodéru:** při editaci hodnoty v seznamu s víc než 20 hodnotami (jas,
rychlost, počet LED) skáče rychlé otáčení po 5. Za rychlé se považuje cvaknutí do
80 ms od předchozího. Pomalé otáčení mění hodnotu po 1. Nastavuje se v `menu.lua`
(`ACCEL_TIME`, `ACCEL_STEP`, `ACCEL_MIN_VALUES`).

Jas a rychlost platí vždy pro právě vybraný efekt. Po změně efektu se v menu ukážou
hodnoty uložené pro nový efekt.

Podmenu **Konfigurace**:

| Řádek | Hodnoty | Význam                                         |
| ----- | ------- | ---------------------------------------------- |
| LED 1 | 1–60    | počet LED na pásku 1 (výchozí 20)              |
| LED 2 | 1–60    | počet LED na pásku 2 (výchozí 3)               |
| WiFi  | Zap/Vyp | wifi ChristmasLights; po potvrzení změny se deska sama restartuje |
| Zpet  | `<`     | stisk vrátí do hlavního menu                   |

Změna počtu LED se projeví hned, LED za novým koncem pásku zhasnou. Během editace
počtu LED (od stisku tlačítka do potvrzení) ukazuje pásek **náhled délky**: všechny
hvězdy svítí zeleně, poslední červeně, na poloviční jas (`PREVIEW_LEVEL` = 128). Po
potvrzení se vrátí běžný efekt.

Wifi se dá zapnout jen při startu (potřebuje paměť dřív, než se načte zbytek
programu), proto změna znamená restart. Vypnutá wifi uvolní asi 70 kB paměti
a nikdo v dosahu nemůže řetěz ovládat.

**Stavový řádek.** Displej je dvoubarevný: horních 48 řádků je modrých, spodních
16 oranžových (displej je otočený, proto je oranžový pruh dole). Menu se kreslí jen
do modré části (`POS_Y = -1` v `menu.lua`) a oranžový pruh slouží jako stavový řádek.
Ukazuje krátké zprávy („Ulozeno“ po uložení nastavení, „Restart...“), jinak aktuální
efekt pásku v režimu Auto a když Auto neběží, stav wifi („WiFi 192.168.4.1“ nebo
„WiFi vypnuta“). Z programu se píše funkcí `Status(text, sekundy)`.

Postup:

1. Otáčením enkodéru vyber řádek.

2. Stiskem tlačítka přejdi do editace hodnoty.

3. Otáčením měň hodnotu, změna se projeví na páscích okamžitě.

4. Dalším stiskem hodnotu potvrdíš a uloží se (vydrží i vypnutí napájení).

### Ovládání z mobilu přes wifi

Řetěz vysílá vlastní otevřenou wifi **ChristmasLights** (bez hesla, bez internetu).

1. V telefonu se připoj k wifi `ChristmasLights`.
2. Telefon obvykle sám nabídne „Přihlásit se k síti“ a otevře ovládací stránku
   (deska odpovídá na všechny adresy, captive portal). Když ne, otevři v prohlížeči
   `http://192.168.4.1`.
3. Na stránce je pro každý pásek mřížka efektů, posuvník jasu (1–100 %), rychlosti
   (1–100) a tlačítka − / + pro počet hvězd. Při změně počtu hvězd pásek na 3 s
   ukáže náhled délky (zelené hvězdy, poslední červená).

Změny z mobilu se chovají stejně jako z enkodéru: hned se projeví na řetězu i na
displeji a za 3 s se uloží. Stránka se každých 10 s obnoví, takže ukazuje i změny
provedené knoflíkem. Android může hlásit, že síť nemá internet; je třeba zvolit,
že připojení má zůstat.

Webové API (GET, odpověď je JSON se stavem): `/s` stav, `/set?k=1&fx=Duha`,
`/set?k=1&br=50`, `/set?k=1&sp=30`, `/set?k=1&cnt=20`.

***

## 6. Efekty

Rychlost 30 je výchozí, popisy platí pro ni.

| Název  | Soubor          | Popis                                                                                              |
| ------ | --------------- | -------------------------------------------------------------------------------------------------- |
| Auto   | (v `xmas.lua`)  | střídá efekty z `AUTO_LIST` zhruba po 30 s                                                         |
| Trpyt  | `fx_trpyt.lua`  | náhodně se rozsvěcující hvězdy v 7 barvách, rychle se rozsvítí a pomalu dohasnou (původní `eff_2`) |
| Duha   | `fx_duha.lua`   | duha posouvající se po řetězu                                                                      |
| Svicka | `fx_svicka.lua` | teplé, nahodile mihotavé světlo jako svíčka                                                        |
| Dech   | `fx_dech.lua`   | celý pásek pomalu „dýchá“, při každém nádechu jiná barva (červená, zelená, zlatá, bílá, modrá)     |
| CerZel | `fx_cerzel.lua` | střídání červené a zelené s plynulým prolnutím                                                     |
| Meteor | `fx_meteor.lua` | světelná hlava s dohasínajícím ohonem, barva se mění                                               |
| Honic  | `fx_honic.lua`  | „honička“: rozsvícená každá třetí LED, posouvá se, barva se pomalu mění                            |
| Ohen   | `fx_ohen.lua`   | plameny (zjednodušený algoritmus Fire2012)                                                         |
| Snih   | `fx_snih.lua`   | tmavě modré pozadí s náhodnými bílými jiskrami                                                     |
| Hvezdy | `fx_hvezdy.lua` | noční nebe: každá hvězda pomalu a nezávisle „dýchá“ teple bíle                                      |
| Pruhy  | `fx_pruhy.lua`  | červenobílé pruhy jako vánoční lízátko, pomalu se posouvají                                        |
| Vlna   | `fx_vlna.lua`   | barevné vlny jasu, které se valí po řetězu sem a tam                                               |
| Zarovka| `fx_zarovka.lua`| staré barevné žárovky (červená, zelená, modrá, žlutá, oranžová), občas některá zabliká             |
| Kometa | `fx_kometa.lua` | hlava s ohonem se odráží tam a zpět, při každém odrazu změní barvu                                 |
| Ples   | `fx_ples.lua`   | disko: náhodné jasné barvy se střídají zhruba třikrát za sekundu                                   |
| Polar  | `fx_polar.lua`  | polární záře: pomalu se přelévající zelená, modrá a fialová                                        |
| Zima   | `fx_zima.lua`   | ledově modrá a bílá se pomalu přelévají, sem tam zajiskří                                          |
| Stopa  | `fx_stopa.lua`  | hvězdy se rozsvítí jedna po druhé, chvíli svítí, pak postupně zhasnou; každé kolo jiná barva      |
| Tepla  | `fx_tepla.lua`  | stálé teplé bílé světlo                                                                            |
| Vyp    | (v `xmas.lua`)  | pásek zhasnutý                                                                                     |

***

## 7. Jak přidat nový efekt

1. Vytvoř soubor `esp32/fx_<nazev>.lua` (název malými písmeny, bez diakritiky):

   ```lua
   -- Muj efekt: popis
   return {
       New = function(n)              -- n = pocet LED
           local stav = {}            -- vlastni stav efektu
           return { Frame = function(px, t, dt)
               -- px(i, r, g, b) nastavi LED i (0..n-1), hodnoty se oriznou
               -- t  = cas efektu (roste o dt kazdy snimek)
               -- dt = rychlost 0.1..10 (menu 1..100 deleno 10, desetinna)
               for i = 0, n - 1 do
                   px(i, Wheel(i * 10 + t))   -- Wheel(0..255) vraci r, g, b
               end
           end }
       end
   }
   ```

   Pravidla:

   - `Frame` musí v každém snímku nastavit **všechny** LED (jinak zůstanou zbytky předchozího efektu).

   - Nečti v `Frame` soubory a nepoužívej `require`, `dofile` ani `nvs` (viz [známé problémy](#10-zn%C3%A1m%C3%A9-probl%C3%A9my-a-omezen%C3%AD)).

   - Dostupná je globální funkce `Wheel(pos)`, která převede 0–255 na barvu duhy.

   - Pro náhodu použij `math.random()`. Pro plynulost násob změny hodnotou `dt`.

2. V `xmas.lua` přidej název (s velkým písmenem, max. 6 znaků kvůli displeji) do `FX_NAMES`, případně i do `AUTO_LIST`. Název souboru musí být `fx_` + název malými.

3. Nahraj oba soubory na desku a restartuj ji (viz další kapitola).

***

## 8. Nástroje a nahrávání skriptů

### Nástroje

| Nástroj                          | Umístění                                                                                 | K čemu                                        |
| -------------------------------- | ---------------------------------------------------------------------------------------- | --------------------------------------------- |
| `wcc.exe` (Whitecat Console)     | `C:\Windows\System32\wcc.exe` (kopie v `C:\dev\KatalogSoucastek\ESP-WROOM-32\WhiteCat\`) | nahrávání a stahování souborů, výpis adresářů |
| esptool v5.7.0                   | `C:\Users\pari\tools\esptool\esptool-windows-amd64\esptool.exe`                          | záloha a obnova celé flash                    |
| Ovladač CP210x                   | Silicon Labs                                                                             | sériový port desky                            |
| Terminál (PuTTY, relace „ESP32“) | `C:\WApp\Putty\putty.exe`                                                                | konzole Lua, 115200 Bd                        |

Původní plugin do Total Commanderu (`WccFs`, soubor `C:\totalcmd\plugins\wfx\WccTc\WccTc.wfx`) je v `wincmd.ini` pořád zaregistrovaný, ale jeho soubory ani zdrojový kód už na disku nejsou. Byl to jen obal nad `wcc.exe`, takže není potřeba.

### Postup nahrání souboru

```powershell
# 1) V konzoli desky (PuTTY) pozastav pasky, aby zapis do flash desku neshodil:
#      Paused = true
# 2) Nahraj soubor (z PowerShellu):
wcc -p COM7 -up C:\dev\PARI\ChristmasLights\esp32\xmas.lua xmas.lua
# 3) Restartuj desku (tlacitko EN/RST nebo vypnout a zapnout).
```

- Po `wcc -up` i `wcc -ls` program `xmas.lua` neběží, deska se musí restartovat.

- Výpis souborů: `wcc -p COM7 -ls /`

- Stažení souboru z desky: `wcc -p COM7 -down /xmas.lua C:\temp\xmas.lua`

- Seznam portů: `wcc -ports`

- **Pozor na port:** obě desky (řetěz i testovací DevKit) mají převodník CP2102 a objevují se jako **COM7**. Před zápisem ověř `wcc -p COM7 -ls /`, že je připojená správná deska (řetěz má `xmas.lua`; DevKit s nanoFrameworkem na `wcc` neodpovídá).

### Konzole

Terminál na COM7, 115200 Bd, 8N1. Užitečné příkazy:

```lua
thread.list()                             -- bezici vlakna a vyuziti zasobniku
print(Strip1.FxName, Strip1.Frames)       -- aktualni efekt a pocet snimku
SetEffect(Strip1, "Duha")                 -- prepnuti efektu
Strip1.Bright = 30                        -- jas
Paused = true                             -- pozastaveni pasku (pred praci s flash)
print(collectgarbage("count"))            -- pouzita pamet Lua v kB
```

***

## 9. Zálohy a obnova

Všechno je ve složce `backup\` (je v `.gitignore`, do gitu se neukládá):

| Záloha                              | Obsah                                                                                                                                                           |
| ----------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `backup\lights-board-flash-4MB.bin` | **Kompletní obraz flash řetězu** (bootloader, tabulka oddílů, Lua RTOS, soubory, NVS) ze dne 10. 12. 2026, před nasazením `xmas.lua`. SHA256 začíná `87B39C74…` |
| `backup\lights-board\`              | Všechny soubory z desky řetězu před úpravami (včetně původního `chl.lua`)                                                                                       |
| `backup\devkit-com7\`               | Soubory z testovací desky DevKit před přeflashováním na nanoFramework                                                                                           |

### Obnova celé desky (nebo naklonování Lua RTOS na jiné ESP32)

```powershell
& "C:\Users\pari\tools\esptool\esptool-windows-amd64\esptool.exe" --port COM7 write-flash 0 "C:\dev\PARI\ChristmasLights\backup\lights-board-flash-4MB.bin"
```

Pokud se esptool nepřipojí („Connecting…“), podrž tlačítko BOOT. Tento obraz vrátí desku do stavu před nasazením `xmas.lua` (s původním `chl.lua`). Novou verzi pak stačí nahrát podle kapitoly 8.

### Nová záloha flash

```powershell
& "C:\Users\pari\tools\esptool\esptool-windows-amd64\esptool.exe" --port COM7 --baud 460800 read-flash 0 ALL "C:\dev\PARI\ChristmasLights\backup\lights-board-flash-4MB.bin"
```

Čtení trvá asi 100 s, deska se pak sama restartuje.

### Návrat k původnímu programu

Nahraj z `backup\lights-board\` soubory `chl.lua`, `eff_1.lua`, `eff_2.lua` a do `_run.lua` dej `dofile("chl.lua")`.

***

## 10. Známé problémy a omezení

### Pád při práci s flash („Cache disabled but cached memory region accessed“)

Lua RTOS při čtení a zápisu flash (soubory SPIFFS, NVS, nahrávání přes `wcc`) dočasně vypíná cache. Přijde-li v tu chvíli přerušení od neopixelu (RMT) nebo enkodéru, ESP32 spadne s chybou `Guru Meditation Error … Cache disabled but cached memory region accessed` a restartuje se. Takto vznikalo zatuhnutí při ovládání menu a nespolehlivý start v první verzi `xmas.lua`.

Ošetření v `xmas.lua`:

- soubory a nastavení se načítají před spuštěním pásků a enkodéru,

- ukládání do NVS a načítání efektů probíhá jen mezi snímky v hlavní smyčce a až chvíli po posledním pohybu enkodéru,

- před nahráváním přes `wcc` nastav v konzoli `Paused = true`.

Zbytkové riziko: kdyby se enkodérem otočilo přesně během zápisu do NVS (zlomek sekundy), deska se může restartovat. Nastavení i program se po restartu obnoví.

### Pád hned po startu bez wifi

Když se wifi nespouští, program by se rozběhl hned po zapnutí. Načítání souborů bez
ladicích informací (`STRIP`) v tu chvíli shazovalo desku (`Guru Meditation …
LoadProhibited`) a deska se restartovala dokola. Proto `_run.lua` na začátku 2 s
čeká. Po restartu ze zatuhlé desky zůstává na displeji poslední text, protože displej
si obsah drží, dokud ho program znovu nenastaví.

**Jak se dostat do konzole, když deska padá při startu:** otevři konzoli, resetuj
desku a hned opakovaně posílej Ctrl+C. Lua RTOS přeruší `autorun.lua` a ukáže
prompt `/ >`. Pak jde nahrát opravený soubor přes `wcc`.

### GPIO12 je strapping pin

GPIO12 (MTDI) ESP32 čte při startu a podle něj nastaví napětí pro flash. Pokud je při zapnutí v log. 1, deska nenaběhne. Při testech (5 restartů po sobě) se to neprojevilo. Kdyby deska po zapnutí občas nenaběhla, je řešením přepojit pásek 1 na jiný pin (např. GPIO13, GPIO25, GPIO26 nebo GPIO27) a upravit `NewStrip(pio.GPIO12, …)` v `xmas.lua`.

### Další

- Firmware nelze znovu stáhnout, záloha flash je nutná (kapitola 9).

- Zásobník hlavního vlákna `lua_main` je využitý asi na 90 %, do hlavního skriptu proto nepřidávej hluboké rekurze.

- Displej zobrazuje bez diakritiky, názvy efektů mají max. 6 znaků.

- **Paměť je těsná.** Wifi zabere asi 40 kB, po startu zbývá asi 56 kB volné paměti. Proto jedno vlákno, efekty načítané až při použití a načítání Lua souborů bez ladicích informací (`STRIP = true` v `_run.lua`, šetří asi třetinu paměti kódu). Chybová hlášení pak neukazují čísla řádků; při ladění nastav `STRIP = false`. Při přidávání větších věcí sleduj `os.stats("mem")` v konzoli. Wifi lze vypnout v `xmas.lua` (`WIFI = false`).

***

## 11. Struktura repozitáře

| Cesta            | Obsah                                                                                   |
| ---------------- | --------------------------------------------------------------------------------------- |
| `esp32/`         | **Aktuální software pro desku** (`xmas.lua`, `menu.lua`, `wifi.lua`, `fx_*.lua`, `_run.lua`)|
| `3dprinting/`    | Modely a G-kódy pro 3D tisk hvězdiček a ovládací skříňky                                |
| `backup/`        | Zálohy desek (v `.gitignore`, do gitu se neukládá)                                      |
| `autoHotKey.ahk` | Klávesové zkratky pro PuTTY (Win+T otevře konzoli, F12 spustí menu)                     |
| `.vscode/`       | Starší nastavení VS Code; úloha UPLOAD volá `wcc` (port je třeba změnit z COM5 na COM7) |

***

## 12. Testovací deska s .NET nanoFramework

Pro pokusy, aniž by se sahalo na řetěz, slouží druhá deska:

|               |                                                                    |
| ------------- | ------------------------------------------------------------------ |
| Deska         | ESP32 DEVKIT V1 (ESP32-D0WDQ6 rev. 1.0, 4 MB flash, CP2102)        |
| MAC           | `80:7D:3A:B8:37:34`                                                |
| Firmware      | .NET nanoFramework `ESP32_REV0` 1.18.0.577 (nahráno přes `nanoff`) |
| Vývoj         | Visual Studio 2026 s rozšířením .NET nanoFramework                 |
| Vestavěná LED | modrá na GPIO2                                                     |

Poznámky:

- Flash nástrojem: `nanoff --platform esp32 --serialport COM7 --update` (`nanoff` je globální dotnet tool; při připojování je potřeba držet tlačítko BOOT).

- NuGet balíčky musí odpovídat stabilnímu firmwaru 1.x. Preview balíčky 2.0 hlásí při nasazení „wrong version … checksum“. Funkční kombinace: `nanoFramework.CoreLibrary` 1.17.12, `nanoFramework.System.Device.Gpio` 1.1.64, `nanoFramework.Runtime.Events` 1.11.39.

- Před nasazením je potřeba mít desku vybranou v okně Device Explorer, jinak VS hlásí „The service provider has not been configured yet“.

***

## 13. 3D tisk: hvězdičky a ovládací skříňka

Soubory jsou ve složce `3dprinting/`. Tiskárna Original Prusa i3 MK3, tryska 0,4 mm, vrstva 0,15 mm, slicer PrusaSlicer / Slic3r Prusa Edition.

![Ovládací skříňka](3dprinting/Control%20Box%20V2%20v24.png)

### Ovládací skříňka

Skříňka obsahuje desku WEMOS ESP32 s displejem, enkodér s knoflíkem, napájecí konektor (vlevo) a dva konektory DIN 5 pro LED pásky (vpravo). Víko a dno drží šrouby v rozích.

| Soubor                   | Obsah                                                                  |
| ------------------------ | ---------------------------------------------------------------------- |
| `BoxBottom.stl`          | dno skříňky                                                            |
| `BoxTop.stl`             | víko skříňky                                                           |
| `Encoder Nest.stl`       | držák enkodéru                                                         |
| `Knob.stl`               | knoflík enkodéru                                                       |
| `chlights.gcode`         | připravený G-kód skříňky: Prusa PETG černý, výplň 20 %, asi 4 h 20 min |
| `Control Box V2 v24.png` | render sestavené skříňky                                               |
| `PXL_20261211_*.jpg`     | fotky zapojení konektorů DIN 5 ve skříňce                              |
| `Encoder.f3d`            | model enkodéru pro Fusion 360 (pro umístění v sestavě)                 |
| `DIN 5 connector.f3d`    | model konektoru DIN 5 pro Fusion 360                                   |
| `Power Connector.f3d`    | model napájecího konektoru pro Fusion 360                              |

Soubory `*.f3d._xx` jsou pomocné soubory Fusion 360.

### Hvězdičky

Každá hvězdička je stínítko jedné LED z pásku.

| Soubor                           | Obsah                                                                     |
| -------------------------------- | ------------------------------------------------------------------------- |
| `Star.stl`                       | model hvězdičky                                                           |
| `6xStar_2_52.3mf`                | projekt PrusaSlicer se 6 hvězdičkami na podložce                          |
| `2xStar_08_0.15mm_PLA_58m.gcode` | 2 hvězdičky: PLA, výplň 0 %, 4,7 g, asi 58 min                            |
| `Star_0.15mm_PLA_11h27m.gcode`   | větší dávka hvězdiček: Fillamentum PLA, výplň 15 %, 50 g, asi 11 h 27 min |

G-kódy jsou z let 2019 (PrusaSlicer 2.1 / Slic3r PE 1.41). Pro jinou tiskárnu nebo materiál je lepší znovu naslicovat z `.stl` nebo `.3mf`.
