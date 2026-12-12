# Service illustrations — 12 December 2026

Created using the built-in OpenAI image-generation tool, with transparent backgrounds. Original output files remain in the generator's storage; the app uses the copies below. No existing artwork was overwritten or used as an edit target.

## Saved files and subjects

Each file is in `assets/illustrations/services/` and is bundled by `pubspec.yaml`.

| ID / file | Exact subject prompt |
| --- | --- |
| `laundry.png` | A neat stack of three folded cotton garments: a cream t-shirt on top, a sage-green sweatshirt in the middle, and pale oatmeal trousers below. Clearly folded clothes, subtle fabric seams. |
| `ticket.png` | A single elegant sage-green customer-support headset with cream ear cushions and a small boom microphone, upright three-quarter view. |
| `leave.png` | A compact sage-green overnight travel bag with cream handles, neatly closed, a small blank luggage tag. No arrows. |
| `rating.png` | A minimal cream refillable cleaning spray bottle with sage-green trigger next to a neatly folded sage microfiber cloth. |
| `guest.png` | Two simple overlapping guest access passes, one cream and one sage green, each with a small abstract embossed person silhouette, no writing or numbers. |
| `content.png` | An open cream handbook with a sage-green cover and a slim green ribbon bookmark, blank pages, no writing. |
| `fingerprint.png` | A small rounded cream access-reader device with a sage-green scanning pad carrying a subtle embossed fingerprint pattern, no writing. |
| `transfer.png` | A small cream moving carton with open flaps and a folded sage-green blanket inside, a simple green home key leaning against it. |
| `due.png` | A compact sage-green leather wallet with cream edging and a small rounded clasp, one cream payment card peeking slightly out of its top slot. No money symbols, no writing. |
| `requests.png` | A compact sage-green clipboard with one cream sheet and a rounded cream clip at the top. On the sheet are three subtle embossed sage horizontal lines with small round check markers, no writing or letters. An upright clipboard, clear silhouette readable as a request list at small icon size. |

## Exact shared prompt

For each image, replace `{id}` with the filename stem and `{subject}` with its table entry:

> Use case: stylized-concept. Create one standalone object illustration for the Falimees hostel app service '{id}'. Subject: {subject} Style: refined minimalist 3D editorial product illustration, soft matte materials, gently rounded realistic proportions, restrained detail, warm white and desaturated sage green only. Camera: three-quarter product view, slightly from above, centered with generous empty margins; object occupies about 70% of a square canvas. Soft studio daylight, subtle natural contact shadow only. Truly transparent background. No circular backing, no pedestal, no tile, no frame, no floating decorations, no text, no letters, no logos, no watermarks, no bright lime. It must read clearly as a useful real object, not a flat icon or a glyph. Cohesive premium calm visual style.

Generation argument: `transparent_background: true`. Each subject used its own generation call. The interrupted handbook, access-reader and moving-box calls were retried after checking the saved files.

The illustrations are decorative. The gallery exposes service names, selected state, navigation controls and the Open action separately to assistive technology.

Home's Due summary uses `due.png`, generated with the same exact shared prompt above through the built-in tool. Requests uses the matching `requests.png` clipboard, distinct from the Support headset. Both use the shared thumbnail contrast treatment, at full opacity on the white property card, with a small chevron beside each label. The wallet's original output is `exec-5483c0f0-ac46-4a17-be28-69b0f165cad4.png`; the clipboard's is `exec-17f21035-c0a1-4a49-83fe-2fae8c5b8edb.png`, in the generator's storage.
