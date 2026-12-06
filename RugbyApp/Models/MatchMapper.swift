//
//  MatchMapper.swift
//  RugbyApp
//
//  Created by marcel on 02.12.2026.
//

import Foundation

enum MatchMapper {
    enum MapperError: LocalizedError {
        case unknownTeam(String)
        case invalidDate(String)
        case invalidURL(String)
        
        var errorDescription: String? {
            switch self {
            case .unknownTeam(let name):
                return "Неизвестная команда: \(name)"
            case .invalidDate(let date):
                return "Не удалось распознать дату матча: \(date)"
            case .invalidURL(let url):
                return "Некорректная ссылка на матч: \(url)"
            }
        }
    }
    static func map(_ rugbyMatch: RugbyMatch) throws -> Match {
        let firstTeam = try team(for: rugbyMatch.firstTeam)
        let secondTeam = try team(for: rugbyMatch.secondTeam)
        let dateText = try parseDate(rugbyMatch.dateText)
        let id = try makeMatchID(from: rugbyMatch.id)
        return Match(id: id, homeTeam: firstTeam, awayTeam: secondTeam, homeScore: rugbyMatch.score?.first, awayScore: rugbyMatch.score?.second, date: dateText, tournament: rugbyMatch.tournament, round: rugbyMatch.round)
    }
    
    static func team(for sourceName: String) throws -> Team {
        let normalizedName = normalize(sourceName: sourceName)
        
        let teams: [String: Team] =
        [
            "dinamo": MatchesData.dinamo,
            "динамо": MatchesData.dinamo,
            
            "strelaakbars": MatchesData.strela,
            "стрелаакбарс": MatchesData.strela,
            
            "enisejstm": MatchesData.enisej,
            "енисейстм": MatchesData.enisej,
            
            "krasnyjy ar": MatchesData.krasnyjYar,
            "krasnyjyar": MatchesData.krasnyjYar,
            "красныйяр": MatchesData.krasnyjYar,
            
            "kuban": MatchesData.kuban,
            "кубань": MatchesData.kuban,
            "скккубань": MatchesData.kuban,
            
            "vva": MatchesData.vva,
            "vvapodmoskove": MatchesData.vva,
            "вваподмосковье": MatchesData.vva,
            
            "lipeck": MatchesData.lipeck,
            "липецк": MatchesData.lipeck,
            
            "taganijrog": MatchesData.rog,
            "таганийрог": MatchesData.rog,
            
            "zastava7": MatchesData.zastava,
            "застава7": MatchesData.zastava,
            
            "baltijskijshtorm": MatchesData.shtorm,
            "балтийскийшторм": MatchesData.shtorm,
            
            "lokomotiv": MatchesData.lokomotiv,
            "локомотив": MatchesData.lokomotiv
        ]
        guard let team = teams[normalizedName] else {
            throw MapperError.unknownTeam(sourceName)
        }
        return team
    }
    
    static func normalize(sourceName: String) -> String {
        return sourceName.lowercased().replacingOccurrences(
            of: "[^a-zа-яё0-9]",
            with: "",
            options: .regularExpression
        )
    }
    static func makeMatchID(from sourceURL: String) throws -> String {
        guard let url = URL(string: sourceURL) else {
            throw MapperError.invalidURL(sourceURL)
        }

        let id = url.lastPathComponent

        guard !id.isEmpty, id != "/" else {
            throw MapperError.invalidURL(sourceURL)
        }

        return id
    }
    static func parseDate(_ value: String) throws -> Date {
        let dateFormats = [
            "dd.MM.yyyy HH:mm:ss",
            "dd.MM.yyyy HH:mm",
            "yyyy-MM-dd HH:mm",
            "d MMMM yyyy HH:mm",
            "dd.MM.yyyy",
            "yyyy-MM-dd",
            "d MMMM yyyy"
        ]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.timeZone = TimeZone(identifier: "Europe/Moscow")
        for format in dateFormats {
            formatter.dateFormat = format
            if let date = formatter.date(from: value) {
                return date
            }
        }
        throw MapperError.invalidDate(value)
        
    }
}
