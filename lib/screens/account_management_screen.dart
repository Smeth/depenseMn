import 'package:flutter/material.dart';
import '../models/account.dart';
import '../services/database_service.dart';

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
        return AlertDialog(
          title: Text(account == null ? 'Nouveau compte' : 'Modifier le compte'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nom'),
                ),
                TextField(
                  controller: _typeController,
                  decoration: const InputDecoration(labelText: 'Type'),
                ),
                TextField(
                  controller: _colorController,
                  decoration: const InputDecoration(labelText: 'Couleur (hex)'),
                ),
                TextField(
                  controller: _iconController,
                  decoration: const InputDecoration(labelText: 'Icône (emoji/texte)'),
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

