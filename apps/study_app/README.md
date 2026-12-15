# Study App (placeholder name)

A small Android app for recorded courses with one-time purchases through
**Google Play Billing**. Students create an account with their email, try free preview
lessons, buy a course once and watch every lesson. It uses the same Supabase
backend as AB Academy, but sells only courses that have a Play product id.
Sign-in is email and password only.

```
lib/
  config.dart            build-time config (app_config.json)
  data/api.dart          Supabase queries, purchase check, deletion request
  data/auth.dart         email sign-up, sign-in, confirm and reset codes
  data/billing.dart      Play Billing: buy, pending, verify, restore
  screens/               sign-in, courses, course, player, account + delete
android/app_identity.properties   app name + package (fill in first)
supabase/functions/play-billing   server-side purchase check + refunds
supabase/migrations/20261128000100_play_billing.sql
```

## 1. Fill in the identity (before anything is uploaded)

`android/app_identity.properties`: `applicationId` (e.g. `in.clientdomain.app`)
and `appName`. **The package can never change after the first upload.** A
release build refuses to run while either is a placeholder.

Copy `app_config.example.json` to `app_config.json` and fill it in. Set
`APP_NAME` to the same name.

## 2. Signing key: a new one, only for this app

```bash
keytool -genkey -v -keystore ~/study-upload.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias upload
```

`android/key.properties` (gitignored):

```
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=/Users/you/study-upload.jks
```

Never reuse AB Academy's upload key. A shared key links the two developer
accounts in Google's eyes.

## 3. Backend

1. Run `supabase/migrations/20261128000100_play_billing.sql` (SQL Editor).
2. Deploy the function and set its secrets:
   ```bash
   supabase functions deploy play-billing --no-verify-jwt
   supabase secrets set PLAY_PACKAGE_NAME=in.clientdomain.app \
     PLAY_SA_EMAIL=play-billing@PROJECT.iam.gserviceaccount.com \
     PLAY_SA_PRIVATE_KEY="$(jq -r .private_key key.json)"
   ```
3. Service account: in Google Cloud, enable **Google Play Android Developer
   API**, create a service account and a JSON key. In Play Console → **Users
   and permissions** → invite its email → give access to this app with
   *View financial data* and *Manage orders and subscriptions*.
4. Refunds: call `{"action":"sync_refunds"}` daily with the service-role key
   (pg_cron + pg_net, or any scheduler). It revokes refunded courses.

## 4. Email sign-in

Students create an account in the app with name, email and password, confirm
it with a 6-digit code from the email, and reset a forgotten password the
same way. In Supabase → **Authentication**:

1. **Sign In / Providers → Email**: enabled, with *Confirm email* on.
2. **Emails → Templates**: the app needs the code, so add `{{ .Token }}` to
   **Confirm signup** and **Reset password**, e.g.
   `Your code is <b>{{ .Token }}</b>`. The existing links keep working, so
   AB Academy is not affected.
3. **Emails → SMTP Settings**: set up a real sender (the client's domain).
   Supabase's built-in sender is limited to a few emails an hour and only
   meant for testing.

## 5. Products in Play Console

Play only lets you create products after a build containing Play Billing
has been uploaded to a testing track. So:

1. `flutter build appbundle --release --dart-define-from-file=app_config.json`
2. Upload `build/app/outputs/bundle/release/app-release.aab` to **Internal
   testing**.
3. **Monetize → Products → In-app products** → create one product per course
   (e.g. `course_physics_12`), set the price, **Activate**.
4. Link it to the course:
   ```sql
   update public.courses set play_product_id = 'course_physics_12' where id = '…';
   ```
5. Add testers under **Settings → License testing** so they can buy without
   being charged.

Test: buy, cancel, a slow test card (pending), restore after reinstalling,
and a refund from Play Console → Order management, then `sync_refunds`.

## 6. Play Console: policy and listing

| Item | What to enter |
|---|---|
| Privacy policy | Client's URL (also set `PRIVACY_POLICY_URL`). It must name the app and developer and cover what's listed under Data Safety below, plus deletion. |
| App access | "All or some functionality is restricted" → give an email + password review account (create it in Supabase → Auth → Users). Give it one owned course, or say that license testing lets reviewers buy. |
| Ads | No ads. |
| Content rating | Education; no violence, no user content, no chat. Purchases: yes. |
| Target audience | **18+, or 13+ without "appeals to children"**. If the audience includes under-13s, the Families policy applies and needs more work (parental consent, Families-certified SDKs only). |
| Data deletion | In-app: Account → Delete account. Web: `DELETE_ACCOUNT_URL` (required; it must work without the app). |
| Financial features | None. |
| Government app | No. |
| News app | No. |

### Data Safety form

Collected (none of it is shared with third parties, all of it is encrypted in transit, and the user can ask for deletion):

| Data type | Purpose | Required |
|---|---|---|
| Personal info → Name | Account management | Yes |
| Personal info → Email address | Account management | Yes |
| Personal info → User IDs | Account management, App functionality | Yes |
| Financial info → Purchase history | App functionality | Yes |

Not collected: app activity (the app records no progress or lesson views), location, contacts, photos, files, audio, messages, health,
device identifiers or advertising ID (`AD_ID` is removed in the manifest),
crash or analytics data (no SDK for either). Payment card details are
handled by Google Play, not by the app.

Videos play in YouTube's embedded player, so **YouTube (Google)** receives
playback data under its own policy. Mention this in the privacy policy.

### Listing

- The name, icon, screenshots and description must be the client's own, not
  AB Academy's. Play's Repetitive Content and Impersonation policies reject
  near-copies of another app.
- Course videos must be the client's own or licensed. Selling access to
  someone else's YouTube videos breaks Play's Intellectual Property policy.
- Don't say "free" anywhere the course is paid. "Free preview lessons" is fine.
- Don't mention other ways to pay (website, UPI, Razorpay) inside the app or
  on the listing.

## Run locally

```bash
flutter run --dart-define-from-file=app_config.json
```

Billing works only in a build installed from a Play testing track (or
sideloaded with the same package and signature) by a license tester.
