import 'package:flutter/material.dart';
import 'account_management_screen.dart';
import 'category_management_screen.dart';
import 'budgets_screen.dart';
import '../services/database_service.dart';

class SettingsScreen extends StatefulWidget {
  final ThemeMode themeMode;
  final String currencySymbol;
  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<String> onCurrencyChanged;

  const SettingsScreen({
    super.key,
    required this.themeMode,
    required this.currencySymbol,
    required this.onThemeChanged,
    required this.onCurrencyChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late ThemeMode _selectedTheme;
  late String _selectedCurrency;

  static const List<Map<String, String>> _currencies = [
    const {'label': 'Euro (€)', 'symbol': '€'},
    const {'label': 'Dollar (\$)', 'symbol': '\$'},
    const {'label': 'Franc CFA (CFA)', 'symbol': 'CFA'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedTheme = widget.themeMode;
    _selectedCurrency = widget.currencySymbol;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paramètres'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSectionTitle('Apparence'),
          Card(
            child: Column(
              children: [
                _buildThemeTile(
                  title: 'Système',
                  subtitle: 'Suivre le thème du téléphone',
                  value: ThemeMode.system,
                ),
                const Divider(height: 0),
                _buildThemeTile(
                  title: 'Clair',
                  subtitle: 'Forcer le thème clair',
                  value: ThemeMode.light,
                ),
                const Divider(height: 0),
                _buildThemeTile(
                  title: 'Sombre',
                  subtitle: 'Forcer le thème sombre',
                  value: ThemeMode.dark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionTitle('Devise'),
          Card(
            child: Column(
              children: _currencies.map((currency) {
                final symbol = currency['symbol']!;
                return Column(
                  children: [
                    RadioListTile<String>(
                      title: Text(currency['label']!),
                      value: symbol,
                      groupValue: _selectedCurrency,
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _selectedCurrency = value);
                        widget.onCurrencyChanged(value);
                      },
                    ),
                    if (currency != _currencies.last)
                      const Divider(height: 0),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionTitle('Données'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Gérer les catégories'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CategoryManagementScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 0),
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Gérer les comptes'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AccountManagementScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 0),
                ListTile(
                  leading: const Icon(Icons.savings_outlined),
                  title: const Text('Budgets'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BudgetsScreen(
                          currencySymbol: widget.currencySymbol,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionTitle('Réinitialisation'),
          Card(
            color: Colors.red.withOpacity(0.05),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.delete_forever, color: Colors.red),
                  title: const Text(
                    'Réinitialiser les données',
                    style: TextStyle(color: Colors.red),
                  ),
                  subtitle: const Text(
                    'Supprime toutes les dépenses et budgets, réinsère les catégories/comptes par défaut.',
                  ),
                  onTap: _confirmResetData,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmResetData() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmer la réinitialisation'),
        content: const Text(
          'Cela supprimera toutes les dépenses et budgets, puis réinsérera les catégories et comptes par défaut. Cette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await DatabaseService.instance.resetAllData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Données réinitialisées'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la réinitialisation : $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  Widget _buildThemeTile({
    required String title,
    required String subtitle,
    required ThemeMode value,
  }) {
    return RadioListTile<ThemeMode>(
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      groupValue: _selectedTheme,
      onChanged: (mode) {
        if (mode == null) return;
        setState(() => _selectedTheme = mode);
        widget.onThemeChanged(mode);
      },
    );
  }
}

