-- Stopa: hvezdy se postupne rozsveci jedna po druhe, chvili sviti,
-- pak postupne zhasnou; v dalsim kole jina barva
local PAL = { {255, 0, 0}, {0, 220, 0}, {255, 150, 0}, {0, 60, 255}, {255, 255, 255}, {170, 0, 255} }
local HOLD = 1500   -- jak dlouho sviti cely retez (jednotky casu efektu, pri rychlosti 30 asi 10 s)

return {
    New = function(n)
        local mode, pos, wait = 1, 0, 0     -- 1 rozsveceni, 2 svit, 3 zhasinani, 4 pauza
        local ci = math.random(1, #PAL)

        return { Frame = function(px, t, dt)
            if mode == 1 then
                pos = pos + 0.02 * dt
                if pos >= n then pos, mode, wait = n, 2, 0 end
            elseif mode == 2 then
                wait = wait + dt
                if wait >= HOLD then mode, pos = 3, 0 end
            elseif mode == 3 then
                pos = pos + 0.02 * dt
                if pos >= n then pos, mode, wait = n, 4, 0 end
            else
                wait = wait + dt
                if wait >= HOLD / 2 then
                    mode, pos = 1, 0
                    ci = ci % #PAL + 1
                end
            end

            local c = PAL[ci]
            for i = 0, n - 1 do
                local l      -- jas hvezdy 0..1, hvezda na hrane se rozsveci plynule
                if mode == 1 then
                    l = pos - i
                elseif mode == 2 then
                    l = 1
                elseif mode == 3 then
                    l = 1 - (pos - i)
                else
                    l = 0
                end
                if l > 1 then l = 1 elseif l < 0 then l = 0 end
                px(i, c[1] * l, c[2] * l, c[3] * l)
            end
        end }
    end
}
