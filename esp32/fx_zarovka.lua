-- Zarovka: stare barevne zarovky, obcas nektera kratce zablika
local PAL = { {255, 0, 0}, {0, 200, 0}, {0, 40, 255}, {255, 170, 0}, {255, 60, 0} }

return {
    New = function(n)
        local fl = {}    -- zbyvajici "cas" blikani kazde zarovky
        for i = 0, n - 1 do fl[i] = 0 end

        return { Frame = function(px, t, dt)
            for i = 0, n - 1 do
                local l = 1
                if fl[i] > 0 then
                    fl[i] = fl[i] - dt
                    l = 0.15 + 0.85 * math.random()
                elseif math.random() < 0.0002 * dt then
                    fl[i] = 20 + math.random(0, 40)
                end
                local c = PAL[i % #PAL + 1]
                px(i, c[1] * l, c[2] * l, c[3] * l)
            end
        end }
    end
}
