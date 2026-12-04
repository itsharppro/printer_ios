<div align="center">

<img src="PrinterApp/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="96" alt="IT#Pro Print">

# IT#Pro Print

**iOS app to find, print to and scan from network printers – AirPrint, IPP Everywhere and eSCL (AirScan)**

[![iOS 17+](https://img.shields.io/badge/iOS-17%2B-000000?style=for-the-badge&logo=apple)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-SwiftUI-F05138?style=for-the-badge&logo=swift&logoColor=white)](#architecture)
[![License: Proprietary](https://img.shields.io/badge/license-proprietary-B91C1C?style=for-the-badge)](LICENSE)
[![ITSharpPRO](https://img.shields.io/badge/ITSharpPRO-IT_Pro_Software_Development-1D88D0?style=for-the-badge)](https://itsharppro.com)

</div>

## Features

| | |
|---|---|
| **Find devices** | Printers and scanners in the local network via Bonjour (`_ipp`, `_ipps`, `_uscan`, `_uscans`), grouped per device; add a device by IP address; system AirPrint printer picker. |
| **Printer status** | State (ready / printing / stopped), problems (paper jam, toner low…), ink and toner levels with colours, supported formats, colour and two-sided support, web admin page, identify (beep / blink). |
| **Print** | PDFs, images, text and photos through AirPrint – with the print dialog or straight to the chosen / default printer; black & white, two-sided, landscape, photo quality; test page. |
| **Scan** | eSCL / AirScan scanners: flatbed or document feeder (also both sides), colour mode, resolution and paper size read from the scanner; pages are saved as PDF. Without a network scanner: document camera (VisionKit). |
| **Documents** | Scans and imported files (also visible in the Files app): preview, print, share, rename, delete. |

## Requirements

- Xcode 16 or newer (Swift 5 language mode), iOS 17+ device or simulator.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) to regenerate the project: `brew install xcodegen && xcodegen generate`.
- The phone must be on the same Wi-Fi as the printers and allowed to use the local network
  (the app asks on first start: *Settings → IT#Pro Print → Local Network*).
- Bonjour does not cross VLANs or guest networks – use **Add by IP address** there.

## Getting started

```bash
brew install xcodegen
xcodegen generate                       # PrinterApp.xcodeproj from project.yml
open PrinterApp.xcodeproj               # Signing & Capabilities → choose your team, then Run
xcodebuild test -scheme PrinterApp -destination 'platform=iOS Simulator,name=iPhone 16'
```

The simulator can print to a real printer on the Mac's network and can scan over eSCL; the document camera
needs a real device.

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
project.yml                     XcodeGen project definition
```

Protocols: IPP/2.0 (RFC 8010/8011, PWG 5100.14 IPP Everywhere) for status and direct PDF printing,
AirPrint via UIKit for printing to every AirPrint printer, eSCL (Mopria / Apple AirScan) for scanning.

## Privacy

Everything stays on the phone and in the local network: no accounts, no analytics, no cloud. The app talks
only to printers and scanners on the same network.

## Authors and ownership

| | |
|---|---|
| **Owner** | ITSharpPRO – IT Pro Software Development · [itsharppro.com](https://itsharppro.com) · [info@itsharppro.com](mailto:info@itsharppro.com) |
| **Author** | Andrii Voznesenskyi · [@SaintAngeLs](https://github.com/SaintAngeLs) |

## License

**Proprietary – © 2026 ITSharpPRO (IT Pro Software Development) and Andrii Voznesenskyi. All rights reserved.** See [LICENSE](LICENSE).
