import SwiftUI
import SpriteKit
import VatraCore

@main struct VatraWatchApp: App {
    @State private var scene: SKScene = {
        let s = SKScene(size: CGSize(width: 200, height: 240)); s.backgroundColor = .darkGray
        let n = SKSpriteNode(color: .orange, size: CGSize(width: 60, height: 60)); n.position = CGPoint(x: 100, y: 120)
        n.run(.repeatForever(.rotate(byAngle: 1, duration: 1))); s.addChild(n); return s
    }()
    var body: some Scene { WindowGroup { SpriteView(scene: scene).ignoresSafeArea().overlay(Text(VatraCoreInfo.name)) } }
}
