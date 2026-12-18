import RestStopCore
import SwiftUI

struct TilesView: View {
    @ObservedObject var model: TilesModel

    var body: some View {
        VStack(spacing: 6) {
            header
            if model.locationDenied {
                Text("Turn on Location for Rest Stop in Settings.")
                    .font(.title2).multilineTextAlignment(.center).padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    GridRow { tile(0); tile(1) }
                    GridRow { tile(2); tile(3) }
                }
            }
        }
        .padding(6)
        .background(Color.black)
    }

    private var header: some View {
        HStack {
            Text(model.course.map { "\(compass($0)) ▲" } ?? "—")
            Spacer()
            Text(model.mph.map { "\(Int($0.rounded())) mph" } ?? "")
        }
        .font(.system(.title3, design: .monospaced).weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
    }

    private func tile(_ i: Int) -> some View {
        let state = model.tiles[i]
        let closed = state.nearest?.stop.isOpen == false
        return Button {
            // A closed stop is no use: send them to the next open one.
            if let target = closed ? state.nextOpen?.stop : state.nearest?.stop { model.go(to: target) }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.kind.label)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(tint(state.kind))
                if let hit = state.nearest {
                    Text(milesText(hit.miles))
                        .font(.system(size: 54, weight: .black, design: .rounded))
                        .minimumScaleFactor(0.5).lineLimit(1)
                    Text(closed ? "CLOSED" : hit.stop.name)
                        .font(.title3.weight(.semibold)).lineLimit(1)
                        .foregroundStyle(closed ? .red : .secondary)
                    if let next = state.nextOpen {
                        Text("open in \(milesText(next.miles))").font(.headline)
                    }
                } else {
                    Text("none ahead").font(.title2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 22))
            .opacity(closed && state.nextOpen == nil ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    private func milesText(_ miles: Double) -> String {
        miles < 10 ? String(format: "%.1f mi", miles) : "\(Int(miles.rounded())) mi"
    }

    private func compass(_ degrees: Double) -> String {
        ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Int((degrees + 22.5) / 45) % 8]
    }

    private func tint(_ kind: StopKind) -> Color {
        switch kind {
        case .rest: return .cyan
        case .gas: return .green
        case .chickFilA: return .red
        case .mcDonalds: return .yellow
        }
    }
}
