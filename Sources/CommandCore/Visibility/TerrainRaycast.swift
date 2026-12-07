extension HeightMap {
    public func firstHit(_ ray: Ray, maxDistance: Double) -> Double? {
        precondition(maxDistance >= 0 && maxDistance.isFinite, "Max distance must be non-negative and finite.")

        // Step 1. turn into grid coordinate
        let (u0, v0) = gridCoordinate(x: ray.origin.x, z: ray.origin.z)
        let du = ray.direction.x / cellSize, dv = ray.direction.z / cellSize

        // Step 2. get t_enter, t_exit

        func slab(d: Double, coord: Double, upper: Double) -> (enter: Double, exit: Double)? {
            let enter, exit: Double
            if abs(d) < 1e-9 {
                guard coord <= upper && coord >= 0 else { return nil }
                enter = -Double.infinity
                exit = Double.infinity
            } else {
                let t1 = (0 - coord) / d, t2 = (upper - coord) / d
                enter = Swift.min(t1, t2)
                exit = Swift.max(t1, t2)
            }
            return (enter, exit)
        }

        guard let (u_enter, u_exit) = slab(d: du, coord: u0, upper: Double(width - 1)) else { return nil }
        guard let (v_enter, v_exit) = slab(d: dv, coord: v0, upper: Double(depth - 1)) else { return nil }

        let t_enter = Swift.max(0, u_enter, v_enter)
        let t_exit = Swift.min(maxDistance, u_exit, v_exit)
        guard t_enter <= t_exit else { return nil }

        // Step 3. get t-values
        var tValues: [Double] = [t_enter, t_exit]

        func addT(f0: Double, df: Double) {
            let ft = { (t: Double) in f0 + t * df }
            if abs(df) > 1e-9 {
                let f1  = ft(t_enter), f2 = ft(t_exit)
                let lo = Int(Swift.min(f1, f2).rounded(.up))
                let hi = Int(Swift.max(f1, f2).rounded(.down))

                for k in stride(from: lo, through: hi, by: 1) {
                    let t = (Double(k) - f0) / df
                    tValues.append(Swift.max(t_enter, Swift.min(t_exit, t)))
                }
            }
        }

        addT(f0: u0, df: du)
        addT(f0: v0, df: dv)
        addT(f0: u0-v0, df: du-dv)

        // Step 4. get intersection
        let eps = 1e-9

        func gap(_ t: Double) -> Double {
            let p = ray.point(at: t)
            return p.y - height(at: p.x, z: p.z)
        }

        tValues.sort()

        var prev = (t: tValues[0], d: gap(tValues[0]))
        if prev.d < -eps { return prev.t }

        for t in tValues.dropFirst() {
            let d = gap(t)
            if d < -eps {
                let s = Swift.min(1, Swift.max(0, prev.d / (prev.d - d)))
                return prev.t + s * (t - prev.t)
            }
            prev = (t, d)
        }
        return nil
    }

    public func firstHit(from a: SIMD3<Double>, to b: SIMD3<Double>) -> Double? {
        let dir = b - a
        let len = dir.length
        guard len != 0 else { return nil }
        return firstHit(Ray(origin: a, direction: dir), maxDistance: len)
    }
}