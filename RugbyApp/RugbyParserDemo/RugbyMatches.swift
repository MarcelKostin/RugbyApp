// Foundation дает URL, URLRequest и URLSession для работы с адресами и сетью.
import Foundation
// SwiftSoup - подключенная библиотека для разбора HTML.
// Она помогает находить элементы страницы по их тегам, классам и атрибутам.
import SwiftSoup

// Модель одного матча. Здесь только данные, без интерфейса и сетевых запросов.
// Identifiable сообщает SwiftUI, какое поле отличает один матч от другого: id.
// Codable позволяет сохранять модель в JSON и читать ее обратно.
// Sendable означает, что значения этой модели можно безопасно передавать между
// задачами Swift Concurrency. Сейчас все ее поля неизменяемые и тоже Sendable.
struct RugbyMatch: Identifiable, Codable, Sendable {
    // Вложенная структура объединяет два числа в один счет.
    // Equatable позволяет сравнить два счета через ==.
    struct Score: Codable, Equatable, Sendable {
        // Порядок соответствует карточке сайта: первая команда и вторая.
        let first: Int
        let second: Int
    }

    // Используем адрес страницы матча как id. Пока ссылка не меняется,
    // повторная загрузка дает тот же id, в отличие от нового UUID каждый раз.
    // Эта же ссылка позволяет пользователю открыть источник информации.
    let id: String
    // Полные названия команд. Мы не предполагаем, кто играет дома или в гостях.
    let firstTeam: String
    let secondTeam: String
    // Адреса логотипов. Сами изображения этот парсер не скачивает.
    let firstLogo: URL
    let secondLogo: URL
    // Название соревнования и тур, например Чемпионат России и 4 тур.
    let tournament: String
    let round: String
    // Дату пока храним готовым текстом сайта, например 15 ноября 2026.
    // Для сортировки по датам позже понадобится преобразование в Date.
    let dateText: String
    // Вопросительный знак означает Optional: счет может отсутствовать.
    // nil и счет 0:0 - разные ситуации, поэтому не подставляем нули.
    let score: Score?
}

// Свои варианты ошибок позволяют понять, на каком этапе произошла проблема.
// LocalizedError дает текст для error.localizedDescription в ContentView.
enum RugbyLoadError: LocalizedError {
    // Пришел ответ, который не удалось представить как HTTPURLResponse.
    case invalidResponse
    // HTTP-ответ пришел, но его код не входит в диапазон успешных.
    // Int хранит сам код, например 404 или 500.
    case httpStatus(Int)
    // Полученные байты не удалось прочитать как текст UTF-8.
    case invalidEncoding
    // В HTML не нашлись ожидаемые карточки или обязательные поля.
    case changedMarkup

    // switch выбирает понятное описание для конкретного варианта ошибки.
    // В case .httpStatus(let code) извлекаем сохраненный внутри ошибки код.
    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The server did not return an HTTP response."
        case .httpStatus(let code): return "The server returned HTTP \(code)."
        case .invalidEncoding: return "The response is not UTF-8 HTML."
        case .changedMarkup: return "The match list is missing or its markup has changed."
        }
    }
}

// enum без case здесь просто объединяет связанные функции.
// static позволяет вызывать RugbyMatches.load() без создания объекта.
// Общая цепочка: адрес -> запрос -> HTML -> карточки -> массив RugbyMatch.
enum RugbyMatches {
    // URL(string:) возвращает Optional, потому что строка может быть некорректной.
    // Здесь ! используется для заранее проверенного постоянного адреса.
    // Для строки, введенной пользователем, нужен безопасный guard let.
    // Этот адрес показывает выбранный сайтом день, а не весь архив матчей.
    static let source = URL(string: "https://rugby.ru/matches/")!

    // async позволяет приостановить эту задачу, пока идет сетевой запрос.
    // throws сообщает, что функция может завершиться ошибкой.
    // При успехе она возвращает [RugbyMatch] - массив матчей.
    static func load() async throws -> [RugbyMatch] {
        // Создаем запрос. По умолчанию URLRequest использует HTTP-метод GET.
        var request = URLRequest(url: source)
        // Ограничиваем ожидание очередных данных от сервера.
        // Это не строгий лимит в 20 секунд на весь процесс загрузки.
        request.timeoutInterval = 20
        // data - байты страницы, response - сведения об ответе сервера.
        // await позволяет задаче ждать ответ, не блокируя поток ожиданием.
        // try нужен, потому что запрос может завершиться ошибкой, например без сети.
        let (data, response) = try await URLSession.shared.data(for: request)
        // as? пробует привести общий ответ к HTTPURLResponse.
        // guard let распаковывает Optional. При неудаче выходим через throw.
        guard let response = response as? HTTPURLResponse else {
            throw RugbyLoadError.invalidResponse
        }
        // Успешные HTTP-коды находятся в диапазоне 200...299.
        // Ошибочную страницу вроде 404 не пытаемся разбирать как список матчей.
        guard (200..<300).contains(response.statusCode) else {
            throw RugbyLoadError.httpStatus(response.statusCode)
        }
        // Превращаем байты в текст HTML. UTF-8 - кодировка текста,
        // которая в том числе поддерживает русские буквы.
        guard let html = String(data: data, encoding: .utf8) else {
            throw RugbyLoadError.invalidEncoding
        }
        // Передаем текст отдельной функции. Ошибка из parse уйдет вызывающему коду.
        return try parse(html)
    }

    // Здесь уже нет сети: на входе текст страницы, на выходе массив моделей.
    // Поэтому функцию можно проверять на заранее сохраненном HTML.
    // _ позволяет писать parse(html), без имени параметра перед аргументом.
    static func parse(_ html: String) throws -> [RugbyMatch] {
        // SwiftSoup превращает HTML в дерево элементов: div, span, a и другие.
        // Второй аргумент - базовый адрес для восстановления относительных ссылок.
        let document = try SwiftSoup.parse(html, source.absoluteString)
        // select ищет элементы по CSS-селектору, как при оформлении веб-страницы.
        // #matches_list - элемент с таким id, .matches-item - с таким классом.
        // > означает прямого потомка, пробел - потомка на любой глубине.
        // В итоге выбираем карточки .match_preview внутри списка матчей.
        let cards = try document.select("#matches_list > .matches-item .match_preview")
        // Пустой список может означать изменение разметки.
        // В этом простом примере день без матчей тоже вызовет эту ошибку:
        // пока мы не умеем отличать его от поломки парсера.
        guard !cards.isEmpty() else { throw RugbyLoadError.changedMarkup }

        // Сюда будем по очереди добавлять разобранные матчи.
        var matches: [RugbyMatch] = []
        // Set хранит уникальные значения. Он поможет заметить повторяющийся id.
        var ids = Set<String>()
        // Все следующие select выполняются внутри одной карточки, а не всей страницы.
        for card in cards {
            // :first-child выбирает .match-row, который идет первым среди
            // дочерних элементов своего родителя; внутри него ищем две команды.
            let teams = try card.select(".match-row:first-child > .match-team")
            // li - элементы списка. В проверенной разметке это турнир и тур.
            let details = try card.select(".match_preview--params > li")
            // Проверяем количество элементов до обращения по индексам.
            // a - тег ссылки, [href] требует наличие атрибута с адресом.
            // first() возвращает Optional: нужного элемента может не оказаться.
            // В этом guard все условия должны выполниться одновременно.
            guard teams.size() == 2, details.size() >= 2,
                  let link = try card.select("a.match_preview-link[href]").first(),
                  let date = try card.select(".match_preview-tournament > div > span").first()
            else { throw RugbyLoadError.changedMarkup }

            // absUrl читает адрес и при необходимости дополняет его базовым URL.
            let id = try link.absUrl("href")
            // Индексы начинаются с нуля: teams[0] - первая команда, teams[1] - вторая.
            // text() извлекает видимый текст без HTML-тегов.
            let firstTeam = try teams[0].select("span").text()
            let secondTeam = try teams[1].select("span").text()
            let tournament = try details[0].text()
            let round = try details[1].text()
            let dateText = try date.text()
            // Одного наличия HTML-элемента мало: его текст может быть пустым.
            // insert(id).inserted равен true только при первом добавлении id в Set.
            // Дубликаты и отсутствие обязательных полей считаем ошибкой.
            // Логотипы в этом примере тоже обязательны.
            guard !id.isEmpty, ids.insert(id).inserted,
                  !firstTeam.isEmpty, !secondTeam.isEmpty, !tournament.isEmpty,
                  !round.isEmpty, !dateText.isEmpty,
                  let firstLogo = try logo(in: teams[0]),
                  let secondLogo = try logo(in: teams[1])
            else { throw RugbyLoadError.changedMarkup }

            // В проверенной карточке счет состоит из трех span: 17, дефис, 10.
            // Сам тег time не гарантирует, что внутри счет: там может быть и время.
            let parts = try card.select(".match-time > time > span")
            // Optional без начального значения здесь равен nil.
            // Заполним счет только после успешной проверки всех его частей.
            var score: RugbyMatch.Score?
            // Сначала проверяем количество частей и разделитель.
            // Int(...) возвращает nil, если текст нельзя преобразовать в целое число.
            // Поэтому, например, 10:00 не станет счетом.
            if parts.size() == 3,
               try parts[1].text() == "-",
               let first = Int(try parts[0].text()),
               let second = Int(try parts[2].text()), first >= 0, second >= 0 {
                // .init - сокращенная запись RugbyMatch.Score(...).
                // Тип понятен Swift из объявления переменной score.
                score = .init(first: first, second: second)
            }
            // Если счет отсутствует или имеет другой формат, он останется nil.
            // Настоящий ноль сохраняется. Наличие счета не доказывает конец игры.
            // Собираем одну модель из полученных полей и добавляем ее в массив.
            matches.append(RugbyMatch(
                id: id, firstTeam: firstTeam, secondTeam: secondTeam,
                firstLogo: firstLogo, secondLogo: secondLogo,
                tournament: tournament, round: round, dateText: dateText, score: score
            ))
        }
        // Возвращаем массив только после успешного разбора всех карточек.
        // Если выше возникнет ошибка, частичный результат не будет возвращен.
        return matches
    }

    // private: вспомогательная функция доступна только внутри этого типа.
    // Element - один HTML-элемент SwiftSoup, здесь блок конкретной команды.
    // URL? может быть nil, а throws отдельно допускает ошибку самого разбора.
    private static func logo(in team: Element) throws -> URL? {
        // img - тег картинки, src - атрибут с ее адресом.
        // Если картинки нет, возвращаем nil; вызывающий guard выше это проверит.
        guard let image = try team.select("img[src]").first() else { return nil }
        // Возвращаем только адрес. Запрос за самой картинкой здесь не выполняется.
        return URL(string: try image.absUrl("src"))
    }
}
