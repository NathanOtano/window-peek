# Version autonome et réglage du raccourci

## Objectif

Permettre à une personne d’utiliser Window Peek sans installer AutoHotkey séparément, avec une configuration visible du raccourci dès l’installation et modifiable ensuite depuis le menu clic droit de l’application.

## État actuel

Ce repo intègre maintenant :

- le menu clic droit dans la zone de notification ;
- la fenêtre `Changer le raccourci...` ;
- la configuration locale dans `%APPDATA%\WindowPeek\config.ini` ;
- `scripts/build-portable.ps1` pour préparer `WindowPeek.exe` ;
- `installer/WindowPeek.iss` pour l’installateur avec écran de choix du raccourci ;
- `scripts/build-installer.ps1` pour compiler l’installateur quand Inno Setup est disponible.

La génération effective de l’exécutable portable dépend de `Ahk2Exe.exe`. La génération effective de l’installateur dépend de `ISCC.exe` d’Inno Setup.

## Expérience utilisateur proposée

### Installation

L’installateur propose une étape “Raccourci Window Peek” avec :

- une liste de choix simples : `XButton2`, `F13`, `Ctrl+!` ;
- une option “détecter une touche” pour capturer un raccourci maintenu ;
- un rappel court indiquant que le raccourci doit être maintenu pour voir la fenêtre en dessous ;
- une case optionnelle “Lancer Window Peek au démarrage de Windows”.

Après installation, Window Peek démarre en zone de notification. Une notification courte confirme le raccourci actif.

### Menu clic droit

Un clic droit sur l’icône Window Peek dans la zone de notification ouvre un menu avec :

- `Changer le raccourci...`
- `Activer au démarrage`
- `Suspendre Window Peek`
- `Relancer`
- `Quitter`

`Changer le raccourci...` ouvre une petite fenêtre de capture :

- l’utilisateur maintient la touche ou le bouton voulu ;
- l’application affiche le raccourci détecté ;
- `Appliquer` recharge le raccourci sans redémarrer Windows.

## Distribution technique

### Portable

Publier un asset GitHub Release :

- `WindowPeek.exe`

Ce fichier est compilé depuis `window-peek.ahk` avec Ahk2Exe et embarque le runtime AutoHotkey. AutoHotkey n’a pas besoin d’être installé sur la machine cible.

### Installateur

Publier un second asset GitHub Release :

- `WindowPeekSetup.exe`

L’installateur copie `WindowPeek.exe`, crée les raccourcis nécessaires, écrit la configuration utilisateur et peut enregistrer le lancement au démarrage si l’utilisateur le choisit.

## Configuration

La configuration doit rester locale et lisible, par exemple :

```ini
[Shortcut]
HoldKeys=XButton2,F13
CtrlBang=1

[Startup]
RunAtLogin=0
```

Le fichier de configuration ne doit contenir ni chemin personnel, ni compte, ni télémétrie.

## Contraintes de sécurité et publication

- Le binaire doit être construit depuis l’arbre public publié.
- Le script source, l’exécutable et l’installateur doivent passer le scan public-release avant upload.
- Les assets doivent avoir des hashes SHA-256 publiés dans la release.
- La release doit indiquer clairement que l’exécutable embarque AutoHotkey.
- La signature de code est recommandée pour réduire les alertes SmartScreen, mais ne bloque pas une première version portable.

## Découpage proposé

1. Ajouter une lecture de configuration externe au script. Fait.
2. Ajouter le menu de zone de notification. Fait.
3. Ajouter la fenêtre “Changer le raccourci...”. Fait.
4. Ajouter une cible de build Ahk2Exe pour `WindowPeek.exe`. Fait.
5. Ajouter un installateur avec choix du raccourci initial. Fait sous forme de script Inno Setup.
6. Publier une release avec `WindowPeek.exe`, `WindowPeekSetup.exe` et `SHA256SUMS.txt`. À faire quand les compilateurs sont disponibles.

## Non-objectifs pour la première version

- Pas de compte utilisateur.
- Pas de synchronisation cloud.
- Pas de télémétrie.
- Pas de mise à jour automatique silencieuse.
- Pas de service Windows permanent.
