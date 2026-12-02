import AVFoundation
import CantoCore
import Foundation

@MainActor
protocol LocalAudioPlaying {
    func load(fileURL: URL, rate: Double) throws
    func play() throws
    func pause()
    func replay() throws
    func setRate(_ rate: Double) throws
}

/// Local-file-only, pitch-preserving playback for persisted Cantonese audio.
@MainActor
final class LocalAudioPlayer: NSObject, LocalAudioPlaying, AVAudioPlayerDelegate {
    var onFinish: ((Bool) -> Void)?
    private var player: AVAudioPlayer?
    private(set) var loadedFileURL: URL?
    var playbackRate: Double { Double(player?.rate ?? 1) }
    private var observers: [NSObjectProtocol] = []

    override init() {
        super.init()
        for name in [AVAudioSession.interruptionNotification, AVAudioSession.routeChangeNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                guard Self.shouldPause(for: notification) else { return }
                Task { @MainActor in self?.pause() }
            })
        }
    }
    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }
    nonisolated static func shouldPause(for notification: Notification) -> Bool {
        if notification.name == AVAudioSession.interruptionNotification {
            return notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue
        }
        if notification.name == AVAudioSession.routeChangeNotification {
            return notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
        }
        return false
    }
    func load(fileURL: URL, rate: Double) throws {
        guard fileURL.isFileURL else { throw PlaybackError.localFileRequired }
        try validateRate(rate)
        let next = try AVAudioPlayer(contentsOf: fileURL)
        next.enableRate = true
        next.rate = Float(rate)
        guard next.duration > 0, next.prepareToPlay() else { throw PlaybackError.invalidAudio }
        player?.stop()
        player = next
        next.delegate = self
        loadedFileURL = fileURL
    }
    func play() throws {
        guard let player else { throw PlaybackError.missingAudio }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio)
        try session.setActive(true)
        guard player.play() else { throw PlaybackError.invalidAudio }
    }
    func pause() {
        player?.pause()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    func replay() throws {
        guard let player else { throw PlaybackError.missingAudio }
        player.currentTime = 0
        try play()
    }
    func setRate(_ rate: Double) throws {
        try validateRate(rate)
        guard let player else { throw PlaybackError.missingAudio }
        player.rate = Float(rate)
    }
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.player === player else { return }
            self.onFinish?(flag)
        }
    }
    private func validateRate(_ rate: Double) throws {
        guard rate.isFinite, (0.5...1.5).contains(rate) else { throw PlaybackError.invalidRate }
    }
    enum PlaybackError: Error { case localFileRequired, missingAudio, invalidAudio, invalidRate }
}
