# Nova for iPhone (iOS 15+)

SwiftUI port of Nova. Notes, journal, photos (camera / gallery), cut-out + colorways, the swipe-up
Journal book with page-turn animation, paper sound, collage pages, haptics, bouncy animations.

## Get the IPA
Push to GitHub -> Actions -> "Build IPA" -> download the `Nova-ipa` artifact (or the Release asset on a `v*` tag).

## Install with Sideloadly
1. Install Sideloadly (Windows or macOS) and connect your iPhone by USB.
2. Drag `Nova.ipa` into Sideloadly, enter your Apple ID, press Start.
3. iPhone: Settings > General > VPN & Device Management > trust your Apple ID.
4. iOS 16+: Settings > Privacy & Security > Developer Mode > On, then restart.
Free Apple IDs expire after 7 days - re-run Sideloadly to refresh.

## Notes
- iOS 17+: cut-out works on any object. iOS 15/16: Apple only provides people cut-out.
- Sound uses the Ambient audio category, so it follows the silent switch.
