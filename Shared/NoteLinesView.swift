import SwiftUI

struct NoteLinesView: View {
    let lines: [NoteLine]
    let size: Double
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: size * 0.5) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                row(line)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.system(size: size))
    }

    @ViewBuilder
    private func row(_ line: NoteLine) -> some View {
        switch line {
        case .item(let text, let done):
            HStack(alignment: .firstTextBaseline, spacing: size * 0.6) {
                checkmark(done)
                    .frame(width: size * 1.15, height: size * 1.15)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + size * 0.35 }
                Text(text)
                    .strikethrough(done)
                    .foregroundStyle(done ? .secondary : .primary)
                    .lineLimit(2)
            }
        case .text(let text):
            Text(text)
        case .gap:
            Color.clear.frame(height: size * 0.2)
        }
    }

    @ViewBuilder
    private func checkmark(_ done: Bool) -> some View {
        if done {
            Image(systemName: "checkmark.circle.fill")
                .resizable()
                .foregroundStyle(tint)
                .widgetAccentable()
        } else {
            Circle().strokeBorder(.tertiary, lineWidth: 1.2)
        }
    }
}
