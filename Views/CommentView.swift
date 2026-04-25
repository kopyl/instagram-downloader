import SwiftUI

func coloredCommentText(_ text: String) -> Text {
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

func formatCommentTimestamp(_ unixTimestamp: Int) -> String {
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

func formatLikeCount(_ count: Int) -> String {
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

            VStack(alignment: .leading, spacing: 4) {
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

                coloredCommentText(reel.commentText ?? "")
                    .font(.system(size: 14))
                    .kerning(-0.14)
                    .lineSpacing(-0.64)
                    .fixedSize(horizontal: false, vertical: true)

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
