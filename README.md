<p align="center">
  <img src="neadesk/logo.svg" alt="Logo NEADESK" width="120"><br>
  <b>NEADESK</b> — contrôle d'écran à distance, simple et sécurisé<br>
  <a href="#télécharger">Télécharger</a> •
  <a href="#utiliser-neadesk">Utiliser</a> •
  <a href="#serveur-neadesk">Serveur</a> •
  <a href="#compiler">Compiler</a> •
  <a href="#confidentialité">Confidentialité</a> •
  <a href="#licence">Licence</a>
</p>

NEADESK permet d'aider quelqu'un à distance, ou de se faire aider, en voyant et en contrôlant son écran. Il fonctionne sur **Windows** (PC) et **Android** (téléphones et tablettes récents, 64 bits).

NEADESK utilise son **propre serveur**, déjà intégré dans l’application : il n’y a rien à régler, il suffit d’installer et de lancer.

La personne aidée garde toujours la main : chaque demande de connexion doit être acceptée sur son écran, elle choisit les autorisations (souris et clavier, fichiers, son…) et peut couper la session à tout moment.

> [!CAUTION]
> N'utilisez NEADESK que sur des appareils pour lesquels vous avez l'accord de leur propriétaire. Tout accès sans autorisation est interdit.

## Télécharger

Les versions de test se trouvent sur la page **[Releases → neadesk-test](https://github.com/daganyigite/NeaDesk/releases/tag/neadesk-test)**.

| Appareil | Fichier à prendre |
|---|---|
| Windows | `neadesk-…-x86_64.exe` (sans installation) ou `.msi` (installateur) |
| Android (téléphones récents, 64 bits) | `neadesk-…-aarch64.apk` |

**À savoir pour l'installation**

- **Windows** : avant d'installer une nouvelle version, quittez NEADESK (clic droit sur son icône près de l'horloge → Quitter).
- **Android** : autorisez l'installation d'applications « de sources inconnues » quand le téléphone le demande.
- **Android, version du 04/12/2026 et après** : l’application a changé d’identifiant interne (`com.neadesk.app`). **Désinstallez l’ancienne NEADESK** avant d’installer la nouvelle, sinon les deux apparaîtront. Le téléphone recevra un nouvel identifiant NEADESK.

**Fonctions principales**

- contrôle de l’écran, de la souris et du clavier ;
- transfert de fichiers ;
- **appel vocal** pendant la session (bouton **Appeler** dans la barre du haut ; la personne aidée clique sur **Décrocher**) ;
- **discussion** : le dernier message reçu s’affiche en grand chez la personne aidée.

## Utiliser NEADESK

### Se faire aider

1. Ouvrez NEADESK.
2. Donnez votre **identifiant** et votre **mot de passe à usage unique** à la personne qui vous aide. Le bouton **Copier l'invitation** prépare un message prêt à envoyer.
3. Quand la demande s'affiche, vérifiez que vous connaissez la personne, choisissez les autorisations, puis cliquez sur **Accepter**.

### Aider quelqu'un

1. Demandez l'identifiant du poste distant.
2. Saisissez-le dans **Contrôler un poste distant**.
3. Cliquez sur **Se connecter**, puis entrez son mot de passe si on vous le demande.

Pendant la session, la barre du haut affiche le nom du poste, la latence, le nombre d'images par seconde et un cadenas **Chiffré** lorsque la session est chiffrée. Le bouton rouge **Terminer** met fin à la session.

## Serveur NEADESK

Pour que les connexions soient fluides, NEADESK s'appuie sur un serveur proche des utilisateurs :

- **hbbs** : l'annuaire, qui met les appareils en relation ;
- **hbbr** : le relais, utilisé quand une connexion directe entre les deux appareils est impossible.

Ce sont les programmes officiels et libres de [rustdesk-server](https://github.com/rustdesk/rustdesk-server). Le serveur NEADESK tourne sous **Windows Server 2025**.

Une fois la session lancée, les deux appareils se parlent le plus souvent **en direct** : le serveur ne sert qu’à les mettre en relation (et à relayer si le direct est impossible). Si le serveur est coupé, une session déjà ouverte continue, mais aucune nouvelle connexion n’est possible.

**Installation sur Windows Server** (2025, 2022, ou Windows 10/11) : copiez le dossier [`serveur/`](serveur/) sur le serveur, puis clic droit sur `INSTALLER-SERVEUR.cmd` → **Exécuter en tant qu’administrateur**. Le script installe hbbs et hbbr dans `C:\NeaDesk-serveur`, les fait démarrer avec Windows, ouvre le pare-feu et affiche la clé à mettre dans NEADESK.

**Installation sur Ubuntu** : copiez [`serveur/installer-ubuntu.sh`](serveur/installer-ubuntu.sh) sur le serveur puis lancez `sudo bash installer-ubuntu.sh`. Le script installe hbbs et hbbr, les fait démarrer tout seuls et affiche la clé à mettre dans NEADESK.

**Ports à ouvrir** : TCP 21115 à 21117 et UDP 21116 (et aucun autre).

**Sécurité** : les scripts vérifient l’empreinte SHA-256 des programmes téléchargés, n’acceptent que les appareils qui ont la clé du serveur (`-k _`), font tourner le serveur avec un compte sans droits administrateur et protègent la clé privée `id_ed25519`, qui ne doit jamais être publiée.

**Serveur intégré à l’application** : l’adresse et la clé publique du serveur sont ajoutées au moment de la compilation, à partir de deux **secrets GitHub** du dépôt (Settings → Secrets and variables → Actions) :

| Secret | Contenu |
|---|---|
| `RENDEZVOUS_SERVER` | adresse publique du serveur (IP ou nom de domaine) |
| `RS_PUB_KEY` | contenu du fichier `id_ed25519.pub` créé par hbbs |

Ces valeurs n’apparaissent jamais dans le code public. Pour changer de serveur : modifier les deux secrets puis relancer une compilation. Sans secrets, l’application utilise les serveurs publics de RustDesk.

On peut toujours forcer un autre serveur à la main sur un appareil : Paramètres → Réseau → Serveur ID/Relais.

## Compiler

### Avec GitHub Actions (recommandé)

Les compilations se lancent à la main depuis l'onglet **Actions** du dépôt, et publient les fichiers dans la pré-release `neadesk-test` :

| Workflow | Contenu | Durée |
|---|---|---|
| **NEADESK Windows** (`neadesk-windows.yml`) | Windows x64 uniquement | ≈ 1 h |
| **NEADESK Windows + Android** (`neadesk-win-android.yml`) | Windows x64 et Android 64 bits | ≈ 1 h |

Une dernière étape renomme automatiquement les fichiers `rustdesk-*` en `neadesk-*` (script `.github/neadesk-renommer.sh`).

Les deux secrets `RENDEZVOUS_SERVER` et `RS_PUB_KEY` doivent exister (voir [Serveur NEADESK](#serveur-neadesk)).

### Sur un PC Windows (interface seulement)

Pour tester rapidement un changement d'interface (≈ 3 minutes), sans recompiler le cœur Rust :

1. Installer [Flutter 3.24.5](https://docs.flutter.dev/release/archive) et Visual Studio Build Tools 2022 (charge de travail « Développement Desktop en C++ »), puis activer le **mode développeur** de Windows.
2. Depuis un run GitHub Actions réussi, récupérer :
   - l'artifact `bridge-artifact` → copier `generated_bridge.dart` et `generated_bridge.freezed.dart` dans `flutter/lib/` ;
   - l'artifact `rustdesk-unsigned-windows-x86_64` → copier `librustdesk.dll` dans `target/release/` (et `dylib_virtual_display.dll` dans `target/release/deps/`).
3. Dans `flutter/` : `flutter pub get`, puis `flutter analyze` pour vérifier le code, puis `flutter build windows --release`.

Les textes de l'interface sont stockés dans le cœur Rust (`src/lang/`) : un nouveau texte n'apparaît qu'après une compilation GitHub Actions.

Pour une compilation complète du cœur Rust, voir la [documentation de RustDesk](https://rustdesk.com/docs/en/dev/build/).

## Ce qui est propre à NEADESK

| Élément | Emplacement |
|---|---|
| Nom de l'application, serveur intégré | `libs/hbb_common/src/config.rs` (fork [neadesk_hbb_common](https://github.com/daganyigite/neadesk_hbb_common), branche `neadesk`) |
| Programme Windows (`neadesk.exe`) | `flutter/windows/CMakeLists.txt`, `flutter/windows/runner/Runner.rc` |
| Identifiant Android (`com.neadesk.app`) | `flutter/android/app/build.gradle`, `flutter/android/app/src/main/kotlin/com/neadesk/app/` |
| Liens affichés (site, téléchargement, confidentialité) | `flutter/lib/consts.dart` (`kNeadesk*`) |
| Appel vocal | `flutter/lib/models/server_model.dart`, `chat_model.dart` |
| Discussion (message en grand) | `flutter/lib/common/widgets/chat_page.dart` |
| Scripts du serveur | `serveur/` |
| Couleurs et styles de l'interface | `flutter/lib/desktop/widgets/neadesk_style.dart` |
| Écran d'accueil (PC) | `flutter/lib/desktop/pages/desktop_home_page.dart`, `connection_page.dart` |
| Fenêtre de demande entrante (PC) | `flutter/lib/desktop/pages/server_page.dart` |
| Barre de session (PC) | `flutter/lib/desktop/widgets/remote_toolbar.dart` |
| Écrans du téléphone | `flutter/lib/mobile/pages/connection_page.dart`, `server_page.dart` |
| Textes (français et anglais) | `src/lang/fr.rs`, `src/lang/en.rs` (clés `neadesk_*`) |
| Logo et icônes | `neadesk/` (sources SVG, rendus PNG, script `generer_icones.php`) |

Pour régénérer toutes les icônes après une modification du logo : rendre les SVG de `neadesk/sources/` en PNG 1024 px, puis lancer
`php neadesk/generer_icones.php <dossier des PNG> .`

### Noms techniques

| | Windows | Android |
|---|---|---|
| Nom affiché | NEADESK | NEADESK |
| Programme / identifiant | `neadesk.exe`, installé sous `C:\Program Files\NEADESK\NEADESK.exe` | `com.neadesk.app` |

Certains noms internes restent ceux de RustDesk parce qu’ils ne se voient pas et que les changer casserait la compilation : la bibliothèque `librustdesk.dll` / `librustdesk.so`, le paquet Dart `flutter_hbb`, et les noms des dossiers de compilation (`rustdesk-unsigned-…`). La mention « Utilise la technologie RustDesk » est gardée volontairement (licence AGPL).

## Confidentialité

- NEADESK ne collecte aucune donnée personnelle et n’affiche aucune publicité.
- Les sessions sont **chiffrées de bout en bout** : le serveur NEADESK met les appareils en relation, mais ne voit ni l’écran, ni les fichiers, ni les messages, ni le son.
- Le serveur ne garde que ce qui est nécessaire pour mettre les appareils en relation (identifiant NEADESK et adresse IP de chaque appareil).
- NEADESK ne contacte pas les serveurs de RustDesk pour chercher des mises à jour.
- Chaque connexion doit être acceptée par la personne aidée, qui peut l’arrêter à tout moment.

## Licence

NEADESK est basé sur [RustDesk](https://github.com/rustdesk/rustdesk) (© Purslane Tech Pte. Ltd.) et distribué sous la même licence, **[AGPL-3.0](LICENCE)** : le code source, y compris les modifications, reste public.

Le README d'origine de RustDesk est conservé dans [docs/README-RUSTDESK.md](docs/README-RUSTDESK.md).
