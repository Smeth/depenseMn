import 'package:flutter/material.dart';
import '../models/category.dart';
import '../services/database_service.dart';
import '../widgets/color_picker.dart';
import '../widgets/icon_picker.dart';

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
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(category == null ? 'Nouvelle catégorie' : 'Modifier la catégorie'),
              contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nom',
                        prefixIcon: Icon(Icons.label),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Sélecteur d'icône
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
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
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
                    const SizedBox(height: 20),
                    // Sélecteur de couleur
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
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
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
                    const SizedBox(height: 20),
                    CheckboxListTile(
                      value: _isDefault,
                      onChanged: (v) {
                        setDialogState(() {
                          _isDefault = v ?? false;
                        });
                      },
                      title: const Text('Catégorie par défaut'),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    if (_nameController.text.trim().isEmpty ||
                        _iconController.text.trim().isEmpty ||
                        _colorController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Veuillez remplir tous les champs'),
                        ),
                      );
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
                padding: const EdgeInsets.all(16),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  return Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: CircleAvatar(
                        backgroundColor: Colors.grey.shade200,
                        radius: 24,
                        child: Text(
                          category.icon,
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                      title: Text(
                        category.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          category.color,
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (category.isDefault)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(Icons.lock, size: 18, color: Colors.grey),
                            ),
                          IconButton(
                            icon: const Icon(Icons.edit, size: 22),
                            onPressed: () => _showCategoryDialog(category: category),
                            padding: const EdgeInsets.all(8),
                            constraints: const BoxConstraints(),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 22),
                            onPressed: () => _deleteCategory(category),
                            padding: const EdgeInsets.all(8),
                            constraints: const BoxConstraints(),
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

