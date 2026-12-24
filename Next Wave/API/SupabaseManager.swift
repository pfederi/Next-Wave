import Foundation
import Supabase

actor SupabaseManager {
    static let shared = SupabaseManager()

    let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: SupabaseConfig.url,
            supabaseKey: SupabaseConfig.anonKey,
            // Opt in to supabase-swift's future default (PR #822): emit the stored
            // session as-is. We don't observe authStateChanges, and
            // `ensureSession()` reads `auth.session`, which refreshes an expired
            // session itself, so behavior is unchanged; this silences the runtime warning.
            options: SupabaseClientOptions(
                auth: .init(emitLocalSessionAsInitialSession: true)
            )
        )
    }

    /// Ensures an anonymous session exists. Returns the current user id.
    @discardableResult
    func ensureSession() async throws -> UUID {
        if let session = try? await client.auth.session {
            return session.user.id
        }
        let session = try await client.auth.signInAnonymously()
        return session.user.id
    }
}
