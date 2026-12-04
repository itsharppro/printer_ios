<div align="center">

<img src="PrinterApp/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="96" alt="IT#Pro Print">

# IT#Pro Print

**iOS app to find, print to and scan from network printers – AirPrint, IPP Everywhere and eSCL (AirScan)**

[![App Store](https://img.shields.io/badge/App_Store-IT%23Pro_Print-0D96F6?style=for-the-badge&logo=appstore&logoColor=white)](https://apps.apple.com/us/app/it-pro-print/id6842963563)
[![iOS 17+](https://img.shields.io/badge/iOS-17%2B-000000?style=for-the-badge&logo=apple)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-SwiftUI-F05138?style=for-the-badge&logo=swift&logoColor=white)](#architecture)
[![License: Proprietary](https://img.shields.io/badge/license-proprietary-B91C1C?style=for-the-badge)](LICENSE)
[![ITSharpPRO](https://img.shields.io/badge/ITSharpPRO-IT_Pro_Software_Development-1D88D0?style=for-the-badge)](https://itsharppro.com)

<img src="docs/app-store/creative/header-3840x1646.png" alt="IT#Pro Print – print and scan from your iPhone" width="100%">

</div>

## Screenshots

<p align="center">
  <img src="docs/app-store/screenshots/iphone/01-devices.png" width="180" alt="Devices on the network">
  <img src="docs/app-store/screenshots/iphone/02-printer.png" width="180" alt="Printer status and ink levels">
  <img src="docs/app-store/screenshots/iphone/03-print.png" width="180" alt="Print files and photos">
  <img src="docs/app-store/screenshots/iphone/04-scan.png" width="180" alt="Scan to PDF">
  <img src="docs/app-store/screenshots/iphone/05-documents.png" width="180" alt="Documents">
</p>

<p align="center">
  <img src="docs/app-store/previews/preview-iphone.gif" width="260" alt="App preview: devices, printer status, print, scan, documents"><br>
  <sub>App preview · full videos: <a href="docs/app-store/previews/preview-iPhone-6.9.mp4">iPhone</a> · <a href="docs/app-store/previews/preview-iPad-13.mp4">iPad</a></sub>
</p>

The screenshots show the app's demo data (invented device names), captured in the iOS Simulator. All App Store
material – screenshots for iPhone and iPad, preview videos, header and search images, texts and the answers
given in App Store Connect – is in **[docs/app-store](docs/app-store/README.md)**.

## Features

| | |
|---|---|
| **Find devices** | Printers and scanners in the local network via Bonjour (`_ipp`, `_ipps`, `_uscan`, `_uscans`), grouped per device; add a device by IP address; system AirPrint printer picker. |
| **Printer status** | State (ready / printing / stopped), problems (paper jam, toner low…), ink and toner levels with colours, supported formats, colour and two-sided support, web admin page, identify (beep / blink). |
| **Print** | PDFs, images, text and photos through AirPrint – with the print dialog or straight to the chosen / default printer; black & white, two-sided, landscape, photo quality; test page. |
| **Scan** | eSCL / AirScan scanners: flatbed or document feeder (also both sides), colour mode, resolution and paper size read from the scanner; pages are saved as PDF. Without a network scanner: document camera (VisionKit). |
| **Documents** | Scans and imported files (also visible in the Files app): preview, print, share, rename, delete. |

## Requirements

- Xcode 26 or newer (App Store uploads need the iOS 26 SDK or later), Swift 5 language mode, iOS 17+ device or simulator.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) to regenerate the project: `brew install xcodegen && xcodegen generate`.
- The phone must be on the same Wi-Fi as the printers and allowed to use the local network
  (the app asks on first start: *Settings → IT#Pro Print → Local Network*).
- Bonjour does not cross VLANs or guest networks – use **Add by IP address** there.

## Getting started

```bash
brew install xcodegen
xcodegen generate                       # PrinterApp.xcodeproj from project.yml (team LMNJAS5AB6)
open PrinterApp.xcodeproj               # Run on a simulator or a registered device
xcodebuild test -scheme PrinterApp -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

The simulator can print to a real printer on the Mac's network and can scan over eSCL; the document camera
needs a real device.

## Release to the App Store

1. Raise the build number (`CURRENT_PROJECT_VERSION` in `project.yml`, or Target → General → Build) and, for a
   new version, `MARKETING_VERSION`; then `xcodegen generate`.
2. Xcode: destination **Any iOS Device (arm64)** → **Product → Archive** → Organizer → **Distribute App** →
   **App Store Connect** → Upload.
3. App Store Connect → IT#Pro Print → the version → select the build, check the texts and media from
   [docs/app-store](docs/app-store/README.md) → **Add for Review** → **Submit**.

Encryption: the app uses only the encryption built into iOS (HTTPS to local devices) – answer *None of the
algorithms mentioned above*, or set `ITSAppUsesNonExemptEncryption = NO` in `Info.plist`.

## Architecture

```
PrinterApp/
  App/PrinterApp.swift          app entry, tabs: Devices · Print · Scan · Documents
  Models/Device.swift           Bonjour services grouped into devices, IPP/eSCL URLs from TXT records
  Models/AppSettings.swift      default printer / scanner, AirPrint printer
  Services/DiscoveryService.swift  NetServiceBrowser + resolve, manual devices
  Services/IPP.swift            IPP/2.0 encoder/decoder, Get-Printer-Attributes, Print-Job, Identify-Printer
  Services/ESCL.swift           eSCL capabilities, ScanJobs, NextDocument
  Services/PrintService.swift   AirPrint (UIPrintInteractionController, UIPrinter)
  Services/DocumentStore.swift  scans and imports, PDF builder, test page
  Support/LocalNetwork.swift    URLSession that accepts self-signed certificates of local devices only
  Views/…                       SwiftUI screens
PrinterAppTests/                IPP codec, eSCL parsing, device URLs
docs/app-store/                 App Store screenshots, previews, header/search images, texts
tools/store-creative/           generator for the header and search-result images
project.yml                     XcodeGen project definition
```

Protocols: IPP/2.0 (RFC 8010/8011, PWG 5100.14 IPP Everywhere) for status and direct PDF printing,
AirPrint via UIKit for printing to every AirPrint printer, eSCL (Mopria / Apple AirScan) for scanning.

## Privacy

Everything stays on the phone and in the local network: no accounts, no analytics, no cloud. The app talks
only to printers and scanners on the same network.

- Privacy policy: <https://www.itsharppro.com/apps/itpro-print/privacy/>
- Privacy choices: <https://www.itsharppro.com/apps/itpro-print/privacy-choices/>
- App Store privacy label: **Data Not Collected**

## Authors and ownership

| | |
|---|---|
| **Owner** | ITSharpPRO – IT Pro Software Development · [itsharppro.com](https://itsharppro.com) · [info@itsharppro.com](mailto:info@itsharppro.com) |
| **Author** | Andrii Voznesenskyi · [@SaintAngeLs](https://github.com/SaintAngeLs) · [@AlexCoreLabs](https://github.com/AlexCoreLabs) · [av@kompea.pl](mailto:av@kompea.pl) |
| **App Store** | Seller: Andrii Voznesenskyi · App ID 6842963563 · bundle `com.itsharppro.printer` |

## License

**Proprietary – © 2026 ITSharpPRO (IT Pro Software Development) and Andrii Voznesenskyi. All rights reserved.** See [LICENSE](LICENSE).
