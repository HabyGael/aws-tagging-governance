# Gouvernance par les balises AWS : trouver, arrêter et résilier des ressources

🇬🇧 [English version](README.md)

## Le problème
Dans un compte AWS partagé, des dizaines d'instances tournent côte à côte pour différents projets et environnements. Sans convention de balisage, personne ne sait à qui appartient quoi, les coûts ne peuvent pas être répartis par projet, et des serveurs oubliés continuent de tourner. Dans ce lab (AWS re/Start, lab 188), j'ai utilisé les **balises** pour trouver des ressources, agir dessus en masse et appliquer une règle de gouvernance simple : **chaque instance doit avoir une balise `Environment`, sinon elle est résiliée**.

## Ce que j'ai fait
1. **Interroger les instances par balise** avec l'AWS CLI et JMESPath (`Project`, `Environment`, `Version`)
2. **Arrêter puis redémarrer** toutes les instances de développement d'un projet grâce à un filtre de balises
3. **Écrire mon propre script Bash**, [`terminate-noncompliant.sh`](scripts/terminate-noncompliant.sh), pour appliquer la règle de balisage. Le lab fournissait un script PHP ; le défi permettait une autre approche, je l'ai donc écrit en Bash avec l'AWS CLI
4. **Contourner une région bloquée** avec un deuxième script, [`stop-start-by-tags.sh`](scripts/stop-start-by-tags.sh), quand le script du lab a planté

## Comment fonctionne la règle « balise ou résiliation »

![Logique de décision](diagram.fr.png)

Le script compare deux listes : **toutes** les instances du sous-réseau, et celles qui **ont** une balise `Environment`. La différence, ce sont les instances non conformes. Rien n'est résilié sans une confirmation humaine.

## Étape par étape

### 1. Trouver des ressources par balise
Une seule commande CLI avec JMESPath renvoie seulement l'information utile (ID, zone de disponibilité, Project, Environment, Version) pour les instances d'un projet et d'un environnement :

![Filtre par balises](captures/01-filter-by-tags.png)

### 2. Arrêter par balise dans toutes les régions
Le script `stopinator` du lab parcourt chaque région AWS et arrête les instances qui correspondent aux balises :

![Stopinator dans les régions](captures/02-stopinator-regions.png)

### 3. Appliquer la règle avec mon script
Mon script liste les 7 instances du sous-réseau, trouve les 5 qui ont une balise `Environment` et identifie **2 instances non conformes**. Il demande une confirmation avant d'agir :

![Exécution du script](captures/05-tag-or-terminate-run.png)

Après confirmation, seules les 2 instances non conformes sont résiliées (`shutting-down`). Les 5 instances conformes ne sont pas touchées :

![Résultat de la résiliation](captures/06-terminate-result.png)

## Un vrai problème résolu
La deuxième fois que j'ai fait le lab, le script `stopinator` a planté immédiatement.

| Étape | Ce qui s'est passé |
|---|---|
| **Symptôme** | `UnauthorizedOperation`, statut 403, sur `ec2:DescribeInstances`, *« with an explicit deny in a service control policy »*, dans la région `ap-south-1`. Aucune instance arrêtée. |
| **Cause** | Le script parcourt toutes les régions et commence par `ap-south-1`, que le compte du lab bloque avec une **politique de contrôle des services (SCP)**. L'erreur PHP arrête tout le script, qui n'atteint jamais `us-east-1`, où se trouvent mes instances. |
| **Correctif** | J'ai ciblé uniquement `us-east-1` avec l'AWS CLI, ce que j'ai ensuite transformé en [`stop-start-by-tags.sh`](scripts/stop-start-by-tags.sh). |
| **Vérification** | Les deux instances de développement sont passées à `Stopping` ; les autres sont restées `Running`. |

![Refus explicite de la SCP](captures/03-scp-explicit-deny.png)

![Instances en cours d'arrêt](captures/04-instances-stopping.png)

Lors de ce deuxième passage, j'ai ensuite lancé l'étape « balise ou résiliation » sur le sous-réseau : deux instances ont fini en `Terminated`, les autres ont continué de tourner.

![Instances résiliées](captures/07-instances-terminated.png)

**Ce que j'en retiens :** un `Deny` explicite dans une SCP l'emporte sur toutes les permissions, même celles d'un administrateur. Et un script qui parcourt plusieurs régions devrait gérer les erreurs région par région au lieu de s'arrêter à la première.

## Pourquoi les balises comptent

| Usage | Exemple |
|---|---|
| **Répartition des coûts** | Ventiler la facture par projet, département ou environnement dans Cost Explorer |
| **Automatisation** | Arrêter les serveurs de développement chaque soir, les redémarrer chaque matin |
| **Gouvernance** | Trouver et retirer les ressources qui ne respectent pas la convention de l'entreprise |
| **Contrôle d'accès** | Politiques IAM qui n'autorisent des actions que sur les ressources portant une balise donnée |

Une balise, c'est une **clé** (la catégorie, ex. `Environment`) et une **valeur** (ex. `development`). Une convention commune est essentielle : si une équipe écrit `Dev` et une autre `development`, les filtres et les scripts ratent des ressources sans rien signaler.

## Scripts

| Script | Ce qu'il fait |
|---|---|
| [`terminate-noncompliant.sh`](scripts/terminate-noncompliant.sh) | Résilie, après confirmation, les instances d'un sous-réseau sans balise `Environment` |
| [`stop-start-by-tags.sh`](scripts/stop-start-by-tags.sh) | Arrête ou démarre les instances qui portent une balise `Project` et une balise `Environment`, dans une seule région |

```bash
./scripts/terminate-noncompliant.sh subnet-0123456789abcdef0
./scripts/stop-start-by-tags.sh stop ERPSystem development us-east-1
```

Les deux scripts passent [ShellCheck](https://www.shellcheck.net/). Les captures montrent la version exécutée pendant le lab, qui affichait ses messages en français.

## Ce que je ferais différemment en production
- Imposer les balises obligatoires **dès la création** avec des **politiques de balises** (AWS Organizations) ou une SCP, plutôt que résilier après coup
- Détecter les ressources non conformes en continu avec **AWS Config** (règle `required-tags`)
- Planifier les arrêts et démarrages avec **EventBridge Scheduler** ou **AWS Instance Scheduler** plutôt qu'à la main
- Ne jamais résilier automatiquement sans délai de grâce : baliser d'abord l'instance, prévenir son propriétaire, puis résilier
- Gérer les erreurs région par région dans les scripts multirégions

---
*Projet réalisé dans le cadre du programme AWS re/Start. L'énoncé du lab et les scripts PHP fournis appartiennent à AWS ; ce dépôt contient mes propres scripts et mes résultats.*
