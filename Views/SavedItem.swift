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
                                    .frame(width: screenWidth)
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


#Preview {
    SavedItemView(reel: .mock, notification: AlertNotification())
}
