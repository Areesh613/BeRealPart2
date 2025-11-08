//
//  Post.swift
//  lab-insta-parse
//
//  Created by Charlie Hieger on 11/29/22.
//

import Foundation

// TODO: Pt 1 - Import Parse Swift
import ParseSwift

// TODO: Pt 1 - Create Post Parse Object model
// https://github.com/parse-community/Parse-Swift/blob/3d4bb13acd7496a49b259e541928ad493219d363/ParseSwift.playground/Pages/1%20-%20Your%20first%20Object.xcplaygroundpage/Contents.swift#L33

struct Post: ParseObject {
    // These are required by ParseObject
    var objectId: String?
    var createdAt: Date?
    var updatedAt: Date?
    var ACL: ParseACL?
    var originalData: Data?

    // Your own custom properties.
    var caption: String?
    var user: User?
    var imageFile: ParseFile?
    var location: String?
    var timeAgo: String {
            guard let createdAt = createdAt else { return "" }

            let secondsAgo = Int(Date().timeIntervalSince(createdAt))
            let minute = 60
            let hour = 60 * minute
            let day = 24 * hour

            if secondsAgo < minute {
                return "\(secondsAgo)s ago"
            } else if secondsAgo < hour {
                return "\(secondsAgo / minute)m ago"
            } else if secondsAgo < day {
                return "\(secondsAgo / hour)h ago"
            } else {
                return "\(secondsAgo / day)d ago"
            }
        }
}
