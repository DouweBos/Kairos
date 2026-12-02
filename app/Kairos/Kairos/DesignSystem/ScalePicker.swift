// DesignSystem/ScalePicker.swift
// Kairos
//
// The floating Years · Months · All Photos switch over the library.

import SwiftUI

struct ScalePicker<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button {
                    withAnimation(.snappy(duration: 0.3)) { selection = option.value }
                } label: {
                    Text(option.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? Theme.pillSelectedText : Theme.textPrimary)
                        .padding(.horizontal, Theme.Spacing.md)
                        .padding(.vertical, 7)
                        .background {
                            if isSelected {
                                Capsule().fill(Theme.pillSelected).matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .glassSurface(in: Capsule())
        .shadow(color: Theme.viewerBackground.opacity(0.18), radius: 16, y: 6)
    }
}

#Preview {
    @Previewable @State var selection = 2
    ZStack {
        GeneratedArtwork(seed: "picker")
        ScalePicker(options: [(0, "Years"), (1, "Months"), (2, "All Photos")], selection: $selection)
    }
    .frame(width: 400, height: 200)
}
