//
//  Components.swift
//  CougarTech
//

import SwiftUI

// MARK: - Theme

enum Theme {
    static let navy = Color(red: 0.0, green: 0.18, blue: 0.365)
    static let green = Color(red: 0.18, green: 0.62, blue: 0.36)
    static let amber = Color(red: 0.91, green: 0.64, blue: 0.09)
    static let red = Color(red: 0.84, green: 0.27, blue: 0.27)
    static let grey = Color.gray

    static func color(for status: FollowUpStatus) -> Color {
        switch status {
        case .green: green
        case .amber: amber
        case .red: red
        case .done: grey
        }
    }
}

// MARK: - Brand logos (Simple Icons SVGs; Microsoft and Windows drawn)

struct BrandLogo: View {
    let make: String
    var size: CGFloat = 28

    private static let colors: [String: Color] = [
        "apple": .primary,
        "dell": Color(red: 0.0, green: 0.49, blue: 0.72),
        "hp": Color(red: 0.0, green: 0.59, blue: 0.84),
        "lenovo": Color(red: 0.89, green: 0.14, blue: 0.10),
        "asus": .primary,
        "acer": Color(red: 0.51, green: 0.72, blue: 0.10),
        "samsung": Color(red: 0.08, green: 0.16, blue: 0.63)
    ]

    var body: some View {
        if let brand = Brand.named(make) {
            if brand.slug == "microsoft" {
                MicrosoftLogo(size: size)
            } else {
                Image("logo-\(brand.slug)")
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .foregroundStyle(Self.colors[brand.slug] ?? .primary)
            }
        } else {
            Image(systemName: "laptopcomputer")
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .foregroundStyle(.secondary)
        }
    }
}

// Four colored squares in Microsoft's colors
struct MicrosoftLogo: View {
    var size: CGFloat = 28

    var body: some View {
        let gap = size * 0.06
        let tile = (size - gap) / 2

        VStack(spacing: gap) {
            HStack(spacing: gap) {
                Rectangle().fill(Color(red: 0.95, green: 0.31, blue: 0.13)).frame(width: tile, height: tile)
                Rectangle().fill(Color(red: 0.50, green: 0.73, blue: 0.0)).frame(width: tile, height: tile)
            }
            HStack(spacing: gap) {
                Rectangle().fill(Color(red: 0.0, green: 0.64, blue: 0.94)).frame(width: tile, height: tile)
                Rectangle().fill(Color(red: 1.0, green: 0.73, blue: 0.0)).frame(width: tile, height: tile)
            }
        }
        .frame(width: size, height: size)
    }
}

// Monochrome four-pane window, drawn in code (not in SF Symbols or Simple Icons)
struct WindowsLogo: View {
    var size: CGFloat = 16

    var body: some View {
        let gap = size * 0.1
        let tile = (size - gap) / 2

        VStack(spacing: gap) {
            HStack(spacing: gap) {
                Rectangle().frame(width: tile, height: tile)
                Rectangle().frame(width: tile, height: tile)
            }
            HStack(spacing: gap) {
                Rectangle().frame(width: tile, height: tile)
                Rectangle().frame(width: tile, height: tile)
            }
        }
        .frame(width: size, height: size)
    }
}

// Black/white platform icon: Apple, Windows, Android
struct PlatformIcon: View {
    let platform: Platform
    var size: CGFloat = 16

    var body: some View {
        Group {
            switch platform {
            case .apple:
                Image("logo-apple").resizable().renderingMode(.template).scaledToFit()
            case .android:
                Image("logo-android").resizable().renderingMode(.template).scaledToFit()
            case .windows:
                WindowsLogo(size: size * 0.9)
            case .other:
                Image(systemName: "laptopcomputer").resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .foregroundStyle(.primary)
        .accessibilityLabel(platform.title)
    }
}

// MARK: - Demo caption banner

struct CaptionBanner: View {
    var viewModel: WorkOrderViewModel

    // Compact caption pill: tap = next caption, long press = previous
    var body: some View {
        if viewModel.showCaptions {
            HStack(spacing: 8) {
                Button {
                    withAnimation { viewModel.previousCaption() }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.footnote.weight(.bold))
                        .frame(width: 24, height: 32)
                        .contentShape(Rectangle())
                }
                .opacity(viewModel.canGoBackCaption ? 0.55 : 0.15)
                .disabled(!viewModel.canGoBackCaption)

                Text(viewModel.currentCaption)
                    .font(.system(size: 15, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    withAnimation { viewModel.nextCaption() }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.bold))
                        .frame(width: 24, height: 32)
                        .contentShape(Rectangle())
                }
                .opacity(viewModel.canGoForwardCaption ? 0.55 : 0.15)
                .disabled(!viewModel.canGoForwardCaption)
            }
            .tint(.white)
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(Capsule().fill(Theme.navy.opacity(0.9)))
            .shadow(radius: 6, y: 3)
            .padding(.horizontal, 16)
            .contentShape(Capsule())
            .onTapGesture { withAnimation { viewModel.nextCaption() } }
            .onLongPressGesture { withAnimation { viewModel.previousCaption() } }
            .animation(.default, value: viewModel.demoStep)
        }
    }
}

// MARK: - Signed-in technician menu

struct ActingTechMenu: View {
    var viewModel: WorkOrderViewModel

    var body: some View {
        Menu {
            Section("Signed in as \(viewModel.actingTech.name) · \(viewModel.actingTech.title)") {
                Button(role: .destructive) {
                    viewModel.clockOut()
                } label: {
                    Label("Clock out", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "person.crop.circle.fill")
                Text(viewModel.actingTechName)
                    .fontWeight(.semibold)
                    .fixedSize()
            }
        }
    }
}

// MARK: - Toast

struct ToastView: View {
    let message: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
            Image(systemName: "phone.fill")
            Text(message)
                .font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Capsule().fill(Theme.green))
        .shadow(radius: 8, y: 4)
    }
}

// MARK: - Follow-up pill

struct FollowUpPill: View {
    let order: WorkOrder
    let now: Date

    var body: some View {
        let status = order.followUpStatus(now: now)
        let color = Theme.color(for: status)

        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(order.sinceContactText(now: now))
                .lineLimit(1)
        }
        .fixedSize()
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(0.18)))
    }
}

// MARK: - Work order card

struct WorkOrderCard: View {
    let order: WorkOrder
    var showLane = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let status = order.followUpStatus(now: context.date)

            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Theme.color(for: status))
                    .frame(width: 6)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(order.customerName)
                            .font(.headline)
                            .lineLimit(1)
                        Spacer()
                        if showLane {
                            Text(order.lane.title)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Theme.navy)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Theme.navy.opacity(0.1)))
                                .fixedSize()
                        }
                        PlatformIcon(platform: order.platform)
                        if order.isUnderWarranty {
                            Image(systemName: "checkmark.shield.fill")
                                .foregroundStyle(Theme.green)
                        }
                    }

                    Text(order.deviceDescription)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(order.problem)
                        .font(.caption)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        FollowUpPill(order: order, now: context.date)
                        Spacer(minLength: 4)
                        Label(order.assignedTechName ?? "Unassigned", systemImage: "person.fill")
                            .font(.caption)
                            .lineLimit(1)
                            .foregroundStyle(order.assignedTechName == nil ? .secondary : Theme.navy)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Last update (shift handoff) card

struct LastUpdateCard: View {
    let entry: LogEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Where the last person left off", systemImage: "arrow.uturn.forward.circle.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.navy)

            if let entry {
                Text(entry.note)
                    .font(.body.weight(.medium))
                HStack {
                    Image(systemName: "person.fill")
                    Text(entry.technicianName)
                    Text("·")
                    Text(entry.timestamp, style: .relative)
                    Text("ago")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                Text("No notes yet.")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.navy.opacity(0.08)))
    }
}

// MARK: - Log row

struct LogRow: View {
    let entry: LogEntry
    var isEditable = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Image(systemName: entry.isSystem ? "gearshape" : "text.bubble.fill")
                    .foregroundStyle(entry.isSystem ? Color.secondary : Theme.navy)
                Text(entry.technicianName)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if isEditable {
                    Label("Swipe to edit · 5 min", systemImage: "pencil")
                        .font(.caption2)
                        .foregroundStyle(Theme.navy)
                } else if !entry.isSystem {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(entry.timestampString)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(entry.note)
                .font(entry.isSystem ? .callout.italic() : .callout)
                .foregroundStyle(entry.isSystem ? .secondary : .primary)
        }
        .padding(.vertical, 2)
    }
}
