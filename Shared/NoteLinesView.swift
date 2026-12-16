import SwiftUI

struct NoteLinesView: View {
    let lines: [NoteLine]
    let size: Double
    let tint: Color
    var toggleURL: ((Int) -> URL)?

    var body: some View {
        TopFittingStack(spacing: size * 0.5, minRowHeight: size * 1.25) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                row(line, index: index)
            }
        }
        .font(.system(size: size))
    }

    @ViewBuilder
    private func row(_ line: NoteLine, index: Int) -> some View {
        switch line {
        case .item(let text, let done):
            HStack(alignment: .firstTextBaseline, spacing: size * 0.6) {
                toggle(index) {
                    checkmark(done)
                        .frame(width: size * 1.15, height: size * 1.15)
                }
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + size * 0.35 }
                Text(text)
                    .strikethrough(done)
                    .foregroundStyle(done ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .text(let text):
            Text(text)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .gap:
            Color.clear.frame(height: size * 0.2)
        }
    }

    @ViewBuilder
    private func toggle(_ index: Int, @ViewBuilder label: () -> some View) -> some View {
        if let toggleURL {
            Link(destination: toggleURL(index), label: label)
        } else {
            label()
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

struct TopFittingStack: Layout {
    let spacing: CGFloat
    let minRowHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let ideal = subviews.reduce(0) { total, row in
            total + row.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        } + spacing * CGFloat(max(subviews.count - 1, 0))
        return CGSize(width: width, height: min(ideal, proposal.height ?? ideal))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in subviews {
            let ideal = row.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
            let remaining = bounds.maxY - y
            guard remaining >= min(ideal, minRowHeight) else {
                row.place(at: CGPoint(x: bounds.minX, y: bounds.maxY + 10_000), proposal: .zero)
                continue
            }
            let height = min(ideal, remaining)
            row.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
                      proposal: ProposedViewSize(width: bounds.width, height: height))
            y += height + spacing
        }
    }
}
