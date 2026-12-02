import SwiftUI

/// Visual vocabulary for the state of a test or of a run. Domain types (e.g. TestDeckKit's
/// `TestStatus`) map onto this, so color, symbol and label are defined once for the suite.
/// System colors keep light / dark / increased-contrast working; the symbol means color is
/// never the only signal.
public enum RunStatus: String, CaseIterable, Sendable {
    case notRun, queued, running, passed, failed, error, skipped, incomplete, risky, cancelled

    /// Whether the state is still in progress (drives the pulsing dot / spinner).
    public var isActive: Bool { self == .queued || self == .running }

    public var label: String {
        switch self {
        case .notRun: "Not executed"
        case .queued: "Queued"
        case .running: "Running"
        case .passed: "Passed"
        case .failed: "Failed"
        case .error: "Error"
        case .skipped: "Skipped"
        case .incomplete: "Incomplete"
        case .risky: "Risky"
        case .cancelled: "Cancelled"
        }
    }

    public var symbol: String {
        switch self {
        case .notRun: "circle"
        case .queued: "clock"
        case .running: "arrow.triangle.2.circlepath"
        case .passed: "checkmark.circle.fill"
        case .failed: "xmark.circle.fill"
        case .error: "exclamationmark.octagon.fill"
        case .skipped: "forward.circle"
        case .incomplete: "circle.lefthalf.filled"
        case .risky: "exclamationmark.triangle.fill"
        case .cancelled: "stop.circle"
        }
    }

    @MainActor
    public var color: Color {
        switch self {
        case .notRun, .queued: .secondary
        case .running: DeckStyle.accent
        case .passed: .green
        case .failed, .error: .red
        case .skipped, .cancelled: .gray
        case .incomplete: .yellow
        case .risky: .orange
        }
    }
}

/// Status icon used in trees and lists (symbol + color + accessibility label).
public struct RunStatusIcon: View {
    public let status: RunStatus
    public var size: CGFloat

    public init(_ status: RunStatus, size: CGFloat = 13) {
        self.status = status
        self.size = size
    }

    public var body: some View {
        Image(systemName: status.symbol)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(status.color)
            .symbolEffect(.pulse, isActive: status.isActive)
            .frame(width: size + 4)
            .accessibilityLabel(status.label)
            .help(status.label)
    }
}
