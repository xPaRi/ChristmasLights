-- Polar: polarni zare, pomalu se prelevajici zelena, modra a fialova
local C1 = {0, 255, 60}     -- zelena
local C2 = {0, 110, 255}    -- modra
local C3 = {160, 0, 255}    -- fialova

local function Mix(a, b, x)
    return a[1] + (b[1] - a[1]) * x, a[2] + (b[2] - a[2]) * x, a[3] + (b[3] - a[3]) * x
end

return {
    New = function(n)
        return { Frame = function(px, t, dt)
            for i = 0, n - 1 do
                local x = (math.sin(i * 0.35 + t * 0.003) + math.sin(i * 0.17 - t * 0.0022 + 1.3) + 2) / 4
                local r, g, b
                if x < 0.5 then
                    r, g, b = Mix(C1, C2, x * 2)
                else
                    r, g, b = Mix(C2, C3, (x - 0.5) * 2)
                end
                local l = 0.5 + 0.5 * math.sin(i * 0.5 + t * 0.004 + 2)
                l = 0.15 + 0.85 * l * l
                px(i, r * l, g * l, b * l)
            end
        end }
    end
}
