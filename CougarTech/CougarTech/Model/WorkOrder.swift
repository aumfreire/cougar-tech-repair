//
//  WorkOrder.swift
//  CougarTech
//

import Foundation
import SwiftData

// MARK: - Lane

enum Lane: String, CaseIterable, Identifiable, Codable {
    case ready, inProgress, contactOwner, complete

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ready: "Not Started"
        case .inProgress: "In Progress"
        case .contactOwner: "Contact Owner"
        case .complete: "Complete"
        }
    }

    var subtitle: String {
        switch self {
        case .ready: "Checked in · waiting for a technician to start"
        case .inProgress: "A technician is working on it"
        case .contactOwner: "Repair done or question · call the customer"
        case .complete: "Finished · timer stopped"
        }
    }

    var icon: String {
        switch self {
        case .ready: "tray"
        case .inProgress: "wrench.and.screwdriver"
        case .contactOwner: "phone"
        case .complete: "checkmark.seal"
        }
    }

    var next: Lane? {
        let all = Lane.allCases
        guard let index = all.firstIndex(of: self), index + 1 < all.count else { return nil }
        return all[index + 1]
    }

    var previous: Lane? {
        let all = Lane.allCases
        guard let index = all.firstIndex(of: self), index > 0 else { return nil }
        return all[index - 1]
    }
}

// MARK: - Skill

enum Skill: String, CaseIterable, Identifiable, Codable {
    case apple, pc

    var id: String { rawValue }

    var title: String {
        switch self {
        case .apple: "Apple"
        case .pc: "PC"
        }
    }

    // Prefill rule: Apple/Mac makes need the Apple skill, everything else is PC
    static func suggested(forMake make: String) -> Skill {
        let lowered = make.lowercased()
        let appleWords = ["apple", "mac", "imac", "macbook"]
        return appleWords.contains { lowered.contains($0) } ? .apple : .pc
    }
}

// MARK: - Technician

struct Technician: Identifiable, Hashable {
    let name: String
    let title: String
    let skills: Set<Skill>
    let pin: String

    var id: String { name }

    func isQualified(for skill: Skill) -> Bool {
        skills.contains(skill)
    }

    static let alex = Technician(name: "Alex", title: "Tech A", skills: [.pc], pin: "1111")
    static let sam = Technician(name: "Sam", title: "Tech B", skills: [.pc], pin: "2222")
    static let morgan = Technician(name: "Morgan", title: "Apple-certified", skills: [.apple, .pc], pin: "3333")

    static let all = [alex, sam, morgan]
    static let appleCertified = morgan

    static func named(_ name: String?) -> Technician? {
        all.first { $0.name == name }
    }
}

// MARK: - Brand

struct Brand: Identifiable, Hashable {
    let name: String
    let slug: String

    var id: String { name }

    static let all = [
        Brand(name: "Apple", slug: "apple"),
        Brand(name: "Dell", slug: "dell"),
        Brand(name: "HP", slug: "hp"),
        Brand(name: "Lenovo", slug: "lenovo"),
        Brand(name: "Microsoft", slug: "microsoft"),
        Brand(name: "ASUS", slug: "asus"),
        Brand(name: "Acer", slug: "acer"),
        Brand(name: "Samsung", slug: "samsung")
    ]

    static func named(_ make: String) -> Brand? {
        all.first { $0.name.caseInsensitiveCompare(make) == .orderedSame }
    }
}

// MARK: - Platform

enum Platform: String, CaseIterable, Identifiable, Codable {
    case apple, windows, android, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .apple: "Apple"
        case .windows: "Windows"
        case .android: "Android"
        case .other: "Other"
        }
    }

    // Prefill rule: Apple → Apple, known PC brands → Windows, unknown → Other
    static func suggested(forMake make: String) -> Platform {
        if Skill.suggested(forMake: make) == .apple {
            return .apple
        }

        return Brand.named(make) == nil ? .other : .windows
    }
}

// MARK: - Follow-up status

enum FollowUpStatus {
    case green, amber, red, done

    static let amberHours = 24
    static let redHours = 48

    var label: String {
        switch self {
        case .green: "On track"
        case .amber: "Call soon"
        case .red: "Overdue"
        case .done: "Done"
        }
    }
}

// MARK: - WorkOrder

@Model
final class WorkOrder {

    // MARK: - Properties

    var id: UUID
    var customerName: String
    var phone: String
    var email: String
    var deviceMake: String
    var deviceModel: String
    var problem: String
    var isUnderWarranty: Bool
    var laneRaw: String
    var requiredSkillRaw: String
    var assignedTechName: String?
    var createdAt: Date
    var lastContactedAt: Date
    var isArchived: Bool
    var archivedAt: Date?
    var platformRaw: String = ""

    @Relationship(deleteRule: .cascade, inverse: \LogEntry.workOrder)
    var logEntries: [LogEntry] = []

    // MARK: - Initialization

    init(customerName: String, phone: String, email: String, deviceMake: String,
         deviceModel: String, problem: String, isUnderWarranty: Bool,
         lane: Lane = .ready, requiredSkill: Skill, assignedTechName: String? = nil,
         createdAt: Date = Date(), lastContactedAt: Date? = nil, platform: Platform? = nil) {
        self.id = UUID()
        self.customerName = customerName
        self.phone = phone
        self.email = email
        self.deviceMake = deviceMake
        self.deviceModel = deviceModel
        self.problem = problem
        self.isUnderWarranty = isUnderWarranty
        self.laneRaw = lane.rawValue
        self.requiredSkillRaw = requiredSkill.rawValue
        self.assignedTechName = assignedTechName
        self.createdAt = createdAt
        // Intake counts as a contact (edge case #2)
        self.lastContactedAt = lastContactedAt ?? createdAt
        self.isArchived = false
        self.archivedAt = nil
        self.platformRaw = (platform ?? Platform.suggested(forMake: deviceMake)).rawValue
    }
}

extension WorkOrder {
    var lane: Lane {
        get { Lane(rawValue: laneRaw) ?? .ready }
        set { laneRaw = newValue.rawValue }
    }

    var requiredSkill: Skill {
        get { Skill(rawValue: requiredSkillRaw) ?? .pc }
        set { requiredSkillRaw = newValue.rawValue }
    }

    var deviceDescription: String {
        "\(deviceMake) \(deviceModel)"
    }

    var platform: Platform {
        get { Platform(rawValue: platformRaw) ?? Platform.suggested(forMake: deviceMake) }
        set { platformRaw = newValue.rawValue }
    }

    var sortedLog: [LogEntry] {
        logEntries.sorted { $0.timestamp > $1.timestamp }
    }

    var latestEntry: LogEntry? {
        sortedLog.first
    }

    // Latest note written by a person (not an automatic system entry)
    var latestTechNote: LogEntry? {
        sortedLog.first { !$0.isSystem }
    }

    func hoursSinceContact(now: Date = Date()) -> Int {
        max(0, Int(now.timeIntervalSince(lastContactedAt) / 3600))
    }

    func followUpStatus(now: Date = Date()) -> FollowUpStatus {
        if lane == .complete {
            return .done
        }

        let hours = hoursSinceContact(now: now)

        if hours >= FollowUpStatus.redHours {
            return .red
        } else if hours >= FollowUpStatus.amberHours {
            return .amber
        }

        return .green
    }

    func sinceContactText(now: Date = Date()) -> String {
        if lane == .complete {
            return "Done"
        }

        let hours = hoursSinceContact(now: now)

        if hours >= 48 {
            return "\(hours / 24)d \(hours % 24)h since contact"
        }

        return "\(hours)h since contact"
    }
}

// MARK: - LogEntry

@Model
final class LogEntry {
    var id: UUID
    var technicianName: String
    var timestamp: Date
    var note: String
    var isSystem: Bool
    var workOrder: WorkOrder?

    init(technicianName: String, timestamp: Date = Date(), note: String, isSystem: Bool = false) {
        self.id = UUID()
        self.technicianName = technicianName
        self.timestamp = timestamp
        self.note = note
        self.isSystem = isSystem
    }
}

extension LogEntry {
    var timestampString: String {
        timestamp.formatted(date: .abbreviated, time: .shortened)
    }
}

// MARK: - WorkOrderDraft (form state for intake and edit)

struct WorkOrderDraft {
    var customerName = ""
    var phone = ""
    var email = ""
    var deviceMake = ""
    var deviceModel = ""
    var problem = ""
    var isUnderWarranty = false
    var requiredSkill: Skill = .pc
    var platform: Platform = .windows

    init() { }

    init(order: WorkOrder) {
        customerName = order.customerName
        phone = order.phone
        email = order.email
        deviceMake = order.deviceMake
        deviceModel = order.deviceModel
        problem = order.problem
        isUnderWarranty = order.isUnderWarranty
        requiredSkill = order.requiredSkill
        platform = order.platform
    }

    private func filled(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // Edge case #1: at least one of phone or email
    var hasContact: Bool {
        filled(phone) || filled(email)
    }

    var isValid: Bool {
        filled(customerName) && hasContact && filled(deviceMake)
            && filled(deviceModel) && filled(problem)
    }
}
