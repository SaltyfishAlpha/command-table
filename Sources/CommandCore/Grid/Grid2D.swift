public struct Grid2D<Element> {
    public let width: Int
    public let depth: Int
    private var elements: [Element]

    public init(width: Int, depth: Int, initialValue: Element) {
        precondition(width >= 0 && depth >= 0, "Width and depth must be greater than 0")
        self.width = width
        self.depth = depth
        self.elements = Array(repeating: initialValue, count: width * depth)
    }

    public init(width: Int, depth: Int, elementClosure: (Int, Int) -> Element) {
        precondition(width >= 0 && depth >= 0, "Width and depth must be greater than 0")

        self.width = width
        self.depth = depth
        self.elements = []
        self.elements.reserveCapacity(width * depth)
        for z in 0..<depth {
            for x in 0..<width {
                elements.append(elementClosure(x, z))
            }
        }
    }

    public subscript(x: Int, z: Int) -> Element {
        get {
            precondition(x >= 0 && x < width, "x index out of bounds")
            precondition(z >= 0 && z < depth, "z index out of bounds")
            return elements[z * width + x]
        }
        set {
            precondition(x >= 0 && x < width, "x index out of bounds")
            precondition(z >= 0 && z < depth, "z index out of bounds")
            elements[z * width + x] = newValue
        }
    }
}

extension Grid2D: Sendable where Element: Sendable {}
extension Grid2D: Equatable where Element: Equatable {}
extension Grid2D: Sequence {
    /// Iterates over the elements of the grid in row-major order (i.e., iterating over x for each z).
    public func makeIterator() -> IndexingIterator<[Element]> {
        return elements.makeIterator()
    }
}