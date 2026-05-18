import Foundation

nonisolated struct FAQItem: Identifiable, Hashable, Sendable {
    let id: String
    let category: String
    let question: String
    let answer: String
    let symbol: String

    static let all: [FAQItem] = [
        FAQItem(
            id: "scan-scope",
            category: "Getting Started",
            question: "What does Memory Cleaner AI scan?",
            answer: "Memory Cleaner AI scans the content you allow it to access, including photos, videos, screenshots, blurry photos, large videos, and duplicate contacts. It prepares cleanup recommendations for you to review.",
            symbol: "sparkles"
        ),
        FAQItem(
            id: "automatic-deletion",
            category: "Safety",
            question: "Does the app delete anything automatically?",
            answer: "No. Nothing is deleted automatically. Memory Cleaner AI only prepares recommendations. You review and confirm before anything is removed, compressed, or merged.",
            symbol: "checkmark.shield.fill"
        ),
        FAQItem(
            id: "recently-deleted-location",
            category: "Deleting & Recently Deleted",
            question: "Where do deleted photos and videos go?",
            answer: "When photos or videos are deleted, they move to Apple Photos > Recently Deleted when supported. They usually remain there for a limited time before permanent deletion. You can recover them there or permanently delete them to free space immediately.",
            symbol: "trash.fill"
        ),
        FAQItem(
            id: "storage-delay",
            category: "Deleting & Recently Deleted",
            question: "Why did my storage not change right away after deleting?",
            answer: "Storage may not fully update until Apple Photos refreshes or until items are permanently removed from Recently Deleted.",
            symbol: "internaldrive.fill"
        ),
        FAQItem(
            id: "compression-meaning",
            category: "Video Compression",
            question: "What happens when I compress a video?",
            answer: "Compression creates a smaller version of your video by reducing file size, and sometimes resolution or bitrate. The app should save the compressed copy to your Photos library. The original is not deleted unless you choose to move it to Recently Deleted.",
            symbol: "arrow.down.forward.video.fill"
        ),
        FAQItem(
            id: "quality-restore",
            category: "Video Compression",
            question: "Can compressed video quality be restored?",
            answer: "If you delete the original high-quality video, the compressed version cannot be restored back to the true original quality unless the original still exists in Photos, Recently Deleted, iCloud, or another backup.",
            symbol: "exclamationmark.triangle.fill"
        ),
        FAQItem(
            id: "compression-original",
            category: "Video Compression",
            question: "Does video compression delete the original?",
            answer: "No. The app should not delete the original automatically. After compression, you can choose to keep both versions, move the original to Recently Deleted, or delete the compressed copy.",
            symbol: "video.badge.checkmark"
        ),
        FAQItem(
            id: "exact-duplicates",
            category: "Photos & Videos",
            question: "What does Exact Duplicates mean?",
            answer: "Exact Duplicates are photos that appear to be identical copies. The app recommends keeping one and reviewing the extra copies for deletion.",
            symbol: "rectangle.on.rectangle.angled"
        ),
        FAQItem(
            id: "similar-shots",
            category: "Photos & Videos",
            question: "What does Similar Shots mean?",
            answer: "Similar Shots are photos that look alike but are not exact duplicates, such as multiple photos from the same moment. The app recommends the best result to keep and lets you review the rest.",
            symbol: "square.stack.3d.up.fill"
        ),
        FAQItem(
            id: "screenshot-pileup",
            category: "Photos & Videos",
            question: "What is Screenshot Pileup?",
            answer: "Screenshot Pileup includes screenshots, receipts, confirmations, saved codes, app screenshots, website screenshots, and old screen captures that may no longer be needed.",
            symbol: "iphone.gen3"
        ),
        FAQItem(
            id: "blurry-photos",
            category: "Photos & Videos",
            question: "What are Blurry Photos?",
            answer: "Blurry Photos are images that appear low-focus, motion-blurred, or poor quality. The app recommends them for review, but you decide what to keep or delete.",
            symbol: "camera.filters"
        ),
        FAQItem(
            id: "large-videos",
            category: "Photos & Videos",
            question: "What are Large Videos?",
            answer: "Large Videos are videos that take up significant storage or may benefit from compression. You can review each video before deciding whether to compress, keep, or delete it.",
            symbol: "video.fill"
        ),
        FAQItem(
            id: "duplicate-contacts",
            category: "Contacts",
            question: "What are Duplicate Contacts?",
            answer: "Duplicate Contacts are contact records that may belong to the same person or business. The app helps you review and merge them safely.",
            symbol: "person.2.fill"
        ),
        FAQItem(
            id: "merge-contact-safety",
            category: "Contacts",
            question: "Will merging contacts delete information?",
            answer: "No unique phone numbers, emails, addresses, notes, or other contact details should be deleted. Duplicate contacts should be merged by preserving all unique information in one contact.",
            symbol: "person.crop.circle.badge.checkmark"
        ),
        FAQItem(
            id: "photos-permission",
            category: "Privacy & Permissions",
            question: "Why does the app need Photos permission?",
            answer: "Photos permission is needed so the app can scan and display your photos and videos for review. If you allow limited access, the app can only scan the items you selected.",
            symbol: "photo.on.rectangle.angled"
        ),
        FAQItem(
            id: "contacts-permission",
            category: "Privacy & Permissions",
            question: "Why does the app need Contacts permission?",
            answer: "Contacts permission is needed to find duplicate contacts and help you merge them safely. The app should not change contacts without your confirmation.",
            symbol: "addressbook.fill"
        ),
        FAQItem(
            id: "limited-access",
            category: "Privacy & Permissions",
            question: "What if I only gave limited photo access?",
            answer: "If you gave limited photo access, Memory Cleaner AI can only scan the photos and videos you selected. To scan your full library, update Photos permission to full access in your iPhone settings.",
            symbol: "lock.rectangle.stack.fill"
        ),
        FAQItem(
            id: "privacy",
            category: "Privacy & Permissions",
            question: "Are my photos, videos, and contacts private?",
            answer: "Your content should remain private. The app uses your permissions to scan and prepare recommendations. Update this answer to match the final privacy policy so users understand what is processed on-device and what, if anything, is stored or transmitted.",
            symbol: "hand.raised.fill"
        ),
        FAQItem(
            id: "private-badge",
            category: "Privacy & Permissions",
            question: "What does the Private badge mean?",
            answer: "The Private badge means the app is designed to help you review your own content safely and deliberately. Nothing should be deleted, compressed, or merged without your confirmation.",
            symbol: "lock.shield.fill"
        ),
        FAQItem(
            id: "unavailable-media",
            category: "Troubleshooting",
            question: "Why are some photos or videos unavailable?",
            answer: "Some items may be unavailable because they are stored in iCloud, permission access is limited, or the file cannot be loaded. Try opening the item again, updating permissions, or checking your Photos app.",
            symbol: "icloud.slash.fill"
        ),
        FAQItem(
            id: "scan-again",
            category: "Troubleshooting",
            question: "How do I scan again?",
            answer: "Go to the Clean tab and tap Scan Again to refresh your cleanup recommendations.",
            symbol: "arrow.triangle.2.circlepath"
        )
    ]
}
