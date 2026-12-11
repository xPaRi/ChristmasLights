-- Meteor: svetelna hlava s dohasinajicim ohonem
return {
    New = function(n)
        local buf = {}
        for i = 0, n - 1 do buf[i] = 0 end
        local pos = 0
        local cr, cg, cb = 200, 220, 255

        return { Frame = function(px, t, dt)
            local f = 1 - 0.06 * dt
            if f < 0 then f = 0 end
            for i = 0, n - 1 do
                if math.random() < 0.6 then buf[i] = buf[i] * f end
            end

            local h = math.floor(pos)
            if h >= 0 and h < n then buf[h] = 1 end

            pos = pos + 0.08 * dt
            if pos > 2 * n then
                pos = 0
                if math.random() < 0.5 then
                    cr, cg, cb = 200, 220, 255
                else
                    cr, cg, cb = Wheel(math.random(0, 255))
                end
            end

            for i = 0, n - 1 do
                local v = buf[i]
                px(i, cr * v, cg * v, cb * v)
            end
        end }
    end
}
