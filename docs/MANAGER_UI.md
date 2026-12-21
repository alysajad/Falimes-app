# Manager workspace

The manager portal shares the resident app’s Nunito typography, forest-green text, white surfaces, soft green accents, bundled 3D service artwork, and floating navigation. Dashboard summaries are actionable; supporting information is disclosed inside records.

## Navigation

On phones, **Today**, **Residents**, **Tasks**, and **More** provide the main destinations. More contains Finance, Bookings, Properties, Reports, and Settings. Task detail pages have a Back to tasks control; secondary account pages have Back to more. The desktop sidebar retains direct access to all eight existing destinations. Assigned-property selection remains available across screens.

## Screens

- **Today:** selected property, occupied and available beds, payment reviews, open support requests, arrivals, unfinished house tasks, and recent payment submissions. Counts reflect the existing server snapshot; they are not new analytics.
- **Residents:** searchable compact rows with identity status. Resident contact information is available in Record details. Refer sends walk-ins for administrator approval. More → Applications shows approved contacts, activation and a shortcut to Bookings.
- **Tasks:** grouped House care, Resident requests, and Community links. All ten manager operation types remain available, including laundry and fingerprint registration.
- **Finance:** horizontal category tabs and searchable rows. Payment reference and amount remain visible when opening a payment; other facts expand under Record details. Manager recommendations and administrator verification remain separate workflows.
- **Bookings and properties:** the existing allocation and room controls use the compact page shell and list treatment.
- **Reports:** rent collected and outstanding amounts appear first. Financial breakdown, occupancy/operations, and monthly activity expand independently. Date ranges and CSV export remain available.
- **Settings:** manager identity, notifications, assigned properties, and standalone sign-out.

## Accessibility and permissions

Navigation respects reduced motion and Android safe-area insets. Rows remain tappable across their width, with visible chevrons and text labels. Large text wraps rather than truncating operational names. A 320px / 1.4× text widget check covers dashboard, tasks, record actions, and finance navigation.

This is a presentation change. Existing database access policies, server authorization, manager scopes, and command handlers remain in place. Managers still cannot verify payments, access salaries, change roles, or open resident identity files. The administrator workspace retains its controls.

## Verification

`npm run test:manager` uses the web preview at port 8080 (or `FALIMEES_PREVIEW_URL`) and checks 320px, 390px, and 1440px navigation, resident record details, task completion form access, finance restrictions, report disclosures, and settings. Screenshots are saved under `artifacts/screenshots/manager-*`.

Validated with `flutter analyze`, all 20 Flutter tests, the resident/admin browser regression suite, and manager browser checks at all three widths. Android debug and web release builds passed. The debug APK was installed on the connected Android device for review. Browser checks use demo data; no live backend or role policy changes were deployed.
