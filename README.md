# WDA Decompiler — T4C (The 4th Coming)

Outil qui **déchiffre et décompile** les fichiers `.WDA` (données de monde des serveurs *The 4th Coming*) en un fichier texte lisible : créatures, objets, sorts, **temps de spawn des monstres**, téléporteurs, clans, quêtes, etc.

C'est un **portage fidèle du loader du serveur lui-même** (`CWDAUtils`, dans `Exe Server/NMWda/WDAUtils.cpp`). Tout ce que le serveur sait lire, l'outil sait l'extraire.

> ⚠️ Outil destiné à l'administration de **votre propre** serveur T4C et à l'analyse de vos propres fichiers de données.

---

## Sommaire

- [Fonctionnalités](#fonctionnalités)
- [Prérequis](#prérequis)
- [Installation](#installation)
- [Utilisation](#utilisation)
  - [Glisser-déposer](#glisser-déposer-le-plus-simple)
  - [Ligne de commande](#ligne-de-commande)
  - [Options](#options)
- [Exemple de sortie](#exemple-de-sortie)
- [Comprendre le format WDA](#comprendre-le-format-wda)
- [Vérifier que le décodage a réussi](#vérifier-que-le-décodage-a-réussi)
- [Dépannage](#dépannage)
- [Fonctionnement interne](#fonctionnement-interne)

---

## Fonctionnalités

- 🔓 **Déchiffrement automatique** du XOR propriétaire des fichiers WDA.
- 🧩 **Décompilation complète** de toutes les sections : sorts, maps, objets (+ item pods), **créatures**, **creature groups / hives** (temps de spawn), téléporteurs, clans, quêtes, et données « misc » (apparences, icônes, effets visuels).
- 🔎 **Filtre par nom** (`-Filter Griroesh`) pour n'extraire qu'un monstre/objet précis.
- 🖱️ **Glisser-déposer** : aucune installation, aucun compilateur.
- ✅ **Auto-détection** chiffré / déjà déchiffré, avec diagnostic en cas d'échec.

---

## Prérequis

- **Windows** avec **PowerShell** (Windows PowerShell 5.1 intégré, ou [PowerShell 7+](https://github.com/PowerShell/PowerShell)).
- Aucune dépendance externe, aucune compilation.

---

## Installation

Copiez simplement le dossier `WDA-Tools/` quelque part. Il contient :

| Fichier | Rôle |
|---|---|
| `Decompiler-WDA.bat` | Lanceur glisser-déposer |
| `wda-decompile.ps1` | Le décompilateur |
| `README.md` | Ce fichier |

---

## Utilisation

### Glisser-déposer (le plus simple)

Glissez un fichier `.WDA` sur **`Decompiler-WDA.bat`**.

Le résultat est écrit **à côté** du `.wda` : `<fichier>.wda.decompiled.txt`.

### Ligne de commande

```powershell
# Tout décompiler
pwsh -File wda-decompile.ps1 "T4C Edit.WDA"

# N'extraire qu'un monstre / objet précis
pwsh -File wda-decompile.ps1 "T4C Edit.WDA" -Filter Griroesh

# Choisir le fichier de sortie
pwsh -File wda-decompile.ps1 "T4C Edit.WDA" -Out dump.txt

# Forcer le mode si l'auto-détection se trompe
pwsh -File wda-decompile.ps1 "T4C Edit.WDA" -Crypt off
```

### Options

| Option | Effet |
|---|---|
| `-Filter <texte>` | N'affiche que les sorts/objets/créatures/creature groups dont le nom contient `<texte>` (insensible à la casse). |
| `-Crypt auto\|on\|off` | `auto` (défaut) : essaie chiffré puis clair. `on` : force le déchiffrement XOR. `off` : traite le fichier comme déjà déchiffré. |
| `-Out <fichier>` | Fichier de sortie (défaut : `<entrée>.decompiled.txt`). |

---

## Exemple de sortie

```text
================ CREATURES (...) ================
[creature]
  binded ID = 22546
  ID (as text) = "Griroesh"
  name = "[2848]Griroesh"
  endurance = 46   agility = 46   intelligence = 57
  resist: air=103 earth=103 water=103 fire=103 dark=103 light=5000
  level = 35   health points = 710   dodge = 150   armor class = 17.000000
  XP per hit = 4.440000   XP per death = 1575.000000
  attack 1: damage="1d45+33" attack level=430 percentage=100 spell ID=0 cast range=0 to 0
  dropped item 1: item 40082 (1.00% chances)
  ...

================ CREATURE GROUPS / HIVES (...) ================
[creature group]
  minimum spawn time = 900   (seconds)
  maximum spawn time = 1100   (seconds)
  number of spawns = 6
  range = 1
  name = "Griroesh"
  creature 1's ID (as text) = "Griroesh"
  spawn position 1 = 1096,157,1
  spawn position 2 = 1131,159,1
```

> 💡 **Temps de respawn** : un monstre réapparaît après un délai tiré au hasard entre `minimum spawn time` et `maximum spawn time` (en **secondes**). Ici : entre 900 s (15 min) et 1100 s (18 min 20).

---

## Comprendre le format WDA

- **Chiffrement** : XOR octet par octet avec une clé de **3418 octets** qui se répète (`octet[i] ^= clé[i % 3418]`). La clé est intégrée dans le script.
- **Structure** : **purement séquentielle**, sans table d'offsets. Pour atteindre une section, il faut avoir lu correctement toutes les précédentes. Ordre exact :

  1. En-tête (5 octets)
  2. **Spells**
  3. **Maps** (bitmap de collision, ignoré au décodage)
  4. **Items** + Item Pods
  5. **Creatures**
  6. **Creature groups / Hives** ← *temps de spawn / respawn des monstres*
  7. **Area Links** (téléporteurs)
  8. **Clans**
  9. **Quest Flags**
  10. Bloc **misc** optionnel : Appearance Items/Monsters, Item Locations, Spell Icons, Visual Effects

- Tous les entiers sont en **little-endian**. Les chaînes sont préfixées d'une **longueur sur 4 octets** (sans terminateur nul), encodées en **Windows-1252**.

> ℹ️ Un WDA de monde vide pèse **≥ ~50 octets**. Un `.wda` de 8 octets (ex. un `NPCS.wda` vide) n'est **pas** un fichier de données de monde : l'outil le signale et s'arrête proprement.

---

## Vérifier que le décodage a réussi

À la fin, l'outil affiche un **SUMMARY** :

```text
==================== SUMMARY ====================
spells=...  maps=...  items=...  creatures=...  hives=...
consumed 1,066,900 / 1,066,946 bytes  (remainder 46)
```

- **`remainder` proche de 0** → parsing complet réussi. ✅
- **`remainder` important** ou message *« PARSING STOPPED at byte … »* → désalignement (voir Dépannage).

---

## Dépannage

| Symptôme | Cause probable / solution |
|---|---|
| `too small to be a world-data WDA` | Le fichier fait moins de ~50 octets : c'est un stub vide ou un autre type de fichier. Rien à décompiler. |
| `Auto-detect: neither mode parsed to completion` | L'outil affiche jusqu'où il est allé dans chaque mode. Essayez `-Crypt on` puis `-Crypt off`. |
| `PARSING STOPPED at byte N` | Le format diffère à partir de l'octet N (variante du serveur). La sortie partielle est quand même écrite ; notez l'octet et la dernière section affichée. |
| Caractères accentués bizarres | Les chaînes sont en Windows-1252 ; ouvrez la sortie dans un éditeur qui respecte cet encodage. |

---

## Fonctionnement interne

`wda-decompile.ps1` reproduit fidèlement, en PowerShell, la séquence de lecture
du loader natif du serveur (`CWDAUtils::LoadWDA` → `ReadListSpell`,
`GetMapInfo`, `ReadListItems`, `ReadListCreature`, `ReadListHives`,
`ReadListLinkArea`, `ReadListClan`, `ReadQuestFlag`, puis le bloc misc).

Les primitives de lecture (`get_dword`, `get_word`, `get_byte`, `get_long`,
`get_short`, `get_double`, `get_string`) sont portées à l'identique, ce qui
garantit que l'outil lit les octets exactement comme le serveur.
