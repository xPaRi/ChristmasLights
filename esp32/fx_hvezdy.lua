-- Hvezdy: nocni nebe, kazda hvezda pomalu a nezavisle "dycha" teple bile
return {
    New = function(n)
        local ph, rate = {}, {}
        for i = 0, n - 1 do
            ph[i] = math.random()
            rate[i] = 0.5 + math.random()
        end

        return { Frame = function(px, t, dt)
            for i = 0, n - 1 do
                ph[i] = (ph[i] + rate[i] * 0.0012 * dt) % 1
                local w = 0.5 + 0.5 * math.sin(ph[i] * 2 * math.pi)
                local l = 0.12 + 0.88 * w * w
                px(i, 255 * l, 170 * l, 80 * l)
            end
        end }
    end
}
