-- wifi.lua - ovladani retezu z mobilu pres otevrenou wifi "ChristmasLights"
--
-- Deska vytvori vlastni wifi (AP) bez hesla, adresa 192.168.4.1.
-- Captive DNS posle vsechny domeny na desku, takze telefon po pripojeni
-- sam nabidne stranku ("Prihlasit se k siti"); jinak http://192.168.4.1
--
-- Webovy server je jednoduchy a neblokujici: W.Poll() se vola z hlavni smycky
-- pasku jednou za snimek a vyridi nejvyse jeden pozadavek.
-- Stranka je ulozena v pameti (ne v souboru), protoze cteni z flash
-- za behu neopixelu shodi desku (viz xmas.lua).
--
-- API (vse GET, odpoved JSON se stavem):
--   /s                      - stav
--   /set?k=1&fx=Duha        - efekt pasku k
--   /set?k=1&br=50          - jas (1..100)
--   /set?k=1&sp=30          - rychlost (1..100)
--   /set?k=1&cnt=20         - pocet LED (1..MAX_LEDS), pasek kratce ukaze nahled delky

local W = {}

W.SSID = "ChristmasLights"

local socket, srv

-- Spusti AP a server. Musi se volat PRED pripojenim pasku a menu.
-- Ochrana proti boot smycce: pred startem zapise do NVS priznak "wfTry";
-- kdyz start desku shodi, pri dalsim bootu se wifi preskoci.
W.Start = function()
    local ok, try = pcall(nvs.read, "xmas", "wfTry")
    if ok and try == 1 then
        print("Wifi: minuly start selhal, tentokrat se preskakuje")
        pcall(nvs.write, "xmas", "wfTry", 0)
        return false
    end
    pcall(nvs.write, "xmas", "wfTry", 1)

    net.wf.setup(net.wf.mode.AP, W.SSID, "")
    net.wf.start()
    pcall(net.service.captivedns.start)

    -- socket.core misto socket (bez Lua nadstavby, mene pameti)
    socket = require("socket.core")
    srv = assert(socket.tcp())
    srv:setoption("reuseaddr", true)
    assert(srv:bind("*", 80))
    assert(srv:listen(4))
    srv:settimeout(0)

    pcall(nvs.write, "xmas", "wfTry", 0)
    return true
end

-- Stav jako JSON
local function Q(s) return '"' .. s .. '"' end

local function State()
    local fx, br, sp, cnt = {}, {}, {}, {}
    for k = 1, 2 do
        local name = Cfg.fx[k]
        fx[k] = Q(name)
        br[k] = GetBright(k, name)
        sp[k] = GetSpeed(k, name)
        cnt[k] = Cfg.cnt[k]
    end
    local names = {}
    for i, n in ipairs(FX_NAMES) do names[i] = Q(n) end
    return '{"fx":[' .. table.concat(fx, ",") .. '],"br":[' .. table.concat(br, ",")
        .. '],"sp":[' .. table.concat(sp, ",") .. '],"cnt":[' .. table.concat(cnt, ",")
        .. '],"max":' .. MAX_LEDS .. ',"names":[' .. table.concat(names, ",") .. ']}'
end

local function Unescape(s)
    s = s:gsub("+", " ")
    return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function Apply(query)
    local p = {}
    for key, val in query:gmatch("([^&=]+)=([^&]*)") do p[key] = Unescape(val) end
    local k = tonumber(p.k)
    if k ~= 1 and k ~= 2 then return end
    if p.fx then WebSet(MainMenu, 3 * k - 2, p.fx) end
    if p.br then WebSet(MainMenu, 3 * k - 1, tonumber(p.br)) end
    if p.sp then WebSet(MainMenu, 3 * k, tonumber(p.sp)) end
    if p.cnt then
        if WebSet(ConfigMenu, k, tonumber(p.cnt)) then
            Strips[k].PreviewUntil = os.clock() + 3
        end
    end
end

local PAGE

local function Handle(path)
    local route, query = path:match("^([^?]*)%??(.*)$")
    if route == "/set" then
        Apply(query)
        return State(), "application/json"
    elseif route == "/s" then
        return State(), "application/json"
    end
    -- cokoliv jineho (i kontrola pripojeni telefonu) dostane stranku
    return PAGE, "text/html; charset=utf-8"
end

-- Rozpracovany pozadavek: klient, prvni radek, zbytek nedoctene radky,
-- cas, kdy to vzdat. Cte se bez cekani, po kouskach v kazdem snimku,
-- aby pomaly telefon nezdrzoval kresleni.
local cli, first, part, deadline

local function Drop()
    if cli ~= nil then cli:close() end
    cli, first, part = nil, nil, ""
end

-- Vyridi nejvyse jeden pozadavek; nikdy neceka na data
W.Poll = function()
    if srv == nil then return end
    if cli == nil then
        cli = srv:accept()
        if cli == nil then return end
        cli:settimeout(0)
        first, part, deadline = nil, "", os.clock() + 3
    end
    while true do
        local line, err, rest = cli:receive("*l")
        if line == nil then
            part = part .. (rest or "")
            if err ~= "timeout" or os.clock() > deadline then Drop() end
            return                          -- dalsi data v pristim snimku
        end
        line = part .. line
        part = ""
        if first == nil then
            first = line
        elseif line == "" then
            break                           -- konec hlavicky
        end
    end
    local c = cli
    cli = nil
    local path = first:match("^GET%s+(%S+)") or "/"
    local ok, body, ctype = pcall(Handle, path)
    if not ok then
        print("Web: " .. tostring(body))
        body, ctype = "chyba", "text/plain"
    end
    c:settimeout(2)
    c:send("HTTP/1.1 200 OK\r\nContent-Type: " .. ctype
        .. "\r\nCache-Control: no-store\r\nConnection: close\r\nContent-Length: "
        .. #body .. "\r\n\r\n")
    c:send(body)
    c:close()
end

PAGE = [[<!DOCTYPE html><html lang="cs"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Vánoční řetěz</title><style>
body{margin:0;font-family:system-ui,sans-serif;background:#0b1320;color:#e8eef6}
h1{font-size:20px;margin:0;padding:16px;text-align:center;background:#123a2a}
.c{background:#16212f;margin:12px;padding:14px;border-radius:14px}
h2{font-size:17px;margin:0 0 10px}
.fx{display:grid;grid-template-columns:repeat(3,1fr);gap:6px}
.fx button{padding:11px 2px;border:0;border-radius:9px;background:#25354b;color:#e8eef6;font-size:14px}
.fx button.on{background:#c0392b;color:#fff;font-weight:600}
label{display:flex;justify-content:space-between;margin:16px 0 2px;font-size:15px}
input[type=range]{width:100%;height:34px;accent-color:#e5b33a}
.n{display:flex;align-items:center;justify-content:space-between;margin-top:6px}
.n button{width:48px;height:42px;font-size:22px;border:0;border-radius:9px;background:#25354b;color:#fff}
.n b{font-size:20px}
#st{text-align:center;font-size:13px;color:#8a9bb0;padding:6px 0 18px}
</style></head><body><h1>🎄 Vánoční řetěz</h1><div id="m"></div><div id="st"></div><script>
var L={Trpyt:"Třpyt",Svicka:"Svíčka",CerZel:"Červ.-zel.",Honic:"Honička",Ohen:"Oheň",Snih:"Sníh",
Hvezdy:"Hvězdy",Zarovka:"Žárovky",Polar:"Polár",Tepla:"Teplá",Vyp:"Vypnuto"},S,B=0,T={},D={};
function $(i){return document.getElementById(i)}
function st(t){$('st').textContent=t}
function q(u){return fetch(u).then(function(r){return r.json()}).then(function(d){S=d;draw();st('')})
.catch(function(){st('Řetěz neodpovídá, jsi připojený k wifi ChristmasLights?')})}
function set(k,p,v){q('/set?k='+k+'&'+p+'='+encodeURIComponent(v))}
function lazy(k,p,v){var id=k+p;D[id]=Date.now();clearTimeout(T[id]);T[id]=setTimeout(function(){set(k,p,v)},250)}
function busy(id){return Date.now()-(D[id]||0)<1000}
function fx(k,n){['br','sp'].forEach(function(p){clearTimeout(T[k+p]);D[k+p]=0});set(k,'fx',n)}
function build(){var h='';for(var k=1;k<3;k++){h+='<div class="c"><h2>Pásek '+k+'</h2><div class="fx">';
S.names.forEach(function(n){h+='<button id="f'+k+n+'" onclick="fx('+k+',\''+n+'\')">'+(L[n]||n)+'</button>'});
h+='</div><label>Jas<b id="bv'+k+'"></b></label><input type="range" min="1" max="100" id="br'+k+'" '+
'oninput="$(\'bv'+k+'\').textContent=this.value+\' %\';lazy('+k+',\'br\',this.value)">'+
'<label>Rychlost<b id="sv'+k+'"></b></label><input type="range" min="1" max="100" id="sp'+k+'" '+
'oninput="$(\'sv'+k+'\').textContent=this.value;lazy('+k+',\'sp\',this.value)">'+
'<label>Počet hvězd</label><div class="n"><button onclick="cnt('+k+',-1)">−</button><b id="cv'+k+'"></b>'+
'<button onclick="cnt('+k+',1)">+</button></div></div>'}$('m').innerHTML=h;B=1}
function cnt(k,d){var v=S.cnt[k-1]+d;if(v<1||v>S.max)return;S.cnt[k-1]=v;$('cv'+k).textContent=v;lazy(k,'cnt',v)}
function draw(){if(!B)build();for(var k=1;k<3;k++){S.names.forEach(function(n){
$('f'+k+n).className=(S.fx[k-1]==n)?'on':''});
if(!busy(k+'br')){$('br'+k).value=S.br[k-1];$('bv'+k).textContent=S.br[k-1]+' %'}
if(!busy(k+'sp')){$('sp'+k).value=S.sp[k-1];$('sv'+k).textContent=S.sp[k-1]}
$('cv'+k).textContent=S.cnt[k-1]}}
q('/s');setInterval(function(){if(!document.hidden)q('/s')},10000);
</script></body></html>]]

return W
