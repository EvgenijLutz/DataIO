import Foundation
import Testing
@testable import DataIO


@Test func `Perspective far plane can be omitted`() throws {
    let camera = try JSONDecoder().decode(GLTFPerspectiveCamera.self, from: Data(#"{"yfov":1,"znear":0.1}"#.utf8))
    #expect(camera.zfar == nil)
    let constructed = GLTFPerspectiveCamera(yfov: 1, znear: 0.1)
    #expect(constructed.zfar == nil)
}


@Test func `Animation target metadata and custom paths round trip`() throws {
    let data = Data(#"{"path":"pointer","extensions":{"KHR_animation_pointer":{"pointer":"/materials/0/roughnessFactor"}},"extras":{"tag":1}}"#.utf8)
    let target = try JSONDecoder().decode(GLTFChannelTarget.self, from: data)
    #expect(target.path == .custom("pointer"))
    let encoded = try JSONEncoder().encode(target)
    #expect(try JSONDecoder().decode(JSONValue.self, from: encoded) == JSONDecoder().decode(JSONValue.self, from: data))
    let custom = try JSONDecoder().decode(GLTFComponentType.self, from: Data("9999".utf8))
    #expect(custom.rawValue == 9999)
    #expect(String(decoding: try JSONEncoder().encode(custom), as: UTF8.self) == "9999")
}


@Test func `Accessor bounds preserve unsigned integer precision`() throws {
    let data = Data(#"{"componentType":5125,"count":1,"type":"SCALAR","min":[16777217],"max":[4294967294]}"#.utf8)
    let accessor = try JSONDecoder().decode(GLTFAccessor.self, from: data)
    let decoded = try JSONDecoder().decode(GLTFAccessor.self, from: JSONEncoder().encode(accessor))
    #expect(decoded.min == [16777217])
    #expect(decoded.max == [4294967294])
}


@Test func `Extension writes encode supplied values and remove only the selected extension`() throws {
    struct Payload: Encodable {
        let ior: Double
    }
    var object = JSONValue.object([:])
    try object.encode(Payload(ior: 1.7), at: "KHR_materials_ior")
    #expect(object == .object(["KHR_materials_ior": .object(["ior": .number(1.7)])]))
    var material = GLTFMaterial()
    material.ior = KHRIOR(ior: 1.7)
    #expect(material.ior?.ior == 1.7)
    try material.extensions?.encode(["value": 2], at: "OTHER")
    material.ior = nil
    #expect(material.extensions == .object(["OTHER": .object(["value": .number(2)])]))
    var invalid = JSONValue.array([])
    #expect(throws: (any Error).self) {
        try invalid.encode(Payload(ior: 1.7), at: "KHR_materials_ior")
    }
}


@Test func `Packed matrix strides include column padding`() {
    let cases: [(GLTFAccessorType, GLTFComponentType, Int)] = [
        (.mat2, .unsignedByte, 8),
        (.mat3, .unsignedByte, 12),
        (.mat3, .unsignedShort, 24),
        (.mat4, .float, 64),
        (.vec3, .unsignedByte, 3),
        (.scalar, .custom(9999), 0),
        (.custom("CUSTOM"), .float, 0)
    ]
    for (type, componentType, expected) in cases {
        #expect(GLTFAccessor(bufferView: nil, componentType: componentType, count: 1, type: type).stride == expected)
    }
}


@Test func `Lookup helpers reject negative and out of range indices`() {
    let gltf = GLTF(
        accessors: [],
        asset: GLTFAsset(version: "2.0"),
        buffers: [],
        bufferViews: [],
        images: [],
        materials: [],
        nodes: [],
        scenes: [],
        textures: []
    )
    for index in [-1, 0, Int.max] {
        #expect(gltf.accessor(at: index) == nil)
        #expect(gltf.buffer(at: index) == nil)
        #expect(gltf.bufferView(at: index) == nil)
        #expect(gltf.image(at: index) == nil)
        #expect(gltf.material(at: index) == nil)
        #expect(gltf.node(at: index) == nil)
        #expect(gltf.scene(at: index) == nil)
        #expect(gltf.texture(at: index) == nil)
    }
}


@Test func `GLB padding is included in chunk length and URI buffers become embedded`() async throws {
    for size in 1...4 {
        let gltf = GLTF(asset: GLTFAsset(version: "2.0"), buffers: [GLTFBuffer(uri: "original.bin", byteLength: size)])
        let contents = Data(repeating: 42, count: size)
        let data = try await GLTFLibrary(gltf: gltf, binaryChunks: [contents]).exportToGLB()
        var reader = DataReader(data)
        reader.set(12)
        let jsonLength: UInt32 = try reader.read()
        reader.set(20 + Int(UInt32(littleEndian: jsonLength)))
        let binLength: UInt32 = try reader.read()
        #expect(UInt32(littleEndian: binLength) == 4)
        let loaded = try await GLTFLibrary.from(data)
        #expect(loaded.gltf.buffers?.first?.uri == nil)
        #expect(loaded.gltf.buffers?.first?.byteLength == size)
        #expect(loaded.binaryChunks.first?.prefix(size) == contents)
        #expect(loaded.binaryChunks.first?.count == 4)
    }
}


@Test func `GLB rejects multiple binary chunks and invalid lengths`() async throws {
    let gltf = GLTF(asset: GLTFAsset(version: "2.0"), buffers: [GLTFBuffer(byteLength: 4)])
    await #expect(throws: (any Error).self) {
        try await GLTFLibrary(gltf: gltf, binaryChunks: [Data(repeating: 0, count: 4), Data(repeating: 0, count: 4)]).exportToGLB()
    }
    var data = try await GLTFLibrary(gltf: gltf, binaryChunks: [Data(repeating: 0, count: 4)]).exportToGLB()
    data[8] = 0
    await #expect(throws: (any Error).self) {
        try await GLTFLibrary.from(data)
    }
}


@Test func `All external and embedded URI buffers load in order`() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer {
        try? FileManager.default.removeItem(at: directory)
    }
    try Data([1, 2]).write(to: directory.appendingPathComponent("first buffer.bin"))
    let gltf = GLTF(asset: GLTFAsset(version: "2.0"), buffers: [
        GLTFBuffer(uri: "first%20buffer.bin", byteLength: 2),
        GLTFBuffer(uri: "data:application/octet-stream;base64,AwQ=", byteLength: 2),
        GLTFBuffer(uri: "data:application/octet-stream,%FF%00", byteLength: 2)
    ])
    let url = directory.appendingPathComponent("scene.gltf")
    try JSONEncoder().encode(gltf).write(to: url)
    let library = try await GLTFLibrary.from(url)
    #expect(library.binaryChunks == [Data([1, 2]), Data([3, 4]), Data([255, 0])])
    #expect(library.data.count == 3)
}


@Test func `Schema validation rejects invalid core property values`() async throws {
    let invalidDocuments = [
        #"{"asset":{"version":"2.0"},"scene":null}"#,
        #"{"asset":{"version":"2.0"},"extensions":[]}"#,
        #"{"asset":{"version":"2.0"},"extensions":{"CUSTOM":4}}"#,
        #"{"asset":{"version":"2.0"},"nodes":[{"translation":[1,2]}]}"#,
        #"{"asset":{"version":"2.0"},"materials":[{"pbrMetallicRoughness":{"metallicFactor":2}}]}"#,
        #"{"asset":{"version":"2.0"},"nodes":[{"mesh":-1}]}"#,
        #"{"asset":{"version":"2.0"},"scene":0}"#,
        #"{"asset":{"version":"2.0"},"nodes":[{"matrix":[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1],"translation":[0,0,0]}]}"#,
        #"{"asset":{"version":"2.0"},"images":[{"bufferView":0}]}"#
    ]
    for document in invalidDocuments {
        await #expect(throws: (any Error).self) {
            try await GLTF.from(Data(document.utf8))
        }
    }
    let valid = Data(#"{"asset":{"version":"2.0"},"extensions":{"CUSTOM":{}},"extras":null,"cameras":[{"type":"perspective","perspective":{"yfov":1,"znear":0.1}}]}"#.utf8)
    _ = try await GLTF.from(valid)
    try GLTF(asset: GLTFAsset(version: "2.0")).validate()
}
