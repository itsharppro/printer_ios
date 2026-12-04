# IT#Pro Print – App Store kit

Everything used for the App Store listing of **IT#Pro Print** (App Store Connect app ID `6842963563`, bundle
`com.itsharppro.printer`, SKU `itpro-print-001`, team `LMNJAS5AB6`, seller Andrii Voznesenskyi): the media
files in this folder plus the texts and answers given in App Store Connect, so the next version can be
prepared without starting from zero.

```
docs/app-store/
  screenshots/iphone/   01-devices … 05-documents   1206 × 2622  (iPhone with Dynamic Island, 6.1"/6.3")
  screenshots/ipad/     01-devices … 05-documents   2064 × 2752  (iPad 13")
  previews/             preview-iPhone-6.9.mp4  886 × 1920 · preview-iPad-13.mp4  1200 × 1600 · preview-iphone.gif
  creative/             header-3840x1646.png · search-3840x2560.png · universal-5244x2950.png
```

## Screenshots

| iPhone | | | | |
|---|---|---|---|---|
| <img src="screenshots/iphone/01-devices.png" width="150"> | <img src="screenshots/iphone/02-printer.png" width="150"> | <img src="screenshots/iphone/03-print.png" width="150"> | <img src="screenshots/iphone/04-scan.png" width="150"> | <img src="screenshots/iphone/05-documents.png" width="150"> |
| Devices | Printer status | Print | Scan | Documents |

| iPad 13" | | |
|---|---|---|
| <img src="screenshots/ipad/01-devices.png" width="240"> | <img src="screenshots/ipad/02-printer.png" width="240"> | <img src="screenshots/ipad/04-scan.png" width="240"> |

Upload in App Store Connect → iOS App → version → **App Previews and Screenshots**, in the order 01 → 05:
the iPhone set on the *iPhone with Dynamic Island* tab (other iPhone sizes are scaled from it), the iPad set on
the *iPad 13" display* tab. Accepted sizes: iPhone 1206 × 2622 or 1179 × 2556; iPad 2064 × 2752 or 2048 × 2732.

**App previews** (15–30 s, H.264, 30 fps, silent stereo track): `previews/preview-iPhone-6.9.mp4` on the
iPhone tab, `previews/preview-iPad-13.mp4` on the iPad tab – drop them on the *Preview* row, not on
*Routing App Coverage File*. Poster frame: the printer page with the ink bars.

## Header and search results

<img src="creative/header-3840x1646.png" width="100%" alt="Product page header">

| Placement | File | Size |
|---|---|---|
| Product page header | `creative/header-3840x1646.png` | 21:9, 3840 × 1646 |
| Search results | `creative/search-3840x2560.png` | 3:2, 3840 × 2560 |
| Both (universal, cropped by the App Store) | `creative/universal-5244x2950.png` | 16:9, 5244 × 2950 |

Version → **Header and Search Results** → *Header* / *Search Results* → Upload. The images are opaque PNGs (no
alpha channel), as App Store Connect requires.

## How the media is made

- **Screenshots and videos**: the app's demo mode (Debug builds only, `PrinterApp/Support/DemoMode.swift`,
  launch argument `-DemoScene devices|printer|print|scan|documents|tour`) shows invented printers, a scanner,
  ink levels and documents without any network access. `tools/capture-store-media.sh` (from PR #2,
  `feature/app-store-media`) builds the app, creates the newest iPhone Pro / Pro Max and iPad Pro 13"
  simulators, sets a 9:41 status bar and saves the screenshots and preview videos to
  `~/Desktop/ITProPrint-AppStore`. iPhone screenshots for the *Dynamic Island (medium)* slot are scaled to
  1206 × 2622: `sips -z 2622 1206 *.png`.
- **Header and search images**: `bash tools/store-creative/make.sh` puts three iPhone screenshots
  (devices, printer, scan) into phone frames on the prepared background (`tools/store-creative/layers`) with
  ffmpeg and writes the three PNGs to `docs/app-store/creative`.
- **GIF for the README**: `ffmpeg -i previews/preview-iPhone-6.9.mp4 -vf "fps=10,scale=260:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse" previews/preview-iphone.gif`

## Product page texts (English U.S.)

**Name:** `IT#Pro Print`

**Subtitle** (30): `Print & scan on your Wi-Fi`

**Promotional text** (170):

```
Find printers and scanners on your Wi-Fi, check ink and toner, print files and photos, and scan straight to PDF – no accounts, no cloud.
```

**Description:**

```
IT#Pro Print finds the printers and scanners on your Wi-Fi and lets you print, scan and check their status from your iPhone or iPad.

FIND YOUR DEVICES
• Printers and scanners are discovered automatically on the local network
• Add a printer by IP address when it is on another network segment
• Set a default printer and scanner

PRINTER STATUS
• Ready, printing or stopped – with problems such as paper jams or low toner
• Ink and toner levels in their real colours
• Supported formats, colour and two-sided printing
• Print a test page, make the printer beep or blink, open its web page

PRINT
• PDFs, images, text files, photos and your scans
• Use the iOS print dialog or print straight to the chosen printer
• Black & white, two-sided, landscape and photo quality

SCAN
• Works with network scanners that support eSCL (AirScan / Mopria scan)
• Flatbed or document feeder, also both sides
• Colour, resolution and paper size read from the scanner
• Pages are saved as PDF – share, print or keep them in the app
• No network scanner? Scan paper with the camera, with automatic edge detection

DOCUMENTS
• All scans in one place, also visible in the Files app
• Preview, print, share, rename and delete

PRIVATE BY DESIGN
No account, no analytics, no cloud. The app only talks to printers and scanners on your own network.

Made by ITSharpPRO – IT Pro Software Development · itsharppro.com
```

**Keywords** (100): `print,scan,printer,scanner,PDF,document,ink,toner,IPP,eSCL,wireless,office,photo,copy`

| Field | Value |
|---|---|
| Support URL | https://itsharppro.com |
| Marketing URL | https://itsharppro.com (optional) |
| Version | 1.0.0 – must match `MARKETING_VERSION` of the build |
| Copyright | 2026 Andrii Voznesenskyi (ITSharpPRO) |
| Routing App Coverage File, App Clip, iMessage App, Game Center | not used |

## App Review information

- **Sign-in required:** no (the app has no login).
- **Contact:** Andrii Voznesenskyi, +48 730 734 518, av@kompea.pl.
- **Notes:**

```
IT#Pro Print works with printers and scanners on the local Wi-Fi network (AirPrint/IPP printers and eSCL scanners); no account is needed.

How to test without a network printer:
1. Scan tab → "Scan with camera" – scan any paper document (requires a real device camera).
2. Save the scan as PDF and open the Documents tab – preview, share, rename, delete.
3. Print tab → add a photo or the scanned PDF → "Print…" opens the iOS print dialog.

With a printer on the same Wi-Fi, the Devices tab lists it automatically and shows its status and ink levels. Please allow "Local Network" access when asked – without it no printer can be found.
```

- **Attachment** (optional): a short screen recording of printing and scanning with a real printer.

## App Information

| Field | Answer |
|---|---|
| Category | Primary **Utilities**, secondary **Productivity** |
| Content rights | No, it does not contain, show, or access third-party content |
| License agreement | Apple's Standard License Agreement |
| Primary language | English (U.S.) |
| Age rating | All questions *No / None* → **4+** (Unrestricted Web Access: No – "Open printer web page" opens Safari) |
| App encryption | *None of the algorithms mentioned above* – only the encryption built into iOS (HTTPS) is used; or `ITSAppUsesNonExemptEncryption = NO` in `Info.plist` |
| App Store server notifications, shared secret | not used (no in-app purchases) |

## App Privacy

| Field | Value |
|---|---|
| Privacy Policy URL | https://www.itsharppro.com/apps/itpro-print/privacy/ |
| User Privacy Choices URL | https://www.itsharppro.com/apps/itpro-print/privacy-choices/ |
| Data collection | **No, we do not collect data from this app** → label *Data Not Collected* |

The two pages live in the company website repository (`version2.0/startup-nextjs-main/src/app/apps/itpro-print/`).

## Pricing, availability, business

- **Price:** Free.
- **Availability:** all countries except **China mainland** (it would need a Security Assessment and an AIGC
  declaration under *App Compliance*).
- **Business → EU Digital Services Act:** trader status declared for the individual account.
- **Release:** manual or automatic after approval, chosen per version.
