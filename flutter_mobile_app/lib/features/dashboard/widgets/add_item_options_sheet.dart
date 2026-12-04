import 'package:flutter/material.dart';

class AddItemOptionsSheet extends StatelessWidget {
  const AddItemOptionsSheet({
    super.key,
    required this.onTakePhoto,
    required this.onChooseGallery,
    required this.onManualEntry,
  });

  final VoidCallback onTakePhoto;
  final VoidCallback onChooseGallery;
  final VoidCallback onManualEntry;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDFE7E2),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Add New Food',
                style: TextStyle(
                  color: Color(0xFF20352A),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'How would you like to add your food?',
                style: TextStyle(color: Color(0xFF5D6F66), fontSize: 13),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 340;
                  final cameraOption = _AddOptionCard(
                    icon: Icons.photo_camera_outlined,
                    title: 'Take Photo',
                    subtitle: 'Scan food item',
                    onTap: onTakePhoto,
                    horizontal: compact,
                  );
                  final galleryOption = _AddOptionCard(
                    icon: Icons.photo_library_outlined,
                    title: 'Gallery',
                    subtitle: 'Choose a photo',
                    onTap: onChooseGallery,
                    horizontal: compact,
                  );

                  if (compact) {
                    return Column(
                      children: [
                        cameraOption,
                        const SizedBox(height: 10),
                        galleryOption,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: cameraOption),
                      const SizedBox(width: 12),
                      Expanded(child: galleryOption),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              _AddOptionCard(
                icon: Icons.edit_note_rounded,
                title: 'Manual Entry',
                subtitle: 'Enter food information yourself',
                onTap: onManualEntry,
                horizontal: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddOptionCard extends StatelessWidget {
  const _AddOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.horizontal = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: horizontal ? 96 : 112,
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDFE7E2)),
          ),
          child: horizontal
              ? Row(
                  children: [
                    Icon(icon, color: const Color(0xFF1F7A52), size: 23),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF20352A),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF5D6F66),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: const Color(0xFF1F7A52), size: 24),
                    const SizedBox(height: 7),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF20352A),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF5D6F66),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
