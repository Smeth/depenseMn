/// Utilitaires pour la gestion des devises avec codes ISO
class CurrencyUtils {
  /// Mapping des codes ISO vers les symboles d'affichage
  static const Map<String, String> isoToSymbol = {
    'XOF': 'CFA',
    'EUR': '€',
    'USD': '\$',
  };

  /// Mapping des symboles vers les codes ISO
  static const Map<String, String> symbolToIso = {
    'CFA': 'XOF',
    '€': 'EUR',
    '\$': 'USD',
  };

  /// Liste des devises disponibles avec leurs labels
  static const List<Map<String, String>> currencies = [
    {'label': 'Franc CFA (CFA)', 'symbol': 'CFA', 'iso': 'XOF'},
    {'label': 'Euro (€)', 'symbol': '€', 'iso': 'EUR'},
    {'label': 'Dollar (\$)', 'symbol': '\$', 'iso': 'USD'},
  ];

  /// Convertit un symbole en code ISO
  static String symbolToIsoCode(String symbol) {
    return symbolToIso[symbol] ?? 'XOF';
  }

  /// Convertit un code ISO en symbole d'affichage
  static String isoCodeToSymbol(String isoCode) {
    return isoToSymbol[isoCode] ?? isoCode;
  }

  /// Récupère le code ISO depuis un symbole ou retourne le symbole si déjà ISO
  static String getIsoCode(String symbolOrIso) {
    if (isoToSymbol.containsKey(symbolOrIso)) {
      return symbolOrIso; // C'est déjà un code ISO
    }
    return symbolToIso[symbolOrIso] ?? 'XOF';
  }

  /// Récupère le symbole d'affichage depuis un code ISO ou symbole
  static String getDisplaySymbol(String isoOrSymbol) {
    if (symbolToIso.containsKey(isoOrSymbol)) {
      return isoOrSymbol; // C'est déjà un symbole
    }
    return isoCodeToSymbol(isoOrSymbol);
  }
}

