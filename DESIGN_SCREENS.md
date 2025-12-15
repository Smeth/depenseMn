# 📱 Conception des Écrans - Application de Gestion de Dépenses

## 🎨 Vue d'ensemble du Design

L'application suit un design moderne et minimaliste avec une palette de couleurs cohérente basée sur Material Design 3.

### Palette de couleurs
- **Couleur primaire** : `#6366F1` (Indigo)
- **Couleur secondaire** : `#8B5CF6` (Violet)
- **Couleur de fond** : `#F8FAFC` (Gris très clair)
- **Couleur de texte primaire** : `#1E293B` (Gris foncé)
- **Couleur de texte secondaire** : `#64748B` (Gris moyen)
- **Couleur dépense** : `#EF4444` (Rouge)
- **Couleur revenu** : `#10B981` (Vert)

---

## 📄 Liste des Écrans

### 1. 🚀 Écran d'Onboarding (`onboarding_screen.dart`)

**Objectif** : Présenter l'application aux nouveaux utilisateurs

**Caractéristiques** :
- ✅ 3 pages avec animations fluides
- ✅ Indicateurs de progression animés
- ✅ Bouton "Passer" pour ignorer
- ✅ Bouton "Suivant" / "Commencer" selon la page
- ✅ Design avec icônes circulaires et dégradés

**Pages** :
1. **Gérez vos dépenses facilement** - Icône portefeuille
2. **Analysez vos habitudes** - Icône analytics
3. **Restez informé** - Icône notifications

**État** : ✅ Implémenté

---

### 2. 🏠 Écran d'Accueil (`home_screen.dart`)

**Objectif** : Afficher la liste des dépenses et le résumé

**Fonctionnalités** :
- ✅ **Résumé des dépenses** : Carte avec total, nombre de transactions, moyenne
- ✅ **Liste des dépenses** : Cartes avec détails (catégorie, compte, date, montant)
- ✅ **Recherche** : Barre de recherche pour filtrer par texte
- ✅ **Filtres avancés** : 
  - Filtre par catégorie
  - Filtre par compte
  - Filtre par date
- ✅ **Pull-to-refresh** : Rafraîchir la liste
- ✅ **Suppression** : Bouton de suppression sur chaque carte
- ✅ **Ajout rapide** : FloatingActionButton pour ajouter une dépense
- ✅ **État vide** : Message informatif quand aucune dépense

**Composants** :
- `ExpenseSummary` : Carte de résumé avec dégradé
- `ExpenseCard` : Carte de dépense avec icône, détails et montant
- Bottom sheet de filtres avec chips sélectionnables

**État** : ✅ Amélioré avec recherche et filtres

---

### 3. ➕ Écran d'Ajout/Édition de Dépense (`add_expense_screen.dart`)

**Objectif** : Permettre d'ajouter ou modifier une dépense

**Champs** :
- ✅ **Montant** : Champ numérique avec validation
- ✅ **Date** : Sélecteur de date
- ✅ **Catégorie** : Chips sélectionnables avec icônes
- ✅ **Compte** : Chips sélectionnables avec icônes
- ✅ **Description** : Champ texte optionnel (multiligne)

**Fonctionnalités** :
- ✅ Validation des champs
- ✅ Chargement des catégories et comptes depuis la base de données
- ✅ Sélection visuelle avec chips colorés
- ✅ Bouton "Enregistrer" avec style primaire

**État** : ✅ Implémenté

---

### 4. 📊 Écran de Statistiques (`statistics_screen.dart`)

**Objectif** : Afficher des analyses et statistiques des dépenses

**Fonctionnalités** :
- ✅ **Dépenses par catégorie** : 
  - Liste avec pourcentages
  - Barres de progression visuelles
  - Tri par montant décroissant
- ✅ **Dépenses récentes** : Liste des 5 dernières dépenses
- ✅ **État vide** : Message quand aucune donnée

**Composants** :
- Cartes avec graphiques linéaires
- Liste des dépenses récentes

**État** : ✅ Implémenté (peut être amélioré avec graphiques)

---

### 5. ⚙️ Écran de Paramètres (À créer)

**Objectif** : Gérer les paramètres de l'application

**Fonctionnalités prévues** :
- Gestion des catégories (ajouter, modifier, supprimer)
- Gestion des comptes (ajouter, modifier, supprimer)
- Paramètres de l'application
- Export des données
- Réinitialisation de l'application

**État** : ⏳ À implémenter

---

### 6. 📁 Écran de Gestion des Catégories (À créer)

**Objectif** : Permettre de gérer les catégories personnalisées

**Fonctionnalités prévues** :
- Liste des catégories
- Ajout de nouvelle catégorie (nom, icône, couleur)
- Modification d'une catégorie
- Suppression d'une catégorie (avec vérification)

**État** : ⏳ À implémenter

---

### 7. 💳 Écran de Gestion des Comptes (À créer)

**Objectif** : Permettre de gérer les comptes

**Fonctionnalités prévues** :
- Liste des comptes
- Ajout de nouveau compte (nom, type, icône, couleur)
- Modification d'un compte
- Suppression d'un compte (avec vérification)

**État** : ⏳ À implémenter

---

## 🎨 Composants UI Réutilisables

### 1. `ExpenseCard`
- Affiche une dépense avec icône de catégorie, détails et montant
- Supporte le tap et la suppression

### 2. `ExpenseSummary`
- Carte avec dégradé affichant le total, nombre de transactions et moyenne

### 3. `CategoryChip`
- Chip sélectionnable pour les catégories avec icône et couleur

### 4. `AccountChip`
- Chip sélectionnable pour les comptes avec icône et couleur

---

## 🔄 Navigation

```
Onboarding (première fois)
    ↓
Home (avec Bottom Navigation)
    ├── HomeScreen
    ├── StatisticsScreen
    └── (Futur: SettingsScreen)
        ├── CategoriesScreen
        └── AccountsScreen
```

---

## 📱 Responsive Design

- **Mobile** : Design optimisé pour smartphones
- **Tablette** : Layout adaptatif (à améliorer)
- **Desktop** : Support basique (à améliorer)

---

## 🎯 Améliorations Futures

1. **Graphiques avancés** : Utiliser `fl_chart` pour des graphiques interactifs
2. **Thème sombre** : Support du mode sombre
3. **Animations** : Ajouter des animations de transition
4. **Export PDF** : Générer des rapports PDF
5. **Synchronisation cloud** : Sauvegarder les données en ligne
6. **Notifications** : Rappels de budget
7. **Widgets** : Widgets pour l'écran d'accueil

---

## 📝 Notes de Design

- **Espacement** : Utilisation cohérente de `SizedBox` avec hauteurs standardisées (8, 16, 24, 32)
- **Bordures arrondies** : `BorderRadius.circular(12-20)` pour les cartes
- **Élévations** : Utilisation subtile des ombres (elevation: 2)
- **Typographie** : Hiérarchie claire avec différentes tailles de police
- **Couleurs** : Utilisation de `withValues(alpha: ...)` pour la transparence

---

**Dernière mise à jour** : Décembre 2024

