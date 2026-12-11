-- Svicka: teple nahodne mihotani
return {
    New = function(n)
        local b = {}
        for i = 0, n - 1 do b[i] = 0.7 end

        return { Frame = function(px, t, dt)
            for i = 0, n - 1 do
                local v = b[i] + (math.random() - 0.5) * 0.08 * dt
                if math.random() < 0.002 * dt then v = 0.35 end
                if v < 0.35 then v = 0.35 elseif v > 1 then v = 1 end
                b[i] = v
                px(i, 255 * v, 100 * v * v, 12 * v * v)
            end
        end }
    end
}
