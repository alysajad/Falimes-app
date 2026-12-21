# Data inventory for the Play Data safety form

Draft engineering inventory, not a completed Console declaration. Owner: client privacy contact + release engineer. Reconcile against the final release, providers, SDK versions and hosted configuration. Closed/open/production tracks require the form; an internal-only track is exempt. Do not confuse service-provider processing with Google's particular definition of sharing.

| Data handled | Purpose / likely Console categories to confirm | Access and collection choices |
| --- | --- | --- |
| Pre-account application, preferences, notes and waitlist | Contact data, user content and hostel preferences | Admin review, assigned managers after approval, Resend email delivery and short-lived request limits |
| Name, email, account ID, phone, address, DOB | Personal info; account management and functionality | Account/profile and assigned staff access; admissions requirements apply |
| Gender and selected avatar | Other personal info/profile personalization | Gender offers prefer-not-to-say; avatar optional; never infer gender from photos |
| Uploaded identity documents and profile/evidence photos | Photos and other personal info represented in documents | Private storage, explicit upload; resident/admin ID read access; photo ownership controls |
| Guardian/emergency names, contact numbers, consent evidence | Personal info of contacts; safety and admission functionality | Collect only appropriate authorized information; manager access limited by property |
| Rent, deposits, payments, references and proof | Financial info, purchase/payment history as applicable | External UPI/manual bank verification; app does not request UPI PIN/card credentials |
| Complaints/messages, leave, guests, ratings, tasks, laundry | Messages, other user-generated content and app activity as applicable | Scope and visibility differ by record type; management complaints restricted |
| Staff expenses/salary and administrator audit records | Financial/personal info and app activity | Salary/admin records must not leak to managers or residents |
| Fingerprint registration status | Profile/registration metadata | No fingerprint templates, images or device biometric collection in this feature |
| Auth/security logs and backend metadata | User IDs/device or other identifiers/diagnostics depending on actual provider processing | Inspect hosted Auth/log retention and providers; do not declare no collection from application code alone |
| FCM registration/installation identifiers | Device or other IDs; messaging functionality | `ENABLE_PUSH=false` by default; auto-init disabled on Android; verify final SDK behaviour. If enabled, include Firebase disclosure |

Provider worksheet: record provider/legal entity, service/purpose, categories processed, region/transfers, retention, service-provider agreement, subprocessors and whether the Console's sharing exceptions apply. Expected providers include Supabase (Auth/Postgres/private files/functions), SMTP and static hosting; Firebase messaging if enabled. Inventory any analytics/crash SDK introduced later. No ads or paid digital functionality is currently planned; verify artifact/deployment before marking those declarations.

Deletion worksheet: map each category to erasure/pseudonymization, retention basis/period, holds, worker, backup suppression and responsible owner. Database retention settings and public `RETENTION_NOTICE` must agree. Resident erasure is implemented; staff-account erasure/handover is still an operational release gate. A request link does not prove processing completes.

Evidence required: final dependency/merged-manifest inventory, device observation of data flows, hosted settings, support mailbox test, confirmed deletion and provider/legal approval. Never upload raw personal data to a public issue or repo.

Sources: [Google Data safety](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en), [Firebase SDK disclosures](https://firebase.google.com/docs/android/play-data-disclosure), [account deletion](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en).
