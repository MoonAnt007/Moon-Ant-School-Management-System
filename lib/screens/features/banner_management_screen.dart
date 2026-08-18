import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

/// Admin screen for the home-page poster carousel (the "Annual Day",
/// "Sports Day", etc. cards). Add, edit or remove posters here — changes
/// show up immediately in the dashboard carousel for every signed-in user.
/// Preset swatches for the poster gradient picker — a fixed "color grade
/// table" rather than free-typed hex, so every pick is guaranteed valid and
/// the preview always renders.
const _swatchPalette = [
  Color(0xFF6B4C3A),
  Color(0xFF3D2B22),
  Color(0xFF1F7A6C),
  Color(0xFF12463D),
  Color(0xFF2C5DA8),
  Color(0xFF16305A),
  Color(0xFFE0507B),
  Color(0xFF7A2C46),
  Color(0xFFE8C158),
  Color(0xFF8A6B1D),
  Color(0xFF9C86CE),
  Color(0xFF5B4A82),
  Color(0xFFE07567),
  Color(0xFF8A3D33),
  Color(0xFF57C2B4),
  Color(0xFF2E7268),
  Color(0xFF5B8FBF),
  Color(0xFF2E4F6E),
  Color(0xFFF0A25A),
  Color(0xFF8C5A28),
];

class BannerManagementScreen extends StatelessWidget {
  const BannerManagementScreen({super.key});

  Color _parseHex(String argb) {
    try {
      return Color(int.parse(argb));
    } catch (_) {
      return AppColors.fieldBorder;
    }
  }

  String _colorToHex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final banners = data.banners;

    return FeatureScaffold(
      title: 'Home Page Posters',
      onRefresh: data.refresh,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.tileBanners,
        onPressed: () =>
            _showBannerForm(context, data, sortOrder: banners.length),
        child: const Icon(
          Icons.add_photo_alternate_outlined,
          color: AppColors.white,
        ),
      ),
      body: banners.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.wallpaper_outlined,
              message: 'No posters yet. Tap + to add one.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: banners.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final banner = banners[i];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap: () => _showBannerForm(
                      context,
                      data,
                      existing: banner,
                      sortOrder: i,
                    ),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: LinearGradient(
                          colors: [
                            _parseHex(banner.gradient[0]),
                            _parseHex(banner.gradient[1]),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                    title: Text(
                      banner.title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      banner.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSoft,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      onPressed: () => _showBannerForm(
                        context,
                        data,
                        existing: banner,
                        sortOrder: i,
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _showBannerForm(
    BuildContext context,
    AppDataProvider data, {
    BannerItem? existing,
    required int sortOrder,
  }) {
    final titleController = TextEditingController(text: existing?.title ?? '');
    final descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    Color startColor = existing != null
        ? _parseHex(existing.gradient[0])
        : _swatchPalette[0];
    Color endColor = existing != null
        ? _parseHex(existing.gradient[1])
        : _swatchPalette[1];

    showResponsiveFormSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Add Poster' : 'Edit Poster',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    hintText: 'Title (e.g. Annual Day)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: 'Description'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _SwatchPicker(
                        label: 'Gradient start',
                        color: startColor,
                        onTap: () => _pickColor(
                          context,
                          startColor,
                          (c) => setSheetState(() => startColor = c),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SwatchPicker(
                        label: 'Gradient end',
                        color: endColor,
                        onTap: () => _pickColor(
                          context,
                          endColor,
                          (c) => setSheetState(() => endColor = c),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  height: 60,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(
                      colors: [startColor, endColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'Preview',
                    style: TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (existing != null)
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: const BorderSide(color: AppColors.danger),
                          ),
                          onPressed: () => runFormSubmit(
                            context,
                            () => data.deleteBanner(existing),
                          ),
                          child: const Text('Delete'),
                        ),
                      ),
                    if (existing != null) const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final title = titleController.text.trim();
                          final description = descriptionController.text.trim();
                          if (title.isEmpty) return;
                          await runFormSubmit(context, () {
                            if (existing != null) {
                              return data.updateBanner(
                                existing,
                                title: title,
                                description: description,
                                gradientStartHex: _colorToHex(startColor),
                                gradientEndHex: _colorToHex(endColor),
                              );
                            }
                            return data.addBanner(
                              title: title,
                              description: description,
                              gradientStartHex: _colorToHex(startColor),
                              gradientEndHex: _colorToHex(endColor),
                              sortOrder: sortOrder,
                            );
                          });
                        },
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _pickColor(
    BuildContext context,
    Color current,
    ValueChanged<Color> onPicked,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose a color'),
        content: SizedBox(
          width: 280,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _swatchPalette.map((swatch) {
              final selected = swatch.toARGB32() == current.toARGB32();
              return GestureDetector(
                onTap: () {
                  onPicked(swatch);
                  Navigator.pop(context);
                },
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: swatch,
                    shape: BoxShape.circle,
                    border: selected
                        ? Border.all(color: AppColors.ink, width: 2.5)
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check,
                          color: AppColors.white,
                          size: 18,
                        )
                      : null,
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

class _SwatchPicker extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SwatchPicker({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.fieldBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 13, color: AppColors.inkSoft),
              ),
            ),
            const Icon(Icons.expand_more, size: 18, color: AppColors.inkSoft),
          ],
        ),
      ),
    );
  }
}
