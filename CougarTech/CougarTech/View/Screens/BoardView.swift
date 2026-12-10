//
//  BoardView.swift
//  CougarTech
//

import SwiftUI
import SwiftData

// MARK: - Root (clock-in, tabs, caption banner, toast)

enum AppTab: Hashable {
    case board, followUp, myJobs, apple
}

struct RootView: View {
    @SwiftDataViewModel private var viewModel: WorkOrderViewModel

    @State private var selectedTab: AppTab = .board
    @State private var boardPath: [WorkOrder] = []
    @State private var followUpPath: [WorkOrder] = []
    @State private var myJobsPath: [WorkOrder] = []
    @State private var applePath: [WorkOrder] = []

    var body: some View {
        Group {
            if viewModel.isClockedIn {
                tabs
            } else {
                ClockInView(viewModel: viewModel)
            }
        }
        .overlay(alignment: .bottom) {
            CaptionBanner(viewModel: viewModel)
                .padding(.bottom, viewModel.isClockedIn ? 96 : 40)
        }
        .overlay(alignment: .bottom) {
            if let message = viewModel.toastMessage {
                ToastView(message: message)
                    .padding(.bottom, 160)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring, value: viewModel.toastMessage)
        .animation(.default, value: viewModel.isClockedIn)
        .onChange(of: viewModel.isClockedIn) { _, _ in
            resetNavigation()
            selectedTab = .board
        }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            Tab("Board", systemImage: "rectangle.split.3x1", value: AppTab.board) {
                BoardView(viewModel: viewModel, path: $boardPath)
            }
            Tab("Follow-up", systemImage: "phone.badge.waveform", value: AppTab.followUp) {
                FollowUpView(viewModel: viewModel, path: $followUpPath)
            }
            .badge(viewModel.overdueCount)
            Tab("My Jobs", systemImage: "person.text.rectangle", value: AppTab.myJobs) {
                MyJobsView(viewModel: viewModel, path: $myJobsPath)
            }
            .badge(viewModel.myJobs.count)
            Tab("Apple Queue", systemImage: "apple.logo", value: AppTab.apple) {
                AppleQueueView(viewModel: viewModel, path: $applePath)
            }
            .badge(viewModel.appleQueue.count)
        }
        // Switching tabs always shows that tab's own list, never a record left open
        .onChange(of: selectedTab) { _, _ in
            resetNavigation()
        }
    }

    private func resetNavigation() {
        boardPath = []
        followUpPath = []
        myJobsPath = []
        applePath = []
    }
}

// MARK: - Order list (shared by the queue tabs)

struct OrderListView<Header: View>: View {
    var viewModel: WorkOrderViewModel
    let orders: [WorkOrder]
    let emptyTitle: String
    let emptySymbol: String
    var allowsContactSwipe = false
    @ViewBuilder var header: () -> Header

    var body: some View {
        List {
            Section {
                ForEach(orders) { order in
                    NavigationLink(value: order) {
                        WorkOrderCard(order: order, showLane: true)
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        if allowsContactSwipe {
                            Button {
                                viewModel.recordContact(for: order)
                            } label: {
                                Label("Contacted", systemImage: "phone.fill")
                            }
                            .tint(Theme.green)
                        }
                    }
                }
            } header: {
                header()
            }
        }
        .overlay {
            if orders.isEmpty {
                ContentUnavailableView(emptyTitle, systemImage: emptySymbol)
            }
        }
        .navigationDestination(for: WorkOrder.self) { order in
            WorkOrderDetailView(order: order, viewModel: viewModel)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                ActingTechMenu(viewModel: viewModel)
            }
        }
    }
}

// MARK: - Board

struct BoardView: View {
    @Bindable var viewModel: WorkOrderViewModel
    @Binding var path: [WorkOrder]

    @State private var selectedLane: Lane = .ready
    @State private var showNewOrder = false
    @State private var showArchived = false
    @State private var orderToArchive: WorkOrder?

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                laneBar

                Text(selectedLane.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.bottom, 4)

                List {
                    ForEach(viewModel.orders(in: selectedLane)) { order in
                        NavigationLink(value: order) {
                            WorkOrderCard(order: order)
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            if let next = order.lane.next {
                                Button {
                                    withAnimation { viewModel.moveForward(order) }
                                } label: {
                                    Label(next.title, systemImage: "arrow.right")
                                }
                                .tint(Theme.navy)
                            }
                            if let previous = order.lane.previous {
                                Button {
                                    withAnimation { viewModel.moveBack(order) }
                                } label: {
                                    Label(previous.title, systemImage: "arrow.left")
                                }
                                .tint(.gray)
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button {
                                orderToArchive = order
                            } label: {
                                Label("Archive", systemImage: "archivebox")
                            }
                            .tint(Theme.red)
                        }
                    }
                }
                .listStyle(.plain)
                .overlay {
                    if viewModel.orders(in: selectedLane).isEmpty {
                        ContentUnavailableView(
                            "No orders in \(selectedLane.title)",
                            systemImage: selectedLane.icon,
                            description: Text("Swipe right on a card to move it between lanes.")
                        )
                    }
                }
            }
            .navigationDestination(for: WorkOrder.self) { order in
                WorkOrderDetailView(order: order, viewModel: viewModel)
            }
            .navigationTitle("Cougar Tech Repair")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ActingTechMenu(viewModel: viewModel)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showArchived = true
                        } label: {
                            Label("Archived (\(viewModel.archivedOrders.count))", systemImage: "archivebox")
                        }
                        Toggle(isOn: $viewModel.showCaptions) {
                            Label("Demo captions", systemImage: "captions.bubble")
                        }
                        Button(role: .destructive) {
                            selectedLane = .ready
                            viewModel.resetDemoData()
                        } label: {
                            Label("Reset demo data", systemImage: "arrow.counterclockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showNewOrder = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showNewOrder, onDismiss: { selectedLane = .ready }) {
                WorkOrderFormView(viewModel: viewModel)
            }
            .sheet(isPresented: $showArchived) {
                ArchivedView(viewModel: viewModel)
            }
            .alert(
                "Archive this work order?",
                isPresented: Binding(
                    get: { orderToArchive != nil },
                    set: { if !$0 { orderToArchive = nil } }
                )
            ) {
                Button("Cancel", role: .cancel) { orderToArchive = nil }
                Button("Archive", role: .destructive) {
                    if let order = orderToArchive {
                        withAnimation { viewModel.archive(order) }
                    }
                    orderToArchive = nil
                }
            } message: {
                Text("It leaves the board and is permanently deleted after 90 days. You can restore it from Archived.")
            }
        }
    }

    private var laneBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Lane.allCases) { lane in
                        let isSelected = lane == selectedLane

                        Button {
                            withAnimation { selectedLane = lane }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: lane.icon)
                                Text(lane.title)
                                Text("\(viewModel.count(in: lane))")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(isSelected ? Color.white.opacity(0.25) : Color.secondary.opacity(0.15)))
                            }
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .foregroundStyle(isSelected ? .white : .primary)
                            .background(Capsule().fill(isSelected ? Theme.navy : Color(.secondarySystemBackground)))
                        }
                        .buttonStyle(.plain)
                        .id(lane)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .onChange(of: selectedLane) { _, lane in
                withAnimation { proxy.scrollTo(lane, anchor: .center) }
            }
        }
    }
}

// MARK: - Follow-up queue

struct FollowUpView: View {
    var viewModel: WorkOrderViewModel
    @Binding var path: [WorkOrder]

    var body: some View {
        NavigationStack(path: $path) {
            OrderListView(viewModel: viewModel, orders: viewModel.followUpQueue,
                          emptyTitle: "All caught up", emptySymbol: "phone.badge.checkmark",
                          allowsContactSwipe: true) {
                Text("Open orders, most overdue first · rule: contact every 48h · swipe right to record a call")
            }
            .navigationTitle("Follow-up Queue")
        }
    }
}

// MARK: - My jobs

struct MyJobsView: View {
    var viewModel: WorkOrderViewModel
    @Binding var path: [WorkOrder]

    var body: some View {
        NavigationStack(path: $path) {
            List {
                let lanes = Lane.allCases.filter { $0 != .complete && !viewModel.myJobs(in: $0).isEmpty }

                ForEach(lanes) { lane in
                    let jobs = viewModel.myJobs(in: lane)

                    Group {
                        Section {
                            ForEach(jobs) { order in
                                NavigationLink(value: order) {
                                    WorkOrderCard(order: order)
                                }
                            }
                        } header: {
                            VStack(alignment: .leading, spacing: 10) {
                                if lane == lanes.first {
                                    Text("Open orders assigned to \(viewModel.actingTech.name) · \(viewModel.actingTech.title)")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                Label("\(lane.title) (\(jobs.count))", systemImage: lane.icon)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(Theme.navy)
                            }
                        }
                    }
                }
            }
            .overlay {
                if viewModel.myJobs.isEmpty {
                    ContentUnavailableView("No jobs assigned to \(viewModel.actingTechName)",
                                           systemImage: "person.text.rectangle")
                }
            }
            .navigationDestination(for: WorkOrder.self) { order in
                WorkOrderDetailView(order: order, viewModel: viewModel)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ActingTechMenu(viewModel: viewModel)
                }
            }
            .navigationTitle("My Jobs")
        }
    }
}

// MARK: - Apple queue

struct AppleQueueView: View {
    var viewModel: WorkOrderViewModel
    @Binding var path: [WorkOrder]

    var body: some View {
        NavigationStack(path: $path) {
            OrderListView(viewModel: viewModel, orders: viewModel.appleQueue,
                          emptyTitle: "No Apple jobs waiting", emptySymbol: "apple.logo") {
                Label("\(Technician.appleCertified.name) · \(Technician.appleCertified.title)",
                      systemImage: "person.badge.shield.checkmark")
            }
            .navigationTitle("Apple Queue")
        }
    }
}

// MARK: - Archived

struct ArchivedView: View {
    var viewModel: WorkOrderViewModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(viewModel.archivedOrders) { order in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(order.customerName).font(.headline)
                            Text(order.deviceDescription).font(.subheadline).foregroundStyle(.secondary)
                            if let purge = viewModel.purgeDate(for: order) {
                                Text("Deleted permanently on \(purge.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption)
                                    .foregroundStyle(Theme.red)
                            }
                        }
                        Spacer()
                        Button("Restore") {
                            withAnimation { viewModel.restore(order) }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .overlay {
                if viewModel.archivedOrders.isEmpty {
                    ContentUnavailableView("Nothing archived", systemImage: "archivebox")
                }
            }
            .navigationTitle("Archived")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
