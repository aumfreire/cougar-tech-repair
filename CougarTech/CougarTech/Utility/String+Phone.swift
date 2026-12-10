//
//  String+Phone.swift
//  CougarTech
//

import Foundation

extension String {
    // Formats digits as (xxx) xxx-xxxx while typing; extra digits are dropped
    var formattedPhone: String {
        let digits = String(filter(\.isNumber).prefix(10))

        switch digits.count {
        case 0:
            return ""
        case 1...3:
            return "(\(digits)"
        case 4...6:
            return "(\(digits.prefix(3))) \(digits.dropFirst(3))"
        default:
            return "(\(digits.prefix(3))) \(digits.dropFirst(3).prefix(3))-\(digits.dropFirst(6))"
        }
    }
}
