//
//  MatchesViewModel.swift
//  RugbyApp
import Foundation
import Combine

@MainActor
final class MatchesViewModel: ObservableObject {
    @Published var matches: [Match] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    func loadFromFirebase () async {
        isLoading = true
        errorMessage = nil
        
        defer {
            isLoading = false
        }
        do {
            matches = try await FirebaseService.shared.fetchMatches()
            print("Загружено из Firebase: \(matches.count) матчей")
        } catch {
            errorMessage = error.localizedDescription
            print("Ошибка загрузки матчей из Firebase \(error)")
        }
    }
    
    func updateFirebaseFromParser() async {
        isLoading = true
        errorMessage = nil
        
        defer {
            isLoading = false
        }
        
        do {
            let rugbyMatches = try await RugbyMatches.load()
            let convertedMatches = try rugbyMatches.map {
                try MatchMapper.map($0)
            }
            
            try await FirebaseService.shared.saveMatches(matches: convertedMatches)
            matches = try await FirebaseService.shared.fetchMatches()
        }
        catch {
            errorMessage = error.localizedDescription
            print("Ошибка обновления матчей \(error)")
        }
    }
}
