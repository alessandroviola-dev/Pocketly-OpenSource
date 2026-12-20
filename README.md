# Pocketly

Pocketly is a local-first budget journal for iPhone and iPad. It connects a practical question — what can I spend today? — to the accounts, expenses and savings goals you record for the month. It does not connect to your bank, require a Pocketly account or offer financial advice. The app interface is in Italian.

<img src="docs/screens/home.webp" alt="Pocketly home screen with the daily spending allowance, remaining budget, and recent transactions based on fictional data" width="248">

*Real interface, with fictional data from the in-memory Simulator demo.*

## What it does

- Track accounts, income, expenses and categories manually. See today's spending allowance and the projected remaining monthly budget.
- Plan one-off and recurring expenses. Review monthly spending statistics and savings history, set savings goals, or simulate a purchase.
- Optionally schedule local reminders or add a chosen item to Calendar. Calendar events can sync through the calendar account you use.
- Optionally lock the app with device authentication. The Home Screen widget shows a daily summary only after explicit opt-in; enabling it can show financial information outside the app.

## Requirements and distribution

- Mac with **Xcode 26.6** (tested) and an iOS Simulator runtime, or a connected iPhone/iPad on **iOS/iPadOS 26.0 or later**.
- Swift, SwiftUI, SwiftData, WidgetKit, Charts and other Apple SDK frameworks. No Swift packages, third-party frameworks or bundled fonts to install.
- This project provides **source code**. There is no App Store listing, prebuilt IPA, or one-tap install. Xcode builds the app and, for a physical device, signs it with your own development identity.

## Get and run the code

Use **Code → Download ZIP** on the repository page, or run:

```sh
git clone https://github.com/alessandroviola-dev/Pocketly-OpenSource.git
cd Pocketly-OpenSource
open NoraApp/NoraApp.xcodeproj
```

In Xcode, choose the shared **NoraApp** scheme, pick an iPhone or iPad Simulator, and select **Run** (⌘R). No Apple account is needed for the simulator. The project and targets retain their historical `Nora` names; the app is called Pocketly.

### Run on your own iPhone or iPad

1. Add your Apple Account in **Xcode → Settings → Accounts**. Choose a unique reverse-DNS bundle ID you control. Create `NoraApp/Signing.local.xcconfig` (ignored by Git) with your own values, for example:

   ```xcconfig
   POCKETLY_BUNDLE_ID = com.exampleyourname.Pocketly
   POCKETLY_APP_GROUP = group.$(POCKETLY_BUNDLE_ID)
   ```

   The widget target uses the same base with `.NoraWidgetExtension` appended. Both bundles and entitlements receive the same App Group from this configuration. Do not copy someone else's identifiers, certificates or provisioning profiles.
2. In **Signing & Capabilities** for both `NoraApp` and `NoraWidgetExtension`, select the **same team** and enable **Automatically manage signing**. Verify that both targets include the matching App Groups capability and group; create/register that group for your team if needed. If Xcode changes the entitlement file while configuring it, check that the resulting group matches `POCKETLY_APP_GROUP` for both targets before running. Keep local identifiers and team changes out of commits.
3. Connect and trust the device, enable **Developer Mode** if prompted, choose your device as the destination, then Run. Resolve any provisioning or capability errors in Xcode; a team must be able to sign both targets with the matching group for the widget. If provisioning cannot be completed, use the simulator rather than removing protections.
4. A self-built install with different IDs is a separate app. It does not migrate or replace any existing Pocketly data. Do not uninstall a copy with your ledger to troubleshoot signing.

Apple's free **Personal Team** is for personal on-device testing, not distribution. Apple documents up to 10 App IDs and up to 3 devices **per platform**, with 7-day expiration for App IDs, device registrations and provisioning profiles; you may need to rebuild and reinstall with Xcode. The two targets require separate App IDs. Check Apple's [account limits](https://developer.apple.com/help/account/basics/about-your-developer-account/) and [iOS capability matrix](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) for changes. Apple lists development App Groups for Apple Developer accounts; provisioning still has to work with your own team. This checkout was compiled for Simulator, not installed with a second developer account.

## Tests and contributions

```sh
bash Tests/run-pocketly-regression.sh
bash Tests/store-compatibility.sh
```

Use a new Simulator or the debug launch argument `-pocketly-demo` for fictional data; `POCKETLY_SCREEN=stats` shows the demo statistics. Do not use a personal ledger in reports. Open a GitHub issue with your Xcode/iOS version, expected behavior, and reproduction steps; never attach backups, credentials, or personal financial screenshots. For contributions, open a focused pull request with tests where applicable.

## License and credits

Pocketly's source and accompanying project materials in this checkout are released under the [MIT License](LICENSE), copyright Alessandro Viola. The public-build icon is original geometric artwork; screenshots use Pocketly’s synthetic demo. Apple platform frameworks, fonts and system symbols are provided by the SDK/OS under Apple's terms and are not redistributed or relicensed here.
