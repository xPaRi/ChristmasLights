-- Spousti xmas.lua. Lua soubory se nacitaji bez ladicich informaci
-- (STRIP = true), coz setri asi tretinu pameti kodu - wifi ji potrebuje.
-- Pri hledani chyby nastav STRIP = false: chybova hlaseni pak ukazou cisla radku.
STRIP = true

function LoadLua(path)
    local f, err = loadfile(path)
    if f == nil then error(err) end
    if STRIP then f = assert(load(string.dump(f, true), "=" .. path)) end
    return f
end

LoadLua("/xmas.lua")()
