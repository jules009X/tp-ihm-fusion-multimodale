import Foundation

// Grammaire volontairement limitee aux commandes du TP. Aucun mot inconnu ignore.
enum GrammarError: Error, CustomStringConvertible {
    case unknown(String), empty
    var description: String {
        switch self { case .unknown(let word): return "Mot hors grammaire : \(word)"
        case .empty: return "Aucun concept reconnu" }
    }
}
enum FrenchGrammar {
    static func parse(_ phrase: String) throws -> [String] {
        let normalized = phrase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
        let words = normalized.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        let phrases: [([String], String)] = [
            (["de", "cette", "couleur"], "THIS_COLOR"),
            (["de", "la", "meme", "couleur"], "THIS_COLOR"),
            (["cet", "objet"], "THIS_OBJECT"), (["cette", "forme"], "THIS_OBJECT")
        ]
        let dictionary = ["creer":"CREATE", "cree":"CREATE", "creez":"CREATE",
            "deplacer":"MOVE", "deplace":"MOVE", "deplacez":"MOVE",
            "cercle":"CIRCLE", "rectangle":"RECTANGLE", "carre":"RECTANGLE",
            "triangle":"TRIANGLE", "losange":"DIAMOND", "rouge":"RED",
            "vert":"GREEN", "verte":"GREEN", "bleu":"BLUE", "bleue":"BLUE",
            "ici":"HERE", "valider":"VALIDATE", "valide":"VALIDATE", "validez":"VALIDATE",
            "annuler":"CANCEL", "annule":"CANCEL", "annulez":"CANCEL"]
        let articles: Set<String> = ["un","une","le","la","les","l","ce","cet","cette","de","du"]
        var result: [String] = []; var i = 0
        while i < words.count {
            var matched = false
            for (pattern, concept) in phrases where i + pattern.count <= words.count {
                if Array(words[i..<(i + pattern.count)]) == pattern {
                    result.append(concept); i += pattern.count; matched = true; break
                }
            }
            if matched { continue }
            if let concept = dictionary[words[i]] { result.append(concept) }
            else if !articles.contains(words[i]) { throw GrammarError.unknown(words[i]) }
            i += 1
        }
        if result.isEmpty { throw GrammarError.empty }
        return result
    }
}

// Une emission au maximum par cycle, exclusivement a partir d'un resultat final.
final class UtteranceDelivery {
    private var delivered = Set<UUID>()
    private var order: [UUID] = []
    private var np = 0
    func message(id: UUID, text: String, confidences: [(Float, TimeInterval)]) throws -> String? {
        guard !delivered.contains(id) else { return nil }
        delivered.insert(id); order.append(id)
        if order.count > 128 { delivered.remove(order.removeFirst()) }
        let concepts = try FrenchGrammar.parse(text)
        let valid = confidences.filter { $0.0.isFinite && $0.0 >= 0 && $0.0 <= 1 && $0.1.isFinite && $0.1 >= 0 }
        guard !valid.isEmpty else { throw NSError(domain: "SpeechAgent", code: 1, userInfo: [NSLocalizedDescriptionKey: "Confiance Apple indisponible : aucune commande envoyee"]) }
        // Apple donne une confiance par segment, pas par phrase : moyenne ponderee documentee.
        let weight = valid.reduce(0.0) { $0 + max($1.1, 0.01) }
        let confidence = valid.reduce(0.0) { $0 + Double($1.0) * max($1.1, 0.01) } / weight
        np += 1
        let score = String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), confidence)
        return "sra5 Parsed='\(concepts.joined(separator: " "))' Confidence=\(score) NP=\(np) Num_A=0"
    }
}
