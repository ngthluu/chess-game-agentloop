import Foundation

#if canImport(AVFoundation)
import AVFoundation
#endif

public final class AVFoundationMoveSoundPlayer {
    private var players: [MoveSound: PlatformAudioPlayer] = [:]

    public init(
        assetManifest: ChessUIAssetManifest? = ChessUIAssetManifest.load(),
        bundle: Bundle? = nil
    ) {
        guard let assetManifest else { return }
        let bundle = bundle ?? .module

        for sound in MoveSound.allCases {
            guard let url = assetManifest.soundURL(for: sound, bundle: bundle),
                  let player = PlatformAudioPlayer(url: url) else {
                continue
            }
            players[sound] = player
        }
    }

    public var availableSounds: Set<MoveSound> {
        Set(players.keys)
    }

    public func play(_ sound: MoveSound) {
        guard availableSounds.contains(sound) else { return }
        players[sound]?.playFromStart()
    }
}

#if canImport(AVFoundation)
private final class PlatformAudioPlayer {
    private let player: AVAudioPlayer

    init?(url: URL) {
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        self.player = player
        self.player.prepareToPlay()
    }

    func playFromStart() {
        player.currentTime = 0
        player.play()
    }
}
#else
private final class PlatformAudioPlayer {
    init?(url: URL) {
        return nil
    }

    func playFromStart() {}
}
#endif
