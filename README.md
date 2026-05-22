# Zenith

Zenith is an astronomical exploration app developed as a project for the CPM course at FEUP. It provides users with a dynamic, highly accurate celestial map of the night sky, allowing them to explore stars, constellations, and planets from their specific geographic location using augmented reality (AR) device orientation.

## Key Features

* **Interactive Sky View:** Real-time projection of the night sky based on your GPS coordinates and device orientation (gyroscope/compass).
* **Constellations & Sky Cultures:** Visualizations of constellation lines and artwork, featuring beautiful, historically accurate astronomical representations from Western sky cultures.
* **Celestial Search:** A normalized, highly performant search engine to find and locate approximately 120,000 stars (HYG catalog), alongside our solar system's planets (Astronomia) and standard constellations.
* **Astronomy Picture of the Day (APOD):** Seamless integration with NASA's APOD service to provide daily astronomical discoveries.

## Data Sources & Attributions

Zenith relies on high-quality, open-source astronomical datasets and libraries:

* **Stellarium Skycultures:** Constellation artwork and mapping data are sourced from the [Stellarium Skycultures Repository](https://github.com/Stellarium/stellarium-skycultures). Depending on the specific sky culture, these images and data are typically licensed under Creative Commons (CC BY-SA 4.0) or GNU GPL.
* **HYG Database:** The core stellar catalog used for projecting star positions, magnitudes, and classifications is the [HYG Database v4.2 (2025)](https://www.astronexus.com/projects/hyg), released under the Creative Commons Attribution-ShareAlike license.
* **Astronomia (VSOP87):** Planetary positions and orbital mechanics are dynamically calculated in real-time using the high-precision VSOP87 engine via the open-source Dart `astronomy` library.
* **NASA APOD API:** Daily astronomical imagery is fetched via the public domain [NASA APOD API](https://api.nasa.gov/planetary/apod) (requires an [API key](https://api.nasa.gov/?#signUp)). Images can be viewed on the official [APOD website](https://apod.nasa.gov/apod/astropix.html).

## Development & Setup

### Using Firebase Emulators

**Prerequisites:** `flutter`, the Firebase CLI (`firebase-tools`) installed, and `JDK v21+`.

Install or update the Firebase CLI if needed:

```bash
npm install -g firebase-tools
```

From the root folder (where `firebase.json` is), start the emulators:

```bash
# start Firestore and Auth
firebase emulators:start --only firestore,auth

# start all emulators configured in firebase.json
firebase emulators:start
```

In a new terminal, fetch packages and run the app on an Android emulator or device:

```bash
flutter pub get
flutter run
```

**Notes:**
* This app's debug build is preconfigured to use the Android emulator host `10.0.2.2` for Firestore, Auth and Storage (see `lib/main.dart`).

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
}
```
