import Foundation
import SwiftUI

func convertStringToDictionary(_ text: String) throws -> [String: Any]? {
    if let data = text.data(using: .utf8) {
        let json = try JSONSerialization.jsonObject(with: data, options: .mutableContainers) as? [String: Any]
        return json
    }
    return nil
}

func deleteAllTmpFiles() throws {
    let tempDirectory = FileManager.default.temporaryDirectory
    
    let fileURLs = try FileManager.default.contentsOfDirectory(at: tempDirectory, includingPropertiesForKeys: nil)
    
    for fileURL in fileURLs {
        try? FileManager.default.removeItem(at: fileURL)
    }
}

func forwardToTelegram(mediaURL: URL, type: URLTypes) async {
    await forwardMediaGroupToTelegram(items: [(mediaURL, type)])
}

func forwardMediaGroupToTelegram(items: [(url: URL, type: URLTypes)]) async {
    guard !items.isEmpty else { return }

    let enabled = UserDefaults(suiteName: Names.APPGROUP)?.bool(forKey: "telegramForwardingEnabled")
    let chatID = UserDefaults(suiteName: Names.APPGROUP)?.string(forKey: "telegramChatID") ?? ""
    let botToken = UserDefaults(suiteName: Names.APPGROUP)?.string(forKey: "telegramBotToken") ?? ""

    guard enabled ?? false, !chatID.isEmpty, !botToken.isEmpty else { return }

    if items.count == 1 {
        let item = items[0]
        let method = item.type == .video ? "sendVideo" : "sendPhoto"
        let fieldName = item.type == .video ? "video" : "photo"

        var components = URLComponents(string: "https://api.telegram.org/bot\(botToken)/\(method)")!
        components.queryItems = [
            URLQueryItem(name: "chat_id", value: chatID),
            URLQueryItem(name: fieldName, value: item.url.absoluteString),
        ]

        var request = URLRequest(url: components.url!)
        request.httpMethod = "GET"
        _ = try? await URLSession.shared.data(for: request)
        return
    }

    let media: [[String: String]] = items.map { item in
        [
            "type": item.type == .video ? "video" : "photo",
            "media": item.url.absoluteString,
        ]
    }

    guard let mediaJSON = try? JSONSerialization.data(withJSONObject: media),
          let mediaString = String(data: mediaJSON, encoding: .utf8) else { return }

    var components = URLComponents(string: "https://api.telegram.org/bot\(botToken)/sendMediaGroup")!
    components.queryItems = [
        URLQueryItem(name: "chat_id", value: chatID),
        URLQueryItem(name: "media", value: mediaString),
    ]

    var request = URLRequest(url: components.url!)
    request.httpMethod = "GET"
    _ = try? await URLSession.shared.data(for: request)
}

func downloadFile(from url: _URL) async throws -> URL? {
    guard let (tempFileURL, _) = try? await URLSession.shared.download(from: url.url) else {
        throw Errors.makeRequestForDownloadingFinalMediaFileFailed
    }
    
    var destinationURL: URL
    switch url.type {
    case .video:
        destinationURL = tempFileURL.appendingPathExtension("mp4")
    case .image:
        destinationURL = tempFileURL.appendingPathExtension("png")
    }
    
    try FileManager.default.moveItem(at: tempFileURL, to: destinationURL)

    return destinationURL
}

func urlToVideoCode(_ url: String) -> String? {
    guard let urlComponents = URL(string: url) else { return nil }
    let path = urlComponents.path
    let parts = path.split(separator: "/").map { String($0) }
    return parts.last
}

func urlToCleanURL(_ url: String) -> String? {
    guard let url = URL(string: url),
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }

        components.query = nil
        components.scheme = nil
        components.host = components.host?.replacingOccurrences(of: "www.", with: "")
        
        return components.url?.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
}

func videoCodeToVideoID(_ shortcode: String) -> Int? {
    let encodingChars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    var table: [Character: Int] = [:]
    
    for (index, char) in encodingChars.enumerated() {
        table[char] = index
    }
    
    var result = 0
    let base = table.count
    
    for char in shortcode.prefix(11) {
        guard let value = table[char] else { return nil }
        let (multiplied, mulOverflow) = result.multipliedReportingOverflow(by: base)
        guard !mulOverflow else { return nil }
        let (added, addOverflow) = multiplied.addingReportingOverflow(value)
        guard !addOverflow else { return nil }
        result = added
    }

    return result
}

func videoIDToAPIURl(_ id: Int) -> String {
    let API_BASE_URL = "https://i.instagram.com/api/v1"
    return "\(API_BASE_URL)/media/\(id)/info/"
}


var HEADERS: [String: String] = [
    "X-IG-App-ID": "936619743392459",
    "X-ASBD-ID": "198387",
    "X-IG-WWW-Claim": "0",
    "Origin": "https://www.instagram.com",
    "Accept": "*/*",
    "X-Requested-With": "XMLHttpRequest",
]

func makeRequest(strUrl: String) async throws -> Data {
    guard let url = URL(string: strUrl) else {
        throw Errors.InvalidURL
    }

    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    
    guard let sharedDefaults = UserDefaults(suiteName: Names.APPGROUP),
          let savedCookies = sharedDefaults.array(forKey: Names.cookies) as? [[String: String]] else {
        throw Errors.noCookiesSavedFromWebView
    }

    if let csrfToken = savedCookies.first(where: { $0["name"] == "csrftoken" })?["value"] {
        HEADERS["X-CSRFToken"] = csrfToken
    }
    
    HEADERS["Referer"] = strUrl
    HEADERS.forEach { key, value in
        request.setValue(value, forHTTPHeaderField: key)
    }

    let cookieHeader = savedCookies.map { "\($0["name"] ?? "")=\($0["value"] ?? "")" }.joined(separator: "; ")
    request.setValue(cookieHeader, forHTTPHeaderField: "Cookie")

#if DEBUG
    // Log request in cURL format
    var curlParts = ["curl -v"]
    curlParts.append("-X \(request.httpMethod ?? "GET")")
    if let headers = request.allHTTPHeaderFields {
        for (key, value) in headers.sorted(by: { $0.key < $1.key }) {
            curlParts.append("-H '\(key): \(value)'")
        }
    }
    if let body = request.httpBody, let bodyString = String(data: body, encoding: .utf8) {
        curlParts.append("-d '\(bodyString)'")
    }
    curlParts.append("'\(request.url?.absoluteString ?? "")'")
    print("--- cURL ---\n\(curlParts.joined(separator: " \\\n  "))\n--- end cURL ---")
#endif

    guard let (data, _) = try? await URLSession.shared.data(for: request) else {
        throw Errors.makeRequestFailed
    }
    
    return data
}

enum Errors: LocalizedError {
    case InvalidURL
    case itemVersionIsEmpty
    case invalidItemURL
    case emptyLocalFileURL
    case invalidImageVersion
    case noWidth
    case URLOBjectInvalid
    case noSavedCookies
    case noSavedHeaders
    case noDownloadURL
    case noCookiesSavedFromWebView
    case makeRequestFailed
    case makeRequestForDownloadingFinalMediaFileFailed
    case loginStatusIsFailed
    case jsonWithMediaURLsCantBeRead
    case urlIsNotFromInstagram
    
    case keyNotFoundError(String?)
    static var keyNotFoundError: Errors {
        .keyNotFoundError(nil)
    }
    
    var errorDescription: String? {
        let mirror = Mirror(reflecting: self)
        guard let label = mirror.children.first?.label else {
            return String(describing: self)
        }
        
        if case .keyNotFoundError(let key) = self, let k = key {
            return "\(label)(\(k))"
        }
        return label
    }
}

func getFirstItemFrom(from responseData: Data) throws -> [String : Any] {
    var jsonObject: Any
    
    do {
        jsonObject = try JSONSerialization.jsonObject(with: responseData, options: [])
    } catch {
        throw Errors.jsonWithMediaURLsCantBeRead
    }

    guard let jsonDictionary = jsonObject as? [String: Any] else {
        throw Errors.keyNotFoundError
    }

    guard let items = jsonDictionary["items"] as? [[String: Any]], items.count == 1 else {
        throw Errors.keyNotFoundError
    }
    
    guard let firstItem = items.first else {
        throw Errors.keyNotFoundError
    }
    
    return firstItem
}

func getBiggestItem(itemVersion: [[String : Any]]) throws -> String {
    guard !itemVersion.isEmpty else { throw Errors.itemVersionIsEmpty }
    
    let sortedItemVersions = try itemVersion.sorted {
        guard let width1 = $0["width"] as? Int else { throw Errors.noWidth }
        guard let width2 = $1["width"] as? Int else { throw Errors.noWidth }
        return width1 > width2
    }

    guard let firsItem = sortedItemVersions.first, let firsItemURL = firsItem["url"] as? String else {
        throw Errors.invalidItemURL
    }

    return firsItemURL
}

func getCarousel(item initialJson: [String : Any]) throws -> [[String : Any]]? {
    if let carouselMedia = initialJson["carousel_media"] as? [[String : Any]] {
        return carouselMedia
    }
    return nil
}

func getBiggestVideoOrImageURL(from initialJson: [String: Any]) throws -> _URL {
    if let videoVersions = initialJson["video_versions"] as? [[String: Any]] {
        let biggestItem = try getBiggestItem(itemVersion: videoVersions)
        guard let _url = URL(string: biggestItem) else { throw Errors.URLOBjectInvalid }
        return _URL(type: .video, url: _url)
    }
    guard
        let imageCandidates = initialJson["image_versions2"] as? [String: [[String: Any]]],
        let imageVersion = imageCandidates["candidates"]
    else {
        throw Errors.invalidImageVersion
    }
    let biggestItem = try getBiggestItem(itemVersion: imageVersion)
    guard let _url = URL(string: biggestItem) else { throw Errors.URLOBjectInvalid }
    return _URL(type: .image, url: _url)
}


enum URLTypes: String, Codable {
    case video
    case image
}

struct CommentData {
    let text: String
    let createdAt: Int
    let commentType: Int
    let hasLiked: Bool
    let likeCount: Int
    let username: String?
    let userProfilePicURL: String?
}

struct _URL {
    let type: URLTypes
    let url: URL
    var mediaIdentifierFromPhotosApp: String? = nil
    var localFilePath = URL(string: "")
    var initReelURL = ""
    var thumbnail: UIImage?
    var commentData: CommentData?
}

func downloadRegularMediaURLs(reelURL: String) async throws -> [_URL] {
    guard let videoCode = urlToVideoCode(reelURL) else { throw Errors.InvalidURL }
    guard let videoID = videoCodeToVideoID(videoCode) else { throw Errors.InvalidURL }
    let videoApiURL = videoIDToAPIURl(videoID)

    let response = try await makeRequest(strUrl: videoApiURL)
    let firstItem = try getFirstItemFrom(from: response)
    
    let carouselMedia = try getCarousel(item: firstItem)
    if let cm = carouselMedia {
        var itemURLs: [_URL] = []
        for carouselItem in cm {
            var itemURL = try getBiggestVideoOrImageURL(from: carouselItem)
            itemURL.initReelURL = reelURL
            itemURLs.append(itemURL)
        }
        return itemURLs
    }
    
    var itemURL = try getBiggestVideoOrImageURL(from: firstItem)
    itemURL.initReelURL = reelURL

    return [itemURL]
}

func extractCommentID(from reelURL: String) -> String? {
    guard let components = URLComponents(string: reelURL),
          let commentID = components.queryItems?.first(where: { $0.name == "comment_id" })?.value else {
        return nil
    }
    return commentID
}

func stripCommentID(from reelURL: String) -> String {
    guard var components = URLComponents(string: reelURL) else { return reelURL }
    components.queryItems = components.queryItems?.filter { $0.name != "comment_id" }
    if components.queryItems?.isEmpty == true { components.queryItems = nil }
    return components.string ?? reelURL
}

func parseCommentData(from comment: [String: Any]) -> CommentData {
    let user = comment["user"] as? [String: Any]
    return CommentData(
        text: comment["text"] as? String ?? "",
        createdAt: comment["created_at_utc"] as? Int ?? 0,
        commentType: comment["type"] as? Int ?? 0,
        hasLiked: comment["has_liked_comment"] as? Bool ?? false,
        likeCount: comment["comment_like_count"] as? Int ?? 0,
        username: user?["username"] as? String,
        userProfilePicURL: user?["profile_pic_url"] as? String
    )
}

func fetchCommentData(commentID: String, mediaID: Int) async -> CommentData? {
    func matches(_ comment: [String: Any]) -> Bool {
        String(describing: comment["pk"] ?? "") == commentID || comment["strong_id__"] as? String == commentID
    }

    // `target_comment_id` (what the iOS app sends when opening a shared comment) makes the server
    // pin the target's thread first: a top-level target comes back as comments[0], a reply comes
    // back inside its parent's `preview_child_comments` — no matter how deep in the thread it is.
    // (`permalink_comment_id` is ignored server-side, so it can't locate replies.)
    let commentsURL = "https://www.instagram.com/api/v1/media/\(mediaID)/comments/?can_support_threading=true&target_comment_id=\(commentID)"
    if let response = try? await makeRequest(strUrl: commentsURL),
       let json = try? JSONSerialization.jsonObject(with: response) as? [String: Any],
       let comments = json["comments"] as? [[String: Any]] {
        for comment in comments {
            if matches(comment) { return parseCommentData(from: comment) }
            if let child = (comment["preview_child_comments"] as? [[String: Any]])?.first(where: matches) {
                return parseCommentData(from: child)
            }
        }
        log("[Comment] target_comment_id=\(commentID) not found in \(comments.count) returned comments")
    }

    // Fallback for top-level comments: child_comments returns the comment itself as parent_comment
    let childURL = "https://www.instagram.com/api/v1/media/\(mediaID)/comments/\(commentID)/child_comments/"
    if let response = try? await makeRequest(strUrl: childURL),
       let json = try? JSONSerialization.jsonObject(with: response) as? [String: Any],
       let parentComment = json["parent_comment"] as? [String: Any] {
        return parseCommentData(from: parentComment)
    }

    log("[Comment] could not resolve comment \(commentID) on media \(mediaID)")
    return nil
}

func getDownloadURLs(reelURL: String) async throws -> [_URL] {
    if !reelURL.contains("instagram") {
        throw Errors.urlIsNotFromInstagram
    }

    let commentID = extractCommentID(from: reelURL)
    let cleanURL = stripCommentID(from: reelURL)

    if cleanURL.contains("/stories/") {
        return try await getStoryDownloadURLs(reelURL: cleanURL)
    }

    if URL(string: cleanURL)?.pathComponents.dropFirst().first == "s" {
        return try await getShareLinkDownloadURLs(reelURL: cleanURL)
    }

    if let commentID = commentID,
       let videoCode = urlToVideoCode(cleanURL),
       let videoID = videoCodeToVideoID(videoCode) {
        let commentData = await fetchCommentData(commentID: commentID, mediaID: videoID)
        var url = _URL(type: .video, url: URL(string: cleanURL)!)
        url.initReelURL = reelURL
        url.commentData = commentData
        return [url]
    }

    return try await downloadRegularMediaURLs(reelURL: cleanURL)
}

/// Story/highlight items carry a `pk` of either `123` or `"123_456"` — normalize to the media ID.
func storyItemPK(_ item: [String: Any]) -> String? {
    if let pk = item["pk"] as? String {
        return pk.split(separator: "_").first.map(String.init)
    }
    if let pk = item["pk"] as? Int {
        return String(pk)
    }
    return nil
}

/// `instagram.com/s/<base64>` share links encode the reel id, e.g. `highlight:18121961327502193`.
func decodeShareLinkReelID(from url: URL) -> String? {
    let pathComponents = Array(url.pathComponents.dropFirst())
    guard pathComponents.count >= 2, pathComponents[0] == "s" else { return nil }

    var base64 = pathComponents[1]
        .replacingOccurrences(of: "-", with: "+")
        .replacingOccurrences(of: "_", with: "/")
    while base64.count % 4 != 0 { base64 += "=" }

    guard let data = Data(base64Encoded: base64),
          let decoded = String(data: data, encoding: .utf8) else { return nil }
    return decoded
}

func getShareLinkDownloadURLs(reelURL: String) async throws -> [_URL] {
    guard let url = URL(string: reelURL),
          let reelID = decodeShareLinkReelID(from: url) else {
        throw Errors.InvalidURL
    }

    let mediaID = URLComponents(string: reelURL)?.queryItems?
        .first(where: { $0.name == "story_media_id" })?.value?
        .split(separator: "_").first.map(String.init)

    let encodedReelID = reelID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? reelID
    let feedAPIURL = "https://i.instagram.com/api/v1/feed/reels_media/?reel_ids=\(encodedReelID)"
    let feedResponse = try await makeRequest(strUrl: feedAPIURL)

    guard let feedJSON = try JSONSerialization.jsonObject(with: feedResponse) as? [String: Any] else {
        throw Errors.keyNotFoundError
    }

    // The endpoint answers with either `reels_media: [...]` or `reels: { "<reel_id>": {...} }`
    var reels: [[String: Any]] = feedJSON["reels_media"] as? [[String: Any]] ?? []
    if reels.isEmpty, let reelsDict = feedJSON["reels"] as? [String: Any] {
        reels = reelsDict.values.compactMap { $0 as? [String: Any] }
    }

    let items = reels.flatMap { $0["items"] as? [[String: Any]] ?? [] }
    guard !items.isEmpty else { throw Errors.keyNotFoundError }

    let storyItem: [String: Any]
    if let mediaID = mediaID {
        guard let match = items.first(where: { storyItemPK($0) == mediaID }) else {
            throw Errors.keyNotFoundError
        }
        storyItem = match
    } else {
        storyItem = items[0]
    }

    var itemURL = try getBiggestVideoOrImageURL(from: storyItem)
    itemURL.initReelURL = reelURL

    return [itemURL]
}

func getStoryDownloadURLs(reelURL: String) async throws -> [_URL] {
    guard let url = URL(string: reelURL) else {
        throw Errors.InvalidURL
    }
    let pathComponents = Array(url.pathComponents.dropFirst())
    guard
        pathComponents.count >= 3,
        pathComponents[0] == "stories"
    else {
        throw Errors.InvalidURL
    }

    let username = pathComponents[1]
    let storyID = pathComponents[2]

    let userProfileAPIURL = "https://www.instagram.com/api/v1/users/web_profile_info/?username=\(username)"
    let userProfileResponse = try await makeRequest(strUrl: userProfileAPIURL)
    
    guard let userProfileJSON = try JSONSerialization.jsonObject(with: userProfileResponse) as? [String: Any],
          let data = userProfileJSON["data"] as? [String: Any],
          let user = data["user"] as? [String: Any],
          let userID = user["id"] as? String else {
        throw Errors.keyNotFoundError
    }
    
    let storyAPIURL = "https://i.instagram.com/api/v1/feed/user/\(userID)/story/"
    let storyResponse = try await makeRequest(strUrl: storyAPIURL)
    
    guard let storyJSON = try JSONSerialization.jsonObject(with: storyResponse) as? [String: Any],
          let reel = storyJSON["reel"] as? [String: Any],
          let items = reel["items"] as? [[String: Any]] else {
        throw Errors.keyNotFoundError
    }
    
    guard let storyItem = items.first(where: { storyItemPK($0) == storyID }) else {
        throw Errors.keyNotFoundError
    }
    
    var itemURL = try getBiggestVideoOrImageURL(from: storyItem)
    itemURL.initReelURL = reelURL
    
    return [itemURL]
}
