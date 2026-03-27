//
//  Item.swift
//  trackerApp
//
//  Created by pzuzarte on 2026-03-27.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
