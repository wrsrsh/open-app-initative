import Foundation

enum StudyLanguage: String, Codable, CaseIterable, Identifiable {
    case spanish = "Spanish", french = "French", german = "German", italian = "Italian"
    case japanese = "Japanese", vietnamese = "Vietnamese", portuguese = "Portuguese"
    var id: Self { self }
    var flag: String {
        switch self {
        case .spanish: "🇪🇸"
        case .french: "🇫🇷"
        case .german: "🇩🇪"
        case .italian: "🇮🇹"
        case .japanese: "🇯🇵"
        case .vietnamese: "🇻🇳"
        case .portuguese: "🇧🇷"
        }
    }
    var voice: String {
        switch self {
        case .spanish: "es-ES"
        case .french: "fr-FR"
        case .german: "de-DE"
        case .italian: "it-IT"
        case .japanese: "ja-JP"
        case .vietnamese: "vi-VN"
        case .portuguese: "pt-BR"
        }
    }
    func grade(_ input: String, expected: String) -> Bool {
        let key = spellingKey(expected, acceptAccents: true)
        return !key.isEmpty && spellingKey(input, acceptAccents: true) == key
    }
}

extension StudyLanguage {
    /// Preserve letters whose marks change identity, such as Spanish ñ,
    /// Vietnamese tones, and German umlauts. The unaccented form is used
    /// separately to explain an error without weakening the grading rule.
    func spellingKey(_ text: String, acceptAccents: Bool = false) -> String {
        let local = text.precomposedStringWithCanonicalMapping.lowercased()
        let joined = local.split { $0.isPunctuation || $0.isWhitespace }
            .joined(separator: self == .japanese ? "" : " ")
        guard acceptAccents && [.french, .spanish, .italian, .portuguese].contains(self) else { return joined }
        if self == .spanish {
            return joined.map { c in
                c == "ñ" ? "ñ" : String(c).folding(options: .diacriticInsensitive, locale: Locale(identifier: voice))
            }.joined()
        }
        return joined.folding(options: .diacriticInsensitive, locale: Locale(identifier: voice))
    }
}

struct Phrase: Identifiable {
    let id: Int
    let english: String
    let symbol: String
    let local: String
    var tiles: [String] { local.split(separator: " ").map(String.init) }
    var display: String {
        let japanese = local.unicodeScalars.contains {
            $0.properties.isIdeographic || (0x3040...0x30FF).contains($0.value)
        }
        return japanese ? local.replacingOccurrences(of: " ", with: "") : local
    }
}

struct MiniUnit: Identifiable {
    let id: Int
    let title: String
    let subtitle: String
    let phrases: [Phrase]

    // Each row has English, a picture and seven short original translations,
    // in StudyLanguage.allCases order. Spaces delimit selectable phrase tiles.
    private static let chapters: [(String, String, [String])] = [
        ("First steps", "Order a snack", [
            "coffee|☕️|café|café|Kaffee|caffè|コーヒー|cà phê|café",
            "bread|🥖|pan|pain|Brot|pane|パン|bánh mì|pão",
            "water|💧|agua|eau|Wasser|acqua|水|nước|água",
            "tea|🍵|té|thé|Tee|tè|お茶|trà|chá",
            "milk|🥛|leche|lait|Milch|latte|牛乳|sữa|leite",
            "Bread and water|🥖|Pan y agua|Du pain et de l’eau|Brot und Wasser|Pane e acqua|パン と 水|Bánh mì và nước|Pão e água",
            "A coffee, please|☕️|Un café por favor|Un café s’il vous plaît|Einen Kaffee bitte|Un caffè per favore|コーヒー を ください|Cho tôi một cà phê|Um café por favor"
        ]),
        ("At the market", "Shop for fruit", [
            "apple|🍎|manzana|pomme|Apfel|mela|りんご|táo|maçã",
            "pear|🍐|pera|poire|Birne|pera|梨|lê|pera",
            "orange|🍊|naranja|orange|Orange|arancia|みかん|cam|laranja",
            "grape|🍇|uva|raisin|Traube|uva|ぶどう|nho|uva",
            "banana|🍌|plátano|banane|Banane|banana|バナナ|chuối|banana",
            "An apple and a pear|🍎|Una manzana y una pera|Une pomme et une poire|Ein Apfel und eine Birne|Una mela e una pera|りんご と 梨|Một quả táo và một quả lê|Uma maçã e uma pera",
            "I like bananas|🍌|Me gustan los plátanos|J’aime les bananes|Ich mag Bananen|Mi piacciono le banane|バナナ が 好きです|Tôi thích chuối|Eu gosto de bananas"
        ]),
        ("Animals", "Describe a pet", [
            "dog|🐕|perro|chien|Hund|cane|犬|chó|cachorro",
            "cat|🐈|gato|chat|Katze|gatto|猫|mèo|gato",
            "fish|🐟|pez|poisson|Fisch|pesce|魚|cá|peixe",
            "bird|🐦|pájaro|oiseau|Vogel|uccello|鳥|chim|pássaro",
            "rabbit|🐇|conejo|lapin|Kaninchen|coniglio|うさぎ|thỏ|coelho",
            "The cat sleeps|🐈|El gato duerme|Le chat dort|Die Katze schläft|Il gatto dorme|猫 が 寝ています|Con mèo ngủ|O gato dorme",
            "I have a dog|🐕|Tengo un perro|J’ai un chien|Ich habe einen Hund|Ho un cane|犬 を 飼っています|Tôi có một con chó|Eu tenho um cachorro"
        ]),
        ("On the move", "Ask about transport", [
            "train|🚆|tren|train|Zug|treno|電車|tàu hỏa|trem",
            "car|🚙|coche|voiture|Auto|auto|車|ô tô|carro",
            "bicycle|🚲|bicicleta|vélo|Fahrrad|bicicletta|自転車|xe đạp|bicicleta",
            "bus|🚌|autobús|bus|Bus|autobus|バス|xe buýt|ônibus",
            "plane|✈️|avión|avion|Flugzeug|aereo|飛行機|máy bay|avião",
            "Where is the train?|🚆|Dónde está el tren|Où est le train|Wo ist der Zug|Dov’è il treno|電車 は どこ ですか|Tàu hỏa ở đâu|Onde está o trem",
            "The bus arrives|🚌|El autobús llega|Le bus arrive|Der Bus kommt|Arriva l’autobus|バス が 来ます|Xe buýt đến|O ônibus chega"
        ]),
        ("Outdoors", "Talk about a place", [
            "mountain|⛰️|montaña|montagne|Berg|montagna|山|núi|montanha",
            "tree|🌳|árbol|arbre|Baum|albero|木|cây|árvore",
            "flower|🌷|flor|fleur|Blume|fiore|花|hoa|flor",
            "sun|☀️|sol|soleil|Sonne|sole|太陽|mặt trời|sol",
            "moon|🌙|luna|lune|Mond|luna|月|mặt trăng|lua",
            "The sun shines|☀️|El sol brilla|Le soleil brille|Die Sonne scheint|Il sole splende|太陽 が 輝いています|Mặt trời chiếu sáng|O sol brilha",
            "I see the moon|🌙|Veo la luna|Je vois la lune|Ich sehe den Mond|Vedo la luna|月 が 見えます|Tôi thấy mặt trăng|Eu vejo a lua"
        ]),
        ("At home", "Find everyday objects", [
            "book|📘|libro|livre|Buch|libro|本|sách|livro",
            "key|🔑|llave|clé|Schlüssel|chiave|鍵|chìa khóa|chave",
            "chair|🪑|silla|chaise|Stuhl|sedia|椅子|ghế|cadeira",
            "bed|🛏️|cama|lit|Bett|letto|ベッド|giường|cama",
            "door|🚪|puerta|porte|Tür|porta|ドア|cửa|porta",
            "Where is my key?|🔑|Dónde está mi llave|Où est ma clé|Wo ist mein Schlüssel|Dov’è la mia chiave|私の 鍵 は どこ ですか|Chìa khóa của tôi ở đâu|Onde está minha chave",
            "I read a book|📘|Leo un libro|Je lis un livre|Ich lese ein Buch|Leggo un libro|本 を 読みます|Tôi đọc một cuốn sách|Eu leio um livro"
        ])
    ]

    static func lessons(for language: StudyLanguage) -> [MiniUnit] {
        let column = StudyLanguage.allCases.firstIndex(of: language)! + 2
        return chapters.enumerated().map { i, chapter in
            let rows = chapter.2.enumerated().map { j, row in
                let parts = row.components(separatedBy: "|")
                precondition(parts.count == StudyLanguage.allCases.count + 2)
                return Phrase(id: 10 * i + j, english: parts[0], symbol: parts[1], local: parts[column])
            }
            return MiniUnit(id: i, title: chapter.0, subtitle: chapter.1, phrases: rows)
        }
    }
}
