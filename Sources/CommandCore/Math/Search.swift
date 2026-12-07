enum Search {
    // get max value from unimodal function f
    static func goldenSectionMax(lo: Double, hi: Double, iterations: Int, _ f: (Double) -> Double) -> Double {
        let r = (5.squareRoot() - 1) / 2
        var (a, b) = (lo, hi)
        var c = b - r * (b - a); var fc = f(c)
        var d = a + r * (b - a); var fd = f(d)

        for _ in 0..<iterations {
            if fc < fd {
                a = c; c = d
                fc = fd
                d = a + r * (b - a)
                fd = f(d)
            } else {
                b = d; d = c
                fd = fc
                c = b - r * (b - a)
                fc = f(c)
            }
        }
        return (a + b) / 2
    }

    static func bisect(lo: Double, hi: Double, iterations: Int, _ pred: (Double) -> Bool) -> Double {
        var lo = lo; var hi = hi
        let pLo = pred(lo)

        for _ in 0..<iterations {

            let mid = (lo + hi) / 2
            if pred(mid) == pLo {
                lo = mid
            } else {
                hi = mid
            }
        }
        return (lo + hi) / 2
    }
}