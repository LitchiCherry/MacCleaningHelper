import Foundation
import OpenDirectory

enum PasswordVerifier {
    static func currentUserCanBeResolved() -> Bool {
        (try? currentUserRecord()) != nil
    }

    static func verify(_ password: String) -> Bool {
        guard !password.isEmpty else { return false }
        do {
            let record = try currentUserRecord()
            try record.verifyPassword(password)
            return true
        } catch {
            // No credentials or authentication errors are logged or persisted.
            return false
        }
    }

    private static func currentUserRecord() throws -> ODRecord {
        let node = try ODNode(session: ODSession.default(), type: UInt32(kODNodeTypeAuthentication))
        return try node.record(withRecordType: kODRecordTypeUsers, name: NSUserName(), attributes: nil)
    }
}
