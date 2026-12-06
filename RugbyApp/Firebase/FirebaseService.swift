//
//  FirebaseService.swift
//  RugbyApp
//
//  Created by marcel on 05.12.2026.
//
import Foundation
import FirebaseFirestore

final class FirebaseService {
    static let shared = FirebaseService()
    private let db = Firestore.firestore()
    private let matchesCollection = "matches"
    
    private init() {}
    
    func saveMatches (matches: [Match]) async throws {
        let encoder = Firestore.Encoder()
        
        for startIndex in stride(from: 0, to: matches.count, by: 500) {
            let batch = db.batch()
            let endIndex = min(startIndex+500, matches.count)
            for match in matches[startIndex..<endIndex] {
                let data = try encoder.encode(match)
                let document = db.collection(matchesCollection).document(match.id)
                batch.setData(data, forDocument: document)
            }
            try await batch.commit()
        }
    }
    func fetchMatches() async throws -> [Match] {
        let snapshot = try await db.collection(matchesCollection).order(by: "date").getDocuments()
        let matches = try snapshot.documents.map {
            document in try document.data(as: Match.self)
        }
        return matches
    }
}
