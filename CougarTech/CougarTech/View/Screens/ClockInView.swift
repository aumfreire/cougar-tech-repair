//
//  ClockInView.swift
//  CougarTech
//
//  Shared front-desk device: each tech clocks in with their own PIN.
//

import SwiftUI

struct ClockInView: View {
    var viewModel: WorkOrderViewModel

    private struct Constants {
        static let pinLength = 4
    }

    @State private var selectedTech: Technician?
    @State private var pin = ""
    @State private var showError = false
    @FocusState private var pinFocused: Bool

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 12)

            VStack(spacing: 8) {
                Image(systemName: "wrench.and.screwdriver.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.white)
                    .frame(width: 88, height: 88)
                    .background(RoundedRectangle(cornerRadius: 20).fill(Theme.navy))
                Text("Cougar Tech Repair")
                    .font(.title.bold())
                Text(selectedTech == nil ? "Who's working? Tap your name to clock in." : "Enter your 4-digit PIN")
                    .foregroundStyle(.secondary)
            }

            if let tech = selectedTech {
                pinEntry(for: tech)
            } else {
                techButtons
            }

            Spacer()

            Text("Demo PINs · Alex 1111 · Sam 2222 · Morgan 3333")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .animation(.default, value: selectedTech)
    }

    private var techButtons: some View {
        VStack(spacing: 12) {
            ForEach(Technician.all) { tech in
                Button {
                    selectedTech = tech
                    pin = ""
                    showError = false
                    pinFocused = true
                } label: {
                    HStack {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.title)
                            .foregroundStyle(Theme.navy)
                        VStack(alignment: .leading) {
                            Text(tech.name).font(.headline)
                            Text("\(tech.title) · \(tech.skills.map(\.title).sorted().joined(separator: ", "))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemGroupedBackground)))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func pinEntry(for tech: Technician) -> some View {
        VStack(spacing: 16) {
            Text(tech.name)
                .font(.title2.bold())

            HStack(spacing: 14) {
                ForEach(0..<Constants.pinLength, id: \.self) { index in
                    Circle()
                        .fill(index < pin.count ? Theme.navy : Color.secondary.opacity(0.25))
                        .frame(width: 18, height: 18)
                }
            }
            .modifier(ShakeEffect(shakes: showError ? 2 : 0))

            // Hidden field drives the number pad
            SecureField("", text: $pin)
                .keyboardType(.numberPad)
                .focused($pinFocused)
                .frame(width: 1, height: 1)
                .opacity(0.01)
                .onChange(of: pin) { _, newValue in
                    pin = String(newValue.filter(\.isNumber).prefix(Constants.pinLength))
                    if pin.count == Constants.pinLength {
                        submit(for: tech)
                    }
                }

            if showError {
                Text("Wrong PIN, try again")
                    .font(.callout)
                    .foregroundStyle(Theme.red)
            }

            Button("Not \(tech.name)? Go back") {
                selectedTech = nil
                pin = ""
            }
            .font(.callout)
        }
        .contentShape(Rectangle())
        .onTapGesture { pinFocused = true }
        .onAppear { pinFocused = true }
    }

    private func submit(for tech: Technician) {
        if viewModel.clockIn(tech.name, pin: pin) {
            selectedTech = nil
            pin = ""
            showError = false
        } else {
            withAnimation(.default) { showError = true }
            pin = ""
        }
    }
}

struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(shakes * .pi * 2), y: 0))
    }
}
