# LIRA — Firebase setup (login for therapists and patients)

Everything here works on Firebase's **free (Spark) plan**.

## 1. Create the Firebase project (once)
1. Go to https://console.firebase.google.com → **Add project** → name it `lira` (Google Analytics: optional).
2. **Build → Authentication → Get started → Sign-in method → Email/Password → Enable → Save.**
3. **Build → Firestore Database → Create database**
   - Location: `eur3 (europe-west)` or the one closest to you.
   - Start in **production mode**.
4. Firestore → **Rules** tab → delete what's there → paste the whole content of `firestore.rules` from this repo → **Publish**.

## 2. Connect the app (once per computer)
```bash
dart pub global activate flutterfire_cli
flutterfire configure        # pick the "lira" project, choose Android + iOS
flutter pub get
```
`flutterfire configure` replaces `lib/firebase_options.dart` with your project's real keys and adds
`google-services.json` (Android) and `GoogleService-Info.plist` (iOS).

**Android:** in `android/app/build.gradle` make sure `minSdkVersion` is at least **23**.
**iOS:** in `ios/Podfile` set `platform :ios, '13.0'` (or higher), then `cd ios && pod install`.

## 3. Try it
1. `flutter run`
2. Login screen → **معالج** → **معالج جديد؟ أنشئ حساباً** → create a therapist account.
3. **مريض جديد** → fill in name, username (e.g. `ahmad.k`), keep the generated password,
   pick the injured leg and target → **إنشاء حساب المريض** → copy the login details.
4. Menu → **تسجيل الخروج** → **مريض** → sign in with the username + password.

## How it works
| | |
|---|---|
| `users/{uid}` | role (`therapist` / `patient`), name, and for patients `username` + `therapistId` |
| `patients/{uid}` | clinical data the therapist edits: injured leg, target %, tolerance, surgery date, notes, active |
| `patients/{uid}/sessions/{id}` | session summaries (written by the session screen — next step) |

- Patients sign in with a **username**. Behind the scenes it becomes `username@patients.lira.app`,
  so they don't need a real email.
- When a therapist adds a patient, the login is created through a temporary second Firebase app,
  so the therapist **stays signed in**.
- `firestore.rules`: a therapist only sees/edits **their own** patients; a patient only sees
  **their own** data and can't change their plan.
- Patients are **archived**, never deleted (their history stays).

## Known limits (free plan)
- A therapist can't reset a patient's password or delete a login — that needs Cloud Functions
  (paid Blaze plan). Workaround: archive the patient and create a new account.
- Therapist sign-up is open to anyone who has the app. Fine for the graduation project;
  for real use, add an approval step.
