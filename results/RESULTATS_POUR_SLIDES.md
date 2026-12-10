# LBM-MNAR sur les votes de l'Assemblée : 2018 et 2025

Document de passation pour préparer les slides et le texte oral de la partie « résultats / 2025 »
(environ 2 min, présentation beamer en français, faite avec Manon).
Tout ce qui suit a été calculé dans ce dépôt, en R.

Article reproduit : Frisch, Leger & Grandvalet (2022), *Learning from missing data with the
Binary Latent Block Model* (LBM avec données manquantes MNAR), section sur l'Assemblée nationale 2018.

---

## 1. Ce qui a été fait

1. **Implémentation du modèle en R.** Une petite partie est en C++ (Rcpp + OpenMP) pour la vitesse : `R/lbm_mnar.R` et `src/lbm_mnar.cpp`.
   - Même critère variationnel J et mêmes approximations de Taylor d'ordre 2 que le code des auteurs.
   - Optimisation par ascension par blocs :
     - L-BFGS-B, avec gradients exacts, pour les paramètres gaussiens, μ et π ;
     - formules fermées pour σ², α et β ;
     - mises à jour champ moyen pour les classes τ et η.
   - Pourquoi du C++ : les ≈ 560 000 cellules manquantes × 196 blocs doivent être sommées à chaque évaluation. En R pur, c'est trop lent. Les cellules observées restent en R, avec des matrices creuses.
2. **2018.** Données de l'article : 576 députés × 1 256 scrutins. On a ajusté le MNAR 14 × 14, le modèle retenu par l'article.
3. **2025.** On a construit la matrice nous-mêmes à partir de data.assemblee-nationale.fr (17ᵉ législature, scrutins de 2025).
   - **614 lignes :** une ligne par député, remplaçants compris. NA quand la personne n'était pas députée ce jour-là (siège tenu par un autre, ou membre du gouvernement).
   - **Mises au point de vote ignorées**, comme dans l'article.
   - **Scrutins tirés au sort :** l'année compte 4 422 scrutins, et on en tire **1 256 au hasard** (graine 2025). C'est la même taille qu'en 2018, ce qui rend la comparaison juste et garde un temps de calcul raisonnable.
4. **Comparaison MNAR / MAR et petite grille sur K et L en 2025**, avec choix du modèle par ICL (section 3).

Codage des données : 1 = pour, −1 = contre, 0 = manquant (abstention, non-votant ou absent), NA = non applicable.

| | 2018 | 2025 |
|---|---|---|
| Députés (lignes) | 576 | 614 |
| Scrutins utilisés | 1 256 (tous) | 1 256 tirés parmi 4 422 |
| Pour / Contre / Manquant | 5,9 % / 8,5 % / **85,5 %** | 12,5 % / 14,7 % / **72,8 %** |
| Groupes politiques | 9 | 12 |

## 2. Le modèle, en bref

- Les députés sont regroupés en K classes et les scrutins en L classes. Le bloc (k, l) a une probabilité de « pour » π_kl.
- Le manque n'est **pas aléatoire** (MNAR). La probabilité de voter dépend de quatre effets :
  - A_i : propension du député i à voter (sa présence) ;
  - **B_i : propension du député i à se déplacer surtout quand il vote pour** (B > 0) ou **surtout quand il vote contre** (B < 0) ;
  - C_j : attractivité du scrutin j ;
  - D_j : le scrutin j attire surtout ses partisans (D > 0) ou ses opposants (D < 0).
- Formules :
  - P(pour) = π_kl · expit(μ + A_i + B_i + C_j + D_j)
  - P(contre) = (1 − π_kl) · expit(μ + A_i − B_i + C_j − D_j)
- **Le MAR est le même modèle sans B ni D :** le fait de voter n'y dépend plus du sens du vote.
- ν_A et ν_B, sur les figures, sont les estimations (moyennes variationnelles) de A_i et B_i.

## 3. Choix du modèle : ICL (2025)

L'ICL est le critère J, moins l'entropie des classes, moins une pénalité de type BIC (nombre de paramètres × log n).
- **Plus il est haut, mieux c'est.**
- Il ne se compare que sur les mêmes données.
- Il récompense un modèle qui explique bien les votes **avec des classes nettes et peu de paramètres**.

| Modèle 2025 | ICL | Écart au meilleur | Itérations | Temps |
|---|---|---|---|---|
| **MNAR 18 × 18** | −370 111 | **meilleur** | 19 | 50 min |
| MNAR 14 × 14 | −371 113 | −1 002 | 22 | 71 min |
| MNAR 10 × 10 | −375 203 | −5 092 | 21 | 17 min |
| MAR 19 × 23 (meilleur MAR de l'article en 2018) | −379 344 | −9 233 | 24 | 78 min |
| MAR 14 × 14 | −380 462 | −10 351 | 40 | 118 min |

Pour 2018, on n'a ajusté que le MNAR 14 × 14 (ICL −252 710), le modèle de l'article. Le MNAR 3 × 5, un test rapide, fait −261 580.

**Conclusions :**
1. **Le MNAR bat le MAR quelle que soit la taille.** Même le MAR à 19 × 23 reste environ 9 200 points sous le MNAR. Le gain vient du mécanisme du manque, pas du nombre de classes. C'est le même message que l'article pour 2018.
2. **K et L : l'ICL monte encore jusqu'à 18** (10 → 14 : +4 100 ; 14 → 18 : +1 000).
   - Le gain diminue, mais le maximum n'est pas trouvé.
   - 1 000 points, c'est petit devant l'écart MNAR/MAR (9 fois moins) : il n'y a pas de grosse découverte à attendre.
3. **On garde le MNAR 14 × 14 pour toutes les figures.** Il est comparable à 2018 (même taille que l'article), plus lisible, et à seulement environ 1 000 points d'ICL du meilleur.

**Limites à assumer à l'oral :** chaque ajustement prend environ 1 h sur un portable.
- On n'a testé que K = L ∈ {10, 14, 18} en MNAR et 2 tailles en MAR. On n'a pas fait de vraie grille, et une seule initialisation par modèle.
- On n'a pas comparé « meilleur MNAR contre meilleur MAR » sur une grille complète.
- 2025 repose sur un tirage de 1 256 scrutins sur 4 422.

Phrase proposée par Anne-Laure pour la slide (à adapter) :
> « On a testé MNAR avec K = L ∈ {10, 14, 18} et MAR 14 × 14 et 19 × 23 : le meilleur ICL est MNAR 18 × 18, et le MNAR bat le MAR quelle que soit la taille. Le temps de calcul (≈ 1 h par modèle) ne permettait pas une comparaison complète ; nos figures utilisent 14 × 14, comme l'article. »

**À propos de « ICL > J » dans les tableaux :** ce n'est pas une erreur. J contient l'entropie des lois gaussiennes variationnelles, qui est négative quand les variances sont petites. Inutile d'en parler.

## 4. Résultats : 2018 contre 2025 (MNAR 14 × 14)

### Chiffres clés

| | 2018 | 2025 | Lecture |
|---|---|---|---|
| μ (niveau de participation de base) | −2,55 | −1,34 | on vote plus en 2025 (72,8 % de manquants contre 85,5 %) |
| σ²_A (variance de la présence des députés) | 1,46 | 0,88 | |
| **σ²_B (variance de l'effet « je vote quand je suis pour/contre »)** | **1,42** | **0,017** | **l'effet MNAR des députés disparaît presque en 2025** |
| σ²_C (attractivité des scrutins) | 1,17 | 0,84 | |
| σ²_D (scrutin qui attire ses partisans/opposants) | 1,87 | 0,46 | |
| ARI entre classes et groupes politiques | **0,11** | **0,67** | en 2018 les classes sont homogènes politiquement mais LaREM est découpée en 9 classes (ce qui fait chuter l'ARI) ; en 2025 une classe ≈ un groupe |
| R² de ν_B expliqué par le groupe (ANOVA) | **78 %** | 6 % | en 2018, l'effet MNAR est une affaire de groupe |
| R² de ν_A expliqué par le groupe | 8 % | 28 % | en 2025, c'est la présence qui dépend du groupe |

Définitions :
- **ARI** (indice de Rand ajusté) : il vaut 1 si les classes sont exactement les groupes, et 0 si l'accord n'est pas meilleur que le hasard.
- **R² de l'ANOVA** : part de la variance de ν expliquée par l'appartenance au groupe, via `lm(nu ~ groupe)`. Tous les tests F sont significatifs.

### ν_B moyen par groupe

- **2018, opposition positive :** LR +0,64, UDI-AGIR +0,60, GDR +0,47, SOC +0,46, FI +0,42.
- **2018, majorité négative :** MODEM −0,94, **LaREM −1,36**.
- **2025 :** tous les groupes sont entre −0,06 et +0,06.

Lecture pour 2018 :
- L'opposition se déplace surtout pour voter **pour** (ses propres amendements).
- La majorité LaREM se déplace surtout pour voter **contre** (les amendements de l'opposition).

C'est exactement le mécanisme MNAR décrit dans l'article. En 2025, sans majorité absolue, cet effet a presque disparu. Ce qui distingue les groupes, c'est leur **présence** (ν_A) :
- les plus présents : RN +0,58 et LFI +0,38 ;
- les plus absents : LIOT −1,10, GDR −1,13, NI −1,17, DR −0,63.

### Classes de députés (MNAR 14 × 14, de gauche à droite)

**2018 : classes homogènes politiquement, mais une classe ≠ un groupe (ARI 0,11).** L'ARI est bas parce que LaREM est découpée en 9 classes, pas parce que les classes mélangent la gauche et la droite.
- La gauche (SOC, FI, GDR) forme **une seule classe** de 94 députés.
- **LaREM est éclatée en 9 classes** : 2 à 10, souvent avec du MODEM. Elles se distinguent par *les scrutins auxquels ils assistent*, pas par leur position politique.
- Ensuite viennent UDI-AGIR (+ LT, LR) et 3 classes LR (dont une avec 8 NI).

**2025 : les classes suivent les groupes (ARI 0,67).**

| # | Composition | n |
|---|---|---|
| 1 | LFI 69, GDR 12 | 85 |
| 2 | ECOS 36, GDR 6 | 45 |
| 3 | SOC 67 | 67 |
| 4 | LIOT 10 | 14 |
| 5 | EPR 62 | 73 |
| 6 | EPR 16, DEM 6 | 24 |
| 7 | EPR 17, HOR 8 | 27 |
| 8 | DEM 22, LIOT 3 | 27 |
| 9 | HOR 13, EPR 8, DR 3, LIOT 3 (mixte) | 29 |
| 10 | DR 12, LIOT 7 | 24 |
| 11 | HOR 9, DR 3, EPR 2 | 15 |
| 12 | DR 37 | 39 |
| 13 | RN 18, UDR 16 | 37 |
| 14 | RN 106 | 108 |

- La gauche est nette (LFI+GDR, ECOS, SOC) et la droite aussi (DR, RN, RN+UDR).
- **Le centre (EPR, DEM, HOR) se mélange sur plusieurs classes**, avec des bouts de DR et de LIOT : c'est le « socle commun ».

### Version 18 × 18 (meilleur ICL), figures disponibles

Le 18 × 18 affine sans changer l'histoire.
- **Chiffres :** μ = −1,33 ; σ²_A = 0,87, σ²_B = 0,019, σ²_C = 0,83, σ²_D = 0,44 (quasi identiques au 14 × 14) ; ARI 0,72 (contre 0,67), R² de ν_B par groupe 15 %, R² de ν_A par groupe 27 %.
- **Ce qu'il apporte :** il **sépare l'UDR du RN** (une classe UDR 17), coupe la gauche écologiste en 2 classes ECOS/GDR et LIOT en 2 classes, et isole EPR en 2 classes (17 et 77).
- **Ce qui ne change pas :** le centre reste mélangé (DEM 20 ; DEM + HOR ; DR 8, EPR 6, HOR 5, LIOT 4 ; HOR 17 ; HOR 8, DR 3), et une mini-classe de 2 députés (EPR 1, HOR 1) apparaît. **Le message 2018/2025 est le même.**

Classes 2025 en 18 × 18, de gauche à droite :

| # | n | Composition |
|---|---|---|
| 1 | 72 | LFI 69 |
| 2 | 28 | ECOS 16, GDR 11 |
| 3 | 30 | ECOS 22, GDR 5 |
| 4 | 66 | SOC 66 |
| 5 | 12 | LIOT 9, NI 2 |
| 6 | 16 | LIOT 9, DEM 4, NI 2 |
| 7 | 17 | EPR 17 |
| 8 | 89 | EPR 77 |
| 9 | 24 | DEM 20 |
| 10 | 2 | EPR 1, HOR 1 |
| 11 | 10 | DEM 7, HOR 2, EPR 1 |
| 12 | 27 | DR 8, EPR 6, HOR 5, LIOT 4 |
| 13 | 21 | HOR 17, EPR 4 |
| 14 | 12 | HOR 8, DR 3 |
| 15 | 43 | DR 43 |
| 16 | 18 | UDR 17 |
| 17 | 107 | RN 105 |
| 18 | 20 | RN 19 |

**Recommandation :** garder le 14 × 14 dans le corps, pour la comparaison directe avec 2018 au même nombre de blocs.
- Option A : mettre `matrice_2025_18x18.png` en annexe (« avec le meilleur modèle selon l'ICL »).
- Option B : la montrer à l'oral pour dire « même avec plus de classes, l'histoire ne change pas, on gagne juste UDR séparé du RN ».

### Classes nettes ?

Mesure : entropie des appartenances. 0 veut dire que chaque député est sûr à 100 % de sa classe.

| | H(τ) députés | H(η) scrutins | députés avec proba max < 0,9 |
|---|---|---|---|
| 2018 MNAR 14 × 14 | 42,5 | 27,0 | 42 / 576 |
| 2025 MNAR 14 × 14 | 83,2 | 16,6 | 70 / 614 |
| 2025 MAR 14 × 14 | 98,4 | 60,9 | 96 / 614 |

Les classes sont très nettes dans tous les cas. Le MAR est moins net, surtout pour les scrutins.

ARI classes/groupes des autres modèles 2025 : MNAR 10 × 10 0,67 ; MNAR 18 × 18 0,72 ; MAR 14 × 14 0,70 ; MAR 19 × 23 0,69.
**Le MAR retrouve donc les groupes aussi bien.** Sa faiblesse est l'ICL, c'est-à-dire l'ajustement aux données, pas la lisibilité des classes.

## 4 bis. Nos résultats 2018 sont-ils ceux de l'article ?

**Oui pour la structure et les conclusions, mais pas à l'identique.** Comparaison avec la fig. 11 et le texte de la section 7 de l'article, même modèle MNAR 14 × 14 :

| | Article (fig. 11) | Nous |
|---|---|---|
| Gauche (SOC, FI, GDR, LT) | 2 classes (0 : 62 députés ; 1 : 15) | 1 classe de 94, qui absorbe aussi 9 LR et 7 LaREM peu présents |
| Droite | LR en 2 classes (11 et 101), UDI-AGIR en 1 classe (22), 1 petite classe mixte (10) | UDI-AGIR en 1 classe (28), LR en 3 classes (38, 33, 31 avec 8 NI) |
| Majorité LaREM/MODEM | 8 classes (6 à 13) | 9 classes (5 à 13) |
| Scrutins A et B | textes du gouvernement : majorité pour, opposition contre | idem (π ≈ 0,99 côté majorité, 0,02 à 0,24 côté opposition) |
| Scrutin C | amendements de l'opposition, pour à gauche et à droite, contre côté majorité | majorité contre (π ≈ 0,26), opposition pour (0,83), surtout la droite |
| ν_B (fig. 12) | opposition > 0, LaREM/MODEM < 0 ; ANOVA très significative | idem : LR +0,64, gauche ≈ +0,45, LaREM −1,36 ; R² = 78 % |
| Choix MNAR 14 × 14 par ICL | grille complète, MNAR 14 × 14 contre MAR 19 × 23 | **non refait sur 2018** : nous avons repris leur 14 × 14 |

**Pourquoi ce n'est pas identique :**
- L'EM variationnel ne trouve qu'un optimum local, et nous n'avons fait qu'une seule initialisation (spectrale).
- Notre optimiseur est différent : ascension par blocs (L-BFGS sur les paramètres continus, formules fermées ailleurs), alors que les auteurs passent tout dans L-BFGS.
- Ces deux points font que les frontières entre classes voisines bougent : le découpage de la gauche, de LR et de LaREM. Les grandes oppositions, les blocs de scrutins et l'effet MNAR, elles, sont retrouvées.

**Figure :** `matrice_2018_article.png`, notre 2018 dans la présentation de l'article.
- Nos couleurs habituelles : bleu = pour, rouge = contre, gris clair = manquant. Les traits noirs séparent les classes.
- Classes numérotées de 0 à 13 avec leurs groupes, « SOC(29) FI(17)… ».
- Scrutins A à N : A et B approuvés par la majorité, C = amendements approuvés par l'opposition.
- Utile pour une slide « on retrouve l'article », à côté de la figure de l'article.

## 5. Les figures

Les figures sont dans `results/figures/slides/` (PNG, 300 dpi, libellés en français). Le .tex utilise `\graphicspath{{figures/}}` : il faut copier les PNG dans `figures/`.

**Plan de slides choisi par Anne-Laure.** Sur les slides de graphes, **seulement le graphe**, sans texte : l'explication va à l'oral ou en annexe.
- Corps : « résultats 2018 » (`matrice_2018.png`), « résultats 2025 » (`matrice_2025.png`), « propensions » (`propensions.png`).
- Annexe :
  - `classes_groupes.png` ;
  - une slide **tableau** MNAR contre MAR, avec les valeurs, sans graphe ;
  - éventuellement `icl_2025.png` pour la grille.

| Fichier | Ce qu'il montre | Comment le lire |
|---|---|---|
| `matrice_2018.png`, `matrice_2025.png` | La matrice des votes réordonnée par classe de députés (lignes) et de scrutins (colonnes) : bleu = pour, rouge = contre, gris clair = manquant. Bande de couleur des groupes à gauche, étiquettes des classes à droite. C'est l'équivalent de la fig. 11 de l'article. | Les blocs homogènes sont les classes. En 2018, une seule bande de gauche, et LaREM découpée en nombreuses bandes qui diffèrent surtout par le gris (présence). En 2025, des bandes qui suivent les couleurs de groupes, beaucoup moins de gris. |
| `propensions.png` | Nuage ν_A (présence) contre ν_B (vote pour ou contre), un point par député, coloré par groupe, une facette par année. Le titre de facette donne les variances. C'est l'équivalent de la fig. 12 de l'article. | En 2018, les groupes sont séparés verticalement : opposition en haut (B > 0), LaREM en bas (B < 0). En 2025, tout est écrasé sur B ≈ 0 (σ²_B = 0,017), et l'étalement est horizontal (présence). |
| `classes_groupes.png` | Pour chaque classe de députés, sa composition en groupes politiques (2018 et 2025). | Visualise l'ARI : en 2018 des classes LaREM partout, en 2025 une classe ≈ un groupe sauf au centre. |
| `matrice_2025_18x18.png` | Même chose que `matrice_2025.png`, avec le MNAR 18 × 18, le meilleur ICL. Les classes de moins de 5 députés n'ont pas d'étiquette. | UDR séparé du RN, gauche plus découpée, centre toujours mélangé. |
| `classes_groupes_18x18.png`, `propensions_18x18.png` | Les mêmes figures, avec 2018 en 14 × 14 et 2025 en 18 × 18. | La version 18 × 18 des propensions est quasi identique : les ν ne dépendent presque pas de K et L. |
| `matrice_2018_article.png` | Notre 2018 dans la présentation de la fig. 11 de l'article, pour comparer côte à côte (voir 4 bis). Script `scripts/10_matrice_article.R`. | Même lecture que la figure de l'article. |
| `icl_2025.png` | ICL de chaque modèle 2025 moins celui du meilleur (points : MNAR bleu, MAR orange). | Plus près de 0, mieux c'est. Les MNAR sont tous devant les MAR, et 18 > 14 > 10. |
| `icl_2018.png` | Même chose pour 2018 (2 modèles seulement : 14 × 14 et 3 × 5). | Peu utile. |
| `hemicycles_2018_2025.png`, `participation_groupes.png`, `participation_oui.png` | Figures sur les données brutes (déjà faites pour la partie données). | — |

## 6. Message principal (pour le texte oral)

1. **En 2018, le manque raconte une histoire politique.** Avec une majorité absolue, l'opposition vient voter pour ses amendements et LaREM vient les rejeter. Le modèle MNAR le capte dans ν_B, qui est expliqué à 78 % par le groupe. Les classes reflètent ensuite surtout *qui est présent quand* : LaREM éclatée, ARI 0,11.
2. **En 2025, ce mécanisme a disparu.** Il n'y a plus de majorité absolue : σ²_B passe de 1,42 à 0,017. On vote plus (73 % de manquants contre 86 %), et les classes retrouvent les groupes politiques (ARI 0,67). Seul le centre reste mélangé.
3. **Le MNAR reste quand même meilleur que le MAR en 2025** (ICL, environ 9 000 points d'écart, même face au MAR 19 × 23). Les effets propres aux scrutins (σ²_D = 0,46) et la présence restent informatifs.
4. **Limite :** le temps de calcul (≈ 1 h par modèle) a limité la recherche de K et L. L'ICL préfère encore un peu plus de classes (18 × 18), mais l'interprétation ne change pas.

Ce qu'il ne faut **pas** affirmer :
- que 18 × 18 est le « vrai » meilleur modèle : on n'a pas testé au-delà ;
- que le MAR donne de mauvaises classes : son ARI est similaire ;
- de causalité sur les raisons politiques : c'est une interprétation.

## 7. Où sont les choses (pour vérifier)

- **Ajustements :** `results/fits/<année>_<mnar|mar>_K<K>_L<L>.rds` ; journaux dans `results/logs/`.
- **Tableau ICL :** `results/tables/icl.csv`.
- **Scripts :**
  - `scripts/04_fit_votes.R` : un ajustement ;
  - `08_fit_grid.R` : la grille ;
  - `09_icl_figure.R` : le tableau et la figure ICL ;
  - `07_slide_figures_model.R` (lancé avec `14 14` par défaut, ou `14 14 18 18` pour la version 2025 en 18 × 18) : les matrices, les propensions, `classes_groupes` et tous les chiffres de la section 4 ;
  - `06_slide_figures_data.R` : les figures sur les données brutes.
