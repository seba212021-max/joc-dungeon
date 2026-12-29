import SpriteKit

extension SKShader {
    /// SpriteKit aruncă, la crearea shaderului, valorile care seamănă între ele (două matrice pornite de la zero sunt „aceeași”), iar shaderul nu se mai compilează.
    /// De aceea, cât se creează, fiecare valoare e alta; apoi își primește înapoi conținutul.
    static func safe(_ source: String, _ uniforms: [SKUniform], _ attributes: [SKAttribute]) -> SKShader {
        var back: [() -> Void] = []
        for (i, u) in uniforms.enumerated() {
            let x = Float(i + 1) * 0.001
            switch u.uniformType {
            case .float: let v = u.floatValue; back.append { u.floatValue = v }; u.floatValue = x
            case .floatVector2: let v = u.vectorFloat2Value; back.append { u.vectorFloat2Value = v }; u.vectorFloat2Value = SIMD2(repeating: x)
            case .floatVector3: let v = u.vectorFloat3Value; back.append { u.vectorFloat3Value = v }; u.vectorFloat3Value = SIMD3(repeating: x)
            case .floatVector4: let v = u.vectorFloat4Value; back.append { u.vectorFloat4Value = v }; u.vectorFloat4Value = SIMD4(repeating: x)
            case .floatMatrix4: let v = u.matrixFloat4x4Value; back.append { u.matrixFloat4x4Value = v }; u.matrixFloat4x4Value = matrix_float4x4(diagonal: SIMD4(repeating: x))
            default: break
            }
        }
        let k = SKShader(source: source, uniforms: uniforms); k.attributes = attributes; back.forEach { $0() }; return k
    }
}
