-- Vlna: barevne vlny jasu, ktere se vali po retezu sem a tam
return {
    New = function(n)
        return { Frame = function(px, t, dt)
            local offset = 25 * math.sin(t * 0.002)
            for i = 0, n - 1 do
                local w = 0.5 + 0.5 * math.sin(i * 0.6 - offset)
                w = 0.05 + 0.95 * w * w
                local r, g, b = Wheel(t * 0.2 + i * 4)
                px(i, r * w, g * w, b * w)
            end
        end }
    end
}
