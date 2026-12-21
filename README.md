# Shankio

Offline indoor volleyball scoring for iPad and iPhone.

- **iPad Scorekeeper**: lineups, rotation, substitutions, libero, time-outs, cards, match log, PDF/CSV export
- **iPad / iPhone Courtside**: large point buttons, server badge, undo, side-change alerts

## Requirements

- Xcode 16+
- iOS 17 / iPadOS 17

This machine currently has Command Line Tools only. Open `Shankio.xcodeproj` on a Mac with Xcode to build, run, and archive.

## Test the rules engine

```bash
cd Packages/ShankioCore
swift test
```

If Swift Testing is not on the default search path:

```bash
swift test \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks
```

## PDF export

Exports use the official **FIVB A3 scoresheet** template bundled at `ShankioApp/Resources/FIVB-Volleyball-Scoresheet-A3-template.pdf` (from [BUCS / FIVB](https://www.bucs.org.uk/static/8be53d2e-be80-418c-b854c5a488621222/FIVB-Volleyball-Scoresheet-A3.pdf)). Shankio draws match data on top of the blank form (home = Team A, away = Team B). If the template is missing from the app bundle, export falls back to a plain text PDF.

## TestFlight

1. Open `Shankio.xcodeproj` in Xcode and set your Development Team.
2. Product → Archive.
3. Distribute App → App Store Connect.
4. `ExportOptions.plist` is included for `xcodebuild -exportArchive`.

```bash
xcodebuild -scheme Shankio -destination 'generic/platform=iOS' -archivePath build/Shankio.xcarchive archive
xcodebuild -exportArchive -archivePath build/Shankio.xcarchive -exportOptionsPlist ExportOptions.plist -exportPath build/export
```

## Match rules (v1)

- Rally point, win by two, no cap
- Indoor 25 / deciding set 15; beach preset 21 / deciding 15
- Best of 3 or 5; 6 or 8 substitutions
- Side-out rotation, paired substitutions, libero tracker
- Offline SwiftData persistence
