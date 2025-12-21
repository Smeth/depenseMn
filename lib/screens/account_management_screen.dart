import 'package:flutter/material.dart';
import '../models/account.dart';
import '../services/database_service.dart';
import '../widgets/color_picker.dart';
import '../widgets/icon_picker.dart';

class AccountManagementScreen extends StatefulWidget {
  const AccountManagementScreen({super.key});

  @override
  State<AccountManagementScreen> createState() => _AccountManagementScreenState();
}

class _AccountManagementScreenState extends State<AccountManagementScreen> {
  final _nameController = TextEditingController();
  final _typeController = TextEditingController();
  final _colorController = TextEditingController();
  final _iconController = TextEditingController();

  List<Account> _accounts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    setState(() => _loading = true);
    final db = DatabaseService.instance;
    final accs = await db.getAllAccounts();
    if (!mounted) return;
    setState(() {
      _accounts = accs;
      _loading = false;
    });
  }

  Future<void> _showAccountDialog({Account? account}) async {
    if (account != null) {
      _nameController.text = account.name;
      _typeController.text = account.type;
      _colorController.text = account.color;
      _iconController.text = account.icon;
    } else {
      _nameController.clear();
      _typeController.clear();
      _colorController.clear();
      _iconController.clear();
    }

    await showDialog(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(account == null ? 'Nouveau compte' : 'Modifier le compte'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nom',
                        prefixIcon: Icon(Icons.label),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _typeController.text.isEmpty ? null : _typeController.text,
                      decoration: const InputDecoration(
                        labelText: 'Type',
                        prefixIcon: Icon(Icons.category),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                        DropdownMenuItem(value: 'Carte bancaire', child: Text('Carte bancaire')),
                        DropdownMenuItem(value: 'Compte bancaire', child: Text('Compte bancaire')),
                        DropdownMenuItem(value: 'Wave', child: Text('Wave')),
                        DropdownMenuItem(value: 'Orange Money', child: Text('Orange Money')),
                        DropdownMenuItem(value: 'Autre', child: Text('Autre')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          _typeController.text = value;
                          setDialogState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (iconContext) => AlertDialog(
                            title: const Text('Sélectionner une icône'),
                            content: IconPicker(
                              selectedIcon: _iconController.text.isEmpty ? null : _iconController.text,
                              onIconSelected: (icon) {
                                _iconController.text = icon;
                                setDialogState(() {});
                                Navigator.pop(iconContext);
                              },
                            ),
                          ),
                        );
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Icône',
                          prefixIcon: _iconController.text.isEmpty
                              ? const Icon(Icons.emoji_emotions)
                              : Text(
                                  _iconController.text,
                                  style: const TextStyle(fontSize: 24),
                                ),
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                        ),
                        child: Text(
                          _iconController.text.isEmpty ? 'Appuyer pour sélectionner' : '',
                          style: TextStyle(
                            color: _iconController.text.isEmpty
                                ? Colors.grey
                                : Colors.black,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (colorContext) => AlertDialog(
                            title: const Text('Sélectionner une couleur'),
                            content: ColorPicker(
                              selectedColor: _colorController.text.isEmpty ? null : _colorController.text,
                              onColorSelected: (color) {
                                _colorController.text = color;
                                setDialogState(() {});
                                Navigator.pop(colorContext);
                              },
                            ),
                          ),
                        );
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Couleur',
                          prefixIcon: _colorController.text.isEmpty
                              ? const Icon(Icons.color_lens)
                              : Container(
                                  width: 24,
                                  height: 24,
                                  margin: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: _parseColor(_colorController.text),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.grey.shade300),
                                  ),
                                ),
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                        ),
                        child: Text(
                          _colorController.text.isEmpty ? 'Appuyer pour sélectionner' : _colorController.text,
                          style: TextStyle(
                            color: _colorController.text.isEmpty
                                ? Colors.grey
                                : Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (_nameController.text.trim().isEmpty ||
                        _typeController.text.trim().isEmpty ||
                        _colorController.text.trim().isEmpty ||
                        _iconController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Veuillez remplir tous les champs'),
                        ),
                      );
                      return;
                    }
                    final db = DatabaseService.instance;
                    final acc = Account(
                      id: account?.id,
                      name: _nameController.text.trim(),
                      type: _typeController.text.trim(),
                      color: _colorController.text.trim(),
                      icon: _iconController.text.trim(),
                      createdAt: account?.createdAt ?? DateTime.now(),
                    );
                    if (account == null) {
                      await db.insertAccount(acc);
                    } else {
                      await db.updateAccount(acc);
                    }
                    if (mounted) {
                      Navigator.pop(context);
                      _loadAccounts();
                    }
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Color _parseColor(String hex) {
    try {
      final hexCode = hex.replaceAll('#', '');
      return Color(int.parse('FF$hexCode', radix: 16));
    } catch (_) {
      return Colors.grey;
    }
  }

  Future<void> _deleteAccount(Account account) async {
    final db = DatabaseService.instance;
    await db.deleteAccount(account.id!);
    _loadAccounts();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _typeController.dispose();
    _colorController.dispose();
    _iconController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comptes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAccountDialog(),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAccounts,
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: _accounts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final account = _accounts[index];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.grey.shade200,
                        child: Text(account.icon),
                      ),
                      title: Text(account.name),
                      subtitle: Text('${account.type} • ${account.color}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _showAccountDialog(account: account),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteAccount(account),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

