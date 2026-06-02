import ChessEngine
import Observation

@Observable
public final class GameViewModel {
    public var position: Position
    public var isBoardFlipped: Bool

    public init(position: Position = .start, isBoardFlipped: Bool = false) {
        self.position = position
        self.isBoardFlipped = isBoardFlipped
    }
}
