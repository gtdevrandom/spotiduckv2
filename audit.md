# Audit du projet SpotiDuck

**Date :** 19 décembre 2026  
**Périmètre :** code Flutter, service Spotify/OAuth, pont Android/MediaStore, sauvegardes, dépendances, tests et workflow de publication.  
**Nature :** audit statique et validations automatisées; aucune modification de code n’a été effectuée dans le cadre de cet audit.

## Résumé

Le projet s’analyse, ses tests passent et l’APK Android de release se construit. Les principaux risques relevés concernent la cohérence des données en cas d’échec de persistance, le durcissement de la chaîne de publication GitHub Actions et les imports de sauvegardes sans limite de taille ni transaction atomique.

## Constats

### Moyen — Les changements de playlists ne sont pas annulés en cas d’échec d’écriture

Les mutations de playlists sont appliquées à l’état en mémoire avant l’écriture dans `SharedPreferences`. Si l’écriture échoue, l’état affiché n’est pas restauré. Les fonctions de renommage et de suppression ne gèrent pas non plus l’erreur de persistance; l’échec peut remonter sans notification à l’utilisateur. Une modification peut donc sembler appliquée puis disparaître ou réapparaître après redémarrage.

**Recommandation :** persister avant de valider la mutation à l’écran, ou restaurer l’état précédent et afficher une erreur explicite. Appliquer le même traitement à la création et à la modification des pistes.

**Références :** [`_persistPlaylists`](lib/app.dart#L569), [`renamePlaylist`](lib/app.dart#L618), [`deletePlaylist`](lib/app.dart#L642).

### Moyen — Actions GitHub non épinglées et keystore conservé dans l’espace de travail

Le workflow accorde `contents: write` au job et référence des Actions externes par tags mutables (`@v4`, `@v2`). Il décode également le keystore dans l’espace de travail pour signer l’APK, sans supprimer les fichiers de signature après le build. Une compromission d’une Action exécutée dans ce job pourrait ainsi avoir accès au jeton de publication et aux fichiers de signature présents sur le runner.

**Recommandation :** épingler les Actions par SHA de commit vérifié; supprimer le keystore et `key.properties` dès qu’ils ne sont plus nécessaires; limiter autant que possible les permissions et la durée d’exposition des secrets.

**Références :** [permissions et checkout](.github/workflows/release.yml#L11), [configuration du keystore](.github/workflows/release.yml#L70), [publication de release](.github/workflows/release.yml#L127).

### Faible — L’import JSON ne limite pas la taille du fichier

Le pont Android lit intégralement le fichier choisi en mémoire (`readText()`), puis le transmet à Flutter pour décodage. Un fichier extrêmement volumineux peut provoquer une forte consommation mémoire, bloquer l’application ou la faire quitter.

**Recommandation :** imposer une taille maximale avant lecture et valider également la taille du contenu avant décodage JSON.

**Références :** [lecture du fichier importé](android/app/src/main/kotlin/com/spotiduck/app/MainActivity.kt#L300), [début de l’import Flutter](lib/app.dart#L3004).

### Faible — L’import des préférences n’est pas atomique

Après validation du document, l’import écrit successivement les playlists, favoris, historique et réglage du minuteur. Si une écriture intermédiaire échoue, les données précédentes ont déjà pu être remplacées, et l’import laisse un état partiellement appliqué.

**Recommandation :** préparer les valeurs avant toute modification, puis utiliser une stratégie transactionnelle ou un rollback pour revenir à l’état antérieur en cas d’échec.

**Référence :** [écritures successives de l’import](lib/app.dart#L3010).

## Vérifications effectuées

| Vérification | Résultat |
| --- | --- |
| `flutter analyze --fatal-infos` | Réussi, aucune anomalie signalée |
| `flutter test` | Réussi, 24 tests |
| `flutter build apk --release` | Réussi, APK de 53,5 Mo |
| `flutter pub outdated` | Dépendances de développement à jour; `cupertino_icons` est sur la branche 1.x, alors que la dernière version détectée est 2.0.0 |
| Recherche de secrets évidents dans les fichiers suivis | Aucun secret évident détecté |
| État Git après audit | Aucun fichier suivi modifié par l’audit |

`flutter pub outdated` vérifie l’actualité des versions, mais ne constitue pas un scan d’avis CVE. La mise à jour de `cupertino_icons` vers 2.x est majeure et doit être évaluée séparément.

## Limites

L’audit n’inclut pas de test sur appareil Android physique, de test de charge avec une bibliothèque audio très volumineuse, ni de vérification exhaustive des avis de sécurité des dépendances. Les constats de sécurité décrivent des risques de configuration et de robustesse observés dans le dépôt; ils ne signifient pas qu’une compromission ou une exploitation a été constatée.
