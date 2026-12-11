-- Ohen: zjednoduseny algoritmus Fire2012
return {
    New = function(n)
        local heat = {}
        for i = 0, n - 1 do heat[i] = 0 end
        local acc = 0
        local cooling = 550 // n + 2

        local function Step()
            for i = 0, n - 1 do
                heat[i] = heat[i] - math.random(0, cooling)
                if heat[i] < 0 then heat[i] = 0 end
            end
            for k = n - 1, 2, -1 do
                heat[k] = (heat[k - 1] + heat[k - 2] * 2) // 3
            end
            if math.random(0, 255) < 120 then
                local y = math.random(0, math.min(6, n - 1))
                heat[y] = heat[y] + math.random(160, 255)
                if heat[y] > 255 then heat[y] = 255 end
            end
        end

        return { Frame = function(px, t, dt)
            acc = acc + dt
            while acc >= 3 do Step() acc = acc - 3 end

            for i = 0, n - 1 do
                local t192 = heat[i] * 191 // 255
                local ht = (t192 % 64) * 4
                if t192 > 128 then
                    px(i, 255, 255, ht)
                elseif t192 > 64 then
                    px(i, 255, ht, 0)
                else
                    px(i, ht, 0, 0)
                end
            end
        end }
    end
}
