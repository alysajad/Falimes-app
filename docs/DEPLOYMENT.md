# Deployment

Apple distribution: follow [APP_STORE_RELEASE.md](APP_STORE_RELEASE.md) and [APPLE_APP_PRIVACY.md](APPLE_APP_PRIVACY.md). The iOS Run Script now requires Node on PATH and blocks release/profile/archive builds without approved production configuration. Android preview packaging still retains all demo roles.

All-role in-app deletion requires migration `202612210012_all_role_account_deletion.sql`; deploy it before shipping the updated staff Settings flow. Validate self-request ownership, administrator handover, Auth/job retries and avatar Storage removal in staging. No remote migration was applied during the local Apple-readiness pass.

## Hosted pilot

On 21/12/2026 the operator installed the combined SQL on project `ckwhrmoacrpultteqpvv`. All 33 application tables had row-level security enabled. After verifying the schema and recording versions 001–014 in the CLI history, a dry run reported no pending migrations. Use incremental migrations for this project. Never run the first-install bundle again on it.

The hosted project uses invitation-only Auth, email confirmation, TOTP and the mobile callback `com.falimees.app://login-callback`. The staff invitation target uses that callback until the HTTPS portal is available. Both Edge Functions are deployed. Cron runs database operations every 15 minutes and calls the protected worker every five minutes using Vault.

Run `npm run test:backend` with the public project config to check Auth settings, the catalogue, application date validation and worker access. Check real delivery separately. When either Resend setting is missing the worker skips admissions processing, including expiry, so it cannot exhaust email retries. Keep listings closed and avoid referrals until the sender domain is verified, both secrets are set and delivery has been tested. Configure SMTP for staff and recovery before expanding beyond the pilot.

## Calendar rules

Apply migration `202612210014_calendar_rules.sql` after the admissions migration and redeploy `api` and `jobs` for the updated emails. New clients send a confirmed arrival date with bed approvals. Earlier clients can approve only if the requested date is still within the reservation window.

All roles use IST (Asia/Kolkata) and display dates as DD/MM/YYYY. API payloads use ISO calendar dates and timestamps with an explicit timezone. The server rechecks cutoffs on submission. Check the following cases when testing a release.

- [Admissions](ADMISSIONS.md) and bed requests start tomorrow. Check-in requires an unexpired reservation and a verified birth date at least 16 years ago.
- Leave, guest departure and scheduled tasks require future times. Leave return follows departure. Completion uses the task creation minute through now, with missed recurring work allowed from its scheduled minute.
- Laundry allows future slots today and tomorrow. Residents can cancel more than one hour ahead. Staff can change slots until they start.
- Payments, expenses, salaries and opening balances allow historical dates through today. A payout cannot precede its expense. New charge due dates and hold expiries start today.
- Reports and exports accept ordered dates from 01/01/2020 through today, at most 730 days apart.

## Install the database

Use a dedicated Supabase project. The migrations create Falimees tables and restrict public function access. Review before applying them to a populated unrelated database.

With project-owner access on your machine:

```bash
npx supabase login
npx supabase link --project-ref ckwhrmoacrpultteqpvv
npx supabase db push --dry-run
npx supabase db push
```

Alternatively run `node scripts/build_sql_bundle.mjs`, then execute `supabase/setup.sql` once in the project's SQL editor. This generated bundle is for a fresh install. Do not mix manual installation and CLI tracking without marking applied versions using `supabase migration repair`. Do not rerun initial CREATE TABLE migrations over production data.

The platform migration creates private bucket `private-media` and a 15-minute database Cron job. Confirm Cron is enabled. Database jobs produce rent, laundry slots, recurring tasks and reminders. The separate worker sends push and removes expired Storage files.

## Auth and the first administrator

1. Disable public signup. Enable email/password, email confirmation and TOTP MFA. `supabase/config.toml` configures local development; mirror its auth settings in the hosted dashboard.
2. Configure client-owned SMTP and test invitation/recovery delivery. The default development mailer is not a launch mail service.
3. Set Auth site URL to the final HTTPS portal; allow exact production redirects and `com.falimees.app://login-callback`. Localhost is for development only.
4. Invite the first administrator in Supabase Auth. Replace the email placeholder in `supabase/admin/bootstrap_admin.sql` and run it in the SQL editor. It provisions membership, not a password or email-confirmation bypass.
5. Accept the invitation, choose a password of at least 12 characters, enroll an authenticator. Administrator business APIs require AAL2. Keep a client-owned MFA recovery procedure.
6. Create properties, UPI destinations and beds; invite and assign managers, then follow the [admissions rollout](ADMISSIONS.md) before publishing listings.

## Edge Functions and scheduling

```bash
npx supabase functions deploy api
npx supabase functions deploy jobs
```

`verify_jwt = false` is intentional. `api` validates bearer tokens and roles for all protected requests. `jobs` checks a high-entropy worker secret. The sole public Edge action is `api` with `action=apply`. It rate limits submissions and returns only the receipt and status. Public Auth signup stays disabled.

Set function secrets in the dashboard or an ignored file passed to `supabase secrets set --env-file`:

| Secret | Value |
| --- | --- |
| `APP_URL` | Mobile callback for app invitations or the exact HTTPS staff portal URL |
| `ADMISSIONS_FROM` | Verified Resend sender for application mail |
| `RESEND_API_KEY` | Server-only Resend delivery key |
| `ALLOWED_ORIGINS` | Comma-separated allowed portal origins, no trailing slash |
| `WORKER_SECRET` | Random high-entropy scheduler credential |
| `FCM_SERVICE_ACCOUNT` | Optional Firebase messaging service-account JSON |

Supabase supplies server-side URL/anon/service-role variables. Never copy the service-role key into Flutter. Keep worker/FCM secrets out of Git and logs.

Schedule `jobs` every five minutes using Cron, `pg_net` and Vault with `supabase/admin/schedule_worker.sql`. Save the URL and worker secret in Vault first. Run once and inspect results. Retention/deletion cleanup works even when FCM is absent.

## Web

```bash
flutter build web --release -t lib/main_staff.dart --dart-define-from-file=config/local.json
```

Publish `build/web` on the client's HTTPS static host. Entry points affect presentation only; database roles decide access. Configure SPA fallback and cache invalidation for bootstrap/index files. Default hash routes include `/#/privacy`, `/#/support`, and `/#/delete-account`.

Supply `SUPPORT_EMAIL` and `LEGAL_ENTITY` in the build configuration before launch. The client must approve the final legal notice, contact details and retention schedule.

## Android and iOS

Current bundle/application identifier: `com.falimees.falimees`; callback scheme: `com.falimees.app`. Register the chosen identifiers in the client's store and Firebase projects.

For optional push, use FlutterFire platform configuration or matching public Dart defines `FCM_API_KEY`, `FCM_APP_ID`, `FCM_SENDER_ID`, `FCM_PROJECT_ID`, `FCM_IOS_BUNDLE_ID`. Keep separate ignored configurations for Android and iOS. On iOS enable Push Notifications in Xcode and upload the client's APNs key to Firebase. Background modes are declared in Info.plist. Test permission denial, registration, token changes, logout and background opening on physical devices. The inbox works without push.

Android release builds require client signing. Create ignored `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, `keyPassword`; keep the keystore outside Git. Run `flutter build appbundle --release`. iOS provisioning/archive requires macOS/Xcode. A debug APK is not a store-ready release.

## Pilot gate

Test separate accounts for all roles and a second property; minor admission/leave; ID privacy; concurrent reservations/payment approvals; callbacks/SMTP; hosted private Storage; worker retries; backup restoration; and PRD acceptance cases. Confirm UPI recipients, legal/support details, retention, backup operator and release signing. Local tests do not replace hosted-service and device acceptance.

References: [Supabase authorization](https://supabase.com/docs/guides/functions/auth), [Supabase account deletion](https://supabase.com/docs/reference/javascript/auth-admin-deleteuser), [Firebase Flutter messaging](https://firebase.google.com/docs/cloud-messaging/flutter/get-started).


### Profile appearance update

The expanded nine-avatar picker also requires `202612120010_more_profile_avatars.sql`, which extends both the profile constraint and the command's approved avatar IDs. Apply it after the appearance migration before enabling the new choices for live users.

Apply `supabase/migrations/202612120009_profile_appearance.sql` and redeploy the `api` Edge Function before using live profile-photo uploads or the new profile editor. This change adds gender, avatar selection, private photo references and split emergency-contact fields. It validates international phone format on the server as well as the client, normalizes formatting, and preserves the verified-birth-date and guardian-review rules. Format checks do not confirm phone ownership or whether a number is allocated.

Profile photos use the existing `private-media` bucket (150 KB cap), own-user upload authorization, and existing authorized media reads. Replaced photos are immediately unreadable and queued in `deletion_manifest` for the existing privacy worker. Abandoned photos expire after one day. Confirm the privacy worker runs and exercise Auth/Storage upload/read/replacement on staging. The migration is additive; old combined emergency contacts remain readable, and the editor asks for an explicit country code instead of guessing one.

## Play release preparation (21 December 2026)

Use [the release tracker](PLAY_RELEASE.md), [data inventory](DATA_SAFETY.md) and [review-access packet](PLAY_REVIEW_PACKET.md). Release Android builds now require explicit production configuration, disabled demo access and recorded legal approval, as well as signing. Run `npm run release:preflight -- config/release.local.json` before building. Do not reuse the development `config/local.json` as a release config.

Migration `202612210011_release_media_quota.sql` keeps bytes charged while files await confirmed deletion, including expired reservations; deploy it before release. The restore suppression script now also clears gender, photo/avatar references and split emergency contacts, and fixes its ambiguous request variable. Test only in an isolated recovery project with public access/email/push disabled.

The shared legal content is `assets/legal/public_pages.json`. Set the approved operator details, processor disclosure, retention and deletion timetable in an ignored release config, then run `npm run build:public -- config/release.local.json`. Host its root landing page, fonts, artwork and three plain HTML directories at the configured URLs. Supply `GOOGLE_PLAY_URL` and `APP_STORE_URL` when listings are live. The generator refuses missing values/unapproved copy; no pages have been published automatically. Set `ENABLE_PUSH=false` for inbox-only builds or supply the Firebase defines and verify delivery before opting in. Development browser previews now require `--dart-define=ENABLE_DEMO=true` when built in release mode.

### Client demo APKs

For a shareable optimized demo, see [client testing](CLIENT_TESTING.md) and run `bash scripts/build_client_preview.sh`. The explicit `APP_ENV=preview` path uses the separate `.preview` application ID, retains all three demo roles and development signing, and refuses backend configuration and App Bundles. Production application signing and release requirements remain unchanged.
