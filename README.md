# SpotiDuck

<p align="center">
  <a href="https://github.com/gtdevrandom/spotiduckv2/releases/latest">
    <img src="https://img.shields.io/badge/Download-Latest_APK-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Download Latest APK" />
  </a>
</p>

SpotiDuck est un lecteur Android construit avec **Flutter**. Il analyse la bibliothèque audio locale de l'appareil, parcourt les morceaux et albums, et lit les fichiers sélectionnés en arrière-plan via Android MediaSession. Un petit catalogue public de démonstration reste disponible si l'appareil ne contient pas de musique.

> SpotiDuck ne se connecte pas aux API privées de Spotify et ne fournit aucun flux musical protégé. La recherche et la lecture portent sur les fichiers présents sur l'appareil et les exemples publics intégrés. N'ajoutez que des fichiers que vous êtes autorisé à écouter.

## Architecture choisie

**Flutter** offre ici le meilleur équilibre entre rapidité de développement, interface cohérente Android/iOS et intégration Android native pour la lecture. Le projet utilise :

- `just_audio` pour la lecture audio ;
- `material_ui` pour l'interface Material ;
- `audio_service` pour la notification persistante, les boutons média, le verrouillage et les commandes Bluetooth/casque ;
- Android `Media3`/AudioService avec `FOREGROUND_SERVICE_MEDIA_PLAYBACK` ;
- Android `MediaStore` via un MethodChannel pour l'indexation des fichiers audio et pochettes locales ;
- `shared_preferences` pour les paramètres et playlists locales ;
- `path_provider` pour le cache hors-ligne ;
- GitHub Actions pour les builds `.apk`.

## Arborescence

```text
lib/
  main.dart         # démarrage Flutter et AudioService
  app.dart          # écrans, navigation et interface
  audio_handler.dart # lecture, MediaSession et mode hors-ligne
  catalog.dart      # catalogue de démonstration
android/
  app/src/main/
    AndroidManifest.xml
    kotlin/com/spotiduck/app/MainActivity.kt
.github/workflows/release.yml
```

## Captures d'écran

Les captures de l'application seront ajoutées ici après un premier build Android validé.

## Fonctionnalités

- Thème sombre OLED profond ;
- Accueil, recherche, bibliothèque et paramètres ;
- Analyse de la musique locale Android (permission demandée au scan) ;
- Parcours des albums et artistes locaux, avec une file de lecture dédiée ;
- Recherche dans les titres, artistes et albums locaux ;
- Mini-lecteur persistant avec seekbar ;
- Lecture plein écran ;
- Piste suivante/précédente, reprise, pause et notification Android ;
- Recherche avec historique récent ;
- Téléchargement de pistes dans le stockage local ;
- Création, renommage, suppression et réorganisation de playlists locales ;
- Favoris, file d'attente, aléatoire et répétition ;
- Export/import JSON de sauvegarde ;
- Qualité audio, fondu enchaîné et minuteur de sommeil ;
- Actions clavier, casque, Bluetooth et verrouillage via MediaSession.

## Permissions Android

Le manifeste déclare `INTERNET`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS` et `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.

Lors du premier lancement, ouvrez **Accueil > Analyser la musique de mon appareil** et autorisez l'accès aux fichiers audio. SpotiDuck indexe les morceaux via Android MediaStore et rechargera la bibliothèque aux lancements suivants tant que l'autorisation reste accordée.

Pour améliorer la stabilité en arrière-plan :

1. Ouvrez **Paramètres > Applications > SpotiDuck**.
2. Ouvrez **Batterie**.
3. Sélectionnez **Non restreint** ou désactivez l'optimisation batterie.

## Installation

1. Téléchargez le dernier APK depuis la [page Releases](https://github.com/gtdevrandom/spotiduckv2/releases/latest).
2. Autorisez l'installation depuis votre navigateur ou votre gestionnaire de fichiers : **Paramètres > Applications > Accès spéciaux > Installer des applications inconnues**.
3. Ouvrez le fichier `.apk` et touchez **Installer**.

## Compiler localement

Prérequis : Flutter 3.50.3 ou plus récent (Dart 3.13+), JDK 17 et Android SDK.

```bash
flutter pub get
flutter run
flutter test
flutter build apk --release
```

L'APK est produit dans `build/app/outputs/flutter-apk/app-release.apk`.

## Build et Releases GitHub

Le workflow `.github/workflows/release.yml` :

- fonctionne sur les pushes vers `main`, les tags `v*` et par exécution manuelle ;
- installe JDK 17, Android SDK et Flutter ;
- analyse le code et compile un APK de release ;
- à chaque push vers `main`, incrémente le numéro de patch après le dernier tag stable (`vX.Y.Z`) et publie une GitHub Release avec notes générées ;
- utilise le numéro d'exécution GitHub comme `versionCode` Android ;
- publie également une release quand un tag `v*` est poussé ; une exécution manuelle produit un artifact sans créer de release.

Créer manuellement une release avec une version précise :

```bash
git tag v1.0.0
git push origin v1.0.0
```

## Signature optionnelle

Sans secrets, GitHub produit un APK signé avec la clé de debug disponible pendant le build. Pour une signature permanente :

1. Générez un keystore :
   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Encodez-le en base64 :
   ```bash
   # PowerShell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks"))
   ```
3. Ajoutez dans **GitHub > Settings > Secrets and variables > Actions** :
   - `ANDROID_KEYSTORE_BASE64`
   - `ANDROID_KEY_ALIAS`
   - `ANDROID_KEY_PASSWORD`
   - `ANDROID_STORE_PASSWORD`

Le workflow détectera automatiquement les secrets et configurera la clé de release.
