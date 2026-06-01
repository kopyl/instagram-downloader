import Foundation

class Names {
    static let APPGROUP = "group.CY-041AF8F6-4884-11E7-AB8C-406C8F57CB9A.com.cydia.Extender"
    static let cookies = "savedCookiesFromWebView"
    static let hasUserLoggedInAtLeastOnce = "hasUserLoggedInAtLeastOnce"
}

let commentVerticalPaddingKey = "commentVerticalPadding"
let defaultCommentVerticalPadding: Double = 28

func storedCommentVerticalPadding() -> Double {
    UserDefaults(suiteName: Names.APPGROUP)?.object(forKey: commentVerticalPaddingKey) as? Double
        ?? defaultCommentVerticalPadding
}
