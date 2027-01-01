import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../cards/section_card.dart';

/// A card with preset chips plus a "Custom" option for a whole-number value.
class ValuePicker extends StatelessWidget {
  const ValuePicker({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.presets,
    required this.onChanged,
    required this.unit,
    required this.min,
    required this.max,
    this.formatter,
  });

  final String title;
  final String subtitle;
  final int value;
  final List<int> presets;
  final ValueChanged<int> onChanged;

  /// Unit shown in the custom dialog hint, e.g. `minutes`.
  final String unit;
  final int min;
  final int max;
  final String Function(int)? formatter;

  String _format(int v) => formatter != null ? formatter!(v) : '$v';

  Future<void> _pickCustom(BuildContext context) async {
    final int? result = await showDialog<int>(
      context: context,
      builder: (_) => _CustomValueDialog(
        title: title,
        unit: unit,
        min: min,
        max: max,
        initial: presets.contains(value) ? null : value,
      ),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool isCustom = !presets.contains(value);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: text.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final int p in presets)
                _ValueChip(
                  label: _format(p),
                  selected: p == value,
                  onTap: () => onChanged(p),
                ),
              _ValueChip(
                label: isCustom ? 'Custom: ${_format(value)}' : 'Custom',
                selected: isCustom,
                onTap: () => _pickCustom(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ValueChip extends StatelessWidget {
  const _ValueChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppColors.primary,
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _CustomValueDialog extends StatefulWidget {
  const _CustomValueDialog({
    required this.title,
    required this.unit,
    required this.min,
    required this.max,
    required this.initial,
  });

  final String title;
  final String unit;
  final int min;
  final int max;
  final int? initial;

  @override
  State<_CustomValueDialog> createState() => _CustomValueDialogState();
}

class _CustomValueDialogState extends State<_CustomValueDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final int? v = int.tryParse(_controller.text.trim());
    if (v == null || v < widget.min || v > widget.max) {
      setState(
        () => _error = 'Enter a number from ${widget.min} to ${widget.max}.',
      );
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          hintText: 'Number of ${widget.unit}',
          errorText: _error,
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
