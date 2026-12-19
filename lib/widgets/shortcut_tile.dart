import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'touch_scale.dart';

class ShortcutTile extends StatelessWidget {
  const ShortcutTile({
    super.key,
    required this.title,
    required this.artwork,
    required this.onTap,
  });

  final String title;
  final Widget artwork;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: TouchScale(
        onTap: onTap,
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.elevated,
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              SizedBox(width: 56, height: 56, child: artwork),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.trackTitle.copyWith(fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}
