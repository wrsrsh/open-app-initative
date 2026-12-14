import Foundation

/// Context for the two authored sentences in every unit, in course order.
/// These are short notes about the examples themselves, never explanations
/// inferred from a learner's free text.
struct LessonNote {
    let sentence: Phrase
    let detail: String

    init?(language: StudyLanguage, phraseID: Int) {
        let unit = phraseID / 10
        let item = phraseID % 10
        let lessons = MiniUnit.lessons(for: language)
        guard phraseID >= 0, lessons.indices.contains(unit), (0...6).contains(item) else { return nil }
        let example: Int
        if item == 5 || item == 6 { example = item - 5 }
        else {
            let secondSubjects = [0, 4, 0, 3, 4, 0]
            example = item == secondSubjects[unit] ? 1 : 0
        }
        sentence = lessons[unit].phrases[5 + example]
        detail = Self.collection(language)[unit * 2 + example]
    }

    private static func collection(_ language: StudyLanguage) -> [String] {
        switch language {
        case .spanish: [
            "The short word «y» joins pan and agua. In English it means “and.”",
            "«Un» goes before café. Put «por favor» at the end to make a polite request.",
            "Manzana and pera both take «una». Use it before each fruit here.",
            "«Me gustan» goes with the plural los plátanos. One banana would take «me gusta».",
            "«El gato» is the cat. The action duerme comes right after it.",
            "«Tengo» already means “I have.” You can leave out yo.",
            "Ask where something is with «dónde está». Accent marks matter in questions.",
            "«El autobús» is the subject. Llega tells you it arrives.",
            "«El sol» is the sun. The word brilla describes what it does.",
            "«Veo» means “I see.” Luna takes the article la.",
            "«Mi» means “my.” It goes right before llave.",
            "«Leo» means “I read.” Un libro means “a book.”"
        ]
        case .french: [
            "«Du pain» and «de l’eau» refer to unspecified amounts. Et joins them.",
            "«Un» goes before café. The phrase s’il vous plaît makes the order polite.",
            "Pomme and poire both take «une» here. Et joins the two fruits.",
            "«Je» shortens to j’ before aime. Les marks bananes as plural.",
            "«Le chat» is the cat. Dort describes the action, sleeping.",
            "«J’ai» combines je and ai. Together they mean “I have.”",
            "«Où» asks where. Without its accent, ou means “or.”",
            "«Le bus» is the subject. Arrive tells you what it does.",
            "«Le soleil» is the sun. Brille is the verb “shines.”",
            "«Je vois» means “I see.” Lune takes the article la.",
            "«Ma» means “my” and agrees with the feminine noun clé.",
            "«Je lis» means “I read.” Un livre means “a book.”"
        ]
        case .german: [
            "Brot and Wasser are nouns, so both start with capitals. Und joins them.",
            "An order for Kaffee takes «einen» here. Bitte makes the request polite.",
            "Apfel takes «ein» and Birne takes «eine». The nouns start with capitals.",
            "«Ich mag» means “I like.” Bananen is the plural of Banane.",
            "«Die Katze» is the cat. The verb schläft keeps its umlaut.",
            "Use «einen Hund» after ich habe because the dog is the object.",
            "Start with the question word wo, then ist. Der Zug is the train.",
            "«Kommt an» is a split verb. The small word an goes at the end.",
            "«Die Sonne» is the sun. Scheint describes how it shines.",
            "Der Mond becomes «den Mond» because it is the thing you see.",
            "«Mein» goes before Schlüssel. Keep the two dots over ü.",
            "«Ich lese» means “I read.” Ein Buch means “a book.”"
        ]
        case .italian: [
            "«E» joins pane and acqua. With an accent, è would mean “is.”",
            "«Un caffè» is one coffee. Per favore makes the request polite.",
            "Mela and pera both take «una» in this example.",
            "«Mi piacciono» goes with the plural le banane. One banana takes mi piace.",
            "«Il gatto» is the cat. Dorme tells you that it sleeps.",
            "«Ho» means “I have.” The h is silent.",
            "«Dov’è» joins dove and è. It means “where is.”",
            "Autobus starts with a vowel, so the article becomes «l’».",
            "«Il sole» is the sun. Splende means “shines.”",
            "«Vedo» means “I see.” Use la with luna.",
            "«La mia chiave» includes the article la before the possessive mia.",
            "«Leggo» means “I read.” Un libro means “a book.”"
        ]
        case .japanese: [
            "The particle と goes between パン and 水. It means “and” here.",
            "を marks what you want. ください at the end makes this a request.",
            "と joins the two fruits. The nouns here need no word for “a.”",
            "が marks the thing you like. 好きです expresses liking it.",
            "が marks the cat as the subject. 寝ています describes sleeping now.",
            "を marks the dog as the pet you keep. 飼っています expresses keeping a pet.",
            "は marks the train as the topic. どこですか asks where it is.",
            "が marks the bus as the subject. 来ます means “comes.”",
            "が marks the sun as the subject. 輝いています describes it shining.",
            "が marks what is visible. 見えます means “is visible” or “can be seen.”",
            "私の means “my.” Put it before 鍵, the key.",
            "を marks the book as the thing being read. The verb 読みます comes last."
        ]
        case .vietnamese: [
            "«Và» joins bánh mì and nước. Keep the tone mark on à.",
            "«Cho tôi» begins the request. Một means one.",
            "«Một quả» comes before each fruit when counting it. Và joins the pair.",
            "«Tôi thích» means “I like.” Chuối is the fruit.",
            "«Con» is a classifier for animals. Con mèo means the cat here.",
            "«Tôi có» means “I have.” Một con chó means one dog.",
            "«Ở đâu» asks where. It comes after the thing you are looking for.",
            "«Xe buýt» is a bus. Đến means “arrives.” Keep the stroke in đ.",
            "«Mặt trời» is the sun. The phrase chiếu sáng means “shines.”",
            "«Tôi thấy» means “I see.” Mặt trăng is the moon.",
            "«Của tôi» follows chìa khóa to show that the key is mine.",
            "«Tôi đọc» means “I read.” Sách means book or books here."
        ]
        case .portuguese: [
            "«E» joins pão and água. Pão keeps the tilde over ã.",
            "«Um café» is one coffee. Por favor makes the request polite.",
            "Maçã and pera both take «uma» here. E joins the fruits.",
            "Use «gosto de» for “I like.” De comes before bananas.",
            "«O gato» is the cat. Dorme tells you that it sleeps.",
            "«Eu tenho» means “I have.” Um cachorro is one dog.",
            "«Onde está» asks where something is. O trem is the train.",
            "«O ônibus» means the bus. Chega describes it arriving.",
            "«O sol» is the sun. Brilha means “shines.”",
            "«Eu vejo» means “I see.” Lua takes the article a.",
            "«Minha» agrees with chave. A minha chave means “my key.”",
            "«Eu leio» means “I read.” Um livro is one book."
        ]
        }
    }
}
