-- Duha posouvajici se po retezu
return {
    New = function(n)
        return { Frame = function(px, t, dt)
            for i = 0, n - 1 do px(i, Wheel(i * 256 // n + t // 3)) end
        end }
    end
}
