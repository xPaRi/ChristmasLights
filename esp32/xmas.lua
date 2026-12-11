-- xmas.lua - Vanocni retez s prepinanim efektu za behu
-- Lua RTOS (Whitecat), deska WEMOS-ESP32-OLED
--
-- Princip: kazdy pasek ma jedno vlakno, ktere se nikdy nezastavuje.
-- Ve smycce kresli "aktualni efekt" (s.Fx). Menu jen preda pozadavek
-- (s.Pending, s.PendingCount) a vlakno pasku si ho v dalsim snimku provede,
-- takze neni potreba thread.stop ani mutexy.
--
-- Efekt je modul fx_<nazev>.lua, ktery vraci { New = function(n) ... }
-- a objekt s funkci Frame(px, t, dt):
--   px(i, r, g, b) - nastavi pixel i (0..n-1), hodnoty se oriznou a ztlumi jasem
--   t              - cas efektu (roste o dt kazdy snimek)
--   dt             - rychlost efektu (0.1..10 = hodnota z menu 1..100 deleno 10)
-- Efekt musi v kazdem snimku nastavit vsechny pixely.
--
-- Jas a rychlost se pamatuji zvlast pro kazdy pasek a kazdy efekt.

-- Wifi ovladani (wifi.lua). Spousti se jako uplne prvni, protoze wifi
-- potrebuje asi 40 kB souvisle pameti a pozdeji by se nemusela vejit.
-- Nacitani Lua souboru (v _run.lua bez ladicich informaci kvuli pameti)
LoadLua = LoadLua or function(path) return assert(loadfile(path)) end

-- Zapnuti wifi se pamatuje v NVS (klic "wifi": 1 zap, 0 vyp; meni se v Konfig)
local wfOk, wfVal = pcall(nvs.read, "xmas", "wifi")
WIFI = not (wfOk and wfVal == 0)
Web = nil
if WIFI then
    local ok, res = pcall(function()
        local w = LoadLua("/wifi.lua")()
        if w.Start() then return w end
    end)
    if ok then
        Web = res
    else
        print("Wifi: " .. tostring(res))
        pcall(nvs.write, "xmas", "wfTry", 0)
    end
end

FRAME_MS = 20          -- delka snimku (cca 50 snimku za sekundu)
AUTO_FRAMES = 1500     -- v rezimu Auto zmena efektu po cca 30 s
MAX_LEDS = 60          -- nejvetsi nastavitelny pocet LED na pasku
DEF_BRIGHT = 60        -- vychozi jas efektu
DEF_SPEED = 30         -- vychozi rychlost efektu (1..100, 10 = zakladni tempo)
PREVIEW_LEVEL = 128     -- jas nahledu delky pasku (polovicni)

FX_NAMES = {"Auto", "Trpyt", "Duha", "Svicka", "Dech", "CerZel",
            "Meteor", "Honic", "Ohen", "Snih", "Hvezdy", "Pruhy",
            "Vlna", "Zarovka", "Kometa", "Ples", "Polar", "Zima",
            "Stopa", "Tepla", "Vyp"}
AUTO_LIST = {"Trpyt", "Duha", "Svicka", "Dech", "CerZel",
             "Meteor", "Honic", "Ohen", "Snih", "Hvezdy", "Pruhy",
             "Vlna", "Zarovka", "Kometa", "Ples", "Polar", "Zima", "Stopa"}
-- Cela cisla (displej neumi desetinna cisla)
-- Jas v %: 1..100 po 1 (rychle otaceni enkoderem skace po 5, viz menu.lua)
BRIGHT_VALUES = {}
for i = 1, 100 do BRIGHT_VALUES[i] = i end
-- Rychlost 1..100 po 1: 10 = zakladni tempo efektu, 1 = desetkrat pomaleji, 100 = desetkrat rychleji
SPEED_VALUES = BRIGHT_VALUES   -- stejne hodnoty 1..100, sdilena tabulka setri pamet
COUNT_VALUES = {}
for i = 1, MAX_LEDS do COUNT_VALUES[i] = i end

-- Nastaveni (vychozi hodnoty, prepisou se ulozenymi z NVS)
--   fx[k]          - efekt pasku k
--   cnt[k]         - pocet LED pasku k
--   br[k][efekt]   - jas efektu na pasku k (chybi = DEF_BRIGHT)
--   sp[k][efekt]   - rychlost efektu na pasku k (chybi = DEF_SPEED)
Cfg = { fx = {"Trpyt", "Svicka"}, cnt = {20, 3}, br = {{}, {}}, sp = {{}, {}} }

-- Spolecne pomocne funkce (pouzivaji je efekty) ---------------------------

-- Barevne kolo 0..255 -> r, g, b
function Wheel(pos)
    pos = math.floor(pos) % 256
    if pos < 85 then
        return 255 - pos * 3, pos * 3, 0
    elseif pos < 170 then
        pos = pos - 85
        return 0, 255 - pos * 3, pos * 3
    else
        pos = pos - 170
        return pos * 3, 0, 255 - pos * 3
    end
end

local function Clamp(v)
    v = math.floor(v + 0.5)
    if v < 0 then return 0 end
    if v > 255 then return 255 end
    return v
end

local function IndexOf(list, value)
    for i, v in ipairs(list) do
        if v == value then return i end
    end
    return nil
end

function GetBright(k, name) return Cfg.br[k][name] or DEF_BRIGHT end
function GetSpeed(k, name) return Cfg.sp[k][name] or DEF_SPEED end

-- Nacteni a ulozeni nastaveni ----------------------------------------------
--
-- Klice v NVS (jmenny prostor "xmas"):
--   fx1, fx2          - efekt pasku
--   c1, c2            - pocet LED pasku
--   b1_<efekt> ...    - jas efektu na pasku 1 (b2_ pro pasek 2)
--   r1_<efekt> ...    - rychlost efektu na pasku 1, 1..100 (r2_ pro pasek 2)

local Dirty = {}       -- zmenene klice, ktere se maji ulozit

local function NvsRead(key)
    local ok, val = pcall(nvs.read, "xmas", key)
    if ok then return val end
    return nil
end

local function LoadCfg()
    for k = 1, 2 do
        local fx = NvsRead("fx" .. k)
        if fx ~= nil and IndexOf(FX_NAMES, fx) then Cfg.fx[k] = fx end

        local c = NvsRead("c" .. k)
        if type(c) == "number" and c >= 1 and c <= MAX_LEDS then Cfg.cnt[k] = c end

        for _, name in ipairs(FX_NAMES) do
            local b = NvsRead("b" .. k .. "_" .. name)
            if IndexOf(BRIGHT_VALUES, b) then Cfg.br[k][name] = b end
            local s = NvsRead("r" .. k .. "_" .. name)
            if IndexOf(SPEED_VALUES, s) then Cfg.sp[k][name] = s end
        end
    end
end

local function MarkDirty(key, value) Dirty[key] = value end

function SaveCfg()
    for key, value in pairs(Dirty) do
        local ok, err = pcall(nvs.write, "xmas", key, value)
        if not ok then print("NVS " .. key .. ": " .. tostring(err)) end
    end
    Dirty = {}
end

-- Efekty ----------------------------------------------------------------------

local FxModules = {}

local function OffFx(n)
    return { Frame = function(px) for i = 0, n - 1 do px(i, 0, 0, 0) end end }
end

-- Efekty se nacitaji ze souboru az ve chvili, kdy jsou potreba, a v pameti
-- zustanou jen ty, ktere prave nektery pasek pouziva (setri pamet pro wifi).
-- Nacitani probiha jen v hlavni smycce mezi snimky (neopixel nevysila).
local function UsedBy(name)
    for _, s in ipairs(Strips or {}) do
        if s.FxMod == name then return true end
    end
    return false
end

local function CreateFx(name, n, s)
    local mod = FxModules[name]
    if mod == nil and name ~= "Vyp" and name ~= "Auto" then
        thread.sleepms(5)   -- at neopixel urcite dovysila
        local ok, res = pcall(function() return LoadLua("/fx_" .. string.lower(name) .. ".lua")() end)
        if ok then
            mod = res
        else
            print("Nelze nacist fx_" .. string.lower(name) .. ": " .. tostring(res))
        end
    end
    if s ~= nil then s.FxMod = name end
    -- moduly, ktere uz zadny pasek nepouziva, zahodit
    for key in pairs(FxModules) do
        if not UsedBy(key) then FxModules[key] = nil end
    end
    if mod == nil then return OffFx(n) end
    if s == nil or s.FxMod == name then FxModules[name] = mod end
    return mod.New(n)
end

-- Pozadavek na zmenu efektu (vola se z menu). Samotne vytvoreni efektu
-- probehne az ve vlakne pasku, aby obsluha enkoderu delala co nejmene.
function SetEffect(s, name)
    s.Pending = name
end

-- Pozadavek na zmenu poctu LED (vola se z menu)
function SetCount(s, count)
    s.PendingCount = count
end

-- Skutecne prepnuti efektu (vola se jen z vlakna pasku nebo pri startu).
-- Nastavi i jas a rychlost ulozene pro tento efekt a pasek.
local function ApplyEffect(s, name)
    s.FxName = name
    s.Bright = GetBright(s.K, name)
    s.Speed = GetSpeed(s.K, name) / 10
    s.Auto = (name == "Auto")
    if s.Auto then
        s.AutoIdx = 1
        s.AutoNext = s.Frames + AUTO_FRAMES
        s.Fx = CreateFx(AUTO_LIST[1], s.Count, s)
    else
        s.Fx = CreateFx(name, s.Count, s)
    end
end

-- Zhasne vsechny LED, ktere muze pasek mit (i za koncem nastaveneho poctu)
local function ClearAll(s)
    for i = 0, MAX_LEDS - 1 do s.Neo:setPixel(i, 0, 0, 0) end
end

-- Pasky -----------------------------------------------------------------------
-- Neopixel se pripoji vzdy na MAX_LEDS, efekt kresli jen na s.Count LED.
-- Diky tomu jde pocet LED menit za behu bez noveho neopixel.attach.

local function NewStrip(k, gpio)
    local s = { K = k, Count = Cfg.cnt[k], T = 0, Frames = 0 }
    s.Neo = neopixel.attach(neopixel.WS2812B, gpio, MAX_LEDS)
    s.Px = function(i, r, g, b)
        local f = s.Bright / 100
        s.Neo:setPixel(i, Clamp(r * f), Clamp(g * f), Clamp(b * f))
    end
    ApplyEffect(s, Cfg.fx[k])
    return s
end

-- Jeden snimek pasku s
local function Step(s)
    local count = s.PendingCount
    if count ~= nil then
        s.PendingCount = nil
        s.Count = count
        ClearAll(s)
        if s.Pending == nil then s.Pending = s.FxName end
    end

    -- Prepnuti efektu (cte soubor z flash) az 0,4 s po posledni zmene, aby se
    -- pri rychlem otaceni enkoderem nenacitalo zbytecne a behem preruseni enkoderu
    local pending = s.Pending
    if pending ~= nil and os.clock() - LastInput > 0.4 then
        s.Pending = nil
        local ok, err = pcall(ApplyEffect, s, pending)
        if not ok then print("Chyba prepnuti " .. tostring(pending) .. ": " .. tostring(err)) end
    end

    if s.Preview or (s.PreviewUntil ~= nil and os.clock() < s.PreviewUntil) then
        -- Nahled delky pasku (pri nastavovani poctu LED):
        -- vsechny hvezdy zelene, posledni cervene, polovicni jas
        for i = 0, s.Count - 2 do s.Neo:setPixel(i, 0, PREVIEW_LEVEL, 0) end
        s.Neo:setPixel(s.Count - 1, PREVIEW_LEVEL, 0, 0)
    else
        local ok, err = pcall(s.Fx.Frame, s.Px, s.T, s.Speed)
        if not ok then
            print("Chyba efektu " .. tostring(s.FxName) .. ": " .. tostring(err))
            -- pri nedostatku pameti efekt nechat (zkusi se znovu), jinak zhasnout
            if tostring(err):find("memory") then collectgarbage() else s.Fx = OffFx(s.Count) end
        end
    end
    s.Neo:update()

    s.T = s.T + s.Speed
    s.Frames = s.Frames + 1

    if s.Auto and s.Frames >= s.AutoNext then
        s.AutoIdx = s.AutoIdx % #AUTO_LIST + 1
        s.AutoNext = s.Frames + AUTO_FRAMES
        s.Fx = CreateFx(AUTO_LIST[s.AutoIdx], s.Count, s)
    end
end

-- Start -----------------------------------------------------------------------
--
-- POZOR: Lua RTOS pri praci s flash (cteni/zapis souboru, NVS) vypina cache.
-- Kdyz v tu chvili prijde preruseni od neopixelu (RMT) nebo enkoderu, deska
-- spadne ("Cache disabled but cached memory region accessed").
-- Proto: vse ze souboru se nacte PRED spustenim pasku a menu,
-- a pri ukladani do NVS se pasky na chvili pozastavi (Paused = true).
-- Pred nahravanim souboru pres wcc staci v konzoli napsat: Paused = true

Paused = false
LastInput = 0

LoadCfg()

collectgarbage("setpause", 120)   -- uklizet pamet casteji (vychozi 200 nechava hodne smeti)
collectgarbage()

local menuOk, menuMod = pcall(function() return LoadLua("/menu.lua")() end)
if menuOk then Menu = menuMod else print("Menu: " .. tostring(menuMod)) end

Strip1 = NewStrip(1, pio.GPIO12)
Strip2 = NewStrip(2, pio.GPIO14)
Strips = { Strip1, Strip2 }

-- Menu (enkoder A=34, B=35, tlacitko=32; OLED SSD1306 na I2C 0x3C) -------------
-- Otoceni pri editaci hodnoty se projevi hned (ValueChange),
-- potvrzeni tlacitkem nastaveni ulozi (ValueChanged).

SaveRequested = false

local function Save() SaveRequested = true LastInput = os.clock() end

-- Obal obsluhy zmeny hodnoty: chyby se vypisou na konzoli
-- a neshodi obsluhu enkoderu.
local function Safe(fn)
    return function(i, v)
        local ok, err = pcall(fn, v)
        if not ok then print("Menu: " .. tostring(err)) end
    end
end

local function Row(text, values, value, onChange)
    return { Text = text, Values = values, SelIndex = IndexOf(values, value) or 1,
             ValueChange = Safe(onChange), ValueChanged = Save }
end

MainMenu = {}
ConfigMenu = {}

-- Radky hlavniho menu pro pasek k: efekt, jas, rychlost (radky 3k-2 .. 3k)
local function StripRows(k)
    local s = Strips[k]
    local rowFx, rowBr, rowSp = 3 * k - 2, 3 * k - 1, 3 * k

    MainMenu[rowFx] = Row("Pasek " .. k, FX_NAMES, Cfg.fx[k], function(v)
        Cfg.fx[k] = v
        MarkDirty("fx" .. k, v)
        SetEffect(s, v)
        -- jas a rychlost zobrazit podle ulozenych hodnot noveho efektu
        MainMenu[rowBr].SelIndex = IndexOf(BRIGHT_VALUES, GetBright(k, v)) or 1
        MainMenu[rowSp].SelIndex = IndexOf(SPEED_VALUES, GetSpeed(k, v)) or 1
        if Menu.MenuList == MainMenu then
            Menu.RefreshRow(rowBr)
            Menu.RefreshRow(rowSp)
        end
    end)

    MainMenu[rowBr] = Row("Jas " .. k, BRIGHT_VALUES, GetBright(k, Cfg.fx[k]), function(v)
        local name = Cfg.fx[k]
        Cfg.br[k][name] = v
        MarkDirty("b" .. k .. "_" .. name, v)
        s.Bright = v
    end)

    MainMenu[rowSp] = Row("Rychl " .. k, SPEED_VALUES, GetSpeed(k, Cfg.fx[k]), function(v)
        local name = Cfg.fx[k]
        Cfg.sp[k][name] = v
        MarkDirty("r" .. k .. "_" .. name, v)
        s.Speed = v / 10
    end)
end

StripRows(1)
StripRows(2)

MainMenu[7] = { Text = "Konfig", Values = {">"}, SelIndex = 1,
                Action = function() Menu.SetList(ConfigMenu, 1) end }

for k = 1, 2 do
    ConfigMenu[k] = Row("LED " .. k, COUNT_VALUES, Cfg.cnt[k], function(v)
        Cfg.cnt[k] = v
        MarkDirty("c" .. k, v)
        SetCount(Strips[k], v)
    end)
    -- Behem editace poctu LED pasek ukazuje nahled delky
    ConfigMenu[k].EditStart = function() Strips[k].Preview = true end
    ConfigMenu[k].EditEnd = function() Strips[k].Preview = false end
end

-- Wifi: zmena se projevi az po restartu (wifi musi startovat jako prvni),
-- po potvrzeni ji hlavni smycka ulozi a desku restartuje
ConfigMenu[3] = { Text = "WiFi", Values = {"Zap", "Vyp"}, SelIndex = WIFI and 1 or 2,
                  ValueChanged = function(i, v)
                      local want = (v == "Zap")
                      if want ~= WIFI then WifiRequested = want end
                  end }

ConfigMenu[4] = { Text = "Zpet", Values = {"<"}, SelIndex = 1,
                  Action = function() Menu.SetList(MainMenu, 7) end }

if Menu ~= nil then
    -- Kazdy pohyb enkoderu si poznamename, aby se neukladalo pri otaceni
    local orig = Menu.EncoderCallback
    Menu.EncoderCallback = function(dir, counter, button)
        LastInput = os.clock()
        orig(dir, counter, button)
    end

    local ok, err = pcall(Menu.Init, pio.GPIO34, pio.GPIO35, pio.GPIO32, MainMenu)
    if not ok then print("Menu: " .. tostring(err)) end
end

-- Zmena hodnoty z webu: stejne jako otoceni enkoderem a potvrzeni.
-- list/row = radek menu, value = nova hodnota (musi byt v seznamu hodnot).
function WebSet(list, row, value)
    local item = list[row]
    local idx = IndexOf(item.Values, value)
    if idx == nil then return false end
    item.SelIndex = idx
    item.ValueChange(idx, value)
    if Menu ~= nil and Menu.MenuList == list then Menu.RefreshRow(row) end
    SaveRequested = true
    LastInput = os.clock()
    return true
end

-- Stavovy radek (spodni oranzovy pruh displeje) -------------------------------
-- Prednost ma kratka zprava (Status), jinak aktualni efekt pasku v rezimu Auto,
-- jinak stav wifi.
local stMsg, stUntil, stLast = nil, 0, nil

function Status(text, sec)
    stMsg, stUntil = text, os.clock() + (sec or 2)
    stLast = nil
end

local function StatusText()
    if stMsg ~= nil and os.clock() < stUntil then return stMsg end
    local a = {}
    for k, s in ipairs(Strips) do
        if s.Auto then a[#a + 1] = (s.FxMod or "?") end
    end
    if #a == 1 then return "Auto: " .. a[1] end
    if #a == 2 then return a[1] .. " / " .. a[2] end
    if not WIFI then return "WiFi vypnuta" end
    if Web == nil then return "WiFi chyba" end
    return "WiFi 192.168.4.1"
end

function UpdateStatus()
    if Menu == nil then return end
    local t = StatusText()
    if t ~= stLast then
        stLast = t
        Menu.Status(t)
    end
end

-- Zmena zapnuti wifi: ulozit a restartovat (wifi se spousti jen pri startu)
function ApplyWifi()
    local want = WifiRequested
    WifiRequested = nil
    if SaveRequested then SaveRequested = false SaveCfg() end
    thread.sleepms(20)
    pcall(nvs.write, "xmas", "wifi", want and 1 or 0)
    if Menu ~= nil then Menu.Status("Restart...") end
    thread.sleepms(800)
    os.exit()
end

-- Hlavni smycka: jedno vlakno kresli oba pasky, obsluhuje web a uklada.
-- (Jedno vlakno misto tri setri pamet, kterou potrebuje wifi.)
-- Ukladani do NVS az 3 s po posledni zmene, mezi snimky, kdy neopixel
-- zrovna nevysila.
collectgarbage()
thread.start(function()
    while true do
        if Paused then
            thread.sleepms(FRAME_MS)
        else
            local t0 = os.clock()
            -- chyba (napr. dosla pamet) nesmi ukoncit vlakno, jinak by retez zamrzl
            local ok, err = pcall(Step, Strip1)
            if ok then ok, err = pcall(Step, Strip2) end
            if not ok then print("Smycka: " .. tostring(err)) collectgarbage() end
            if Web ~= nil then
                local ok, err = pcall(Web.Poll)
                if not ok then print("Web: " .. tostring(err)) end
            end
            if SaveRequested and os.clock() - LastInput > 3 then
                SaveRequested = false
                thread.sleepms(20)
                SaveCfg()
                Status("Ulozeno", 2)
            end
            if WifiRequested ~= nil and os.clock() - LastInput > 1 then
                ApplyWifi()
            end
            if Strip1.Frames % 25 == 0 then pcall(UpdateStatus) end
            -- zbytek snimku dospat (kresleni obou pasku zabere cast snimku)
            local rest = FRAME_MS - math.floor((os.clock() - t0) * 1000)
            thread.sleepms(rest > 2 and rest or 2)
        end
    end
end)

print("Xmas bezi. Pasek 1: " .. Cfg.fx[1] .. " (" .. Cfg.cnt[1] .. " LED), pasek 2: "
      .. Cfg.fx[2] .. " (" .. Cfg.cnt[2] .. " LED)")
print("Wifi: " .. (Web and "ChristmasLights, http://192.168.4.1" or "vypnuta") .. ", volna pamet " .. os.stats("mem"))
