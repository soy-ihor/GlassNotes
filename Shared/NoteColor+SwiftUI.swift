import SwiftUI

extension NoteColor {
    var color: Color {
        switch self {
        case .blue: .blue
        case .orange: .orange
        case .green: .green
        case .red: .red
        case .purple: .purple
        case .pink: .pink
        case .yellow: .yellow
        case .gray: .gray
        }
    }
}
