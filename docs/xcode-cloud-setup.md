# Connect Xcode Cloud + TestFlight (one-time, on your Mac)

About 20–30 minutes. Based on Apple's guide: [Configuring your first Xcode Cloud workflow](https://developer.apple.com/documentation/xcode/configuring-your-first-xcode-cloud-workflow).

## Before you start

- Merge both pull requests on GitHub first (the docs PR and the "Steps 1–2" PR). Xcode Cloud builds `main`.
- Xcode 16 or newer on the Mac.
- Your paid Apple Developer account (Account Holder or Admin role).
- Your iPhone or iPad with the **TestFlight** app installed from the App Store.

## A. Get the code onto your Mac

1. Make a GitHub token: open https://github.com/settings/tokens/new?scopes=repo , name it "Xcode", click **Generate token**, copy it.
2. In Xcode: **Xcode > Settings… > Accounts**, click **+**, choose **GitHub**, enter your GitHub username and paste the token. Click **Sign In**.
   - While you're here, make sure your Apple ID is also listed (click **+ > Apple ID** if not).
3. Close Settings. Choose **Integrate > Clone…** (on older Xcode: **Source Control > Clone…**), pick `aprkim/baa-baa-black-sheep`, click **Clone**, and save it anywhere (for example Documents).
4. Xcode opens `BBBS.xcodeproj`. If not, double-click it in Finder.

## B. Set your team (signing)

1. In the left sidebar, click the blue **BBBS** project icon at the top.
2. Under **TARGETS**, click **BBBS**, then the **Signing & Capabilities** tab.
3. Leave **Automatically manage signing** checked. In **Team**, pick your team (LIHA LLC or your name).
4. Check that **Bundle Identifier** shows `com.lihallc.bbbs`. Wait for any spinner to finish (Xcode registers the ID for you).
5. Save this change to GitHub: **Integrate > Commit…**, type "Set team", check **Push to remote** at the bottom, click **Commit and Push**.

## C. Turn on Xcode Cloud

1. Press **⌘9** (Report navigator). Click the **Cloud** tab at the top of that sidebar, then **Get Started**.
2. **Select a Product**: choose **BBBS**, click **Next**. If asked for a team, pick the same one as in B.
3. **Review Workflow**: keep the suggested "Default" workflow as is. Click **Next**.
4. **Grant Access to Your Source Code**: click **Grant Access**. A browser opens on GitHub. Install the Xcode Cloud app for **Only select repositories > baa-baa-black-sheep**, approve, and come back to Xcode. Click **Next**.
5. **App Store Connect app record**: Xcode offers to create one. Name: `Baa Baa Black Sheep Q&A` (names must be unique across the App Store, even for private apps. If it's taken, add any word). Language English, bundle ID `com.lihallc.bbbs`. Click **Complete**.
6. **Start Build**: choose branch `main`, click **Start Build**.
7. Wait for the green check (5–15 minutes). If it fails: click the build in the Report navigator, expand the red step, click **Logs**, and send me a screenshot or the copied error text.

## D. Send builds to TestFlight

1. Open https://appstoreconnect.apple.com > **Apps** > your new app > **TestFlight** tab.
2. In the left sidebar, next to **Internal Testing**, click **+**. Name the group "Family", click **Create**, then add yourself as a tester.
3. Back in Xcode, Report navigator **Cloud** tab: Control-click the app name > **Manage Workflows…** > double-click **Default**.
4. Under **Actions**, click **Archive - iOS** and set **Deployment Preparation** to **TestFlight (Internal Testing Only)**.
5. Next to **Post-Actions**, click **+** > **TestFlight Internal Testing**. Add the group **Family**. Click **Save**.
6. Start one more build: Control-click **Default** > **Start Build** > branch `main`.
7. When it finishes, you get a TestFlight email. On your iPhone/iPad, open **TestFlight**, tap **Baa Baa**, tap **Install**.

From now on, every merge to `main` builds and lands in TestFlight automatically.

## E. Try it with her (this is the step 3 test)

1. Open **Baa Baa**. Allow the microphone and speech recognition.
2. You tap, she talks. Tap again or just wait 2 seconds after she stops.
3. The screen shows what it heard and reads it back. The list keeps this run's tries (nothing is saved).
4. Note the line at the bottom: "on this device" means her audio never leaves the phone.
5. Try 10 or so real questions, then tell me roughly how many it got right, and what it got wrong (for example names, "th" sounds, long pauses).
