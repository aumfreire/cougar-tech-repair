//
//  String+Url.swift
//  CougarTech
//

import Foundation

extension String {
    var url: URL {
        guard let url = URL(string: self) else {
            fatalError("Invalid URL string: \(self)")
        }

        return url
    }
}
