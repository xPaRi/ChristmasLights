-- Honicka (theater chase) s pomalu se menici barvou
return {
    New = function(n)
        return { Frame = function(px, t, dt)
            local q = (t // 12) % 3
            for i = 0, n - 1 do
                if i % 3 == q then
                    px(i, Wheel(t // 4 + i * 8))
                else
                    px(i, 0, 0, 0)
                end
            end
        end }
    end
}
