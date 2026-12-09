//
//  GLTFValidation.swift
//  DataIO
//
//  Created by Evgenij Lutz with AI assistance on 09.12.26.
//

import Foundation


public extension GLTF {
    /// Validates JSON against the core glTF schema before decoding can discard null or unknown fields.
    /// This does not validate referenced binary data or extension-specific semantics.
    static func validate(_ data: Data) throws {
        let value = try JSONDecoder().decode(JSONValue.self, from: data)
        let schemas = try JSONDecoder().decode([String: JSONValue].self, from: Data(_gltfSchemas.utf8))
        guard let schema = schemas["glTF.schema.json"] else {
            throw GLTFError.other("Missing glTF schema")
        }
        try _validateGLTF(value, schema: schema, schemas: schemas, path: "$")
    }


    /// Validates the core schema constraints of this model.
    func validate() throws {
        try Self.validate(JSONEncoder().encode(self))
    }
}


private func _validateGLTF(_ value: JSONValue, schema: JSONValue, schemas: [String: JSONValue], path: String) throws {
    guard case .object(let rules) = schema else {
        return
    }
    func fail(_ message: String) throws -> Never {
        throw GLTFError.other("\(path): \(message)")
    }
    if case .string(let reference) = rules["$ref"], let referenced = schemas[reference] {
        try _validateGLTF(value, schema: referenced, schemas: schemas, path: path)
    }
    if case .string(let type) = rules["type"] {
        let matches: Bool
        switch (type, value) {
        case ("object", .object), ("array", .array), ("string", .string), ("boolean", .bool):
            matches = true
        case ("number", .number(let number)):
            matches = number.isFinite
        case ("integer", .number(let number)):
            matches = number.isFinite && number.rounded() == number
        default:
            matches = false
        }
        if matches == false {
            try fail("Expected \(type)")
        }
    }
    if let constant = rules["const"], value != constant {
        try fail("Unexpected constant value")
    }
    for keyword in ["anyOf", "oneOf"] {
        if case .array(let alternatives) = rules[keyword] {
            let matches = alternatives.filter {
                do {
                    try _validateGLTF(value, schema: $0, schemas: schemas, path: path)
                    return true
                } catch {
                    return false
                }
            }.count
            if matches == 0 || (keyword == "oneOf" && matches != 1) {
                try fail("Does not satisfy \(keyword)")
            }
        }
    }
    if let excluded = rules["not"] {
        let matches: Bool
        do {
            try _validateGLTF(value, schema: excluded, schemas: schemas, path: path)
            matches = true
        } catch {
            matches = false
        }
        if matches {
            try fail("Mutually exclusive properties are present")
        }
    }
    switch value {
    case .number(let number):
        if case .number(let bound) = rules["minimum"], number < bound {
            try fail("Value is below \(bound)")
        }
        if case .number(let bound) = rules["exclusiveMinimum"], number <= bound {
            try fail("Value must exceed \(bound)")
        }
        if case .number(let bound) = rules["maximum"], number > bound {
            try fail("Value exceeds \(bound)")
        }
        if case .number(let divisor) = rules["multipleOf"], number.truncatingRemainder(dividingBy: divisor) != 0 {
            try fail("Value must be a multiple of \(divisor)")
        }
    case .string(let string):
        if case .string(let pattern) = rules["pattern"], string.range(of: pattern, options: .regularExpression) == nil {
            try fail("String does not match \(pattern)")
        }
    case .array(let elements):
        if case .number(let minimum) = rules["minItems"], elements.count < Int(minimum) {
            try fail("Too few array elements")
        }
        if case .number(let maximum) = rules["maxItems"], elements.count > Int(maximum) {
            try fail("Too many array elements")
        }
        if case .bool(true) = rules["uniqueItems"] {
            for index in elements.indices {
                if elements[..<index].contains(elements[index]) {
                    try fail("Duplicate array elements")
                }
            }
        }
        if let itemSchema = rules["items"] {
            for (index, item) in elements.enumerated() {
                try _validateGLTF(item, schema: itemSchema, schemas: schemas, path: "\(path)[\(index)]")
            }
        }
    case .object(let object):
        if case .number(let minimum) = rules["minProperties"], object.count < Int(minimum) {
            try fail("Too few object properties")
        }
        if case .array(let required) = rules["required"] {
            for case .string(let key) in required where object[key] == nil {
                try fail("Missing required property \(key)")
            }
        }
        if case .object(let dependencies) = rules["dependentRequired"] {
            for (key, requirements) in dependencies where object[key] != nil {
                if case .array(let required) = requirements {
                    for case .string(let dependency) in required where object[dependency] == nil {
                        try fail("\(key) requires \(dependency)")
                    }
                }
            }
        }
        var properties: [String: JSONValue] = [:]
        if case .object(let definitions) = rules["properties"] {
            properties = definitions
        }
        for (key, item) in object {
            if let propertySchema = properties[key] ?? rules["additionalProperties"] {
                try _validateGLTF(item, schema: propertySchema, schemas: schemas, path: "\(path).\(key)")
            }
        }
    default:
        break
    }
}


// Core schema validation constraints from KhronosGroup/glTF specification/2.0/schema, retrieved 09.12.26.
// Descriptive annotations and defaults are omitted; defaults remain represented by absent optional properties.
// Source: https://github.com/KhronosGroup/glTF/tree/main/specification/2.0/schema
private let _gltfSchemas = #"""
{
    "sampler.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "magFilter": {
                "type": "integer",
                "anyOf": [
                    {
                        "const": 9728
                    },
                    {
                        "const": 9729
                    },
                    {
                        "type": "integer"
                    }
                ]
            },
            "minFilter": {
                "type": "integer",
                "anyOf": [
                    {
                        "const": 9728
                    },
                    {
                        "const": 9729
                    },
                    {
                        "const": 9984
                    },
                    {
                        "const": 9985
                    },
                    {
                        "const": 9986
                    },
                    {
                        "const": 9987
                    },
                    {
                        "type": "integer"
                    }
                ]
            },
            "wrapS": {
                "type": "integer",
                "anyOf": [
                    {
                        "const": 10497
                    },
                    {
                        "const": 33071
                    },
                    {
                        "const": 33648
                    },
                    {
                        "type": "integer"
                    }
                ]
            },
            "wrapT": {
                "type": "integer",
                "anyOf": [
                    {
                        "const": 10497
                    },
                    {
                        "const": 33071
                    },
                    {
                        "const": 33648
                    },
                    {
                        "type": "integer"
                    }
                ]
            }
        }
    },
    "mesh.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "primitives": {
                "type": "array",
                "items": {
                    "$ref": "mesh.primitive.schema.json"
                },
                "minItems": 1
            },
            "weights": {
                "type": "array",
                "items": {
                    "type": "number"
                },
                "minItems": 1
            }
        },
        "required": [
            "primitives"
        ]
    },
    "camera.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "orthographic": {
                "$ref": "camera.orthographic.schema.json"
            },
            "perspective": {
                "$ref": "camera.perspective.schema.json"
            },
            "type": {
                "type": "string",
                "anyOf": [
                    {
                        "const": "orthographic"
                    },
                    {
                        "const": "perspective"
                    },
                    {
                        "type": "string"
                    }
                ]
            }
        },
        "required": [
            "type"
        ]
    },
    "glTFChildOfRootProperty.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "name": {
                "type": "string"
            }
        }
    },
    "camera.perspective.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "aspectRatio": {
                "type": "number",
                "exclusiveMinimum": 0
            },
            "yfov": {
                "type": "number",
                "exclusiveMinimum": 0
            },
            "zfar": {
                "type": "number",
                "exclusiveMinimum": 0
            },
            "znear": {
                "type": "number",
                "exclusiveMinimum": 0
            }
        },
        "required": [
            "yfov",
            "znear"
        ]
    },
    "accessor.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "bufferView": {
                "$ref": "glTFid.schema.json"
            },
            "byteOffset": {
                "type": "integer",
                "minimum": 0
            },
            "componentType": {
                "type": "integer",
                "anyOf": [
                    {
                        "const": 5120
                    },
                    {
                        "const": 5121
                    },
                    {
                        "const": 5122
                    },
                    {
                        "const": 5123
                    },
                    {
                        "const": 5125
                    },
                    {
                        "const": 5126
                    },
                    {
                        "type": "integer"
                    }
                ]
            },
            "count": {
                "type": "integer",
                "minimum": 1
            },
            "max": {
                "type": "array",
                "items": {
                    "type": "number"
                },
                "minItems": 1,
                "maxItems": 16
            },
            "min": {
                "type": "array",
                "items": {
                    "type": "number"
                },
                "minItems": 1,
                "maxItems": 16
            },
            "normalized": {
                "type": "boolean"
            },
            "sparse": {
                "$ref": "accessor.sparse.schema.json"
            },
            "type": {
                "type": "string",
                "anyOf": [
                    {
                        "const": "SCALAR"
                    },
                    {
                        "const": "VEC2"
                    },
                    {
                        "const": "VEC3"
                    },
                    {
                        "const": "VEC4"
                    },
                    {
                        "const": "MAT2"
                    },
                    {
                        "const": "MAT3"
                    },
                    {
                        "const": "MAT4"
                    },
                    {
                        "type": "string"
                    }
                ]
            }
        },
        "dependentRequired": {
            "byteOffset": [
                "bufferView"
            ]
        },
        "required": [
            "componentType",
            "count",
            "type"
        ]
    },
    "node.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "camera": {
                "$ref": "glTFid.schema.json"
            },
            "children": {
                "type": "array",
                "items": {
                    "$ref": "glTFid.schema.json"
                },
                "uniqueItems": true,
                "minItems": 1
            },
            "matrix": {
                "type": "array",
                "items": {
                    "type": "number"
                },
                "minItems": 16,
                "maxItems": 16
            },
            "mesh": {
                "$ref": "glTFid.schema.json"
            },
            "rotation": {
                "type": "array",
                "items": {
                    "type": "number",
                    "minimum": -1,
                    "maximum": 1
                },
                "minItems": 4,
                "maxItems": 4
            },
            "scale": {
                "type": "array",
                "items": {
                    "type": "number"
                },
                "minItems": 3,
                "maxItems": 3
            },
            "skin": {
                "$ref": "glTFid.schema.json"
            },
            "translation": {
                "type": "array",
                "items": {
                    "type": "number"
                },
                "minItems": 3,
                "maxItems": 3
            },
            "weights": {
                "type": "array",
                "minItems": 1,
                "items": {
                    "type": "number"
                }
            }
        },
        "dependentRequired": {
            "skin": [
                "mesh"
            ],
            "weights": [
                "mesh"
            ]
        },
        "not": {
            "anyOf": [
                {
                    "required": [
                        "matrix",
                        "rotation"
                    ]
                },
                {
                    "required": [
                        "matrix",
                        "scale"
                    ]
                },
                {
                    "required": [
                        "matrix",
                        "translation"
                    ]
                }
            ]
        }
    },
    "glTFProperty.schema.json": {
        "type": "object",
        "properties": {
            "extensions": {
                "$ref": "extensions.schema.json"
            },
            "extras": {
                "$ref": "extras.schema.json"
            }
        }
    },
    "accessor.sparse.values.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "bufferView": {
                "$ref": "glTFid.schema.json"
            },
            "byteOffset": {
                "type": "integer",
                "minimum": 0
            }
        },
        "required": [
            "bufferView"
        ]
    },
    "accessor.sparse.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "count": {
                "type": "integer",
                "minimum": 1
            },
            "indices": {
                "$ref": "accessor.sparse.indices.schema.json"
            },
            "values": {
                "$ref": "accessor.sparse.values.schema.json"
            }
        },
        "required": [
            "count",
            "indices",
            "values"
        ]
    },
    "extensions.schema.json": {
        "type": "object",
        "additionalProperties": {
            "type": "object"
        }
    },
    "material.occlusionTextureInfo.schema.json": {
        "type": "object",
        "$ref": "material.textureInfo.schema.json",
        "properties": {
            "strength": {
                "type": "number",
                "minimum": 0,
                "maximum": 1
            }
        }
    },
    "skin.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "inverseBindMatrices": {
                "$ref": "glTFid.schema.json"
            },
            "joints": {
                "type": "array",
                "items": {
                    "$ref": "glTFid.schema.json"
                },
                "uniqueItems": true,
                "minItems": 1
            },
            "skeleton": {
                "$ref": "glTFid.schema.json"
            }
        },
        "required": [
            "joints"
        ]
    },
    "camera.orthographic.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "xmag": {
                "type": "number"
            },
            "ymag": {
                "type": "number"
            },
            "zfar": {
                "type": "number",
                "exclusiveMinimum": 0
            },
            "znear": {
                "type": "number",
                "minimum": 0
            }
        },
        "required": [
            "xmag",
            "ymag",
            "zfar",
            "znear"
        ]
    },
    "bufferView.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "buffer": {
                "$ref": "glTFid.schema.json"
            },
            "byteLength": {
                "type": "integer",
                "minimum": 1
            },
            "byteOffset": {
                "type": "integer",
                "minimum": 0
            },
            "byteStride": {
                "type": "integer",
                "minimum": 4,
                "maximum": 252,
                "multipleOf": 4
            },
            "target": {
                "type": "integer",
                "anyOf": [
                    {
                        "const": 34962
                    },
                    {
                        "const": 34963
                    },
                    {
                        "type": "integer"
                    }
                ]
            }
        },
        "required": [
            "buffer",
            "byteLength"
        ]
    },
    "scene.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "nodes": {
                "type": "array",
                "items": {
                    "$ref": "glTFid.schema.json"
                },
                "uniqueItems": true,
                "minItems": 1
            }
        }
    },
    "material.textureInfo.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "index": {
                "$ref": "glTFid.schema.json"
            },
            "texCoord": {
                "type": "integer",
                "minimum": 0
            }
        },
        "required": [
            "index"
        ]
    },
    "asset.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "copyright": {
                "type": "string"
            },
            "generator": {
                "type": "string"
            },
            "minVersion": {
                "type": "string",
                "pattern": "^(0|[1-9][0-9]{0,8})\\.(0|[1-9][0-9]{0,8})$"
            },
            "version": {
                "type": "string",
                "pattern": "^(0|[1-9][0-9]{0,8})\\.(0|[1-9][0-9]{0,8})$"
            }
        },
        "required": [
            "version"
        ]
    },
    "accessor.sparse.indices.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "bufferView": {
                "$ref": "glTFid.schema.json"
            },
            "byteOffset": {
                "type": "integer",
                "minimum": 0
            },
            "componentType": {
                "type": "integer",
                "anyOf": [
                    {
                        "const": 5121
                    },
                    {
                        "const": 5123
                    },
                    {
                        "const": 5125
                    },
                    {
                        "type": "integer"
                    }
                ]
            }
        },
        "required": [
            "bufferView",
            "componentType"
        ]
    },
    "extras.schema.json": {},
    "material.pbrMetallicRoughness.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "baseColorFactor": {
                "type": "array",
                "items": {
                    "type": "number",
                    "minimum": 0,
                    "maximum": 1
                },
                "minItems": 4,
                "maxItems": 4
            },
            "baseColorTexture": {
                "$ref": "material.textureInfo.schema.json"
            },
            "metallicFactor": {
                "type": "number",
                "minimum": 0,
                "maximum": 1
            },
            "metallicRoughnessTexture": {
                "$ref": "material.textureInfo.schema.json"
            },
            "roughnessFactor": {
                "type": "number",
                "minimum": 0,
                "maximum": 1
            }
        }
    },
    "animation.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "channels": {
                "type": "array",
                "items": {
                    "$ref": "animation.channel.schema.json"
                },
                "minItems": 1
            },
            "samplers": {
                "type": "array",
                "items": {
                    "$ref": "animation.sampler.schema.json"
                },
                "minItems": 1
            }
        },
        "required": [
            "channels",
            "samplers"
        ]
    },
    "animation.channel.target.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "node": {
                "$ref": "glTFid.schema.json"
            },
            "path": {
                "type": "string",
                "anyOf": [
                    {
                        "const": "rotation"
                    },
                    {
                        "const": "scale"
                    },
                    {
                        "const": "translation"
                    },
                    {
                        "const": "weights"
                    },
                    {
                        "type": "string"
                    }
                ]
            }
        },
        "required": [
            "path"
        ]
    },
    "animation.sampler.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "input": {
                "$ref": "glTFid.schema.json"
            },
            "interpolation": {
                "type": "string",
                "anyOf": [
                    {
                        "const": "CUBICSPLINE"
                    },
                    {
                        "const": "LINEAR"
                    },
                    {
                        "const": "STEP"
                    },
                    {
                        "type": "string"
                    }
                ]
            },
            "output": {
                "$ref": "glTFid.schema.json"
            }
        },
        "required": [
            "input",
            "output"
        ]
    },
    "glTFid.schema.json": {
        "type": "integer",
        "minimum": 0
    },
    "texture.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "sampler": {
                "$ref": "glTFid.schema.json"
            },
            "source": {
                "$ref": "glTFid.schema.json"
            }
        }
    },
    "mesh.primitive.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "attributes": {
                "type": "object",
                "minProperties": 1,
                "additionalProperties": {
                    "$ref": "glTFid.schema.json"
                }
            },
            "indices": {
                "$ref": "glTFid.schema.json"
            },
            "material": {
                "$ref": "glTFid.schema.json"
            },
            "mode": {
                "type": "integer",
                "anyOf": [
                    {
                        "const": 0
                    },
                    {
                        "const": 1
                    },
                    {
                        "const": 2
                    },
                    {
                        "const": 3
                    },
                    {
                        "const": 4
                    },
                    {
                        "const": 5
                    },
                    {
                        "const": 6
                    },
                    {
                        "type": "integer"
                    }
                ]
            },
            "targets": {
                "type": "array",
                "items": {
                    "type": "object",
                    "additionalProperties": {
                        "$ref": "glTFid.schema.json"
                    }
                },
                "minItems": 1
            }
        },
        "required": [
            "attributes"
        ]
    },
    "glTF.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "accessors": {
                "type": "array",
                "items": {
                    "$ref": "accessor.schema.json"
                },
                "minItems": 1
            },
            "animations": {
                "type": "array",
                "items": {
                    "$ref": "animation.schema.json"
                },
                "minItems": 1
            },
            "asset": {
                "$ref": "asset.schema.json"
            },
            "bufferViews": {
                "type": "array",
                "items": {
                    "$ref": "bufferView.schema.json"
                },
                "minItems": 1
            },
            "buffers": {
                "type": "array",
                "items": {
                    "$ref": "buffer.schema.json"
                },
                "minItems": 1
            },
            "cameras": {
                "type": "array",
                "items": {
                    "$ref": "camera.schema.json"
                },
                "minItems": 1
            },
            "extensionsRequired": {
                "type": "array",
                "items": {
                    "type": "string"
                },
                "uniqueItems": true,
                "minItems": 1
            },
            "extensionsUsed": {
                "type": "array",
                "items": {
                    "type": "string"
                },
                "uniqueItems": true,
                "minItems": 1
            },
            "images": {
                "type": "array",
                "items": {
                    "$ref": "image.schema.json"
                },
                "minItems": 1
            },
            "materials": {
                "type": "array",
                "items": {
                    "$ref": "material.schema.json"
                },
                "minItems": 1
            },
            "meshes": {
                "type": "array",
                "items": {
                    "$ref": "mesh.schema.json"
                },
                "minItems": 1
            },
            "nodes": {
                "type": "array",
                "items": {
                    "$ref": "node.schema.json"
                },
                "minItems": 1
            },
            "samplers": {
                "type": "array",
                "items": {
                    "$ref": "sampler.schema.json"
                },
                "minItems": 1
            },
            "scene": {
                "$ref": "glTFid.schema.json"
            },
            "scenes": {
                "type": "array",
                "items": {
                    "$ref": "scene.schema.json"
                },
                "minItems": 1
            },
            "skins": {
                "type": "array",
                "items": {
                    "$ref": "skin.schema.json"
                },
                "minItems": 1
            },
            "textures": {
                "type": "array",
                "items": {
                    "$ref": "texture.schema.json"
                },
                "minItems": 1
            }
        },
        "dependentRequired": {
            "scene": [
                "scenes"
            ]
        },
        "required": [
            "asset"
        ]
    },
    "animation.channel.schema.json": {
        "type": "object",
        "$ref": "glTFProperty.schema.json",
        "properties": {
            "sampler": {
                "$ref": "glTFid.schema.json"
            },
            "target": {
                "$ref": "animation.channel.target.schema.json"
            }
        },
        "required": [
            "sampler",
            "target"
        ]
    },
    "image.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "bufferView": {
                "$ref": "glTFid.schema.json"
            },
            "mimeType": {
                "type": "string",
                "anyOf": [
                    {
                        "const": "image/jpeg"
                    },
                    {
                        "const": "image/png"
                    },
                    {
                        "type": "string"
                    }
                ]
            },
            "uri": {
                "type": "string"
            }
        },
        "dependentRequired": {
            "bufferView": [
                "mimeType"
            ]
        },
        "oneOf": [
            {
                "required": [
                    "bufferView"
                ]
            },
            {
                "required": [
                    "uri"
                ]
            }
        ]
    },
    "buffer.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "byteLength": {
                "type": "integer",
                "minimum": 1
            },
            "uri": {
                "type": "string"
            }
        },
        "required": [
            "byteLength"
        ]
    },
    "material.schema.json": {
        "type": "object",
        "$ref": "glTFChildOfRootProperty.schema.json",
        "properties": {
            "alphaCutoff": {
                "type": "number",
                "minimum": 0
            },
            "alphaMode": {
                "type": "string",
                "anyOf": [
                    {
                        "const": "BLEND"
                    },
                    {
                        "const": "MASK"
                    },
                    {
                        "const": "OPAQUE"
                    },
                    {
                        "type": "string"
                    }
                ]
            },
            "doubleSided": {
                "type": "boolean"
            },
            "emissiveFactor": {
                "type": "array",
                "items": {
                    "type": "number",
                    "minimum": 0,
                    "maximum": 1
                },
                "minItems": 3,
                "maxItems": 3
            },
            "emissiveTexture": {
                "$ref": "material.textureInfo.schema.json"
            },
            "normalTexture": {
                "$ref": "material.normalTextureInfo.schema.json"
            },
            "occlusionTexture": {
                "$ref": "material.occlusionTextureInfo.schema.json"
            },
            "pbrMetallicRoughness": {
                "$ref": "material.pbrMetallicRoughness.schema.json"
            }
        }
    },
    "material.normalTextureInfo.schema.json": {
        "type": "object",
        "$ref": "material.textureInfo.schema.json",
        "properties": {
            "scale": {
                "type": "number"
            }
        }
    }
}
"""#
