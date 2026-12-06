/// One command at a time. Actors are reentrant: while a command waits for the store, another would run, read the
/// session before the first had saved it, and be overwritten (spec timer-core "One command at a time").
///
/// Every public command starts with `await turn()` and `defer { endTurn() }`; the helpers they share don't.
extension TimerService {
    /// Waits until no other command is running.
    func turn() async {
        guard isBusy else {
            isBusy = true
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    /// Hands the turn to the command that has waited longest.
    func endTurn() {
        if waiting.isEmpty {
            isBusy = false
        } else {
            waiting.removeFirst().resume()
        }
    }
}
