import VatraCore

extension SaveGame {
    /// Progresul pe scurt, pentru probele automate: telefonul și ceasul trebuie să ajungă la aceeași linie.
    var digest: String { "viața \(rebirths + 1), nivel \(level), xp \(xp), monede \(coins), obiecte \(inventory.count), relicve \(relics.count), ucideri \(kills), adânc \(depthRecord), versiune \(version)" }
}
