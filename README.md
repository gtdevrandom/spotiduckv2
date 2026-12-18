# SpotiDuck

<p align="center">
  <a href="https://github.com/gtdevrandom/spotiduckv2/releases/latest">
    <img src="https://img.shields.io/badge/Download-Latest_APK-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Download Latest APK" />
  </a>
</p>

SpotiDuck est un lecteur audio Android construit avec **Flutter** et une télécommande Spotify Connect. Il analyse et lit la musique présente sur l’appareil en arrière-plan. Avec un compte Spotify connecté, il permet aussi de parcourir une partie du catalogue et de commander la lecture sur un appareil Spotify Connect.

> SpotiDuck ne peut pas reproduire l’ensemble du service Spotify. L’API officielle permet ici de parcourir le catalogue et de commander Spotify Connect, mais pas de lire les flux audio protégés directement dans SpotiDuck, de télécharger la musique Spotify ni de reproduire toutes les fonctions de Spotify. La lecture Spotify est effectuée par Spotify sur un appareil Connect actif; le démarrage de lecture à distance et le seek requièrent un compte Premium et un appareil actif. Les fichiers locaux restent lus directement par SpotiDuck.

**Périmètre produit :** SpotiDuck vise un lecteur de fichiers locaux fiable et un contrôleur Spotify Connect, pas un remplacement de l’application Spotify. L’onglet **Recherche** permet de choisir explicitement entre **Local + démos** et **Spotify**. La recherche Spotify expose titres, albums, artistes et playlists; certaines pages, notamment les artistes, s’ouvrent dans Spotify.

## Architecture choisie

**Flutter** offre ici le meilleur équilibre entre rapidité de développement, interface cohérente Android/iOS et intégration Android native pour la lecture. Le projet utilise :

- `just_audio` pour la lecture audio ;
- `material_ui` pour l'interface Material ;
- `audio_service` pour la notification persistante, les boutons média, le verrouillage et les commandes Bluetooth/casque ;
- Android `Media3`/AudioService avec `FOREGROUND_SERVICE_MEDIA_PLAYBACK` ;
- Android `MediaStore` via un MethodChannel pour l'indexation des fichiers audio et pochettes locales ;
- OAuth Spotify avec PKCE, `flutter_web_auth_2` et jetons conservés dans le stockage sécurisé Android ;
- API Spotify officielle pour les bibliothèques, les playlists, la recherche et les commandes Spotify Connect ;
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
- Recherche locale dans les titres, artistes et albums, avec choix séparé de la recherche Spotify ;
- Connexion Spotify, profil et affichage des playlists du compte ;
- Titres aimés, écoutes récentes et recherche dans le catalogue Spotify ;
- Recherche Spotify par titres, albums, artistes et playlists ;
- Création de playlists, renommage des playlists possédées, retrait de la bibliothèque, et ajout/retrait de titres ;
- Ajout/retrait des titres aimés depuis les résultats et les listes ;
- Commandes Spotify Connect (lecture, pause/reprise, précédent/suivant, seek, aléatoire, répétition et sélection d’un appareil) ;
- Écran de lecture Spotify avec pochette et progression synchronisée ;
- Mini-lecteur persistant avec seekbar ;
- Lecture plein écran ;
- Piste suivante/précédente, reprise, pause et notification Android ;
- Historique récent de recherche locale ;
- Cache hors ligne des sources audio directes compatibles (pistes de démonstration uniquement; jamais des fichiers Spotify ni la musique protégée Spotify) ;
- Création, renommage, suppression et réorganisation de playlists locales ;
- Favoris, file d'attente, aléatoire et répétition ;
- Export/import JSON versionné des playlists locales, favoris, historique local et réglage du minuteur (les jetons et le compte Spotify ne sont jamais exportés) ;
- Minuteur de sommeil ;
- Actions clavier, casque, Bluetooth et verrouillage via MediaSession.

## Permissions Android

Le manifeste déclare `INTERNET`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS` et `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.

## Connexion Spotify

Chaque utilisateur fournit le **Client ID public** de sa propre application Spotify Developer; aucun Client Secret n’est intégré à l’application mobile.

1. Crée une application sur [Spotify for Developers](https://developer.spotify.com/dashboard).
2. Dans ses paramètres, ajoute exactement l’URI de redirection `spotiduck://callback`.
3. Dans SpotiDuck, ouvre **Paramètres**, colle le Client ID et touche **Connecter Spotify**.
4. Autorise l’accès demandé dans la page Spotify.

Les jetons OAuth sont conservés dans le stockage sécurisé Android. Les autorisations demandées servent à lire le profil, les playlists, les titres aimés, l’historique et l’état Spotify Connect, à modifier les titres aimés et à gérer des playlists. Le démarrage de lecture via l’API exige un compte Spotify Premium et un appareil Connect disponible. L’accès développeur Spotify peut imposer des restrictions de test ou de compte.

SpotiDuck ne remplace pas l’application Spotify : il ne lit pas les flux protégés ni ne télécharge de musique Spotify. Pour écouter, ouvre Spotify ou sélectionne un appareil Connect actif; les fonctions de contrôle à distance dépendent des appareils disponibles et des droits du compte. Les morceaux Spotify ne sont pas ajoutés aux playlists locales de SpotiDuck.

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
Sans `android/key.properties`, la compilation locale de release est non signée et Android ne l'installera pas comme mise à jour d'une release signée.

## Build et Releases GitHub

Le workflow `.github/workflows/release.yml` :

- fonctionne sur les pushes vers `main`, les tags `v*` et par exécution manuelle ;
- installe JDK 17, Android SDK et Flutter ;
- analyse le code, exécute les tests et compile un APK de release ;
- à chaque push vers `main`, calcule un numéro de patch unique à partir du dernier tag stable (`vX.Y.Z`) et du nombre de commits depuis ce tag, puis publie une GitHub Release avec notes générées ;
- utilise le numéro d'exécution GitHub comme `versionCode` Android ;
- publie également une release quand un tag `v*` est poussé ; une exécution manuelle produit un artifact sans créer de release ;
- exige une clé de signature persistante configurée dans les secrets GitHub pour toute publication ; les builds manuels sans clé sont non signés et ne peuvent pas être installés comme mise à jour d'une release signée.

Créer manuellement une release avec une version précise :

```bash
git tag v1.0.0
git push origin v1.0.0
```

## Signature des Releases

Les Releases GitHub ne sont publiées que si un keystore persistant est configuré. Sans secrets, le workflow échoue avant la publication plutôt que de distribuer un APK signé avec une clé debug temporaire. Pour configurer la signature :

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

Le workflow détectera automatiquement ces secrets et configurera la clé de release. Conservez une copie sécurisée du keystore : les versions ultérieures doivent être signées avec la même clé pour s'installer comme mise à jour.

Le minuteur mémorise son échéance et reprend avec le temps restant après le redémarrage de l’application. La sauvegarde importée est validée avant application; les anciens fichiers de sauvegarde contenant uniquement les playlists restent acceptés.

La qualité audio configurable, le fondu enchaîné, les paroles, les recommandations personnalisées, les radios et le téléchargement hors ligne Spotify ne sont pas pris en charge. La notification Android MediaSession contrôle le lecteur local; les contrôles Spotify Connect restent dans l’interface Spotify de SpotiDuck ou dans l’application Spotify.
