-- Ples: disko, nahodne jasne barvy se prestridaji v rytmu
return {
    New = function(n)
        local cr, cg, cb = {}, {}, {}
        local acc = 1000   -- hned v prvnim snimku vybrat barvy

        return { Frame = function(px, t, dt)
            acc = acc + dt
            if acc >= 50 then
                acc = 0
                for i = 0, n - 1 do
                    if math.random() < 0.2 then
                        cr[i], cg[i], cb[i] = 0, 0, 0
                    else
                        cr[i], cg[i], cb[i] = Wheel(math.random(0, 255))
                    end
                end
            end
            for i = 0, n - 1 do px(i, cr[i], cg[i], cb[i]) end
        end }
    end
}
