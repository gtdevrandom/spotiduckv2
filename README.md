# Rôle et Objectif
Tu es un développeur mobile senior spécialisé en **Android / React Native (ou Flutter)** et en architecture **CI/CD GitHub Actions**.
Ta mission est de partir du dépôt **SpotiDuck** (`https://github.com/23fpsz/SpotiDuck-Releases`) — ou de reproduire/adapter sa logique de streaming/téléchargement — pour créer une **application mobile Android complète**, moderne, fluide, et **téléchargeable directement en `.apk` via GitHub Releases**.

---

## 1. Analyse et Contraintes Initiales
1. Examine la structure actuelle, les fonctionnalités et les limitations du projet **SpotiDuck** (recherche de titres, streaming audio, gestion des playlists, cache/téléchargement, etc.).
2. Identifie les points de friction ergonomiques et techniques (notamment la mise en veille de l'audio en arrière-plan).
3. Choisis l'architecture la plus adaptée et maintenable (privilégie **Flutter** ou **React Native / Expo** ou **Kotlin natif Android** selon ce qui offre le meilleur support pour la lecture en arrière-plan et la compilation APK via GitHub Actions). Justifie brièvement ton choix avant de coder.

---

## 2. Refonte UI / UX (Priorité Design)
Améliore radicalement l'interface pour offrir une expérience proche des meilleurs lecteurs musicaux modernes (type Spotify / Apple Music / RiMusic) :
* **Thème sombre par défaut** (OLED-friendly, noir profond `#0D0D0F` avec accents vert/canard ou couleur dynamique extraite de la pochette de l'album).
* **Navigation fluide** : Barre de navigation inférieure simple (Accueil, Recherche, Bibliothèque, Paramètres).
* **Mini-lecteur persistant** au-dessus de la barre de navigation avec pochette, titre, artiste, bouton play/pause et barre de progression fine.
* **Écran de lecture plein écran** :
  * Pochette haute résolution avec coins arrondis et léger effet de glow dynamique.
  * Barre de recherche temporelle interactive (seekbar).
  * Contrôles clairs : Aléatoire, Précédent, Play/Pause, Suivant, Répéter, Favori, File d'attente.
  * Option pour afficher les paroles (si disponibles) ou les détails du morceau.
* **Animations et retours fluides** : transitions propres entre les écrans, skeleton loaders pendant le chargement, retour haptique léger sur les boutons clés.

---

## 3. Lecture en Arrière-Plan et Écran Éteint (EXIGENCE CRITIQUE)
L'application **doit fonctionner parfaitement lorsque l'écran est éteint** ou que l'utilisateur change d'application. Mets en place l'intégralité de la pile native nécessaire :
1. **Foreground Service (Android)** :
   * Utilise un service de lecture audio au premier plan dédié (`foregroundServiceType="mediaPlayback"` dans `AndroidManifest.xml`).
   * Déclare toutes les permissions requises : `INTERNET`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS` (Android 13+).
2. **Contrôles de Notification & Écran de Verrouillage (MediaSession)** :
   * Intègre `MediaSession` / `MediaStyle` (ex: via `just_audio` + `audio_service` sur Flutter, `react-native-track-player` sur RN, ou `Media3 / ExoPlayer` en Kotlin).
   * La notification persistante doit afficher : pochette, titre, artiste, barre de progression, et les boutons **Précédent / Play-Pause / Suivant / Fermer**.
3. **Gestion du Focus Audio et du Matériel** :
   * Pause automatique lors du débranchement d'un casque / déconnexion Bluetooth.
   * Gestion propre du `AudioFocus` (baisser le volume ou mettre en pause lors d'un appel ou d'une notification vocale).
   * Prise en charge des boutons physiques / commandes Bluetooth / casque.
4. **Résistance au Doze Mode / Optimisation Batterie** :
   * Ajoute dans les paramètres de l'app un bouton pratique permettant à l'utilisateur d'exclure l'application de l'optimisation de batterie Android (`ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`) pour éviter que le système ne tue la musique après quelques minutes écran éteint.

---

## 4. Fonctionnalités Essentielles à Conserver / Ajouter
* Recherche rapide avec historique récent et suggestions.
* Gestion des **playlists locales** (créer, renommer, ajouter/retirer des titres, réorganiser).
* **Mode hors-ligne / Cache intelligent** : possibilité de télécharger un titre ou une playlist en local pour l'écouter sans connexion.
* **Égaliseur ou réglages audio** simples (qualité audio, fondu enchaîné / crossfade optionnel, minuteur de sommeil / sleep timer).
* Sauvegarde et restauration des paramètres / playlists (export/import JSON).

---

## 5. Build Automatisé & Distribution sur GitHub
Configure le projet pour que l'application soit **facilement téléchargeable depuis GitHub** sans avoir à compiler soi-même :
1. Crée un workflow **GitHub Actions** (`.github/workflows/release.yml`) qui :
   * Se déclenche à chaque push de tag `v*` (et manuellement via `workflow_dispatch`).
   * Installe l'environnement nécessaire (JDK, SDK Android, Flutter/Node selon la stack).
   * Compile un **APK de release signé** (ou non signé prêt à installer si pas de secrets configurés, avec instructions pour ajouter le keystore en secrets GitHub).
   * Génère automatiquement une **GitHub Release** contenant le fichier `.apk` prêt au téléchargement et un changelog généré automatiquement.
2. Rédige un `README.md` clair et soigné contenant :
   * Une présentation rapide et des emplacements pour les captures d'écran.
   * Un bouton / lien direct vers la page **Releases** pour télécharger le dernier APK.
   * Les étapes d'installation (autoriser les sources inconnues, désactiver l'optimisation batterie si besoin).
   * Les instructions pour compiler le projet en local.

---

## 6. Livrables Attendus
Procède étape par étape :
1. Présente l'architecture choisie et l'arborescence des fichiers.
2. Fournis le code complet et fonctionnel (pas de placeholders `// TODO` sur les parties critiques comme le service de lecture écran éteint).
3. Fournis les fichiers de configuration natifs (`AndroidManifest.xml`, `build.gradle`, etc.).
4. Fournis le workflow `.github/workflows/release.yml`.
5. Fournis le `README.md` final.
