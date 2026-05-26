# Window Peek

`Window Peek` est un petit raccourci AutoHotkey v2 pour basculer temporairement vers la fenêtre visible juste en dessous de la fenêtre active, sur le même écran.

Maintenez le raccourci : la fenêtre du dessous passe au premier plan. Relâchez-le : la fenêtre d’origine revient au premier plan.

## Prérequis

- Windows
- AutoHotkey v2 pour lancer le script source.
- Aucun prérequis AutoHotkey pour une version compilée `WindowPeek.exe`.

## Utilisation

1. Installez AutoHotkey v2 depuis le site officiel.
2. Lancez `window-peek.ahk`.
3. Maintenez l’un des raccourcis par défaut :
   - `XButton2` : bouton latéral “suivant” de la souris.
   - `F13` : pratique si votre souris ou clavier peut mapper un bouton vers `F13`.
   - `Ctrl+!` : contrôle physique plus la touche qui produit `!` sur votre disposition clavier.
4. Relâchez le raccourci pour revenir à la fenêtre d’origine.

## Personnalisation

Depuis la zone de notification Windows, clic droit sur `Window Peek`, puis `Changer le raccourci...`.

La fenêtre de réglage permet de choisir :

- `XButton2`
- `F13`
- `Ctrl+!`
- `XButton2 + F13`
- `F13 + Ctrl+!`
- `XButton2 + F13 + Ctrl+!`

La configuration est enregistrée dans le profil utilisateur Windows.

Le réglage source reste aussi disponible en haut de `window-peek.ahk` :

```autohotkey
global WINDOW_PEEK_HOLD_KEYS := ["XButton2", "F13"]
```

Supprimez `XButton2` si vous voulez garder l’action navigateur “suivant” de votre souris.

Le raccourci `AltGr` est désactivé par défaut, car Windows le traduit comme une combinaison `Ctrl` + `Alt` dépendante de la disposition clavier, ce qui rend le maintien et le relâchement moins fiables.

## Version autonome

Le repo contient les scripts nécessaires pour préparer une distribution autonome, sans installation préalable d’AutoHotkey sur la machine cible.

### Portable

```powershell
pwsh -NoProfile -File .\scripts\build-portable.ps1
```

Ce script produit `dist\WindowPeek.exe` et `dist\SHA256SUMS.txt`.

### Installateur

```powershell
pwsh -NoProfile -File .\scripts\build-installer.ps1
```

Ce script attend `dist\WindowPeek.exe`, puis compile `installer\WindowPeek.iss` avec Inno Setup. L’installateur ajoute un écran pour choisir le raccourci initial et peut inscrire Window Peek au démarrage de Windows.

Voir [le détail de l’intégration](docs/proposals/self-contained-installer.md).

## Vérification

Le script contient un mode de test rapide :

```powershell
& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" .\window-peek.ahk --self-test
```

La commande doit se terminer sans erreur.

## Confidentialité

Le script est local. Il ne contient pas de télémétrie, n’appelle pas le réseau et ne lit pas de configuration personnelle.

## Licence

MIT.
