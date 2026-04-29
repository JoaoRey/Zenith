# Zenith

A project for CPM course at Feup

## Using Firebase Emulators

### Prerequisites: `flutter` and the Firebase CLI (`firebase-tools`) installed and `JDK v21+`.

Install or update the Firebase CLI if needed:

```bash
npm install -g firebase-tools
```

From root folder (where `firebase.json` is), start the emulators:

```bash
# start Firestore and Auth
firebase emulators:start --only firestore,auth

# start all emulators configured in firebase.json
firebase emulators:start
```

- In a new terminal, fetch packages and run the app on an Android emulator or device:

```bash
flutter pub get
flutter run
```

- Notes:
	- This app's debug build is preconfigured to use the Android emulator host `10.0.2.2` for Firestore, Auth and Storage (see `lib/main.dart`).

### How to add or change which emulators run

Persistently configure emulators for this project:

```bash
# run the emulator setup UI and choose the emulators + ports you want
firebase init emulators
```

After `firebase init emulators` you can edit `firebase.json` to fine-tune ports or enable the UI. Example `firebase.json` snippet:

```json
"emulators": {
  "auth": {
    "port": 9099
  },
  "firestore": {
    "port": 8080
  },
  "storage": {
    "port": 9199
  },
  "ui": {
    "enabled": true
  },
  "singleProjectMode": true
},
```

