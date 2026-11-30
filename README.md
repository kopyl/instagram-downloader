# Instagram video and photo downloader to Photos app
*With user cookies and headers for downloading*

**IMPORTANT:** <br>
A user is required to enter username and password from Instagram, so use it on your own risk. <br>
Using a fresh instagram account you're not afraid to loose is highly advised. <br>
I used to use my primary account and in a few weeks got an account restriction for creating multiple sessions.

### Features:
- Video downloads
- Pictures downloads
- Ads downloads
- Stories downloads
- Carousel posts downloads
- History of downloads
- Downloads with Share Extension (Share to -> Reelsaver)
- Downloads via a Shortcut (get it: https://www.icloud.com/shortcuts/3973cdde3dad42c28d91407736b4e80c ; set up: https://youtu.be/gtdAj2Khkoo)
- Copy clean URL to clipboard (withotut garbage parameters like ?igsh=XXX)
- Save first video frame to photos (useful when a picture was uploaded as a video with some music)
- Comment download as a picture

### Here is a video demo on how it works:
<video src="https://github.com/user-attachments/assets/178eb1e9-f142-4d5a-b5ee-62d3fc1d56cc" width="300" controls></video> <br>
\* After downloading a media, it appears both in the app and in the Photos app.

### Plans:
- [x] Add support for downloading stories
- [x] More convenient UI for a media preview
- [x] Save selected frame from video as a picture

How to:

# Distribute

### Change app version:

1. Go to Project settings (not targes)
2. Go to Build Settings
3. Scroll to the very bottom
4. Change `APP_BUILD` to `APP_BUILD` +1 and `APP_VERSION` to any higher number

# Develop:

### Use XCode Previews with SwiftData:

```swift
#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: ReelUrl.self, configurations: config)
    
    let context = container.mainContext
    
    context.insert(
        ReelUrl("https://www.instagram.com/reel/DF2k_eFMhgb/?igsh=ZThrZGtta3czcWt5", type: .video)
    )

    return ContentView()
        .modelContainer(container)
}
```

### Delete all data from SwiftData store:

```swift
let context = try ModelContext(.init(for: ReelUrl.self))
try context.delete(model: ReelUrl.self)
```

### Insert some dummy data to the SwiftData store:

```swift
let context = try ModelContext(.init(for: ReelUrl.self))
context.insert(ReelUrl("shortCode", type: .image))  // add more data if needed
try context.save()  // this is necessary step, otherwise the data is not saved
```

### Download video with a final item URL:

```swift
func downloadAndSaveMedia() async throws {
    var downloadUrl = _URL(type: .video, url: URL(string: "https://github.com/user-attachments/assets/ef9b2c52-b98a-4346-a84e-d546c73a9deb")!)
    guard let file = try await downloadFile(from: downloadUrl) else {
        throw Errors.emptyLocalFileURL
    }
    downloadUrl.localFilePath = file
    
    downloadUrl = try await saveMediaToPhotos(downloadUrl: downloadUrl)

    if let thumbnailImage = try generateThumbnailFromItem(downloadUrl: downloadUrl) {
        downloadUrl.thumbnail = thumbnailImage
    }
    
    try await saveMediaToHistory(downloadUrl: downloadUrl)
    
    try deleteAllTmpFiles()
}
```

### App Store release notice:

This app is never going to be published on the App Store.

Unfortunately, Instagram's terms of service prohibit third-party applications from downloading content from their platform without explicit permission. As a result, apps that facilitate downloading Instagram violates these terms and could not be accepted on the App Store.

### Useful endpoints:
##### Get a comment info by id (useful when you want to download a reel with a comment):
_From Claude Code_:

Step 1 — Get the real media_id from the child_comments endpoint (works with any media_id):

curl -s \
  -X GET \
  -H 'Accept: */*' \
  -H 'Cookie: ...' \
  -H 'Origin: https://www.instagram.com' \
  -H 'Referer: https://www.instagram.com/' \
  -H 'X-ASBD-ID: 198387' \
  -H 'X-CSRFToken: ...' \
  -H 'X-IG-App-ID: ...' \
  -H 'X-IG-WWW-Claim: 0' \
  -H 'X-Requested-With: XMLHttpRequest' \
  'https://www.instagram.com/api/v1/media/3859493132908108959/comments/18072220517149011/child_comments/'

→ Read media_id from any child comment in the response (e.g. 3799888879239846288).


Step 2 — Fetch the actual comment text using the real media_id:

curl -s \
  -X GET \
  -H 'Accept: */*' \
  -H 'Cookie: ...' \
  -H 'Origin: https://www.instagram.com' \
  -H 'Referer: https://www.instagram.com/' \
  -H 'X-ASBD-ID: 198387' \
  -H 'X-CSRFToken: ...' \
  -H 'X-IG-App-ID: ...' \
  -H 'X-IG-WWW-Claim: 0' \
  -H 'X-Requested-With: XMLHttpRequest' \
  'https://www.instagram.com/api/v1/media/3799888879239846288/comments/?can_support_threading=true&permalink_comment_id=18072220517149011'

→ Returns comments with the target comment (pk: 18072220517149011) included: "The boy got his driving license back 😂😂😂" by steven.sh_.

### Python code for some network requests:

```python
# Network.swift -> forwardToTelegram:
import requests


with open(VIDEO_PATH, "rb") as video:
    resp = requests.post(
        f"https://api.telegram.org/bot{BOT_TOKEN}/sendVideo",
        data={"chat_id": CHAT_ID},
        files={"video": ("video.mp4", video, "video/mp4")},
    )

if resp.json().get("ok"):
    print("Video sent successfully.")
else:
    print(f"Failed: {resp.json()}")
```