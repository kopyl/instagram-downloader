//
//  SavedItem.swift
//  instagram-downloader
//
//  Created by Oleh Kopyl on 13.05.2025.
//

import Foundation
import SwiftUI
import AVKit

struct SavedItemView: View {
    let reel: Reel
    public var notification: AlertNotification
    
    @State private var videoPlayer: AVPlayer?
    
    private func openReel(_ reel: Reel) {
        guard let url = URL(string: reel.url) else {
            notification.present(type: .error, title: "Invalid URL")
            return
        }
        UIApplication.shared.open(url)
    }
    
    private func saveCurrentFrame() {
        guard let player = videoPlayer else {
            notification.present(type: .error, title: "Video not loaded")
            return
        }
        
        Task {
            if let image = await VideoPlayerView.captureCurrentFrame(from: player) {
                await MainActor.run {
                    UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                    notification.present(type: .success)
                }
            } else {
                await MainActor.run {
                    notification.present(type: .error, title: "Failed to capture frame")
                }
            }
        }
    }
    
    var body: some View {
        VStack {
            HStack {
                WText(reel.type == .image ? "Image" : "Video").font(.title)
                Spacer()
                HStack {
                    Button(
                        action: {
                            print("Hi")
                            openReel(reel)
                        }, label: {
                            Text("Open in Instagram")
                                .foregroundStyle(.white)
                                .opacity(0.6)
                        }
                    )
                    Image(systemName: "arrow.up.forward")
                        .font(.caption)
                        .opacity(0.6)
                }
                .contentShape(Rectangle())
            }
            .padding(.horizontal, 18)
            VStack {
                if let mediaIdentifierFromPhotosApp = reel.mediaIdentifierFromPhotosApp {
                    VideoPlayerView(
                        mediaIdentifierFromPhotosApp: mediaIdentifierFromPhotosApp,
                        thumbnail: reel.thumbnail,
                        onPlayerReady: { player in
                            videoPlayer = player
                        }
                    )
                }
                else if let image = reel.thumbnail {
                    Image(uiImage: image).resizable()
                }
            }
            if reel.wasSavedWithComment {
                CommentView(reel: reel)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 28)
                    .background(Color(red: 0x22 / 255.0, green: 0x23 / 255.0, blue: 0x28 / 255.0))
                    .padding(.top, 12)
                    .onTapGesture {
                        Task {
                            var avatar: UIImage? = nil
                            if let picURL = reel.commentUserProfilePicURL,
                               let url = URL(string: picURL),
                               let (data, _) = try? await URLSession.shared.data(from: url) {
                                avatar = UIImage(data: data)
                            }
                            await MainActor.run {
                                let screenWidth = UIScreen.main.bounds.width
                                let snapshot = CommentView(reel: reel, avatarImage: avatar)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 28)
                                    .background(Color(red: 0x22 / 255.0, green: 0x23 / 255.0, blue: 0x28 / 255.0))
                                    .frame(width: screenWidth) // match .padding(.horizontal, 18)
                                    .environment(\.sizeCategory, .medium)
                                let renderer = ImageRenderer(content: snapshot)
                                renderer.scale = UIScreen.main.nativeScale
                                if let cgImage = renderer.cgImage {
                                    let width = cgImage.width
                                    let height = cgImage.height
                                    if let context = CGContext(
                                        data: nil,
                                        width: width,
                                        height: height,
                                        bitsPerComponent: 8,
                                        bytesPerRow: width * 4,
                                        space: CGColorSpaceCreateDeviceRGB(),
                                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
                                    ) {
                                        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
                                        if let opaqueImage = context.makeImage() {
                                            UIImageWriteToSavedPhotosAlbum(UIImage(cgImage: opaqueImage), nil, nil, nil)
                                            notification.present(type: .success)
                                        }
                                    }
                                }
                            }
                        }
                    }
            }
            VStack {
                List {
                    Button {
                        reel.thumbnail?.pngData()
                        guard let thumbnail = reel.thumbnail else { return }
                        UIImageWriteToSavedPhotosAlbum(thumbnail, nil, nil, nil)
                        notification.present(type: .success)
                    } label: {
                        HStack {
                            if reel.type == .video {
                                WText("Save first frame")
                            }
                            else {
                                WText("Save picture")
                            }
                            Spacer()
                            Image(systemName: "photo.fill")
                                .foregroundStyle(.white)
                                .opacity(0.9)
                        }
                    }
                    
                    if reel.type == .video {
                        Button {
                            saveCurrentFrame()
                        } label: {
                            HStack {
                                WText("Save current frame")
                                Spacer()
                                Image(systemName: "camera.fill")
                                    .foregroundStyle(.white)
                                    .opacity(0.9)
                            }
                        }
                    }
                    
                    CopyButton(text: "Copy link", reel: reel, notification: notification)

                    if reel.wasSavedWithComment {
                        Button {
                            var parts: [String] = []
                            if let username = reel.commentUsername { parts.append("@\(username)") }
                            if let text = reel.commentText { parts.append(text) }
                            if let likes = reel.commentLikeCount { parts.append("Likes: \(likes)") }
                            if let type = reel.commentType { parts.append("Type: \(type)") }
                            if let liked = reel.commentHasLiked { parts.append("Liked: \(liked)") }
                            if let createdAt = reel.commentCreatedAt { parts.append("Created: \(createdAt)") }
                            if let pic = reel.commentUserProfilePicURL { parts.append("Profile pic: \(pic)") }
                            UIPasteboard.general.string = parts.joined(separator: "\n")
                            notification.present(type: .success)
                        } label: {
                            HStack {
                                WText("Copy comment")
                                Spacer()
                                Image(systemName: "text.bubble")
                                    .foregroundStyle(.white)
                                    .opacity(0.9)
                            }
                        }
                    }
                }
                .scrollDisabled(true)
                .scrollContentBackground(.hidden)
            }
        }
        .background(.appBg)
        .navigationBarBackButtonHidden()
        .onAppear {
            AppState.shared.swipeEnabled = true
        }
        .onDisappear {
            AppState.shared.swipeEnabled = false
        }
    }
}

extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if AppState.shared.swipeEnabled {
            return viewControllers.count > 1
        }
        return false
    }
    
}


private func coloredCommentText(_ text: String) -> Text {
    let mentionColor = Color(red: 0x7E / 255.0, green: 0xA2 / 255.0, blue: 0xFF / 255.0)
    let textColor = Color(red: 0.969, green: 0.969, blue: 0.969)
    let pattern = try! NSRegularExpression(pattern: "@[\\w.]+")
    let nsText = text as NSString
    let matches = pattern.matches(in: text, range: NSRange(location: 0, length: nsText.length))

    var result = Text("")
    var cursor = text.startIndex

    for match in matches {
        guard let range = Range(match.range, in: text) else { continue }
        if cursor < range.lowerBound {
            result = result + Text(text[cursor..<range.lowerBound]).foregroundColor(textColor)
        }
        result = result + Text(text[range]).foregroundColor(mentionColor)
        cursor = range.upperBound
    }

    if cursor < text.endIndex {
        result = result + Text(text[cursor...]).foregroundColor(textColor)
    }

    return result
}

private func formatCommentTimestamp(_ unixTimestamp: Int) -> String {
    let date = Date(timeIntervalSince1970: TimeInterval(unixTimestamp))
    let now = Date()
    let seconds = Int(now.timeIntervalSince(date))

    if seconds < 60 { return "\(seconds)s" }
    let minutes = seconds / 60
    if minutes < 60 { return "\(minutes)m" }
    let hours = minutes / 60
    if hours < 24 { return "\(hours)h" }
    let days = hours / 24
    if days < 7 { return "\(days)d" }
    let weeks = days / 7
    if weeks < 52 { return "\(weeks)w" }
    let years = weeks / 52
    return "\(years)y"
}

private func formatLikeCount(_ count: Int) -> String {
    if count < 1000 { return "\(count)" }
    if count < 1_000_000 {
        let k = Double(count) / 1000.0
        if count >= 100_000 {
            return "\(Int(k))K"
        }
        return k.truncatingRemainder(dividingBy: 1) == 0
            ? "\(Int(k))K"
            : String(format: "%.1fK", k).replacingOccurrences(of: ".0K", with: "K")
    }
    let m = Double(count) / 1_000_000.0
    return m.truncatingRemainder(dividingBy: 1) == 0
        ? "\(Int(m))M"
        : String(format: "%.1fM", m).replacingOccurrences(of: ".0M", with: "M")
}

struct CommentView: View {
    let reel: Reel
    var avatarImage: UIImage? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Avatar
            if let avatarImage {
                Image(uiImage: avatarImage)
                    .resizable()
                    .frame(width: 32, height: 32)
                    .clipShape(Circle())
            } else {
                AsyncImage(url: URL(string: reel.commentUserProfilePicURL ?? "")) { image in
                    image.resizable()
                } placeholder: {
                    Circle().fill(Color.gray.opacity(0.3))
                }
                .frame(width: 32, height: 32)
                .clipShape(Circle())
            }

            // Content column
            VStack(alignment: .leading, spacing: 4) {
                // Username + timestamp row
                HStack(spacing: 4) {
                    Text(reel.commentUsername ?? "")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                        .kerning(0.12)

                    if let createdAt = reel.commentCreatedAt {
                        Text(formatCommentTimestamp(createdAt))
                            .font(.system(size: 12))
                            .foregroundColor(Color(red: 0.631, green: 0.667, blue: 0.702))
                            .kerning(0.12)
                    }
                }
                .frame(height: 14)

                // Comment text
                coloredCommentText(reel.commentText ?? "")
                    .font(.system(size: 14))
                    .kerning(-0.14)
                    .lineSpacing(-0.64) // 0.96 multiplier approximation
                    .fixedSize(horizontal: false, vertical: true)

                // Buttons row
                HStack(spacing: 16) {
                    Text("Reply")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(red: 0.631, green: 0.667, blue: 0.702))
                        .kerning(0.12)

                    Text("See translation")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(red: 0.631, green: 0.667, blue: 0.702))
                        .kerning(0.12)
                }
                .frame(height: 14)
                .padding(.top, 4)
            }

            Spacer()

            // Like button + count (right side)
            VStack(spacing: 8) {
                Image("Heart")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 14)

                if let likeCount = reel.commentLikeCount, likeCount > 0 {
                    Text(formatLikeCount(likeCount))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(red: 0.631, green: 0.667, blue: 0.702))
                        .kerning(0.36)
                }
            }
            .padding(.top, 20)
        }
    }
}

#Preview {
    SavedItemView(reel: .mock, notification: AlertNotification())
}
