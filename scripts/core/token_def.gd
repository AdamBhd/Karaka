class_name TokenDef
extends Resource
## Un jeton : un mot du langage du joueur.
## La catégorie est le symbole terminal que la grammaire utilise.
##
## Deux familles :
##  - les mots-clés (keyword = true) : toujours disponibles, gratuits, illimités (ennemi, moi, si, ;, ->A...)
##  - les cartes : piochées dans le deck (actions, modificateurs, conditions, boucles, fonctions...)

@export var id: StringName
@export var label: String = ""
@export var category: String = ""
@export_multiline var description: String = ""
@export var keyword: bool = false

# ACTION
@export var effect: String = ""           # damage, shield, heal
@export var value: int = 0
@export var burn: int = 0

# CIBLE
@export var target_mode: String = ""      # front (= cible sélectionnée), all, self

# MODIF
@export var multiplier: float = 1.0
@export var self_damage: int = 0

# COND
@export var condition: String = ""        # low_hp, burning, shielded, reg_a

# BOUCLE
@export var repeat: int = 1

# STORE / REG
@export var register: String = ""         # A, B

# FUNC : corps de la fonction (ids des jetons, mots-clés compris)
@export var body: Array[StringName] = []
