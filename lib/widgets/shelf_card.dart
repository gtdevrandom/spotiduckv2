import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'touch_scale.dart';

class ShelfCard extends StatelessWidget {
  const ShelfCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.artwork,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget artwork;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: TouchScale(
        onTap: onTap,
        child: SizedBox(
          width: 148,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 148, height: 148, child: artwork),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.trackTitle.copyWith(fontSize: 14),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
