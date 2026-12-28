# Hogwarts Legacy Access

[English](README.md)

Mod d'accessibilité pour **Hogwarts Legacy : L'Héritage de Poudlard** (PC, Steam). Il permet de jouer avec un lecteur d'écran et au son, sans voir l'écran.

Le mod dit ce qu'un joueur voyant verrait : menus, objets proches, chemin, ennemis, énigmes, portraits. **Il informe, il ne joue pas à votre place** : il ne vise pas, ne résout pas les énigmes et ne révèle pas ce que le jeu cache.

## Sommaire

1. État du mod
2. Ce qu'il faut
3. Installation
4. Premier démarrage
5. Toutes les touches
6. Les menus
7. Se déplacer et trouver son chemin
8. Les combats
9. La furtivité
10. Le vol et les courses
11. Les énigmes et les mini-jeux
12. La Salle sur Demande et les animaux
13. Images, films et portraits
14. Les sons du mod
15. Les réglages
16. Les langues
17. En cas de problème
18. Limites connues
19. Désinstallation
20. Pour les développeurs
21. Licences et droits

## 1. État du mod

Le mod est en développement.

Vu dans le jeu :

- le mod se charge et parle avec NVDA ;
- la langue est reconnue ;
- les options d'accessibilité et la licence se passent au clavier ;
- la création du personnage fonctionne jusqu'au bout.

Le reste a été écrit à partir des fichiers du jeu et vérifié par des tests automatiques. Une grande partie **n'a pas encore été confirmée en jouant** : combats, vol, énigmes et suivi des personnages notamment. Vos retours et le journal du jeu sont donc précieux (voir partie 17).

## 2. Ce qu'il faut

- Windows et Hogwarts Legacy, version Steam.
- **UE4SS**, l'outil qui charge les mods dans ce type de jeu. Version utilisée ici : 4.0.0.
- Un lecteur d'écran. NVDA est celui qui a été testé. Le mod passe par la bibliothèque Prism, qui choisit la meilleure sortie vocale disponible.
- Un clavier et une souris, ou une manette (voir partie 5).
- Un casque ou des écouteurs : beaucoup de sons indiquent une direction.

## 3. Installation

Fermez le jeu avant de commencer.

Le dossier où tout se passe s'appelle ici « dossier du programme ». Dans le dossier du jeu, c'est `Phoenix\Binaries\Win64`, celui qui contient `HogwartsLegacy.exe`.

1. Téléchargez `UE4SS_v4.0.0.zip` sur la [page d'UE4SS 4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) et extrayez-le dans le dossier du programme. Vous devez y trouver le fichier `dwmapi.dll` et le dossier `ue4ss`.
2. Réglez UE4SS comme pour les essais de ce mod, avec un éditeur de texte comme le Bloc-notes :
   - dans `ue4ss\UE4SS-settings.ini`, sous `[EngineVersionOverride]`, écrivez `MajorVersion = 4` et `MinorVersion = 27` ;
   - dans `ue4ss\Mods\mods.txt`, remplacez chaque `1` en fin de ligne par `0`. Cela désactive les mods fournis avec UE4SS, dont celui-ci n'a pas besoin.
3. Téléchargez `HogwartsLegacyAccess-VERSION.zip` dans la [dernière version](https://github.com/blal1/HogwartsLegacyAccess/releases/latest) et extrayez-le dans `ue4ss\Mods`.
4. Vérifiez que `ue4ss\Mods\HogwartsLegacyAccess` contient :
   - les dossiers `Scripts`, `Localization` et `Sounds` ;
   - le fichier vide `enabled.txt`, qui active le mod ;
   - dans `Scripts`, les fichiers `hla_bridge.dll` et `prism.dll`.
5. Lancez votre lecteur d'écran, puis le jeu.

Pour mettre à jour, fermez le jeu et recopiez le dossier par-dessus l'ancien. Si vous avez modifié `Scripts\config.lua`, gardez-en une copie, car il sera remplacé.

Si vous travaillez depuis le dossier du projet, `python scripts/deploy.py` fait cette copie (voir partie 20).

## 4. Premier démarrage

- Le mod dit « Hogwarts Legacy Access, numéro de version, chargé. F9 pour l'aide ».
- S'il annonce aussi que des fonctions sont en panne, une mise à jour du jeu a sans doute changé quelque chose.
- **F9 est la touche à retenir** : l'aide change selon l'endroit (menu, carte, vol, énigme, jeu normal).

Le jeu possède son propre lecteur de menus et ses propres options d'accessibilité. Le mod les complète. Si vous entendez chaque texte deux fois, coupez la lecture des menus du jeu et gardez votre lecteur d'écran.

## 5. Toutes les touches

Le mod n'utilise que des touches que le jeu laisse libres pendant la partie.

### Pendant le jeu

- **Page suivante** : élément proche suivant.
- **Page précédente** : élément proche précédent.
- **F5** : santé, magie ancestrale, sorts, discrétion, hauteur en vol.
- **Alt + F5** : lieu, heure, collections de la région.
- **F6** : objectif de la quête, direction et distance.
- **Alt + F6** : description complète de la quête.
- **F7** : allumer ou éteindre le guidage sonore.
- **F8** : se tourner vers l'élément choisi ou l'objectif.
- **F9** : aide.
- **Suppr** : répéter le dernier message.
- **Alt + Page précédente** et **Alt + Page suivante** : relire les messages passés.

### Sans souris

La souris n'est pas nécessaire pendant le jeu :

- **Flèches** : tourner la caméra. C'est une touche du jeu, le mod la laisse passer.
- **Entrée** : clic gauche, donc lancer de base. Maintenez-la pour un clic maintenu.
- **Contrôle droit**, maintenu : clic droit, donc viser. Il marche aussi dans les menus quand une aide demande un clic droit.
- **F1 à F4** : changer de groupe de sorts, à la place de la molette. Ce sont des touches du jeu.
- Pendant l'apprentissage d'un sort, les **flèches** tracent la forme.
- Avec Wingardium Leviosa, les **flèches haut et bas** lèvent et baissent l'objet.

Dans les menus, Entrée valide l'élément choisi, comme avant.

### Dans les menus

- **Flèches haut et bas** : se déplacer.
- **Flèches gauche et droite** : régler un curseur ou changer une valeur.
- **Entrée** : valider.
- **Page précédente** et **Page suivante** : relire les messages passés.
- **Suppr** : répéter.
- **F9** : lire tout l'écran, puis les touches utiles.

### Avec une manette

Le jeu utilise déjà tous les boutons. Le mod se sert donc du **bouton de la carte**, le petit bouton à gauche du centre (Affichage ou View). Pressé seul, il ouvre toujours la carte, au moment où vous le relâchez. **Maintenu avec un autre bouton**, il donne les touches du mod :

- **Gauche et droite** de la croix : élément proche précédent ou suivant ; dans un menu, messages passés.
- **Haut** : allumer ou éteindre le guidage sonore.
- **Bas** : se tourner vers l'élément choisi ou l'objectif. Deux fois : regarder droit vers lui.
- **A** : objectif, direction et distance.
- **Y** : description complète de la quête.
- **X** : santé, magie ancestrale, sorts.
- **B** : lieu, heure, collections.
- **Clic du stick gauche** : répéter.
- **LB et RB** : relire les messages passés.
- **Menu** (Start) : aide.

Le jeu ne reçoit pas ces combinaisons. Les sticks et les gâchettes restent au jeu : vous pouvez marcher en même temps.

Dans les menus, sans le bouton de la carte :

- **Croix directionnelle** : se déplacer, régler un curseur.
- **A** : valider l'élément choisi avec la croix. Si vous n'avez rien choisi, A reste au jeu.
- **B** : retour, comme d'habitude dans le jeu.

Les aides du mod parlent de la manette ou du clavier selon ce que vous venez d'utiliser.

Manette PlayStation : A est Croix, B est Rond, X est Carré, Y est Triangle. Activez **Steam Input** pour cette manette dans les propriétés du jeu sur Steam, sinon le mod risque de ne pas la voir.

Si le mod dit « Manette connectée », les touches sont prêtes. Sinon, il ne voit pas la manette et le jeu garde tous ses boutons. Pour tout désactiver, mettez `gamepad = false` dans `config.lua`.

Les touches normales du jeu fonctionnent toujours. Quand une action est possible, le mod annonce la touche du jeu à utiliser.

## 6. Les menus

- Les flèches parcourent les boutons visibles dans l'ordre de lecture.
- Le mod dit aussi ce que l'écran montre sans mot : sélectionné, verrouillé, nouveau, vide.
- Les boutons à maintenir et les confirmations sont pris en charge par Entrée.

### Création du personnage

Les visages, coiffures, sourcils, marques, yeux et lunettes ont une description. Les couleurs indiquées sont approximatives. Le prénom et le nom se tapent au clavier.

### Guide du sorcier pendant un tutoriel

Le jeu bloque parfois la page : les onglets et la touche de sortie ne font rien tant qu'une étape n'est pas faite. Le mod le dit et relit l'étape, par exemple « Sélectionnez le menu Défis ». Choisissez alors ce bouton avec les flèches et Entrée.

### Carte

- **Gauche et droite** : changer de liste, entre feux de Cheminette, quêtes et lieux.
- **Haut et bas** : choisir.
- **Entrée** : voyager, suivre la quête ou guider vers le lieu.

Seuls les feux de Cheminette déjà débloqués permettent de voyager.

### Menu des sorts

Le jeu demande normalement de glisser les sorts à la souris. Avec le mod :

1. Entrée sur un sort le prend.
2. Haut et bas choisissent sa touche.
3. Entrée le place.

### Roue des outils

Les flèches font le tour des huit places : potions, plantes, montures.

## 7. Se déplacer et trouver son chemin

### Savoir ce qui est autour

Page suivante parcourt la liste de ce qui est proche. Chaque annonce donne le nom, l'état, l'action possible, la direction, la distance et la place dans la liste.

- L'objectif de la quête vient en premier, s'il est repéré par le jeu.
- Viennent ensuite les autres éléments, du plus proche au plus loin.
- Les choses sans nom passent après, et les portraits à la fin.
- La portée est de 40 mètres à pied et de 300 mètres en vol.
- Les pots, caisses et paniers sont regroupés : seul le plus proche de chaque sorte est cité.

Attendre plus de six secondes refait la liste.

### Le guidage sonore

1. Choisissez un élément avec Page suivante. Sans choix, la cible est l'objectif de la quête.
2. Appuyez sur F7.
3. Tournez-vous jusqu'à entendre le son bien au centre.

Comment lire ce son :

- il vient du côté où il faut aller ;
- aigu : vous êtes en face ;
- normal : la direction est devant vous, sur le côté ;
- grave : il faut faire demi-tour.

Le guide suit les pas de la personne à rejoindre ou l'itinéraire du jeu. S'il n'y en a pas, il cherche un passage au sol, puis indique la ligne droite, et il le dit. Dans ce dernier cas, il peut y avoir un mur ou une falaise sur le trajet.

F8 tourne la caméra vers la prochaine étape du chemin. Appuyez une deuxième fois dans les cinq secondes pour regarder droit vers l'élément choisi, même s'il est en hauteur. C'est utile avant de lancer Accio sur un objet posé sur une corniche.

### Suivre un personnage

Quand la quête demande de suivre quelqu'un, le guidage démarre seul dès que cette personne marche.

- Il suit ses pas, même autour d'un obstacle.
- Il annonce les rebords à monter ou à descendre.
- Il prévient quand la personne est à plus de 12 mètres, car certaines quêtes échouent si on s'éloigne trop.
- F7 l'arrête.

### Sortir de la zone d'une quête

Le jeu lance alors un compte à rebours. Le mod dit le temps restant et guide vers l'endroit d'où vous venez, ou vers la personne à suivre.

### Une étape sans repère

Certaines étapes n'ont aucun repère, même pour un joueur voyant : il faut chercher. Le mod le dit. Utilisez alors Page suivante pour savoir ce qui est autour.

### Dangers et obstacles à pied

- Son de pierre : vous marchez contre un obstacle.
- Son de chute : il y a un vide de plus de deux mètres devant. Plus il est grave, plus la chute est dangereuse.
- Un son particulier signale ce qui peut être escaladé.
- Le mod annonce aussi l'eau, les échelles et les moments où le jeu vous déplace.

## 8. Les combats

- Début et fin du combat, nombre d'ennemis restants, nom de l'ennemi visé.
- Un grognement vient de la direction de l'ennemi qui attaque.
- **Son métallique** : l'attaque peut être bloquée avec Protego.
- **Souffle d'air** : il faut esquiver.
- **Petit tic aigu** : c'est le moment parfait.
- Couleur ou type de bouclier ennemi, ennemi vulnérable, phases des boss.
- Un tic quand un sort est de nouveau prêt, plus aigu de la touche 1 à la touche 4.
- Alerte de santé à 50, 25 et 10 pour cent.
- Magie ancestrale prête, objets à lancer, attaques au sol.

## 9. La furtivité

- Annonce du sortilège de Désillusion, actif ou non.
- Annonce de qui devient méfiant, et dans quelle direction.
- Des tics indiquent les gardes proches : **aigu, il regarde vers vous ; grave, il vous tourne le dos**.
- Dans la liste des éléments proches, chaque ennemi est donné avec son orientation.
- Entrée et sortie des zones interdites.

## 10. Le vol et les courses

- Début et fin du vol, vol stationnaire ou en avant, hauteur, réserve d'accélération.
- Son de pierre pour un obstacle droit devant.
- Zones où le vol est interdit, avec leur compte à rebours.

En course, le prochain anneau s'entend dans sa direction :

- aigu : il est plus haut que vous ;
- grave : il est plus bas ;
- deux fois plus rapide : il est droit devant.

Le mod ne pilote jamais.

## 11. Les énigmes et les mini-jeux

Près d'une énigme, F9 explique la règle, les touches et les sons. Règle commune : **plus le son est aigu, plus vous êtes près de la bonne position**.

### Serrures (Alohomora)

- L'anneau extérieur s'entend à gauche, l'anneau intérieur à droite.
- Tournez-les par petites pressions.
- Quand les deux sont en place, lâchez tout et attendez deux secondes.
- En difficulté Histoire, le jeu peut ouvrir la serrure automatiquement avec F.

### Clés volantes

Le son suit la clé. Appuyez sur Espace à la double note.

### Porte aux serpents

Le cadran du haut s'entend à gauche, celui du bas à droite. Le temps est limité.

### Télescope

Ne bougez pas la souris. Le zoom s'entend au centre, la rotation du côté où il faut tourner.

### Apprentissage des sorts

Le mod annonce la forme, puis chaque direction. Appuyez sur la flèche de la direction dite, deux flèches ensemble pour une diagonale. La direction reste jusqu'à la flèche suivante. À la cloche, appuyez sur la touche annoncée.

### Plateau d'Attraction (cours de sortilèges)

Accio attire la balle tant que le sort est maintenu. Une balle relâchée roule encore un peu.

- Un tic suit la balle. Plus il est aigu et rapide, plus elle est près du bord.
- Le mod dit la zone atteinte : 10, 20, 30 ou 50 points.
- Le son d'alerte signale les derniers centimètres avant la chute.
- À l'arrêt, le mod donne les points de la balle, pour vous et pour l'adversaire.

Le mod ne dit pas quand relâcher : c'est le jeu.

### Autres

- Épreuves de Merlin : règle et progression des neuf sortes.
- Portes d'arithmancie : les images des dés et des portes sont décrites.
- Cloches, portes à pendule, cubes à symboles, papillons, plateformes, statues et ponts à réparer.
- Chambres au trésor, passages cachés, murs de lumière, salle d'échecs et dalles qui cassent.

## 12. La Salle sur Demande et les animaux

- Placement des objets et budget disponible.
- Contenu et temps restant des chaudrons et des pots.
- État des animaux : mâle ou femelle, faim, brossage, produit à récolter.
- Aide pendant la capture d'un animal.

## 13. Images, films et portraits

- **Films de l'histoire** : quinze ont une description minutée.
- **Démonstrations muettes** des sorts, talents et leçons : 94 descriptions.
- **Papiers illustrés et cartes au trésor** : décrits quand on les ouvre.
- **Portraits animés** : les 136 portraits sont décrits.

Pour un portrait, arrêtez-vous devant, à moins de quatre mètres. La description est lue une fois, puis de nouveau au plus tôt cinq minutes après. Les portraits à moins de quinze mètres figurent aussi à la fin de la liste des éléments proches.

## 14. Les sons du mod

Les sons sont des fichiers WAV dans `HogwartsLegacyAccess\Sounds`. Vous pouvez en remplacer un par un autre WAV du même nom. Pour les écouter tranquillement avant de jouer, ouvrez-les depuis ce dossier.

### Orientation

- `guide` : direction à suivre.
- `arrived` : arrivée, réussite.
- `wall` : obstacle.
- `edge` : vide devant.
- `climb` : on peut grimper.
- `ladder` : échelle.
- `ring` : anneau d'une course.

### Éléments proches

- `person`, `beast`, `enemy` : personne, animal, ennemi.
- `chest`, `door`, `item`, `plant` : coffre, porte, objet, plante.
- `place`, `puzzle` : lieu ou divers, élément d'énigme.
- `interact` : une action est possible.

### Combat et furtivité

- `parry` : bloquer.
- `dodge` : esquiver.
- `alert` : danger ou soupçon.
- `sentry` : garde proche.
- `health` : santé basse.
- `boost` : ennemi vulnérable, réserve pleine.

### Énigmes

- `right` et `wrong` : juste, faux.
- `tick` : moment ou étape.
- `crack` et `broken` : dalle qui craque, dalle cassée.

## 15. Les réglages

Ouvrez `HogwartsLegacyAccess\Scripts\config.lua` avec un éditeur de texte comme le Bloc-notes. Changez la valeur après le signe égal, enregistrez, puis relancez le jeu. Gardez la virgule à la fin de la ligne. `true` veut dire oui, `false` veut dire non.

### Lecture

- `read_subtitles` : lire les sous-titres. Non par défaut, car les dialogues ont des voix.
- `read_pickups` : objets, argent, collections. Oui.
- `read_targets` : nom de l'ennemi visé. Oui.
- `read_demos` : décrire les démonstrations muettes. Oui.
- `read_portraits` : décrire un portrait quand on s'arrête devant. Oui.
- `read_prompts` : dire l'action possible et sa touche. Oui.
- `read_legend` : dire les touches d'un nouvel écran. Oui.
- `gamepad` : touches du mod à la manette. Oui.
- `mouse_keys` : Entrée, Contrôle droit et flèches à la place de la souris. Oui.
- `move_cursor` : placer le curseur de la souris sur le bouton choisi dans la Salle sur Demande. Oui.

### Combat

- `parry_tones` : sons pour bloquer et esquiver. Oui.
- `cooldown_sound` : tic quand un sort est prêt. Oui.
- `combat_info` : début, fin, ennemis restants, magie ancestrale. Oui.
- `attack_sounds` : grognement de l'ennemi qui attaque. Oui.
- `health_alerts` : alertes de santé. Oui.

### Déplacement

- `wall_sound` : son contre un obstacle. Oui.
- `edge_warning` : son avant un vide. Oui.
- `follow_auto` : guidage automatique pour suivre quelqu'un. Oui.
- `scan_range` : portée de la liste à pied, en mètres. 40.
- `guide_interval_ms` : temps entre deux sons du guide, en millisecondes. 450. Le minimum est 200.

### Vol

- `flight_info` : annonces de vol. Oui.
- `flight_obstacles` : son avant un obstacle. Oui.
- `race_sound` : son du prochain anneau. Oui.
- `flight_scan_range` : portée de la liste en vol, en mètres. 300.

### Furtivité, énigmes et monde

- `stealth_info` : annonces de furtivité. Oui.
- `stealth_sounds` : tics des gardes. Oui.
- `puzzle_help` : explications et progression des énigmes. Oui.
- `world_events` : fantômes, papillons, feux d'artifice et autres événements. Oui.

### Général

- `sound_volume` : volume des sons du mod, de 0 à 1. 0.5. Le séparateur est un point, pas une virgule.
- `debug` : écrire dans le journal tout ce qui est dit. Oui.

## 16. Les langues

Le mod suit la langue du jeu : allemand, anglais, arabe, chinois simplifié, chinois traditionnel, coréen, espagnol, français, italien, japonais, polonais, portugais et russe. L'anglais sert de secours.

Chaque fois que c'est possible, le mod reprend le texte du jeu lui-même. Les textes propres au mod sont dans `Localization`, un dossier par langue. Hormis le français et l'anglais, les traductions n'ont pas été relues par des personnes dont c'est la langue maternelle.

## 17. En cas de problème

### Le mod ne parle pas

1. Vérifiez que le lecteur d'écran est lancé avant le jeu.
2. Vérifiez la présence de `dwmapi.dll`, du dossier `ue4ss` et du fichier `enabled.txt`.
3. Vérifiez que `hla_bridge.dll` et `prism.dll` sont dans `Scripts`. Un antivirus peut les avoir retirés.

### Une touche ne répond pas

- La fenêtre du jeu doit être active.
- Sur certains ordinateurs portables, il faut tenir la touche Fn pour les touches F5 à F9.

### Un menu est bloqué ou un objet n'a pas de nom

Appuyez sur F9, écoutez l'écran, puis notez où vous êtes et ce que vous avez fait. Le journal contient le reste.

### Le journal

Le fichier est `ue4ss\UE4SS.log`, dans le dossier du programme. Il est réécrit à chaque lancement : **copiez-le avant de relancer le jeu**.

- `[HLA] SAY` : ce que le mod a dit.
- `ERROR` : une erreur du mod.
- `no name:` : un objet sans nom connu.
- `route:` : le chemin choisi par le guide.
- `slow:` : une action du mod qui a pris plus de 30 millisecondes. Utile si le jeu ralentit.

Avant de l'envoyer à quelqu'un, sachez qu'il peut contenir votre pseudo et le nom de votre personnage.

### Le jeu se ferme tout seul

Faites d'abord vérifier les fichiers du jeu par Steam. Puis essayez sans le mod en renommant `enabled.txt`. Si le jeu se ferme encore, le mod n'en est pas la cause.

## 18. Limites connues

- Les **scènes jouées par le moteur du jeu** n'ont pas d'audiodescription. Leurs dialogues ont des voix.
- Trois papiers n'ont pas d'image dans les fichiers du jeu, donc pas de description.
- Le minutage des descriptions de films a été calculé à partir des sous-titres et n'a pas encore été vérifié à l'oreille.
- Les couleurs de la création de personnage sont approximatives.
- Une mise à jour du jeu peut casser une partie du mod.
- La manette n'a pas encore été essayée dans le jeu. Seules les manettes vues par Windows comme des manettes Xbox fonctionnent avec le mod.

## 19. Désinstallation

- **Enlever seulement ce mod** : supprimez `ue4ss\Mods\HogwartsLegacyAccess`.
- **Enlever aussi UE4SS** : supprimez `dwmapi.dll` et le dossier `ue4ss`. Cela retire tous les mods qui l'utilisent.

Le mod ne remplace aucun fichier du jeu.

## 20. Pour les développeurs

### Fonctionnement

- UE4SS charge `Scripts/main.lua`, qui lance `app.lua` dans le fil du jeu.
- Les modules Lua lisent l'état du jeu et réagissent à ses fonctions.
- `hla_bridge.dll`, écrit en C++, surveille le clavier, joue les sons et transmet la parole à `prism.dll`.

**Règle essentielle** : tout le Lua s'exécute dans le fil du jeu. `RegisterKeyBind`, `ExecuteWithDelay`, `ExecuteAsync` et `LoopAsync` sont interdits, car ils ont vraisemblablement causé des plantages. Un test le vérifie.

### Dossiers du projet

- `mod/HogwartsLegacyAccess` : le mod (scripts, langues, sons).
- `native` : le code C++ du pont.
- `lib/prism` : la bibliothèque de sortie vocale.
- `third_party/lua` : Lua, pour le pont et les tests.
- `scripts` : construction, déploiement et outils d'analyse.
- `Tests` : tests hors du jeu.
- `docs` : notes techniques, dont `docs/game-api.md`.
- `project_status.md` : ce qui est fait, vérifié et à faire.

### Modules principaux

- Parole et textes : `speech`, `loc`, `text`.
- Accès protégé au jeu : `game`, `world`.
- Menus : `menus`, `buttons`, `screens`, `looks`, `spellmenu`, `wheel`, `travel`, `places`.
- Orientation : `scan`, `things`, `parts`, `guide`, `walk`, `portraits`, `events`.
- Action : `hud`, `interact`, `combat`, `stealth`, `flight`, `puzzles`, `shapes`, `rooms`, `care`, `scenes`.
- Réglages et touches : `config`, `keys`.

### Construire, tester, installer

Il faut Python 3 et GCC (`gcc` et `g++`) dans le PATH.

```
python scripts/build.py
build/lua.exe Tests/run.lua
build/lua.exe Tests/chaos.lua
python scripts/deploy.py
```

- `build.py` construit `hla_bridge.dll` et `lua.exe`.
- `run.lua` contient les tests. `chaos.lua` fait tourner tout le mod face à un jeu qui répond n'importe quoi.
- `deploy.py` relance les tests, puis copie le mod dans le jeu, qui doit être fermé. Le chemin du jeu est écrit au début du script : adaptez-le.

### Ajouter un texte

Chaque fichier `Localization/<langue>/Mod.txt` contient une ligne par texte : clé, tabulation, texte, tabulation, commentaire. Les treize langues doivent avoir les mêmes clés et les mêmes repères `{0}`, `{1}`. `scripts/addloc.py` ajoute un texte dans toutes les langues à la fois, et les tests vérifient l'ensemble.

### Ne pas publier

- Le dossier `decompiled`, les images et les films extraits du jeu.
- `sounds-local`, qui contient des sons d'un autre jeu.
- `recon-records`.

## 21. Licences et droits

- Projet de fan, sans lien avec Warner Bros. Games, Portkey Games ou Avalanche Software.
- **Prism** est sous licence MPL 2.0. Sa licence et ses mentions sont dans `lib/prism` et sont copiées avec le mod.
- **Lua** et **UE4SS** gardent chacun leur propre licence.
- `sounds-local` contient des sons de Manamon, qui appartiennent à VGStorm. Ils servent uniquement sur l'ordinateur de l'auteur et **ne doivent jamais être distribués**.
- Le mod lui-même est sous [licence MIT](LICENSE).
