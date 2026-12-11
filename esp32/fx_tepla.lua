-- Tepla bila, staticky
return {
    New = function(n)
        return { Frame = function(px, t, dt)
            for i = 0, n - 1 do px(i, 255, 140, 40) end
        end }
    end
}
