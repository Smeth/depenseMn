import 'package:flutter/material.dart';

class ColorPicker extends StatelessWidget {
  final String? selectedColor;
  final Function(String) onColorSelected;

  static const List<String> _presetColors = [
    '#FF6B6B', // Rouge
    '#4ECDC4', // Turquoise
    '#45B7D1', // Bleu clair
    '#FFA07A', // Saumon
    '#98D8C8', // Vert menthe
    '#F7DC6F', // Jaune
    '#BB8FCE', // Violet
    '#85C1E2', // Bleu ciel
    '#F8B739', // Orange
    '#52BE80', // Vert
    '#E74C3C', // Rouge foncé
    '#3498DB', // Bleu
    '#9B59B6', // Violet foncé
    '#1ABC9C', // Turquoise foncé
    '#F39C12', // Orange foncé
    '#E67E22', // Orange rouge
    '#34495E', // Gris bleu
    '#95A5A6', // Gris
    '#2C3E50', // Bleu très foncé
    '#16A085', // Vert émeraude
  ];

  const ColorPicker({
    super.key,
    this.selectedColor,
    required this.onColorSelected,
  });

  Color _hexToColor(String hex) {
    final hexCode = hex.replaceAll('#', '');
    return Color(int.parse('FF$hexCode', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Sélectionner une couleur',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _presetColors.map((colorHex) {
              final isSelected = selectedColor == colorHex;
              return GestureDetector(
                onTap: () => onColorSelected(colorHex),
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: _hexToColor(colorHex),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? Colors.black : Colors.grey.shade300,
                      width: isSelected ? 3 : 1,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: _hexToColor(colorHex).withOpacity(0.5),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 24,
                        )
                      : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          // Option pour entrer une couleur personnalisée
          TextField(
            decoration: InputDecoration(
              labelText: 'Couleur personnalisée (hex, ex: #FF6B6B)',
              hintText: '#FF6B6B',
              prefixIcon: const Icon(Icons.color_lens),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onSubmitted: (value) {
              if (value.isNotEmpty && value.startsWith('#')) {
                try {
                  _hexToColor(value); // Vérifier que c'est valide
                  onColorSelected(value.toUpperCase());
                } catch (_) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Format de couleur invalide'),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}

