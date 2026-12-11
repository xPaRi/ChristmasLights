-- Zima: ledove modra a bila se pomalu prelevaji, obcas zajiskri
return {
    New = function(n)
        local buf = {}
        for i = 0, n - 1 do buf[i] = 0 end

        return { Frame = function(px, t, dt)
            local f = 1 - 0.1 * dt
            if f < 0 then f = 0 end
            for i = 0, n - 1 do
                local w = 0.5 + 0.5 * math.sin(i * 0.4 + t * 0.003)
                local r, g, b = 200 * w, 80 + 140 * w, 255
                local s = buf[i] * f
                if math.random() < 0.0003 * dt then s = 1 end
                buf[i] = s
                local l = 0.35
                px(i, r * l + 255 * s, g * l + 255 * s, b * l + 255 * s)
            end
        end }
    end
}
