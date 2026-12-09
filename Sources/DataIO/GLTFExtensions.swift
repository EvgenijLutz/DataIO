//
//  GLTFExtensions.swift
//  DataIO
//
//  Created by Evgenij Lutz on 16.10.26.
//

import Foundation

public typealias KHRExtension = String
public extension KHRExtension {
    static let ior = "KHR_materials_ior"
}


/// The dielectric BRDF of the metallic-roughness material in glTF uses a fixed value of 1.5 for the index of refraction.
///
/// This is a good fit for many plastics and glass, but not for other materials like water or asphalt, sapphire or diamond. This extension allows users to set the index of refraction to a certain value.
/// - Seealso: [KHR_materials_ior](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_materials_ior/README.md)
public struct KHRIOR: Codable, Sendable {
    public var ior: Float?
    
    public init(ior: Float? = nil) {
        self.ior = ior
    }
}

public extension GLTFMaterial {
    var ior: KHRIOR? {
        get {
            return try? extensions?.decode(KHRExtension.ior, as: KHRIOR.self)
        }
        
        mutating set {
            var dictionary: [String: JSONValue] = [:]
            if case .object(let existing) = extensions {
                dictionary = existing
            }
            if let newValue {
                var value: [String: JSONValue] = [:]
                if let ior = newValue.ior {
                    value["ior"] = .number(Double(ior))
                }
                dictionary[KHRExtension.ior] = .object(value)
            } else {
                dictionary.removeValue(forKey: KHRExtension.ior)
            }
            extensions = dictionary.isEmpty ? nil : .object(dictionary)
        }
    }
}
