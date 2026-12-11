# Verification record

Local verification on 11 December 2026, Flutter 3.47.7 / Dart 3.13.5, Linux, Node 22.22.1. The client Supabase project was not modified.

| Check | Result |
| --- | --- |
| `flutter analyze` | Passed, no issues |
| `flutter test` | 5 tests passed: exact paise parsing, CSV formula escaping, resident navigation, manager dashboard, narrow sign-in |
| `npm run test:db` | 41 PostgreSQL checks passed using PGlite and mocked Auth claims |
| Deno check for `api` and `jobs` | Passed |
| `flutter build web --release --no-wasm-dry-run --dart-define-from-file=config/local.json` | Passed |
| `flutter build apk --debug --dart-define-from-file=config/local.json` | Passed; local artifact `build/app/outputs/flutter-apk/app-debug.apk` |
| `npm run test:browser` | Passed: resident navigation/payment submission/complaint creation, manager finance visibility, administrator controls; no uncaught browser errors |
| Staged source review | No private credentials found by the pattern scan; local configuration, unrelated inputs, signing files and build outputs excluded |

Database coverage includes resident/property isolation, forbidden role escalation, administrator MFA, anniversary clamping, check-in/billing idempotency, payment retries/duplicate references/partial settlement/reversal, salary and private-complaint restrictions, laundry conflicts, last-admin protection, recurrence, actual task completion, feedback privacy, pagination/report access, retention authority/holds/ID expiry/account erasure, separate minor guardian consent for admission and leave, and immediate assignment revocation.

The database test runs one local PostgreSQL connection; it does not prove concurrent independent production transactions. Hosted Auth, SMTP, Storage, Cron, Firebase/APNs, device behavior, live backup/restore and store signing remain staging/release checks. See [implementation status](IMPLEMENTATION_STATUS.md) and [deployment](DEPLOYMENT.md). These results are not a claim that the production backend is deployed or the client acceptance test is complete.
