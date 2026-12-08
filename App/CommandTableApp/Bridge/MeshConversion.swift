import Foundation
import CoreGraphics
import RealityKit
import CommandCore

enum MeshConversionError: Error {
    case cgImageCreationFailed(width: Int, height: Int)
}

@MainActor
func makeMeshResource(_ mesh: TerrainMesh) throws -> MeshResource {
    var d = MeshDescriptor(name: "terrain")
    d.positions = MeshBuffers.Positions(mesh.positions)
    d.normals = MeshBuffers.Normals(mesh.normals)
    d.textureCoordinates = MeshBuffers.TextureCoordinates(mesh.uvs)
    d.primitives = .triangles(mesh.indices)
    return try MeshResource.generate(from: [d])
}

func makeTexture(_ pixels: [SIMD4<UInt8>], width: Int, height: Int) async throws -> TextureResource {
    let data = pixels.withUnsafeBytes { Data($0) }
    guard let provider = CGDataProvider(data: data as CFData),
          let cg = CGImage(width: width, height: height,
                           bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                           space: CGColorSpaceCreateDeviceRGB(),
                           bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                           provider: provider, decode: nil, shouldInterpolate: false,
                           intent: .defaultIntent)
    else { throw MeshConversionError.cgImageCreationFailed(width: width, height: height) }
    return try await TextureResource(image: cg, options: .init(semantic: .color))
}

func makeTerrainMaterial(_ texture: TextureResource) -> UnlitMaterial {
    var m = UnlitMaterial()
    m.color = .init(texture: .init(texture))
    return m
}
