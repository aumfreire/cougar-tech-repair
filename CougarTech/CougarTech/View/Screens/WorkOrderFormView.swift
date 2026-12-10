//
//  WorkOrderFormView.swift
//  CougarTech
//
//  Used for both intake (new) and editing an existing work order.
//

import SwiftUI

struct WorkOrderFormView: View {
    var viewModel: WorkOrderViewModel
    var order: WorkOrder? = nil

    @Environment(\.dismiss) private var dismiss

    @State private var draft = WorkOrderDraft()
    @State private var skillTouched = false
    @State private var didLoad = false
    @State private var showBrandPicker = false
    @State private var isOtherMake = false
    @State private var platformTouched = false

    private var isEditing: Bool { order != nil }

    var body: some View {
        VStack(spacing: 0) {
            NavigationStack {
                Form {
                    Section("Customer") {
                        TextField("Customer name", text: $draft.customerName)
                            .textContentType(.name)
                        TextField("Phone", text: $draft.phone)
                            .keyboardType(.phonePad)
                            .onChange(of: draft.phone) { _, value in
                                let formatted = value.formattedPhone
                                if formatted != value {
                                    draft.phone = formatted
                                }
                            }
                        TextField("Email", text: $draft.email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !draft.hasContact {
                            Label("Enter a phone number or an email", systemImage: "exclamationmark.circle")
                                .font(.caption)
                                .foregroundStyle(Theme.red)
                        }
                    }

                    Section("Device") {
                        Button {
                            showBrandPicker = true
                        } label: {
                            HStack {
                                Text("Make")
                                    .foregroundStyle(.primary)
                                Spacer()
                                if draft.deviceMake.isEmpty || isOtherMake {
                                    Text(isOtherMake ? "Other" : "Choose brand")
                                        .foregroundStyle(.secondary)
                                } else {
                                    HStack(spacing: 8) {
                                        BrandLogo(make: draft.deviceMake, size: 20)
                                        Text(draft.deviceMake)
                                            .foregroundStyle(Theme.navy)
                                    }
                                }
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        if isOtherMake {
                            TextField("Brand name", text: $draft.deviceMake)
                        }
                        TextField("Model (e.g. MacBook Pro 14\")", text: $draft.deviceModel)
                        Picker(selection: Binding(
                            get: { draft.platform },
                            set: { draft.platform = $0; platformTouched = true }
                        )) {
                            ForEach(Platform.allCases) { platform in
                                Text(platform.title).tag(platform)
                            }
                        } label: {
                            Label {
                                Text("Platform")
                            } icon: {
                                PlatformIcon(platform: draft.platform)
                                    .foregroundStyle(Theme.navy)
                            }
                        }
                        Toggle(isOn: $draft.isUnderWarranty) {
                            Label("Under warranty", systemImage: "checkmark.shield")
                        }
                        Picker(selection: Binding(
                            get: { draft.requiredSkill },
                            set: { draft.requiredSkill = $0; skillTouched = true }
                        )) {
                            ForEach(Skill.allCases) { skill in
                                Text(skill.title).tag(skill)
                            }
                        } label: {
                            Label("Required skill", systemImage: "person.badge.shield.checkmark")
                        }
                    }

                    Section("Problem") {
                        TextField("Describe the problem", text: $draft.problem, axis: .vertical)
                            .lineLimit(3...6)
                    }
                }
                .navigationTitle(isEditing ? "Edit Work Order" : "New Work Order")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            save()
                        }
                        .fontWeight(.bold)
                        .disabled(!draft.isValid)
                    }
                }
                .onChange(of: draft.deviceMake) { _, make in
                    // Prefill the required skill from the make until the tech picks one
                    if !skillTouched && !isEditing {
                        draft.requiredSkill = Skill.suggested(forMake: make)
                    }
                    if !platformTouched && !isEditing {
                        draft.platform = Platform.suggested(forMake: make)
                    }
                }
                .onAppear {
                    if let order, !didLoad {
                        draft = WorkOrderDraft(order: order)
                        isOtherMake = !Brand.all.contains { $0.name == order.deviceMake }
                        didLoad = true
                    }
                }
                .sheet(isPresented: $showBrandPicker) {
                    BrandPickerView(selected: isOtherMake ? nil : draft.deviceMake) { brand in
                        if let brand {
                            draft.deviceMake = brand.name
                            isOtherMake = false
                        } else {
                            draft.deviceMake = ""
                            isOtherMake = true
                        }
                    }
                    .presentationDetents([.medium])
                }
            }
        }
    }

    private func save() {
        if let order {
            viewModel.updateOrder(order, from: draft)
        } else {
            viewModel.createOrder(from: draft)
        }

        dismiss()
    }
}

// MARK: - Brand picker grid

struct BrandPickerView: View {
    let selected: String?
    let onPick: (Brand?) -> Void

    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Brand.all) { brand in
                        tile(name: brand.name, isSelected: brand.name == selected) {
                            onPick(brand)
                        }
                    }
                    tile(name: "Other…", isSelected: false) {
                        onPick(nil)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Device brand")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func tile(name: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            dismiss()
        } label: {
            VStack(spacing: 8) {
                BrandLogo(make: name, size: 36)
                    .frame(height: 40)
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemGroupedBackground)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(isSelected ? Theme.navy : Color.secondary.opacity(0.2), lineWidth: isSelected ? 3 : 1))
        }
        .buttonStyle(.plain)
    }
}
