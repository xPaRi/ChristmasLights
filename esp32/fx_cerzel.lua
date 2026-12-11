-- CerZel: stridani cervene a zelene s plynulym prolnutim
local PERIOD = 600

return {
    New = function(n)
        return { Frame = function(px, t, dt)
            local w = math.sin((t % PERIOD) * 2 * math.pi / PERIOD) * 3
            if w > 1 then w = 1 elseif w < -1 then w = -1 end
            w = (w + 1) / 2
            for i = 0, n - 1 do
                local a = w
                if i % 2 == 1 then a = 1 - w end
                px(i, 255 * a, 255 * (1 - a), 0)
            end
        end }
    end
}
