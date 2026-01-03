# FolderPreview

A native macOS Quick Look extension that provides beautiful folder previews directly in Finder. Press Space on any folder to instantly see its contents without opening it.

<p align="center">
  <img src="Screenshots/preview.png" alt="FolderPreview" width="600">
</p>

## Features

- **Quick Look Integration** - Press Space on any folder in Finder to preview
- **Tree View Navigation** - Expand/collapse folders with smooth animations
- **Smart Date Formatting** - Shows "Today", "Yesterday", or formatted dates
- **Total Folder Size** - Calculates and displays total folder size
- **Breadcrumb Path** - Shows parent folder context in header
- **Professional UI** - Apple-style design with alternating rows
- **Quick Actions** - Copy path, open in Finder, or open in Terminal
- **ZIP Support** - Preview contents of ZIP archives

## Screenshots

| Folder Preview | Expanded View |
|----------------|---------------|
| ![Preview](Screenshots/preview.png) | ![Expanded](Screenshots/expanded.png) |

## Requirements

- macOS 13.0 (Ventura) or later
- Xcode 15.0 or later

## Installation

### From Source

1. Clone the repository:
   ```bash
   git clone https://github.com/AdnannM/folder-preview.git
   ```

2. Open `FolderPreview.xcodeproj` in Xcode

3. Build and run the app (Cmd + R)

4. Enable the extension:
   - Open **System Settings**
   - Go to **General** → **Login Items & Extensions**
   - Click **FolderPreview**
   - Enable **Quick Look**

## Usage

1. Select any folder in Finder
2. Press **Space** to preview
3. Click the chevron (▶) to expand subfolders
4. Use the toolbar buttons to:
   - **Copy** - Copy folder path to clipboard
   - **Finder** - Open folder in Finder
   - **Terminal** - Open folder in Terminal

## Architecture

```
FolderPreview/
├── FolderPreview/           # Main app (settings & enable instructions)
│   ├── Models/
│   │   ├── FileItem.swift       # File/folder data model
│   │   ├── FolderReader.swift   # Directory reading & size calculation
│   │   └── ZipReader.swift      # ZIP archive support
│   └── Views/
│       └── FileListView.swift   # Main preview UI
└── PreviewExtension/        # Quick Look extension
    └── PreviewViewController.swift
```

## Technical Details

- Built with **SwiftUI** and **AppKit**
- Uses **QLPreviewingController** for Quick Look integration
- **Lazy loading** of folder contents for performance
- **Async size calculation** to avoid UI blocking
- **Combine** for reactive updates

## License

MIT License - see [LICENSE](LICENSE) for details

## Author

**Adnann Muratovic**

---

*Press Space to preview any folder in Finder*
