# Verification record

Local verification on 11 December 2026, Flutter 3.47.7 / Dart 3.13.5, Linux, Node 22.22.1. The client Supabase project was not modified.

| Check | Result |
| --- | --- |
| `flutter analyze` | Passed, no issues |
| `flutter test` | 7 tests passed: exact paise parsing, CSV formula escaping, resident navigation, IST laundry-window boundaries, clock booking/privacy at 320 px, manager dashboard, narrow sign-in |
| `npm run test:db` | 44 PostgreSQL checks passed using PGlite and mocked Auth claims |
| Deno check for `api` and `jobs` | Passed |
| `flutter build web --release --no-wasm-dry-run --dart-define-from-file=config/local.json` | Passed |
| `flutter build apk --debug --dart-define-from-file=config/local.json` | Passed; local artifact `build/app/outputs/flutter-apk/app-debug.apk` |
| `npm run test:browser` | Passed: resident navigation/payment submission/complaint creation, two-day laundry clock booking/cancellation and occupancy privacy, manager finance visibility, administrator controls; no uncaught browser errors |
| Staged source review | No private credentials found by the pattern scan; local configuration, unrelated inputs, signing files and build outputs excluded |

Database coverage includes resident/property isolation, forbidden role escalation, administrator MFA, anniversary clamping, check-in/billing idempotency, payment retries/duplicate references/partial settlement/reversal, salary and private-complaint restrictions, laundry conflicts, last-admin protection, recurrence, actual task completion, feedback privacy, pagination/report access, retention authority/holds/ID expiry/account erasure, separate minor guardian consent for admission and leave, and immediate assignment revocation.

The database test runs one local PostgreSQL connection; it does not prove concurrent independent production transactions. Hosted Auth, SMTP, Storage, Cron, Firebase/APNs, device behavior, live backup/restore and store signing remain staging/release checks. See [implementation status](IMPLEMENTATION_STATUS.md) and [deployment](DEPLOYMENT.md). These results are not a claim that the production backend is deployed or the client acceptance test is complete.

Laundry revision: only today and tomorrow in hostel time, with a washer selector and AM/PM clock. Forward migration `202612110008_laundry_two_day_window.sql` enforces the rule server-side and preserves existing reservations. Web and Android builds passed; the updated Android APK was installed successfully on the USB-connected device. Screenshots: [phone](screenshots/resident-laundry-clock.png), [desktop](screenshots/resident-laundry-desktop.png).

Visual revision: replaced the paper/pink direction with the lime/mint theme, bundled Nunito, original 3D hostel/house-buddy artwork, rounded surfaces and floating resident navigation. Static analysis and all 7 Flutter tests passed, including the new stay-summary shortcut assertion. The browser suite passed resident payment/support/laundry flows and manager/admin visibility. A final-build smoke check also passed the stay shortcut and payments screen. Reviewed phone layouts at 320 and 390 px and desktop screenshots. Web release and Android debug builds passed; the redesigned APK was installed successfully over USB. This revision did not change the database, Edge Functions or production deployment; their earlier validation results above were not rerun for cosmetic changes.

Updated visual examples: [home](screenshots/resident-home.png), [login](screenshots/login-desktop.png), [services](screenshots/resident-services.png), [payments](screenshots/resident-payments.png), [profile/stay](screenshots/resident-profile.png), [manager](screenshots/manager-dashboard.png). Client visual approval and full assistive-technology acceptance remain outstanding.

Showcase preview: white/coral palette, Barlow Condensed display and DM Sans body, original architectural hostel art, and My stay / Rent / Requests overview controls. Static analysis and all 7 Flutter tests passed; resident widget coverage now exercises the rent/stay switch. The browser suite passed showcase tabs/arrow navigation and the existing payments, support, laundry and staff journeys. Final responsive checks passed the compact stay action and overview switching at 320/390 px, with refreshed home, profile and sign-in screenshots. Web and Android debug builds passed. Backend logic and deployments were not changed by this iteration.
