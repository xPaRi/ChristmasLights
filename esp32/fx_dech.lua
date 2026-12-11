-- Dech: cely pasek pomalu "dycha", s kazdym nadechem jina barva
local PAL = { {255, 0, 0}, {0, 255, 0}, {255, 160, 0}, {255, 255, 255}, {0, 60, 255} }
local PERIOD = 600

return {
    New = function(n)
        return { Frame = function(px, t, dt)
            local ph = t % PERIOD
            local l = (1 - math.cos(ph * 2 * math.pi / PERIOD)) / 2
            l = l * l * 0.95 + 0.05
            local c = PAL[(t // PERIOD) % #PAL + 1]
            for i = 0, n - 1 do px(i, c[1] * l, c[2] * l, c[3] * l) end
        end }
    end
}
