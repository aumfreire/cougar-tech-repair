//
//  WorkOrderDetailView.swift
//  CougarTech
//

import SwiftUI

struct WorkOrderDetailView: View {
    let order: WorkOrder
    var viewModel: WorkOrderViewModel

    @Environment(\.dismiss) private var dismiss

    @State private var newNote = ""
    @State private var showEdit = false
    @State private var confirmArchive = false
    @State private var entryBeingEdited: LogEntry?
    @State private var editedNote = ""
    @State private var contactConfirmedAt: Date?
    @FocusState private var noteFocused: Bool

    var body: some View {
        List {
            Section {
                LastUpdateCard(entry: order.latestTechNote)
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
            } header: {
                Text("Shift handoff")
            }

            statusSection
            escalationSection
            followUpSection
            customerSection
            logSection

            Section {
                Button(role: .destructive) {
                    confirmArchive = true
                } label: {
                    Label("Archive work order", systemImage: "archivebox")
                }
            } footer: {
                Text("Archived orders leave the board and are permanently deleted after 90 days.")
            }
        }
        .overlay {
            if let confirmedAt = contactConfirmedAt {
                ContactConfirmationView(customerName: order.customerName, time: confirmedAt)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .sensoryFeedback(.success, trigger: contactConfirmedAt)
        .task(id: contactConfirmedAt) {
            guard contactConfirmedAt != nil else { return }
            try? await Task.sleep(for: .seconds(2))
            withAnimation { contactConfirmedAt = nil }
        }
        .navigationTitle(order.customerName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ActingTechMenu(viewModel: viewModel)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { showEdit = true }
            }
        }
        .sheet(isPresented: $showEdit) {
            WorkOrderFormView(viewModel: viewModel, order: order)
        }
        .alert("Edit log entry", isPresented: Binding(
            get: { entryBeingEdited != nil },
            set: { if !$0 { entryBeingEdited = nil } }
        )) {
            TextField("Note", text: $editedNote)
            Button("Save") {
                if let entry = entryBeingEdited {
                    viewModel.editLogEntry(entry, note: editedNote)
                }
                entryBeingEdited = nil
            }
            Button("Cancel", role: .cancel) { entryBeingEdited = nil }
        } message: {
            Text("Notes can be changed by their author for 5 minutes, then they lock.")
        }
        .alert("Archive this work order?", isPresented: $confirmArchive) {
            Button("Cancel", role: .cancel) { }
            Button("Archive", role: .destructive) {
                viewModel.archive(order)
                dismiss()
            }
        } message: {
            Text("It leaves the board and is permanently deleted after 90 days.")
        }
    }

    // MARK: - Sections

    private var statusSection: some View {
        Section("Status") {
            Picker(selection: Binding(
                get: { order.lane },
                set: { viewModel.move(order, to: $0) }
            )) {
                ForEach(Lane.allCases) { lane in
                    Text(lane.title).tag(lane)
                }
            } label: {
                Label("Lane", systemImage: order.lane.icon)
            }

            Picker(selection: Binding(
                get: { order.assignedTechName ?? "" },
                set: { viewModel.assign($0.isEmpty ? nil : $0, to: order) }
            )) {
                Text("Unassigned").tag("")
                ForEach(viewModel.qualifiedTechs(for: order)) { tech in
                    Text(tech.name).tag(tech.name)
                }
            } label: {
                Label("Assigned to", systemImage: "person.fill")
            }

            Picker(selection: Binding(
                get: { order.requiredSkill },
                set: { viewModel.setRequiredSkill($0, for: order) }
            )) {
                ForEach(Skill.allCases) { skill in
                    Text(skill.title).tag(skill)
                }
            } label: {
                Label("Required skill", systemImage: "person.badge.shield.checkmark")
            }

        }
    }

    private var escalationSection: some View {
        let morgan = Technician.appleCertified

        return Section {
            if order.requiredSkill == .apple && order.assignedTechName == morgan.name {
                Label("With \(morgan.name), \(morgan.title)", systemImage: "apple.logo")
                    .foregroundStyle(Theme.navy)
            } else {
                Button {
                    viewModel.escalateToApple(order)
                } label: {
                    Label("Escalate to \(morgan.name) (\(morgan.title))", systemImage: "apple.logo")
                }
            }
        } header: {
            Text("Escalation")
        } footer: {
            Text("Apple repairs go to the shop's Apple-certified technician and appear in the Apple Queue.")
        }
    }

    private var followUpSection: some View {
        Section("Customer follow-up") {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                HStack {
                    FollowUpPill(order: order, now: context.date)
                    Spacer()
                    Text(order.followUpStatus(now: context.date).label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.color(for: order.followUpStatus(now: context.date)))
                }
            }
            LabeledContent("Last contact", value: order.lastContactedAt.formatted(date: .abbreviated, time: .shortened))
            Button {
                viewModel.recordContact(for: order)
                withAnimation(.spring) { contactConfirmedAt = Date() }
            } label: {
                Label(contactConfirmedAt == nil ? "Record customer contact" : "Contacted ✓",
                      systemImage: contactConfirmedAt == nil ? "phone.arrow.up.right.fill" : "checkmark.circle.fill")
                    .frame(maxWidth: .infinity)
                    .fontWeight(.semibold)
            }
            .disabled(contactConfirmedAt != nil)
            .buttonStyle(.borderedProminent)
            .tint(Theme.green)
        }
    }

    private var customerSection: some View {
        Section("Customer & device") {
            LabeledContent("Customer", value: order.customerName)
            if !order.phone.isEmpty {
                LabeledContent("Phone", value: order.phone)
            }
            if !order.email.isEmpty {
                LabeledContent("Email", value: order.email)
            }
            LabeledContent("Device") {
                HStack(spacing: 8) {
                    BrandLogo(make: order.deviceMake, size: 20)
                    Text(order.deviceDescription)
                }
            }
            LabeledContent("Platform") {
                HStack(spacing: 6) {
                    PlatformIcon(platform: order.platform)
                    Text(order.platform.title)
                }
            }
            LabeledContent("Warranty", value: order.isUnderWarranty ? "Under warranty" : "Not under warranty")
            VStack(alignment: .leading, spacing: 4) {
                Text("Problem").font(.caption).foregroundStyle(.secondary)
                Text(order.problem)
            }
        }
    }

    private var logSection: some View {
        Section("Technician log") {
            HStack(alignment: .bottom) {
                TextField("Add a note as \(viewModel.actingTechName)…", text: $newNote, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($noteFocused)
                Button {
                    viewModel.addLogEntry(newNote, to: order)
                    newNote = ""
                    noteFocused = false
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                }
                .disabled(newNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            // One list row per entry, so a swipe moves only that note
            ForEach(order.sortedLog) { entry in
                TimelineView(.periodic(from: .now, by: 15)) { context in
                    LogRow(entry: entry, isEditable: viewModel.canModify(entry, now: context.date))
                }
                        .swipeActions(edge: .trailing) {
                            if viewModel.canModify(entry) {
                                Button(role: .destructive) {
                                    viewModel.deleteLogEntry(entry)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                Button {
                                    editedNote = entry.note
                                    entryBeingEdited = entry
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(Theme.navy)
                            }
                        }
            }
        }
    }
}

// MARK: - Contact confirmation popup

struct ContactConfirmationView: View {
    let customerName: String
    let time: Date

    var body: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "phone.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.white)
                    .frame(width: 84, height: 84)
                    .background(Circle().fill(Theme.green))
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white, Theme.navy)
                    .offset(x: 6, y: 6)
            }
            Text("Contact recorded")
                .font(.title3.bold())
            Text("\(customerName) · \(time.formatted(date: .omitted, time: .shortened))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Follow-up timer reset")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.green)
        }
        .padding(28)
        .background(RoundedRectangle(cornerRadius: 24).fill(.regularMaterial))
        .shadow(radius: 20, y: 8)
    }
}
