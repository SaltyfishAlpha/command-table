import Testing
@testable import CommandCore

@Suite("Grid2D")
final class Grid2DTest {

    @Test func testInitialization() {
        let grid1 = Grid2D(width: 3, depth: 2, initialValue: 0)
        #expect(grid1.width == 3)
        #expect(grid1.depth == 2)
        for z in 0..<grid1.depth {
            for x in 0..<grid1.width {
                #expect(grid1[x, z] == 0)
            }
        }
        
        let grid2 = Grid2D<Int>(width: 2, depth: 3) { x, z in
            return x + z * 10
        }
        #expect(grid2.width == 2)
        #expect(grid2.depth == 3)
        for z in 0..<grid2.depth {
            for x in 0..<grid2.width {
                #expect(grid2[x, z] == x + z * 10)
            }
        }
    }

    @Test func testSubscript() {
        var grid = Grid2D(width: 2, depth: 2, initialValue: 0)
        grid[0, 0] = 1
        grid[1, 0] = 2
        grid[0, 1] = 3
        grid[1, 1] = 4
        
        #expect(grid[0, 0] == 1)
        #expect(grid[1, 0] == 2)
        #expect(grid[0, 1] == 3)
        #expect(grid[1, 1] == 4)
    }

    @Test func testCopyOnWrite() {
        var grid1 = Grid2D(width: 2, depth: 2, initialValue: 0)
        let grid2 = grid1 // copy grid1 to grid2
        
        grid1[0, 0] = 1
        #expect(grid1[0, 0] == 1)
        #expect(grid2[0, 0] == 0) // grid2 should remain unchanged
    }

    @Test func edgeCases() {
        let grid = Grid2D(width: 1, depth: 1, initialValue: 42)
        #expect(grid[0, 0] == 42)

        let grid2 = Grid2D(width: 0, depth: 0, initialValue: 0)
        #expect(grid2.width == 0)

        let grid3 = Grid2D(width: 1, depth: 5, initialValue: 7)
        #expect(grid3[0, 0] == 7)
    }

    @Test func testEquatable() {
        let grid1 = Grid2D(width: 2, depth: 2, initialValue: 0)
        var grid2 = Grid2D(width: 2, depth: 2, initialValue: 0)
        #expect(grid1 == grid2)

        grid2[0, 0] = 1
        #expect(grid1 != grid2)
    }
}