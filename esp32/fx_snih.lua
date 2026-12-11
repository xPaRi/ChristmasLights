-- Snih: tmave modre pozadi a nahodne bile jiskry
return {
    New = function(n)
        local buf = {}
        for i = 0, n - 1 do buf[i] = 0 end

        return { Frame = function(px, t, dt)
            local f = 1 - 0.1 * dt
            if f < 0 then f = 0 end
            for i = 0, n - 1 do
                local v = buf[i] * f
                if math.random() < 0.004 * dt then v = 1 end
                buf[i] = v
                px(i, 255 * v, 255 * v, 12 + 243 * v)
            end
        end }
    end
}
