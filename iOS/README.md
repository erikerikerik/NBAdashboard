# Fieldline NBA on iPhone

The iPhone app shares the forecast code in ../Sources/Courtside with the Mac app. Only PhoneApp.swift is iPhone-specific. It needs iOS 17 or later.

It has games, a game page with live scores, season replay and saved picks. Player trends, the replay comparison for referees and schedule load, referee comparisons and JPEG export stay on the Mac. Picks do not sync between devices.

## Put it on TestFlight

You need a paid Apple Developer account and a Mac with Xcode 26 or later. From April 2027 Apple requires Xcode 27.

1. Double-click iOS/FieldlineNBA.xcodeproj.
2. In the left sidebar click the blue FieldlineNBA icon at the top. Under TARGETS click FieldlineNBA, then the Signing & Capabilities tab.
3. Tick Automatically manage signing and choose your team.
4. In App Store Connect, open Apps, click the + button, then New App. Choose iOS and the bundle ID com.erikerikerik.fieldline.nba. Any name and SKU will do.
5. In the bar at the top centre, click the device name and choose Any iOS Device (arm64).
6. In the menu bar choose Product, then Archive.
7. When the Organizer window opens, click Distribute App, choose TestFlight Internal Only, then Distribute.
8. In App Store Connect open the app, then TestFlight. Create an internal group, add yourself and add the build.
9. Install TestFlight from the App Store on your iPhone and accept the invitation.

A build stops working 90 days after upload. Repeat steps 5 to 7 before then. Raise Build under the General tab each time.
