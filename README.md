# Falimees

Flutter resident app and responsive staff portal backed by Supabase Postgres, Auth, private Storage and Edge Functions. Firebase is used only for optional mobile push. The revised UI uses lime/mint backgrounds, rounded Nunito typography, forest feature cards and original 3D hostel artwork. See [the design notes](docs/DESIGN.md).

**Backend integration** — The hosted pilot has Supabase database migrations through 014, a private media bucket, the API and the scheduled worker. Use `npm run test:backend` for a public connectivity check with the ignored local config. Confirm admissions email delivery and complete the [deployment checks](docs/DEPLOYMENT.md) before accepting real applications.

## Run

Requires Flutter 3.47.7 / Dart 3.13.5 or a compatible newer release.

```bash
flutter pub get
flutter run -d chrome --web-port 8080
```

The resident app opens on Kochi hostel search. Choose **Sign in** to access a Resident, Manager or Administrator demo. Staff builds use `lib/main_staff.dart` and open directly on sign-in. Follow the [admissions guide](docs/ADMISSIONS.md) to configure the download site, publish properties and run the queue. Demo data stays in memory and resets on reload. It never sends invitations, payments or production requests. `/?demo=resident`, `/?demo=manager`, and `/?demo=admin` also open the demo.

To connect a provisioned Supabase project:

```bash
test -f config/local.json || cp config/example.json config/local.json
# Fill in the project URL and public publishable key.
flutter run -d chrome --web-port 8080 --dart-define-from-file=config/local.json --dart-define=ENABLE_DEMO=false
```

`SUPABASE_ANON_KEY` accepts the Supabase public publishable key despite its historical name. Never put a service-role/secret key in Flutter, a public build or Git. The supplied client configuration is saved only in ignored `config/local.json` on the development machine.

## Included workflows

- Public hostel search and applications, administrator-approved invitations, waiting-list holds and automatic bed requests.
- Assigned-property manager and administrator accounts; administrator TOTP MFA enforced in the database.
- Admission, guardian confirmation, private ID verification, reservations, check-in, moves, transfers and checkout.
- Anniversary rent, partial UPI evidence, manager review, administrator bank verification, reversals, deposit deductions/refunds, expenses, salaries and disbursements. The app records external payments; it does not move money.
- Complaints and private escalation, recurring cleaning/waste tasks, maintenance, guests, leave, laundry, fingerprint status, notices and feedback.
- Property comparisons, monthly operational counts, manager activity, CSV export and audit events.
- Private image normalization, quotas, retention holds, ID expiry, account erasure, deletion manifests, in-app notifications and optional mobile push.

Requirements and permissions: [PRD.md](PRD.md), [architecture.md](architecture.md), [flow.md](flow.md). Validation boundaries: [implementation status](docs/IMPLEMENTATION_STATUS.md).

## Verify and build

```bash
flutter analyze
flutter test
npm ci
npm run test:db
npx -y deno check --config supabase/functions/deno.json supabase/functions/api/index.ts supabase/functions/jobs/index.ts
flutter build web --release --dart-define-from-file=config/local.json --dart-define=ENABLE_DEMO=false
flutter build apk --debug --dart-define-from-file=config/local.json --dart-define=ENABLE_DEMO=false
```

The database suite uses real PostgreSQL via PGlite with mocked Auth claims. It tests RLS and transactional business rules, not hosted Auth, Storage, Cron, SMTP or FCM.

For browser checks, install Chromium with `npx playwright install chromium`, then run `npm run test:browser`. The test starts its own local preview server on port 8091; set `FALIMEES_PREVIEW_URL` to test an already running preview. Set `PLAYWRIGHT_CHROMIUM_EXECUTABLE` to reuse a compatible installed Chromium. Screenshots go to ignored `artifacts/screenshots/`.

Follow [deployment](docs/DEPLOYMENT.md) and [operations](docs/OPERATIONS.md) before onboarding real residents. `lib/` contains Flutter; `supabase/migrations/` backend rules; `supabase/functions/` privileged integrations; `scripts/` verification/operations; `test/` Flutter tests. iOS signing and device testing require macOS/Xcode.

## Preview

[Resident home](docs/screenshots/resident-home.png) · [Administrator dashboard](docs/screenshots/admin-dashboard.png) · [Laundry clock](docs/screenshots/resident-laundry-clock.png) · [Verification record](docs/VALIDATION.md)

## Google Play release

See [release gates and test matrix](docs/PLAY_RELEASE.md), [Data safety inventory](docs/DATA_SAFETY.md), [reviewer access packet](docs/PLAY_REVIEW_PACKET.md) and [verification results](docs/VALIDATION.md). Production configuration starts from `config/release.example.json`; public legal pages and signing remain client-owned launch requirements. Run `npm run release:preflight -- config/release.local.json` before building the store bundle.
