# Retours de mes playtests

## Ce que je veux

Plusieurs problèmes vus en jouant. Découpe-les en tâches séparées.

### 1. Le bouclier sur moi reste toujours à 0
Le compteur de bouclier dans l'en-tête ne bouge jamais. C'est déjà la tâche T-003 (tour en deux phases) : ne crée pas de doublon, monte-la en tête des priorités.

### 2. Des récompenses qui ne servent à rien
On peut me proposer des déblocages ou des reliques que je ne peux pas utiliser. Exemples dans le code actuel :
- le déblocage « Variables » ajoute la carte `A>0`, qui est une condition, alors que je n'ai peut-être pas encore débloqué les conditions (`si`) : la carte est injouable;
- la relique `cache_l1` (registres gardés entre les combats) peut sortir sans que j'aie les variables;
- la relique `pile_appels` (fonctions qui ne s'épuisent pas) peut sortir sans que j'aie les fonctions.

Règle que je veux : une récompense n'est jamais proposée si rien dans ma run ne permet de s'en servir, et une carte n'est jamais ajoutée à mon deck si je ne peux pas la jouer. Vérifie toutes les récompenses, pas seulement ces exemples.

### 3. Le début est trop dur
À moins de jouer parfaitement, c'est compliqué de passer les premiers combats. Un joueur moyen doit pouvoir passer les deux premiers combats sans jouer parfaitement, et le jeu peut devenir plus exigeant après. Je veux garder la profondeur et les gros combos possibles pour un joueur malin.

### 4. L'interface est surchargée
C'est dur de s'y retrouver. Explore une interface avec des onglets, un peu comme un IDE avec ses onglets de fichiers ou de classes (par exemple : combat, grammaire, deck, reliques). Regarde aussi comment c'est fait dans les jeux du même genre pour t'inspirer.

### 5. Plein écran
Je veux pouvoir jouer en plein écran si je le souhaite.

### 6. Les dégâts passent trop vite
Quand j'inflige ou que je prends des dégâts, l'animation est trop rapide : je n'ai pas le temps de voir ma vie ou celle de l'ennemi descendre.

## Ce que j'ai déjà décidé

- Le bouclier se remet à 0 au début de mon tour, comme maintenant.
- Le plein écran est une option : le jeu démarre en fenêtre.

## Ce que je ne veux pas

- Pas de refonte de l'interface sans m'avoir montré les options avant (point 4).
- Pas de changement de règles du jeu pour régler la difficulté sans mon accord (point 3) : ajuster des chiffres, oui; changer une mécanique, non.

## Décisions à me soumettre avant de coder

- **Point 3 :** propose-moi 2 ou 3 façons de rendre le début plus accessible (par exemple : ennemis plus faibles au début, plus de PV, un meilleur deck de départ, des récompenses plus fortes au premier combat), avec ce que l'équilibrage et le joueur noob mesurent pour chacune.
- **Point 4 :** propose-moi 2 ou 3 maquettes d'organisation de l'écran (captures ou schémas), avec les jeux dont elles s'inspirent. Garde en tête la version mobile.

## Priorité

1. Bouclier (T-003) et dégâts trop rapides : les deux touchent l'affichage du tour, à faire ensemble ou à la suite.
2. Récompenses inutiles.
3. Plein écran.
4. Difficulté du début, après ma décision.
5. Interface, après ma décision.
