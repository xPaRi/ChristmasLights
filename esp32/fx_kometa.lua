-- Kometa: hlava s ohonem se odrazi tam a zpet, pri odrazu zmeni barvu
return {
    New = function(n)
        local buf = {}
        for i = 0, n - 1 do buf[i] = 0 end
        local pos, dir = 0, 1
        local cr, cg, cb = Wheel(math.random(0, 255))

        return { Frame = function(px, t, dt)
            local f = 1 - 0.08 * dt
            if f < 0 then f = 0 end
            for i = 0, n - 1 do buf[i] = buf[i] * f end

            pos = pos + dir * 0.05 * dt
            if pos >= n - 1 then
                pos, dir = n - 1, -1
                cr, cg, cb = Wheel(math.random(0, 255))
            elseif pos <= 0 then
                pos, dir = 0, 1
                cr, cg, cb = Wheel(math.random(0, 255))
            end
            buf[math.floor(pos + 0.5)] = 1

            for i = 0, n - 1 do
                local v = buf[i]
                px(i, cr * v, cg * v, cb * v)
            end
        end }
    end
}
