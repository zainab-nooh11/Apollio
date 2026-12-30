//
//  FirestoreProgressService.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation
import FirebaseFirestore

/// ProgressService on Firestore:
///   challenges/{id}                  `playerIds` finds the finished challenges a player was in
///   users/{uid}/plays/{challengeId}  the player's history, and proof the XP was already added
///   users/{uid}                      the totals
///   rankings/{uid}                   public copy of the name and XP, for the global Rankings
/// The history entry and the totals are written in one transaction, and the rules check both against
/// the challenge's results, so XP can't be lost, added twice or invented.
final class FirestoreProgressService: ProgressService {
    private let db = Firestore.firestore()
    /// The last count, reused until the player finishes another challenge.
    private var bahrainCount: (userId: String, challengesPlayed: Int, progress: BahrainProgress)?

    private func plays(of userId: String) -> CollectionReference {
        db.collection("users").document(userId).collection("plays")
    }

    func claimResults(for user: AppUser) async throws -> AppUser? {
        try await ServiceError.wrap {
            let played = db.collection("challenges").whereField("playerIds", arrayContains: user.id)
            // One read when there's nothing new, which is most of the time.
            let total = try await played.count.getAggregation(source: .server).count.intValue
            guard total != user.challengesPlayed ?? 0 else { return nil }

            let claimed = Set(try await plays(of: user.id).getDocuments(source: .server).documents.map(\.documentID))
            let unclaimed = try await played.getDocuments(source: .server).documents
                .filter { !claimed.contains($0.documentID) && $0.get("status") as? String == Challenge.Status.completed.rawValue }
                // Oldest first, so streaks count the days in order.
                .sorted { Self.endedAt($0) < Self.endedAt($1) }

            let profile = db.collection("users").document(user.id)
            for challenge in unclaimed {
                try await ProgressTransaction.claim(challenge.reference, for: user.id, profile: profile,
                                                    play: plays(of: user.id).document(challenge.documentID), in: db)
            }
            return try FirestoreCoding.decode(AppUser.self, from: try await profile.getDocument(source: .server))
        }
    }

    func plays(userId: String, limit: Int) async throws -> [PlayRecord] {
        try await ServiceError.wrap {
            let snapshot = try await plays(of: userId).order(by: "playedAt", descending: true).limit(to: limit).getDocuments()
            return FirestoreCoding.decodeAll(PlayRecord.self, from: snapshot)
        }
    }

    /// Matches the category's ID, not the name in the history, so renaming a category changes nothing.
    func bahrainProgress(for user: AppUser) async throws -> BahrainProgress {
        let challengesPlayed = user.challengesPlayed ?? 0
        guard challengesPlayed > 0 else { return BahrainProgress() }
        if let saved = bahrainCount, saved.userId == user.id, saved.challengesPlayed == challengesPlayed {
            return saved.progress
        }
        return try await ServiceError.wrap {
            let marked = try await db.collection("categories").whereField("isBahrain", isEqualTo: true)
                .getDocuments(source: .server).documents.map(\.documentID)
            let categoryIds = QuizCategory.bahrainIds.union(marked)
            let finished = try await db.collection("challenges").whereField("playerIds", arrayContains: user.id)
                .getDocuments(source: .server).documents
                .filter { categoryIds.contains($0.get("categoryId") as? String ?? "") }
            // The same rule as the wins on Profile: first place with at least one point.
            let won = finished.filter {
                let result = ($0.get("results") as? [String: Any])?[user.id] as? [String: Any]
                return result?["rank"] as? Int == 1 && (result?["score"] as? Int ?? 0) > 0
            }
            let progress = BahrainProgress(finished: finished.count, won: won.count)
            bahrainCount = (user.id, challengesPlayed, progress)
            return progress
        }
    }

    // MARK: Rankings

    private var rankings: CollectionReference { db.collection("rankings") }

    func publishRanking(userId: String) async throws {
        try await ServiceError.wrap {
            // From the server, because the rules compare the copy with the saved profile.
            let profile = try await db.collection("users").document(userId).getDocument(source: .server)
            guard let user = try FirestoreCoding.decode(AppUser.self, from: profile),
                  user.role == .player, user.status == .active, user.xp > 0 else { return }
            let entry = PlayerRanking(id: userId, name: user.fullName, xp: user.xp)
            let saved = try await rankings.document(userId).getDocument(source: .server)
            guard try FirestoreCoding.decode(PlayerRanking.self, from: saved) != entry else { return }
            try await rankings.document(userId).setData(try FirestoreCoding.encode(entry))
        }
    }

    func topPlayers(limit: Int) async throws -> [PlayerRanking] {
        try await ServiceError.wrap {
            let snapshot = try await rankings.order(by: "xp", descending: true).limit(to: limit).getDocuments(source: .server)
            return FirestoreCoding.decodeAll(PlayerRanking.self, from: snapshot)
        }
    }

    func playerCount(withMoreXPThan xp: Int) async throws -> Int {
        try await ServiceError.wrap {
            try await rankings.whereField("xp", isGreaterThan: xp).count.getAggregation(source: .server).count.intValue
        }
    }

    /// Listens only to blocked accounts, so it costs one read for each. An account that leaves
    /// the query was reactivated: its entry is copied again from the saved profile.
    func syncRankingsWithAccountStatus() async {
        let blocked = [AppUser.Status.suspended.rawValue, AppUser.Status.removed.rawValue]
        let listener = db.collection("users").whereField("status", in: blocked)
            .addSnapshotListener { [rankings] snapshot, _ in
                for change in snapshot?.documentChanges ?? [] {
                    let userId = change.document.documentID
                    switch change.type {
                    case .added: rankings.document(userId).delete()
                    // If this fails, the player's own app does it when they next open it.
                    case .removed: Task { try? await self.publishRanking(userId: userId) }
                    case .modified: break
                    }
                }
            }
        defer { listener.remove() }
        while !Task.isCancelled { try? await Task.sleep(for: .seconds(3_600)) }
    }

    private static func endedAt(_ snapshot: DocumentSnapshot) -> Date {
        (snapshot.get("endedAt") as? Timestamp)?.dateValue() ?? .distantPast
    }
}

/// `nonisolated`: Firestore runs the transaction block on its own queue, not the main thread.
nonisolated private enum ProgressTransaction {
    /// Adds one challenge's result. Does nothing if it was already added or has no result for this player.
    static func claim(_ challenge: DocumentReference, for uid: String, profile: DocumentReference,
                      play: DocumentReference, in db: Firestore) async throws {
        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                guard try !transaction.getDocument(play).exists else { return nil }
                let game = try transaction.getDocument(challenge)
                let user = try transaction.getDocument(profile)
                guard user.exists,
                      let results = game.get("results") as? [String: Any],
                      let result = results[uid] as? [String: Any],
                      let endedAt = game.get("endedAt") as? Timestamp else { return nil }

                func int(_ value: Any?) -> Int { (value as? NSNumber)?.intValue ?? 0 }
                var progress = PlayerProgress(xp: int(user.get("xp")), streak: int(user.get("streak")),
                                              longestStreak: int(user.get("longestStreak")),
                                              lastPlayedDay: int(user.get("lastPlayedDay")),
                                              challengesPlayed: int(user.get("challengesPlayed")),
                                              challengesWon: int(user.get("stats.challengesWon")))
                progress.add(xpEarned: int(result["xpEarned"]), rank: int(result["rank"]),
                             score: int(result["score"]), playedAt: endedAt.dateValue())

                // Copied exactly as stored: the rules compare them with the challenge.
                transaction.setData([
                    "name": game.get("name") ?? "",
                    "categoryName": game.get("categoryName") ?? "",
                    "questionCount": int(game.get("questionCount")),
                    "playerCount": results.count,
                    "score": int(result["score"]),
                    "correctCount": int(result["correctCount"]),
                    "rank": int(result["rank"]),
                    "xpEarned": int(result["xpEarned"]),
                    "playedAt": endedAt
                ], forDocument: play)
                transaction.updateData([
                    "xp": progress.xp,
                    "level": progress.level,
                    "streak": progress.streak,
                    "longestStreak": progress.longestStreak,
                    "lastPlayedDay": progress.lastPlayedDay,
                    "lastPlayId": challenge.documentID,
                    "challengesPlayed": progress.challengesPlayed,
                    "stats.challengesWon": progress.challengesWon
                ], forDocument: profile)
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }
}
