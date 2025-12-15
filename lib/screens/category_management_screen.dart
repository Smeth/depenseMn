import 'package:flutter/material.dart';
import '../models/category.dart';
import '../services/database_service.dart';

class CategoryManagementScreen extends StatefulWidget {
  const CategoryManagementScreen({super.key});

  @override
  State<CategoryManagementScreen> createState() => _CategoryManagementScreenState();
}

class _CategoryManagementScreenState extends State<CategoryManagementScreen> {
  final _nameController = TextEditingController();
  final _iconController = TextEditingController();
  final _colorController = TextEditingController();
  bool _isDefault = false;
  List<Category> _categories = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _loading = true);
    final db = DatabaseService.instance;
    final cats = await db.getAllCategories();
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _loading = false;
    });
  }

  Future<void> _showCategoryDialog({Category? category}) async {
    if (category != null) {
      _nameController.text = category.name;
      _iconController.text = category.icon;
      _colorController.text = category.color;
      _isDefault = category.isDefault;
    } else {
      _nameController.clear();
      _iconController.clear();
      _colorController.clear();
      _isDefault = false;
    }

    await showDialog(
      context: context,
      builder: (_) {
        return AlertDialog(
          title: Text(category == null ? 'Nouvelle catégorie' : 'Modifier la catégorie'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nom'),
                ),
                TextField(
                  controller: _iconController,
                  decoration: const InputDecoration(labelText: 'Icône (emoji ou texte)'),
                ),
                TextField(
                  controller: _colorController,
                  decoration: const InputDecoration(labelText: 'Couleur (hex, ex: #FF6B6B)'),
                ),
                CheckboxListTile(
                  value: _isDefault,
                  onChanged: (v) {
                    setState(() {
                      _isDefault = v ?? false;
                    });
                  },
                  title: const Text('Catégorie par défaut'),
                  controlAffinity: ListTileControlAffinity.leading,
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
                    _iconController.text.trim().isEmpty ||
                    _colorController.text.trim().isEmpty) {
                  return;
                }
                final db = DatabaseService.instance;
                final cat = Category(
                  id: category?.id,
                  name: _nameController.text.trim(),
                  icon: _iconController.text.trim(),
                  color: _colorController.text.trim(),
                  isDefault: _isDefault,
                );
                if (category == null) {
                  await db.insertCategory(cat);
                } else {
                  await db.updateCategory(cat);
                }
                if (mounted) {
                  Navigator.pop(context);
                  _loadCategories();
                }
              },
              child: const Text('Enregistrer'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteCategory(Category category) async {
    // Protéger les catégories par défaut
    if (category.isDefault) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de supprimer une catégorie par défaut')),
      );
      return;
    }
    final db = DatabaseService.instance;
    await db.deleteCategory(category.id!);
    _loadCategories();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _iconController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Catégories'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showCategoryDialog(),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadCategories,
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.grey.shade200,
                        child: Text(category.icon),
                      ),
                      title: Text(category.name),
                      subtitle: Text(category.color),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (category.isDefault)
                            const Padding(
                              padding: EdgeInsets.only(right: 8),
                              child: Icon(Icons.lock, size: 18, color: Colors.grey),
                            ),
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _showCategoryDialog(category: category),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteCategory(category),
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

