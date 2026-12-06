import ChronoCore
import Foundation

extension TimerControlsViewModel {
    /// Closing the panel answers an open question the safe way, forgets a failure it has shown, and saves a typed
    /// title (spec menu-bar D7, D14).
    public func panelClosed() async {
        question = nil
        await flushTitle()
        failure = nil
    }
}
