import Foundation
import FirebaseCore
import FirebaseDatabase

// MARK: - FirebaseTransport

/// `MatchTransport` on Firebase Realtime Database.
///
/// Layout, under the same two top-level nodes earlier versions used:
/// ```
/// lobby/{room}          { waiting, v, private, createdAt, guest? }
/// games/{room}/state    the encoded Match
/// games/{room}/forfeit  "one" or "two"
/// ```
@MainActor
final class FirebaseTransport: MatchTransport {

    /// `false` when the build has no GoogleService-Info.plist. Firebase crashes if it
    /// is configured without one, so online play is switched off instead.
    static let isAvailable: Bool = {
        guard Bundle.main.path (forResource: "GoogleService-Info", ofType: "plist") != nil else { return false }
        if FirebaseApp.app () == nil { FirebaseApp.configure () }
        return true
    }()

    private let db = Database.database ().reference ()

    private func lobby (_ id: String) -> DatabaseReference { db.child ("lobby").child (id) }
    private func game (_ id: String) -> DatabaseReference { db.child ("games").child (id) }

    // MARK: Lobby

    func fetchRooms (_ done: @escaping @MainActor (Result<[Room], Error>) -> Void) {
        db.child ("lobby").observeSingleEvent (of: .value) { snapshot in
            let rooms = snapshot.children.compactMap { ($0 as? DataSnapshot).flatMap (Self.room) }
            MainActor.assumeIsolated { done (.success (rooms)) }
        } withCancel: { error in
            MainActor.assumeIsolated { done (.failure (error)) }
        }
    }

    func createRoom (_ room: Room, _ done: @escaping @MainActor (Error?) -> Void) {
        let ref = lobby (room.id)
        // Without this, force-quitting while searching leaves a ghost room behind.
        ref.onDisconnectRemoveValue ()
        ref.setValue (["waiting": true, "v": room.version, "private": room.isPrivate, "createdAt": room.createdAt]) { error, _ in
            MainActor.assumeIsolated { done (error) }
        }
    }

    func claimRoom (_ id: String, guest: String, _ done: @escaping @MainActor (Bool) -> Void) {
        lobby (id).runTransactionBlock ({ data in
            // `nil` means "not cached yet". Firebase calls again with the real value.
            guard var room = data.value as? [String: Any] else { return .success (withValue: data) }
            guard room ["guest"] == nil, room ["v"] as? Int == Match.version else { return .abort () }
            room ["guest"] = guest
            data.value = room
            return .success (withValue: data)
        }, andCompletionBlock: { _, committed, snapshot in
            let owner = (snapshot?.value as? [String: Any])? ["guest"] as? String
            MainActor.assumeIsolated { done (committed && owner == guest) }
        })
    }

    func observeRoom (_ id: String, _ onChange: @escaping @MainActor (Room?) -> Void) {
        lobby (id).observe (.value) { snapshot in
            let room = Self.room (snapshot)
            MainActor.assumeIsolated { onChange (room) }
        }
    }

    func stopObservingRoom (_ id: String) { lobby (id).removeAllObservers () }

    func removeRoom (_ id: String) {
        lobby (id).cancelDisconnectOperations ()
        lobby (id).removeValue ()
    }

    private nonisolated static func room (_ snapshot: DataSnapshot) -> Room? {
        guard let value = snapshot.value as? [String: Any] else { return nil }
        return Room (id: snapshot.key,
                     version: value ["v"] as? Int ?? 2,
                     isPrivate: value ["private"] as? Bool ?? false,
                     createdAt: value ["createdAt"] as? Double ?? 0,
                     guest: value ["guest"] as? String)
    }

    // MARK: Match

    func publish (_ match: Match, room: String) {
        guard let data = try? JSONEncoder ().encode (match),
              let value = try? JSONSerialization.jsonObject (with: data) else { return }
        game (room).child ("state").setValue (value)
    }

    func observeMatch (_ id: String, _ onChange: @escaping @MainActor (Match) -> Void) {
        game (id).child ("state").observe (.value) { snapshot in
            guard let value = snapshot.value as? [String: Any],
                  let data = try? JSONSerialization.data (withJSONObject: value),
                  let match = try? JSONDecoder ().decode (Match.self, from: data),
                  match.version == Match.version else { return }
            MainActor.assumeIsolated { onChange (match) }
        }
    }

    func observeForfeit (_ id: String, _ onChange: @escaping @MainActor (Side) -> Void) {
        game (id).child ("forfeit").observe (.value) { snapshot in
            guard let side = (snapshot.value as? String).flatMap (Side.init (rawValue:)) else { return }
            MainActor.assumeIsolated { onChange (side) }
        }
    }

    func setForfeit (_ side: Side, room: String)  { game (room).child ("forfeit").setValue (side.rawValue) }
    func armForfeit (_ side: Side, room: String)  { game (room).child ("forfeit").onDisconnectSetValue (side.rawValue) }
    func disarmForfeit (room: String)             { game (room).child ("forfeit").cancelDisconnectOperations () }

    func stopObservingMatch (_ id: String) {
        game (id).child ("state").removeAllObservers ()
        game (id).child ("forfeit").removeAllObservers ()
    }

    func removeMatch (_ id: String) { game (id).removeValue () }
}
