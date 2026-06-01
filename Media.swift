import Photos
import SwiftData
import AVFoundation
import SwiftUI

func generateThumbnailFromVideo(localFilePath: URL) throws -> UIImage? {
    
    let asset = AVURLAsset(url: localFilePath, options: nil)
    let imgGenerator = AVAssetImageGenerator(asset: asset)
    imgGenerator.appliesPreferredTrackTransform = true
    let cgImage = try imgGenerator.copyCGImage(at: CMTimeMake(value: 0, timescale: 1), actualTime: nil)
    let thumbnail = UIImage(cgImage: cgImage)
    return thumbnail
}

func generateThumbnailFromItem(downloadUrl: _URL) throws -> UIImage? {
    guard let localFilePath = downloadUrl.localFilePath else {
        throw Errors.emptyLocalFileURL
    }
    
    if downloadUrl.type == .image {
        return UIImage(contentsOfFile: localFilePath.relativePath)
    }
    
    return try generateThumbnailFromVideo(localFilePath: localFilePath)
}

func downloadMedia(reelURL: String) async throws -> [_URL] {
    let downloadUrls = try await getDownloadURLs(reelURL: reelURL)

    var downloadedUrls: [_URL] = []

    for downloadUrl in downloadUrls {
        var url = downloadUrl
        if url.commentData != nil {
            downloadedUrls.append(url)
            continue
        }
        guard let file = try await downloadFile(from: url) else { continue }
        url.localFilePath = file
        downloadedUrls.append(url)
    }

    return downloadedUrls
}

func saveMediaToPhotos(downloadUrl: _URL) async throws -> _URL {
    var _downloadUrl = downloadUrl
    
    guard let localFilePath = downloadUrl.localFilePath else {
        throw Errors.emptyLocalFileURL
    }
    
    
    try await PHPhotoLibrary.shared().performChanges({
        switch downloadUrl.type {
        case .video:
            guard let request = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: localFilePath) else { return }
            let placeholder = request.placeholderForCreatedAsset
            _downloadUrl.mediaIdentifierFromPhotosApp = placeholder?.localIdentifier
        case .image:
            PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: localFilePath)
        }
    })
    
    return _downloadUrl
}

@MainActor
@discardableResult
func saveCommentScreenshot(for reel: Reel) async -> Bool {
    guard reel.wasSavedWithComment else { return false }

    var avatar: UIImage? = nil
    if let picURL = reel.commentUserProfilePicURL,
       let url = URL(string: picURL),
       let (data, _) = try? await URLSession.shared.data(from: url) {
        avatar = UIImage(data: data)
    }

    let screenWidth = UIScreen.main.bounds.width
    let snapshot = CommentView(reel: reel, avatarImage: avatar)
        .padding(.horizontal, 12)
        .padding(.vertical, storedCommentVerticalPadding())
        .background(Color(red: 0x22 / 255.0, green: 0x23 / 255.0, blue: 0x28 / 255.0))
        .frame(width: screenWidth)
        .environment(\.sizeCategory, .medium)
    let renderer = ImageRenderer(content: snapshot)
    renderer.scale = UIScreen.main.nativeScale
    guard let cgImage = renderer.cgImage else { return false }
    let width = cgImage.width
    let height = cgImage.height
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { return false }
    context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let opaqueImage = context.makeImage() else { return false }
    UIImageWriteToSavedPhotosAlbum(UIImage(cgImage: opaqueImage), nil, nil, nil)
    return true
}

func saveMediaToHistory(downloadUrl: _URL) async throws {
    let context = try ModelContext(.init(for: Reel.self))
    let reel = Reel(
        downloadUrl.initReelURL,
        type: downloadUrl.type,
        mediaIdentifierFromPhotosApp: downloadUrl.mediaIdentifierFromPhotosApp
    )
    reel.thumbnail = downloadUrl.thumbnail
    if let comment = downloadUrl.commentData {
        reel.commentText = comment.text
        reel.commentCreatedAt = comment.createdAt
        reel.commentType = comment.commentType
        reel.commentHasLiked = comment.hasLiked
        reel.commentLikeCount = comment.likeCount
        reel.commentUsername = comment.username
        reel.commentUserProfilePicURL = comment.userProfilePicURL
    }
    context.insert(reel)
    try context.save()
    await saveCommentScreenshot(for: reel)
}

func downloadAndSaveMedia(reelURL: String) async throws {
    let downloadUrls = try await downloadMedia(reelURL: reelURL)

    guard !downloadUrls.isEmpty else {
        throw Errors.noDownloadURL
    }
    
    let avoidSavingToPhotos = UserDefaults(suiteName: Names.APPGROUP)?.bool(forKey: "telegramAvoidSavingToPhotos") ?? false
    let telegramEnabled = UserDefaults(suiteName: Names.APPGROUP)?.bool(forKey: "telegramForwardingEnabled") ?? false
    let skipPhotos = telegramEnabled && avoidSavingToPhotos

    let telegramItems: [(url: URL, type: URLTypes)] = downloadUrls
        .filter { $0.commentData == nil }
        .map { ($0.url, $0.type) }
    await forwardMediaGroupToTelegram(items: telegramItems)

    for downloadUrl in downloadUrls {
        var url = downloadUrl
        let hasComment = url.commentData != nil

        if !skipPhotos && !hasComment {
            url = try await saveMediaToPhotos(downloadUrl: url)
        }

        if !hasComment, let thumbnailImage = try generateThumbnailFromItem(downloadUrl: url) {
            url.thumbnail = thumbnailImage
        }

        try await saveMediaToHistory(downloadUrl: url)
    }

    try deleteAllTmpFiles()
}
