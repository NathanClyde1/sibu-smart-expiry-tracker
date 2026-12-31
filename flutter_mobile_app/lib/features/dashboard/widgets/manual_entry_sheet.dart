import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/manual_pantry_item_draft.dart';
import '../models/pantry_item.dart';

class ManualEntrySheet extends StatefulWidget {
  const ManualEntrySheet({
    super.key,
    this.onSave,
    this.item,
    this.initialPhoto,
  });

  final Future<void> Function(ManualPantryItemDraft)? onSave;
  final PantryItem? item;

  /// Photo chosen in the camera/gallery flow; uploaded when the item saves.
  final XFile? initialPhoto;

  @override
  State<ManualEntrySheet> createState() => _ManualEntrySheetState();
}

class _ManualEntrySheetState extends State<ManualEntrySheet> {
  static const _categories = ['Produce', 'Dairy', 'Meat', 'Bakery', 'Other'];
  static const _locations = ['Pantry', 'Kitchen', 'Fridge', 'Freezer'];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  String _category = _categories.first;
  String _location = _locations.first;
  DateTime _purchaseDate = DateTime.now();
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 7));
  String? _saveMessage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item == null) return;

    _nameController.text = item.name;
    _quantityController.text = item.quantity.toString();
    _category = item.category;
    _expiryDate = item.expiryDate;
    final today = DateUtils.dateOnly(DateTime.now());
    _purchaseDate =
        item.purchaseDate ??
        (item.expiryDate.isBefore(today) ? item.expiryDate : today);
    final savedLocation = item.storageLocation;
    if (savedLocation != null && _locations.contains(savedLocation)) {
      _location = savedLocation;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Column(
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDFE7E2),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 15),
                    Text(
                      widget.item == null ? 'Add New Food' : 'Edit Food Item',
                      style: TextStyle(
                        color: Color(0xFF20352A),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.item == null
                          ? 'Enter the food details for your household'
                          : 'Update the food details for your household',
                      style: TextStyle(color: Color(0xFF5D6F66), fontSize: 12),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
                  child: Form(
                    key: _formKey,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E9D7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFDFE7E2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.initialPhoto != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(
                                File(widget.initialPhoto!.path),
                                height: 140,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    const SizedBox(height: 0),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'This photo will be saved with the item.',
                              style: TextStyle(
                                color: Color(0xFF5D6F66),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ] else if (widget.item?.imageUrl != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: widget.item!.imageUrl!.startsWith('http')
                                  ? Image.network(
                                      widget.item!.imageUrl!,
                                      height: 140,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              const SizedBox(height: 0),
                                    )
                                  : Image.file(
                                      File(widget.item!.imageUrl!),
                                      height: 140,
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              const SizedBox(height: 0),
                                    ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Current photo. Choose a new photo from the camera flow to replace it.',
                              style: TextStyle(
                                color: Color(0xFF5D6F66),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          const Text(
                            'Food Information',
                            style: TextStyle(
                              color: Color(0xFF20352A),
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _fieldLabel('Food Name'),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              hintText: 'e.g. Fresh milk',
                              prefixIcon: Icon(Icons.fastfood_outlined),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter a food name';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          _buildDropdown(
                            label: 'Category',
                            value: _category,
                            values: _categoryOptions,
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _category = value);
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                          _fieldLabel('Quantity'),
                          TextFormField(
                            controller: _quantityController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.numbers_outlined),
                            ),
                            validator: (value) {
                              final quantity = int.tryParse(value ?? '');
                              if (quantity == null || quantity < 1) {
                                return 'Enter a quantity greater than zero';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final purchaseDate = _DateField(
                                label: 'Purchase Date',
                                date: _purchaseDate,
                                onTap: () => _chooseDate(isExpiry: false),
                              );
                              final expiryDate = _DateField(
                                label: 'Expiry Date',
                                date: _expiryDate,
                                onTap: () => _chooseDate(isExpiry: true),
                              );

                              if (constraints.maxWidth < 340) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    purchaseDate,
                                    const SizedBox(height: 10),
                                    expiryDate,
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Expanded(child: purchaseDate),
                                  const SizedBox(width: 10),
                                  Expanded(child: expiryDate),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          _buildDropdown(
                            label: 'Storage Location',
                            value: _location,
                            values: _locations,
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _location = value);
                              }
                            },
                          ),
                          if (_saveMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _saveMessage!,
                              style: const TextStyle(
                                color: Color(0xFFB3352F),
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _isSaving ? null : _submit,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.check_rounded),
                            label: Text(
                              _isSaving
                                  ? 'Saving...'
                                  : widget.item == null
                                  ? 'Save Food Item'
                                  : 'Save Changes',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> get _categoryOptions => [
    ..._categories,
    if (widget.item != null && !_categories.contains(widget.item!.category))
      widget.item!.category,
  ];

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<String> values,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel(label),
        InputDecorator(
          decoration: InputDecoration(
            prefixIcon: Icon(
              label == 'Category'
                  ? Icons.category_outlined
                  : Icons.kitchen_outlined,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              items: values
                  .map(
                    (option) =>
                        DropdownMenuItem(value: option, child: Text(option)),
                  )
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, bottom: 6),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF5D6F66),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Future<void> _chooseDate({required bool isExpiry}) async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: isExpiry ? _expiryDate : _purchaseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selectedDate == null || !mounted) return;

    setState(() {
      if (isExpiry) {
        _expiryDate = selectedDate;
      } else {
        _purchaseDate = selectedDate;
      }
      _saveMessage = null;
    });
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    if (_expiryDate.isBefore(_purchaseDate)) {
      setState(
        () => _saveMessage = 'Expiry date cannot be before purchase date.',
      );
      return;
    }

    final save = widget.onSave;
    if (save == null) {
      setState(
        () => _saveMessage =
            'Saving is not connected yet. This item has not been saved.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _saveMessage = null;
    });

    try {
      await save(
        ManualPantryItemDraft(
          name: _nameController.text.trim(),
          category: _category,
          quantity: int.parse(_quantityController.text),
          purchaseDate: _purchaseDate,
          expiryDate: _expiryDate,
          storageLocation: _location,
          imagePath: widget.initialPhoto?.path,
          imageUrl: widget.item?.imageUrl,
        ),
      );
      // Close only this bottom sheet, and only if it is still open (if the
      // user dismissed it during a slow save, never pop the page underneath).
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveMessage = 'Could not save item: $e';
      });
    }
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dateText =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        minimumSize: const Size.fromHeight(64),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        foregroundColor: const Color(0xFF20352A),
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFDFE7E2)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF5D6F66), fontSize: 10),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 13),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  dateText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
