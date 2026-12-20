# Google Play submission checklist

Checked against Google Play policy on 3 November 2026. Policies change —
re-read the linked pages before each submission.

## Must fix before submitting

### 1. Selling courses inside the app (Payments policy) — **highest risk**

Courses are digital content, so the app sells them through **Google Play
Billing**. In India, BillDesk may be offered **beside** Google Play on Google's
own choice screen ("user choice billing"); there is no BillDesk-only option.
The code is in place for both. Nothing can be sold until these are done, in
this order:

**Google Play**

1. Play Console → Payments profile set up, then **Monetize → Products**: one
   one-time product per course, at the same price as the website.
2. Run the migrations `20261128000100_play_billing.sql` and
   `20261210000100_billdesk_alternative_billing.sql`.
3. Link each course to its product:
   `update public.courses set play_product_id = 'course_physics_12' where id = '…';`
4. Google Cloud: enable **Google Play Android Developer API**, create a service
   account and JSON key. Play Console → Users and permissions → invite it with
   *View financial data* and *Manage orders and subscriptions*.
5. `supabase secrets set PLAY_PACKAGE_NAME=in.akhandbharatacademy.app PLAY_SA_EMAIL=… PLAY_SA_PRIVATE_KEY=…`
   (comma-separate packages if the study app uses it too), then
   `supabase functions deploy play-billing --no-verify-jwt`.
6. Call `play-billing` with `{"action":"sync_refunds"}` daily (service-role key).
7. Test with a licence tester on the internal testing track.

**BillDesk (after Google confirms enrolment)**

1. Play Console → Play apps settings → Monetization settings → **Alternative
   billing**: accept the terms, opt this app in, upload the payment logos.
   Google also asks for PCI DSS compliance and a way to report fraud.
2. Check the URLs and fields in `supabase/functions/billdesk/index.ts` against
   BillDesk's integration kit; they have not been tested with BillDesk yet.
3. Set the `BILLDESK_*` secrets listed at the top of that file and deploy
   `billdesk --no-verify-jwt`. Start with `BILLDESK_ENV=uat`.
4. Call `billdesk` with `{"action":"report_pending"}` hourly (service-role
   key): Google requires every sale to be reported within 24 hours.
5. Build with `--dart-define=BILLDESK=true`. Without it the app sells through
   Google Play only.
6. Refunds: refund in BillDesk's dashboard, then call `billdesk` with
   `{"action":"refund","order_id":"…"}`.

- [Understanding Google Play's Payments policy](https://support.google.com/googleplay/android-developer/answer/10281818)
- [User choice billing in India](https://support.google.com/googleplay/android-developer/answer/13306652)

### 2. Target API level — done in code

New apps and updates must target **Android 16 (API 36)** from 31 August 2026.
`android/app/build.gradle.kts` now sets `compileSdk = 36` and
`targetSdk = 36`. Test on an Android 16 device or emulator before upload:
Android 16 always draws apps edge to edge.

- [Target API level requirements](https://developer.android.com/google/play/requirements/target-sdk)

## Store listing text (build 7)

Rejected three times under Misleading Claims. The first two times for
mentioning Bihar Board / BSEB without an official source link; the third
time because that link (biharboardonline.bihar.gov.in) does not load for
Google's reviewers. Fix in build 7: **the app and the listing no longer
mention any board, exam body or government at all** — the app is simply for
Class 12 students. With no government information there is nothing to source.
Keep it that way: do not add "Bihar Board", "BSEB", official exam dates or
.gov links to the app, the listing, screenshots or graphics.

**App name (max 30):**

```
AB Academy: Class 12 Science
```

**Short description (max 80):**

```
Class 12 Physics, Chemistry & Maths crash course in Hindi and Hinglish.
```

**Full description:**

```
Class 12 Physics, Chemistry and Maths — planned chapter by chapter. AB Academy is a crash course for Class 12 science students, taught by Ajit Sir in Hindi or Hinglish — you choose the language you understand best.

WHAT YOU GET
• Recorded lecture for every chapter — watch at your own pace, as many times as you need
• Classes start 25 December — a 35-day plan, chapter by chapter
• Premium notes for every chapter
• The most important questions — what is asked most in the exam
• A subject summary for the last revision
• Live doubt classes with Ajit Sir
• A free demo course to try the classroom before you start

COURSES
• Class 12 Physics Crash Course — 14 chapters
• Class 12 Physical Chemistry Crash Course — 3 chapters
• Class 12 Maths Crash Course — 13 chapters

BUILT FOR CLASS 12 STUDENTS
• Taught in Hindi and Hinglish
• Simple, clean app that works well on everyday phones
• Sign in with your Google account — your courses appear automatically

HELP WHEN YOU NEED IT
Raise a support ticket from the app and our team replies inside the app. You can also write to support@abacademy.in.

YOUR PRIVACY
We collect only what is needed to run your account and classes. We never sell your data and the app shows no ads. You can delete your account and data from the app at any time (More → Data & Account Deletion).

Website: https://abacademy.in
Privacy policy: https://abacademy.in/privacy
```

### Resubmission checklist (build 9)

Files are in `apps/mobile/store/`.

1. **Backend — done 13 Nov 2026:** the Free Demo Course thumbnail and the
   "Start learning free" home slide now use `launch/feature-notes.jpg`
   instead of `launch/demo-yt.jpg`, which showed the IIT Madras emblem.
2. **App bundle:** upload `apps/mobile/build/app/outputs/bundle/release/app-release.aab`
   (version 1.0.0, build 9) to the production track, replacing earlier builds.
3. **Store listing:** app icon `play-icon-512.png`; feature graphic
   `feature-graphic-1024x500.png`; delete every old screenshot and upload
   `screenshots/*.png`.
4. **Text:** name, short and full description from the section above.
5. **App content:** if asked whether the app is a government app, answer no.
6. **Publishing overview → Send changes for review**, then confirm nothing is
   left under "Not yet submitted".

## Done in this release

| Requirement | Where |
|---|---|
| In-app account deletion | App → More → Account → **Delete account or data** |
| Web account deletion (no reinstall needed) | `https://<your-domain>/data-deletion` — sign in and request, or email |
| Deletion actually deletes (not deactivate) | `process_deletion_request()` removes the sign-in and personal data; super admin completes within 3 days at Admin → **Deletion requests** |
| Privacy policy, in app and on the web | `/privacy`, App → More → Privacy Policy |
| Terms, refund policy | `/terms`, `/refund`, also in App → More |
| Screenshots of paid content blocked | `FLAG_SECURE` on lecture and notes screens |
| No backup of app data | `allowBackup="false"` + data extraction rules |
| Minimal permissions | Build 8: `INTERNET`, `ACCESS_NETWORK_STATE`, `POST_NOTIFICATIONS`, `VIBRATE`, `WAKE_LOCK`, Firebase `RECEIVE`, plus `USE_BIOMETRIC`/`USE_FINGERPRINT` from `androidx.biometric` (normal permissions, no declaration). Razorpay SDK removed from the app (it added NFC and phone-state). Next build adds `com.android.vending.BILLING` for Google Play Billing. |
| Report objectionable posts (UGC policy) | Lecture → Discussion → **Report** under every post by someone else; opens a support ticket staff review |
| No fake ratings | Course star ratings are hidden in the app until they come from real reviews |

## Play Console forms

**Privacy policy URL:** `https://<your-domain>/privacy`

**Account deletion URL (Data safety → Data deletion):** `https://<your-domain>/data-deletion`

**Data safety** — data collected (none sold, none used for ads; all encrypted
in transit; users can request deletion):

| Data type | Collected | Why |
|---|---|---|
| Name, email address | Yes (Google sign-in) | Account management |
| Phone number | Yes (OTP sign-in) | Account management |
| Photos (profile photo from Google) | Yes | Account management |
| Purchase history | Yes | App functionality |
| Other user-generated content (doubts, comments, tickets) | Yes | App functionality |
| App interactions (lectures and notes opened) | Yes | App functionality |
| Device or other IDs (push token) | Yes | App functionality (notifications) |
| Financial info (card / UPI) | **No** — Google Play takes the payment. Review this answer before turning BillDesk on: its page opens inside the app |

Shared with: none for advertising. Service providers (Supabase,
Google/Firebase, YouTube) process data on our behalf, which Play does not
count as "sharing".

**Target audience and content:** students of Class 11–12 are mostly 15–17.
Choose age groups **16–17** and **18+** (add 13–15 only if younger students
will use it). Because minors are included, the app must not show ads or use
analytics SDKs that profile users — it does neither today. If you ever pick an
age group under 13, the stricter Families policy applies.

**Content rating:** fill the IARC questionnaire — education, user-generated
content: **yes** (doubts and comments under lectures).

**User-generated content policy:** students post doubts and comments, so the
app needs (a) terms that forbid objectionable content — in `/terms`; (b) a way
for users to report content or users — today that is Help & support; a
**"Report" action on each comment** is recommended; (c) moderation — staff
review doubts in Admin → Doubts and can remove posts.

**App access for review (required — the app needs a login):** Play Console →
App content → App access → "All or some functionality is restricted" → add
instructions: *On the login screen tap "Sign in with email" and use:* the
`DEMO_EMAIL` / `DEMO_PASSWORD` from `.envv2` (verified working 16 Nov 2026).
The account is enrolled in the Free Demo Course, so lectures and notes open.

**Store listing:** app name, short and full description, 512 px icon, feature
graphic 1024×500, at least 2 phone screenshots. The banners in
`apps/web/public/images/brand/` can be cropped for the feature graphic. Do not
claim results ("100% marks") you cannot back up.

**Signing:** enrol in Play App Signing, then add the **app signing key SHA-1**
from Play Console to the Google Cloud OAuth Android client, or Google sign-in
fails for Play-installed copies.
