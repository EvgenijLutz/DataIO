//
//  GLTFHelpers.swift
//  DataIO
//
//  Created by Evgenij Lutz on 03.06.26.
//

import Foundation


public extension GLTF {
    func accessor(at index: Int?) -> GLTFAccessor? {
        guard let index else {
            return nil
        }
        
        guard let accessors else {
            return nil
        }
        
        guard accessors.indices.contains(index) else {
            return nil
        }
        
        return accessors[index]
    }
    
    
    func material(at index: Int?) -> GLTFMaterial? {
        guard let index else {
            return nil
        }
        
        guard let materials else {
            return nil
        }
        
        guard materials.indices.contains(index) else {
            return nil
        }
        
        return materials[index]
    }
    
    
    func bufferView(at index: Int?) -> GLTFBufferView? {
        guard let index else {
            return nil
        }
        
        guard let bufferViews else {
            return nil
        }
        
        guard bufferViews.indices.contains(index) else {
            return nil
        }
        
        return bufferViews[index]
    }
    
    
    func buffer(at index: Int?) -> GLTFBuffer? {
        guard let index else {
            return nil
        }
        
        guard let buffers else {
            return nil
        }
        
        guard buffers.indices.contains(index) else {
            return nil
        }
        
        return buffers[index]
    }
    
    
    func texture(at index: Int?) -> GLTFTexture? {
        guard let index else {
            return nil
        }
        
        guard let textures else {
            return nil
        }
        
        guard textures.indices.contains(index) else {
            return nil
        }
        
        return textures[index]
    }
    
    
    func image(at index: Int?) -> GLTFImage? {
        guard let index else {
            return nil
        }
        
        guard let images else {
            return nil
        }
        
        guard images.indices.contains(index) else {
            return nil
        }
        
        return images[index]
    }
    
    
    func scene(at index: Int?) -> GLTFScene? {
        guard let index else {
            return nil
        }
        
        guard let scenes else {
            return nil
        }
        
        guard scenes.indices.contains(index) else {
            return nil
        }
        
        return scenes[index]
    }
    
    
    func node(at index: Int?) -> GLTFNode? {
        guard let index else {
            return nil
        }
        
        guard let nodes else {
            return nil
        }
        
        guard nodes.indices.contains(index) else {
            return nil
        }
        
        return nodes[index]
    }
    
}


public extension GLTFAccessor {
    /// Packed element stride, or zero when an extension-defined layout is unknown.
    var stride: Int {
        let componentSize: Int
        switch componentType {
        case .byte: componentSize = 1
        case .unsignedByte: componentSize = 1
        case .short: componentSize = 2
        case .unsignedShort: componentSize = 2
        case .unsignedInt: componentSize = 4
        case .float: componentSize = 4
        case .custom: return 0
        }
        
        let numComponents: Int
        switch type {
        case .scalar: numComponents = 1
        case .vec2: numComponents = 2
        case .vec3: numComponents = 3
        case .vec4: numComponents = 4
        case .mat2: return alignValue(2 * componentSize) * 2
        case .mat3: return alignValue(3 * componentSize) * 3
        case .mat4: return 16 * componentSize
        case .custom: return 0
        }
        
        return numComponents * componentSize
    }
}


public extension JSONValue {
    func decode<T: Decodable>(as type: T.Type) throws -> T {
        let encoder = JSONEncoder()
        let data = try encoder.encode(self)
        
        let decoder = JSONDecoder()
        return try decoder.decode(type, from: data)
    }
    
    func decode<T: Decodable>(_ key: String, as type: T.Type) throws -> T? {
        guard case let .object(dictionary) = self else {
            // TODO: Throw an error - wrong type?
            return nil
        }
        
        guard let value = dictionary[key] else {
            return nil
        }
        
        return try value.decode(as: type)
    }
    
    mutating func encode<T: Encodable>(_ value: T, at key: String) throws {
        guard case var .object(dictionary) = self else {
            throw GLTFError.other("Expected a JSON object")
        }
        
        let encoder = JSONEncoder()
        let data = try encoder.encode(value)
        
        let decoder = JSONDecoder()
        let jsonValue = try decoder.decode(JSONValue.self, from: data)
        dictionary[key] = jsonValue
        
        self = .object(dictionary)
    }
}
