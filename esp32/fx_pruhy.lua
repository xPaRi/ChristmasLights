-- Pruhy: cerveno-bile pruhy jako vanocni lizatko, pomalu se posouvaji
local W = 3     -- sirka pruhu v LED

return {
    New = function(n)
        return { Frame = function(px, t, dt)
            for i = 0, n - 1 do
                local s = math.sin((i + t * 0.007) * math.pi / W) * 3
                if s > 1 then s = 1 elseif s < -1 then s = -1 end
                local a = (s + 1) / 2          -- 1 = cervena, 0 = bila
                px(i, 255, 200 * (1 - a), 200 * (1 - a))
            end
        end }
    end
}
