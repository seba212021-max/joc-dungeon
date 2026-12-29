import VatraCore

/// Legătura dintre evenimentele simulării și sunete.
public enum SoundMap {
    public static func sound(for e: SimEvent) -> (sfx: SFX, volume: Float, at: Vec2?)? {
        switch e {
        case .swing(let c, _, _, _, _, _): (c == 0 ? .swing1 : c == 1 ? .swing2 : .swing3, 1, nil)
        case .shoot(let p, _, let h): (h ? .enemyShoot : .bow, h ? 0.7 : 1, p)
        case .hit(_, let p, _, let crit, let el, let heavy): el == .fire || el == .poison ? (.hit, 0.35, p) : (crit ? .crit : heavy ? .hitHeavy : .hit, 1, p)
        case .blocked(let p): (.block, 1, p)
        case .heroHit: (.hurt, 1, nil)
        case .heal(_, _, let hero): hero ? (.heal, 0.35, nil) : nil
        case .dodge: (.dodge, 1, nil)
        case .enemyDied(let p, _, _, let elite, let boss, _): boss ? (.bossDie, 1, p) : (.enemyDie, elite ? 1.4 : 1, p)
        case .explosion(let p, let r, _): (.explosion, Float(min(1, 0.4 + r * 0.2)), p)
        case .lightning(let l): (.thunder, 0.8, l.first)
        case .beam(let p, _, _): (.shock, 0.7, p)
        case .shockwave(let p, _, _): (.shock, 0.8, p)
        case .roll: (.roll, 1, nil)
        case .potion: (.potion, 1, nil)
        case .noArrows, .notReady: (.denied, 1, nil)
        case .relic(let id, _, _): (relic(id), 1, nil)
        case .pickup(let k, _): switch k { case .coin: (.coin, 1, nil); case .arrows: (.arrows, 1, nil); case .heart: (.heal, 0.8, nil); case .essence: nil; case .item(let i): (i.rarity >= .unic ? .itemUnique : i.rarity == .rar ? .itemRare : .item, 1, nil); case .relic: (.relicFound, 1, nil) }
        case .chestOpened(let p, _): (.chest, 1, p)
        case .crateBroken(let p): (.crate, 1, p)
        case .wallBroken(let p): (.wall, 1, p)
        case .hearthLit: (.hearth, 1, nil)
        case .gateOpened, .gateClosed: (.gate, 1, nil)
        case .bossIntro: (.bossRoar, 1, nil)
        case .bossPhase: (.bossPhase, 1, nil)
        case .rising(let p), .summon(let p), .burrow(let p): (.summon, 0.6, p)
        case .blink(let p): (.blink, 0.8, p)
        case .telegraph(_, let big): big ? (.warn, 0.8, nil) : nil
        case .combo: (.relicFound, 1, nil)
        case .secret: (.itemUnique, 1, nil)
        case .stone(let p, let ok): (ok ? .rune : .denied, 1, p)
        case .warp: (.relicHoly, 0.9, nil)
        case .lastStand: (.relicHoly, 1, nil)
        case .heroDied: (.heroDie, 1, nil)
        case .respawn: (.hearth, 0.6, nil)
        case .missionComplete: (.victory, 1, nil)
        case .missionFailed: (.defeat, 1, nil)
        case .wave: (.wave, 1, nil)
        case .tutorial, .lessonWin: (.rune, 0.8, nil)
        case .perfect: (.relicHoly, 0.8, nil)
        case .lesson, .lessonHint: nil
        case .tide(let up): (up ? SFX.relicIce : SFX.relicWind, 0.5, nil)
        case .pulse(let p): (.shock, 1, p)
        case .trap(let p): (.block, 0.5, p)
        case .hatch(let p): (.crate, 0.9, p)
        case .shielded(let p): (.block, 0.5, p)
        case .allyHit(let p, _): (.hurt, 0.5, p)
        case .allyDied: (.heroDie, 0.8, nil)
        case .goal: (.rune, 1, nil)
        case .nextBoss: (.wave, 1, nil)
        case .warn, .bossDefeated, .interact: nil
        }
    }
    static func relic(_ id: String) -> SFX {
        switch id { case "corn", "fluier", "ulcior", "carlig": .relicWind; case "toiag", "toba", "pana": .relicStorm; case "samanta", "totem", "steaua", "lumanare": .relicFire; case "clopot", "scoica", "panza", "oglinda": .relicIce; case "potir", "ghem", "coroana", "zaruri", "gheara", "ochi", "vartej": .relicShadow; default: .relicHoly }
    }
}
