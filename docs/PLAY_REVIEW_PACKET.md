# Play Console App access packet — complete privately before submission

App: Falimees, `com.falimees.falimees`. Country availability: India. All three roles are in one app. Browse and apply without login. Choose Sign in for existing approved accounts. Public submissions never create accounts directly. App access must remain available to reviewers regardless of their location. Do not add India IP restrictions to authentication.

**Incomplete until independently rehearsed on the exact uploaded production AAB.** Do not put passwords, MFA enrollment material or recovery codes in Git. Enter credentials privately in Play Console. Never use a production administrator with access to real resident records.

## Required access entries

| Role | Synthetic fixture setup | Reviewer walkthrough |
| --- | --- | --- |
| Resident | Active stay/room, sample outstanding charge, payment history, two-day laundry availability, sample request | Sign in → Home → Payments (submit synthetic reference) → Services (laundry/support/leave/rules) → Me (profile/avatar, documents, deletion request) |
| Manager | Assigned synthetic property, residents, tasks, payment awaiting review | Sign in → overview → residents/stays → operations → payment review; verify property scope |
| Admin | Synthetic administration data and working MFA access arrangement | Sign in → complete MFA → approvals/payment decision → properties/people → finance/reporting → settings |

For each role record privately: account identifier, reusable credential/access mechanism, exact English steps, successful independent test timestamp, release version, expected sample state, support owner and fixture reset procedure. No human OTP relay, expiring invitation or first-login password setup may block review. Admin MFA must not be disabled globally and no shared bypass/backdoor may be introduced. The synthetic review arrangement must use genuine supported workflows, not concealed review-only behaviour. Current offline demo is not evidence that hosted or privileged workflows can be reviewed.

If the existing production data model cannot safely isolate synthetic Admin access, resolve that architecture and review-access mechanism before submission. This implementation does not invent a safe hosted review tenant or provision privileged credentials.

## Payments and deletion notes

Payments are for physical hostel accommodation/services, manually verified by authorized staff. Explain that no real payment is necessary to exercise the synthetic review flow and that submission does not mark a charge as paid.

Give the public privacy and deletion URLs. Demonstrate receiving a synthetic outside-app deletion request and completing erasure on the review backend. Resident in-app requests are under Me; staff use the public request route and operator handover process. Do not submit until staff processing has been verified too.

## Pre-submission rehearsal

Fresh install via Play → use supplied credentials only → follow every step → verify no email/OTP/operator contact required → exercise restricted screens → sign out → switch roles → test from an unrelated network → verify real data cannot be reached. Record only non-sensitive evidence. Update access instructions whenever login, MFA or routes change.

Reference: [Google's app access requirements](https://support.google.com/googleplay/android-developer/answer/15748846?hl=en).
