# Window Peek

`Window Peek` est un petit raccourci AutoHotkey v2 pour basculer temporairement vers la fenêtre visible juste en dessous de la fenêtre active, sur le même écran.

Maintenez le raccourci : la fenêtre du dessous passe au premier plan. Relâchez-le : la fenêtre d’origine revient au premier plan.

## Prérequis

- Windows
- AutoHotkey v2

## Utilisation

1. Installez AutoHotkey v2 depuis le site officiel.
2. Lancez `window-peek.ahk`.
3. Maintenez l’un des raccourcis par défaut :
   - `XButton2` : bouton latéral “suivant” de la souris.
   - `F13` : pratique si votre souris ou clavier peut mapper un bouton vers `F13`.
   - `Ctrl+!` : contrôle physique plus la touche qui produit `!` sur votre disposition clavier.
4. Relâchez le raccourci pour revenir à la fenêtre d’origine.

## Personnalisation

Les raccourcis sont définis en haut de `window-peek.ahk` :

```autohotkey
global WINDOW_PEEK_HOLD_KEYS := ["XButton2", "F13"]
```

Supprimez `XButton2` si vous voulez garder l’action navigateur “suivant” de votre souris.

Le raccourci `AltGr` est désactivé par défaut, car Windows le traduit comme une combinaison `Ctrl` + `Alt` dépendante de la disposition clavier, ce qui rend le maintien et le relâchement moins fiables.

## Version autonome proposée

Une version future pourrait être distribuée comme application autonome, sans installation préalable d’AutoHotkey.

La proposition couvre :

- un `WindowPeek.exe` portable compilé avec Ahk2Exe ;
- un installateur `WindowPeekSetup.exe` ;
- un écran d’installation pour choisir le raccourci initial ;
- un menu clic droit dans la zone de notification pour changer le raccourci après installation.

Voir [la proposition détaillée](docs/proposals/self-contained-installer.md).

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
