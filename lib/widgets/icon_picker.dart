import 'package:flutter/material.dart';

class IconPicker extends StatelessWidget {
  final String? selectedIcon;
  final Function(String) onIconSelected;

  static const List<String> _presetIcons = [
    '🍔', '🍕', '🍎', '🥗', '☕', '🍰', '🍺', '🍷',
    '🚗', '🚌', '✈️', '🚇', '🚲', '⛽', '🛫', '🚕',
    '🏠', '🏢', '🏥', '🏪', '🏫', '🏨', '🏰', '⛪',
    '👕', '👔', '👗', '👠', '💄', '💍', '⌚', '👜',
    '💊', '🏥', '💉', '🩺', '🧴', '🦷', '👁️', '🦴',
    '🎮', '🎬', '🎵', '🎨', '📚', '🎯', '🎲', '🎪',
    '💰', '💳', '💵', '💴', '💶', '💷', '💸', '💳',
    '📱', '💻', '⌚', '📷', '🎥', '📺', '📻', '🔊',
    '⚽', '🏀', '🏈', '⚾', '🎾', '🏐', '🏉', '🎱',
    '🎁', '🎂', '🎄', '🎃', '🎊', '🎉', '🎈', '🎀',
    '❓', '⭐', '❤️', '👍', '👎', '🔥', '💯', '✅',
  ];

  const IconPicker({
    super.key,
    this.selectedIcon,
    required this.onIconSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      constraints: const BoxConstraints(maxHeight: 400),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Sélectionner une icône',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: _presetIcons.length,
              itemBuilder: (context, index) {
                final icon = _presetIcons[index];
                final isSelected = selectedIcon == icon;
                return GestureDetector(
                  onTap: () => onIconSelected(icon),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Theme.of(context).primaryColor.withOpacity(0.2)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? Theme.of(context).primaryColor
                            : Colors.grey.shade300,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        icon,
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            decoration: InputDecoration(
              labelText: 'Icône personnalisée (emoji ou texte)',
              hintText: '💰',
              prefixIcon: const Icon(Icons.emoji_emotions),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onSubmitted: (value) {
              if (value.isNotEmpty) {
                onIconSelected(value);
              }
            },
          ),
        ],
      ),
    );
  }
}

