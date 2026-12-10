//
//  WorkOrderViewModel.swift
//  CougarTech
//

import Foundation
import SwiftData

@Observable class WorkOrderViewModel: ContextReferencing {

    // MARK: - Constants

    private struct Constants {
        static let archiveRetentionDays = 90
        static let secondsPerHour: TimeInterval = 60 * 60
        static let secondsPerDay: TimeInterval = 60 * 60 * 24
        static let actingTechKey = "actingTechName"
        static let clockedInKey = "isClockedIn"
        static let logEditWindow: TimeInterval = 5 * 60
        static let duplicateContactWindow: TimeInterval = 10
        static let toastDuration: Duration = .seconds(2)
        static let defaultTech = Technician.alex.name
    }

    static let demoCaptions = [
        "Cougar Tech Repair · digital work orders · IS 543 final demo",
        "Step 1 · Front desk creates a work order for Jane Doe's MacBook Pro 14\" (cracked screen, under warranty)",
        "Step 2 · Jane's order is on the board in Not Started (the brief's Ready lane)",
        "Step 3 · Alex (Tech A) clocks in, moves it to In Progress and adds a diagnostic log entry",
        "Step 4 · Shift change: Sam (Tech B) clocks in, reads the last update and adds a handoff entry",
        "Step 5 · Escalate to Morgan (Apple-certified): it shows in the Apple Queue and Morgan's My Jobs",
        "Step 6 · Follow-up queue: green < 24h · amber 24–48h · red > 48h since contact",
        "Step 7 · Contact Owner → Record contact (timer resets) → Complete",
        "Step 8 · Edit a field on an order, then archive (delete) an order",
        "Thanks for watching · Cougar Tech Repair"
    ]

    // MARK: - Properties

    private let modelContext: ModelContext
    private var orders = [WorkOrder]()

    var actingTechName: String {
        didSet {
            UserDefaults.standard.set(actingTechName, forKey: Constants.actingTechKey)
        }
    }

    var isClockedIn: Bool {
        didSet {
            UserDefaults.standard.set(isClockedIn, forKey: Constants.clockedInKey)
        }
    }

    // Saved so the caption keeps its place across screens, clock-outs and relaunches
    var demoStep = UserDefaults.standard.integer(forKey: "demoStep") {
        didSet {
            UserDefaults.standard.set(demoStep, forKey: "demoStep")
        }
    }
    var showCaptions = true
    private(set) var toastMessage: String?
    private var toastTask: Task<Void, Never>?

    // MARK: - Initialization and ContextReferencing

    required init(modelContext: ModelContext) {
        self.modelContext = modelContext
        self.actingTechName = UserDefaults.standard.string(forKey: Constants.actingTechKey)
            ?? Constants.defaultTech
        self.isClockedIn = UserDefaults.standard.bool(forKey: Constants.clockedInKey)
        purgeExpiredArchives()
        seedIfEmpty()
        loadOrders()
    }

    func update() {
        do {
            try modelContext.save()
        } catch {
            print("Failed to save context: \(error)")
        }

        loadOrders()
    }

    private func loadOrders() {
        let descriptor = FetchDescriptor<WorkOrder>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )

        do {
            let fetched = try modelContext.fetch(descriptor)

            // Only publish a change when the set of orders actually changed,
            // so re-rendering doesn't trigger another observation cycle.
            if fetched.map(\.id) != orders.map(\.id) {
                orders = fetched
            }
        } catch {
            print("Failed to fetch work orders: \(error)")
            orders = []
        }
    }

    // MARK: - Model access

    var actingTech: Technician {
        Technician.named(actingTechName) ?? .alex
    }

    var activeOrders: [WorkOrder] {
        orders.filter { !$0.isArchived }
    }

    func orders(in lane: Lane) -> [WorkOrder] {
        activeOrders.filter { $0.lane == lane }
    }

    func count(in lane: Lane) -> Int {
        orders(in: lane).count
    }

    // Open orders, most overdue (oldest contact) first
    var followUpQueue: [WorkOrder] {
        activeOrders
            .filter { $0.lane != .complete }
            .sorted { $0.lastContactedAt < $1.lastContactedAt }
    }

    var overdueCount: Int {
        followUpQueue.filter { $0.followUpStatus() == .red }.count
    }

    var appleQueue: [WorkOrder] {
        activeOrders.filter { $0.requiredSkill == .apple && $0.lane != .complete }
    }

    var archivedOrders: [WorkOrder] {
        orders.filter { $0.isArchived }
    }

    func myJobs(in lane: Lane) -> [WorkOrder] {
        myJobs.filter { $0.lane == lane }
    }

    // Open orders assigned to the signed-in tech
    var myJobs: [WorkOrder] {
        activeOrders.filter { $0.assignedTechName == actingTechName && $0.lane != .complete }
    }

    // Only the author can change a note, and only for 5 minutes (edge case #4)
    func canModify(_ entry: LogEntry, now: Date = Date()) -> Bool {
        !entry.isSystem
            && entry.technicianName == actingTechName
            && now.timeIntervalSince(entry.timestamp) < Constants.logEditWindow
    }

    func qualifiedTechs(for order: WorkOrder) -> [Technician] {
        Technician.all.filter { $0.isQualified(for: order.requiredSkill) }
    }

    func purgeDate(for order: WorkOrder) -> Date? {
        order.archivedAt?.addingTimeInterval(Double(Constants.archiveRetentionDays) * Constants.secondsPerDay)
    }

    var currentCaption: String {
        Self.demoCaptions[min(demoStep, Self.demoCaptions.count - 1)]
    }

    var canGoBackCaption: Bool { demoStep > 0 }
    var canGoForwardCaption: Bool { demoStep < Self.demoCaptions.count - 1 }

    // MARK: - User intents

    func createOrder(from draft: WorkOrderDraft) {
        guard draft.isValid else { return }

        let order = WorkOrder(
            customerName: clean(draft.customerName),
            phone: clean(draft.phone),
            email: clean(draft.email),
            deviceMake: clean(draft.deviceMake),
            deviceModel: clean(draft.deviceModel),
            problem: clean(draft.problem),
            isUnderWarranty: draft.isUnderWarranty,
            lane: .ready,
            requiredSkill: draft.requiredSkill,
            platform: draft.platform
        )

        modelContext.insert(order)
        log("Work order created at intake", on: order, system: true)
        update()
    }

    func updateOrder(_ order: WorkOrder, from draft: WorkOrderDraft) {
        guard draft.isValid else { return }

        order.customerName = clean(draft.customerName)
        order.phone = clean(draft.phone)
        order.email = clean(draft.email)
        order.deviceMake = clean(draft.deviceMake)
        order.deviceModel = clean(draft.deviceModel)
        order.problem = clean(draft.problem)
        order.isUnderWarranty = draft.isUnderWarranty
        order.platform = draft.platform
        log("Edited work order details", on: order, system: true)
        applyRequiredSkill(draft.requiredSkill, to: order)
        update()
    }

    func move(_ order: WorkOrder, to lane: Lane) {
        guard order.lane != lane else { return }

        order.lane = lane
        var note = "Moved to \(lane.title)"

        // Moving to In Progress assigns the acting tech, if qualified (edge case #8)
        if lane == .inProgress,
           actingTech.isQualified(for: order.requiredSkill),
           order.assignedTechName != actingTechName {
            order.assignedTechName = actingTechName
            note += " · assigned to \(actingTechName)"
        }

        log(note, on: order, system: true)
        update()
    }

    func moveForward(_ order: WorkOrder) {
        if let next = order.lane.next {
            move(order, to: next)
        }
    }

    func moveBack(_ order: WorkOrder) {
        if let previous = order.lane.previous {
            move(order, to: previous)
        }
    }

    // The only action that resets the follow-up timer (edge case #10)
    func recordContact(for order: WorkOrder) {
        // Ignore accidental repeat taps (edge case #15)
        guard Date().timeIntervalSince(order.lastContactedAt) > Constants.duplicateContactWindow else {
            return
        }

        order.lastContactedAt = Date()
        log("Contacted customer · follow-up timer reset", on: order, system: true)
        update()
        showToast("Contact recorded for \(order.customerName)")
    }

    func clockIn(_ techName: String, pin: String) -> Bool {
        guard let tech = Technician.named(techName), tech.pin == pin else {
            return false
        }

        actingTechName = tech.name
        isClockedIn = true
        return true
    }

    func clockOut() {
        isClockedIn = false
    }

    func editLogEntry(_ entry: LogEntry, note: String) {
        let trimmed = clean(note)

        guard canModify(entry), !trimmed.isEmpty else { return }

        entry.note = trimmed
        update()
    }

    func deleteLogEntry(_ entry: LogEntry) {
        guard canModify(entry) else { return }

        modelContext.delete(entry)
        update()
    }

    func addLogEntry(_ note: String, to order: WorkOrder) {
        let trimmed = clean(note)

        guard !trimmed.isEmpty else { return }

        log(trimmed, on: order, system: false)
        update()
    }

    func assign(_ techName: String?, to order: WorkOrder) {
        guard order.assignedTechName != techName else { return }

        if let techName, let tech = Technician.named(techName),
           !tech.isQualified(for: order.requiredSkill) {
            return
        }

        order.assignedTechName = techName
        log(techName.map { "Assigned to \($0)" } ?? "Unassigned", on: order, system: true)
        update()
    }

    func setRequiredSkill(_ skill: Skill, for order: WorkOrder) {
        applyRequiredSkill(skill, to: order)
        update()
    }

    func escalateToApple(_ order: WorkOrder) {
        let morgan = Technician.appleCertified
        order.requiredSkill = .apple
        order.assignedTechName = morgan.name
        log("Escalated to \(morgan.name) (\(morgan.title))", on: order, system: true)
        update()
    }

    func archive(_ order: WorkOrder) {
        order.isArchived = true
        order.archivedAt = Date()
        log("Archived (purged after \(Constants.archiveRetentionDays) days)", on: order, system: true)
        update()
    }

    func restore(_ order: WorkOrder) {
        order.isArchived = false
        order.archivedAt = nil
        log("Restored from archive", on: order, system: true)
        update()
    }

    func resetDemoData() {
        for order in (try? modelContext.fetch(FetchDescriptor<WorkOrder>())) ?? [] {
            modelContext.delete(order)
        }

        try? modelContext.save()
        seed()
        demoStep = 0
        orders = []
        update()
    }

    func nextCaption() {
        if canGoForwardCaption { demoStep += 1 }
    }

    func previousCaption() {
        if canGoBackCaption { demoStep -= 1 }
    }

    // MARK: - Helpers

    private func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Constants.toastDuration)

            if !Task.isCancelled {
                self?.toastMessage = nil
            }
        }
    }

    private func clean(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func log(_ note: String, on order: WorkOrder, system: Bool, at date: Date = Date(),
                     by techName: String? = nil) {
        let entry = LogEntry(technicianName: techName ?? actingTechName, timestamp: date,
                             note: note, isSystem: system)
        modelContext.insert(entry)
        entry.workOrder = order
    }

    // Changing the required skill unassigns a tech who lacks it
    private func applyRequiredSkill(_ skill: Skill, to order: WorkOrder) {
        guard order.requiredSkill != skill else { return }

        order.requiredSkill = skill
        var note = "Required skill set to \(skill.title)"

        if let owner = Technician.named(order.assignedTechName), !owner.isQualified(for: skill) {
            order.assignedTechName = nil
            note += " · \(owner.name) unassigned (not \(skill.title)-qualified)"
        }

        log(note, on: order, system: true)
    }

    private func purgeExpiredArchives() {
        let cutoff = Date().addingTimeInterval(-Double(Constants.archiveRetentionDays) * Constants.secondsPerDay)
        let all = (try? modelContext.fetch(FetchDescriptor<WorkOrder>())) ?? []

        for order in all where order.isArchived {
            if let archivedAt = order.archivedAt, archivedAt < cutoff {
                modelContext.delete(order)
            }
        }

        try? modelContext.save()
    }

    private func seedIfEmpty() {
        let count = (try? modelContext.fetchCount(FetchDescriptor<WorkOrder>())) ?? 0

        if count == 0 {
            seed()
            try? modelContext.save()
        }
    }

    private func seed() {
        let now = Date()

        func hoursAgo(_ hours: Double) -> Date {
            now.addingTimeInterval(-hours * Constants.secondsPerHour)
        }

        func make(_ name: String, _ phone: String, _ email: String, _ makeName: String,
                  _ model: String, _ problem: String, warranty: Bool, lane: Lane,
                  skill: Skill, owner: String?, created: Double, contacted: Double,
                  logs: [(String, Double, String, Bool)]) {
            let order = WorkOrder(customerName: name, phone: phone, email: email,
                                  deviceMake: makeName, deviceModel: model, problem: problem,
                                  isUnderWarranty: warranty, lane: lane, requiredSkill: skill,
                                  assignedTechName: owner, createdAt: hoursAgo(created),
                                  lastContactedAt: hoursAgo(contacted))
            modelContext.insert(order)
            log("Work order created at intake", on: order, system: true,
                at: hoursAgo(created), by: logs.first?.0 ?? "Sam")

            for (tech, hours, note, system) in logs {
                log(note, on: order, system: system, at: hoursAgo(hours), by: tech)
            }
        }

        make("Chris Park", "(801) 555-0110", "", "Microsoft", "Surface Laptop 5",
             "Battery drains in under 2 hours", warranty: true, lane: .ready, skill: .pc,
             owner: nil, created: 3, contacted: 3, logs: [])

        make("Priya Shah", "(801) 555-0187", "priya.shah@example.com", "HP", "Pavilion 15",
             "RAM upgrade to 16 GB", warranty: false, lane: .inProgress, skill: .pc,
             owner: "Alex", created: 52, contacted: 30, logs: [
                ("Alex", 51, "Moved to In Progress · assigned to Alex", true),
                ("Alex", 50, "Confirmed 8 GB installed. Ordered 2×8 GB DDR4 kit.", false),
                ("Sam", 28, "Kit arrived. Installed, running memory test overnight.", false)
             ])

        make("Tom Nguyen", "(801) 555-0123", "tom.nguyen@example.com", "Dell", "XPS 13",
             "Windows won't boot", warranty: false, lane: .inProgress, skill: .pc,
             owner: "Sam", created: 96, contacted: 72, logs: [
                ("Sam", 95, "Moved to In Progress · assigned to Sam", true),
                ("Sam", 70, "Boot loop at Windows logo. Startup repair running.", false),
                ("Alex", 40, "Startup repair failed. Need customer OK to back up and reinstall.", false)
             ])

        make("Lee Chen", "", "lee.chen@example.com", "Apple", "iMac 24\"",
             "Display flickers after waking from sleep", warranty: true, lane: .inProgress,
             skill: .apple, owner: "Morgan", created: 20, contacted: 6, logs: [
                ("Sam", 19, "Escalated to Morgan (Apple-certified)", true),
                ("Morgan", 6, "Reproduced flicker. Running Apple Diagnostics.", false)
             ])

        make("Maria Lopez", "(801) 555-0199", "maria.lopez@example.com", "Lenovo", "ThinkPad T14",
             "Keyboard replacement", warranty: false, lane: .contactOwner, skill: .pc,
             owner: "Alex", created: 40, contacted: 12, logs: [
                ("Alex", 14, "New keyboard installed and tested.", false),
                ("Alex", 13, "Moved to Contact Owner", true)
             ])

        make("Ben Carter", "(801) 555-0144", "", "Apple", "MacBook Air M2",
             "macOS reinstall", warranty: false, lane: .complete, skill: .apple,
             owner: "Morgan", created: 120, contacted: 100, logs: [
                ("Morgan", 110, "Clean install of macOS done, data restored.", false),
                ("Morgan", 100, "Customer picked up. Moved to Complete.", true)
             ])
    }
}
