enum ExitPolicy {
    static func permitsExit(cleaning: Bool, protected: Bool, passwordVerified: Bool) -> Bool {
        !cleaning || !protected || passwordVerified
    }
}
