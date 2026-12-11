-- Trpyt: nahodne rozsvecovani hvezd ruznymi barvami (puvodni eff_2)
return {
    New = function(n)
        local lvl, dir, cr, cg, cb = {}, {}, {}, {}, {}
        for i = 0, n - 1 do lvl[i] = 0 dir[i] = 0 cr[i] = 0 cg[i] = 0 cb[i] = 0 end

        return { Frame = function(px, t, dt)
            for i = 0, n - 1 do
                if dir[i] > 0 then
                    lvl[i] = lvl[i] + 12 * dt
                    if lvl[i] >= 255 then lvl[i] = 255 dir[i] = -1 end
                elseif dir[i] < 0 then
                    lvl[i] = lvl[i] - 2 * dt
                    if lvl[i] <= 6 then lvl[i] = 6 dir[i] = 0 end
                elseif math.random() < 0.0015 * dt then
                    dir[i] = 1
                    repeat
                        cr[i] = math.random(0, 1) cg[i] = math.random(0, 1) cb[i] = math.random(0, 1)
                    until cr[i] + cg[i] + cb[i] > 0
                end
                local l = lvl[i]
                px(i, cr[i] * l, cg[i] * l, cb[i] * l)
            end
        end }
    end
}
