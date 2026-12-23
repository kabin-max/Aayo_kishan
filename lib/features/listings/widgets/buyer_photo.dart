import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/produce_photo.dart';

/// A listing's photo, which moves from the feed into the detail screen.
class BuyerPhoto extends StatelessWidget {
  const BuyerPhoto({
    super.key,
    required this.listingId,
    required this.url,
    required this.label,
  });

  final String listingId;
  final String? url;
  final String label;

  @override
  Widget build(BuildContext context) => Hero(
    tag: 'listing-photo-$listingId',
    // Keeps the photo at one size inside while its frame moves. Otherwise it
    // would be decoded again for every frame.
    flightShuttleBuilder: (_, _, _, from, _) {
      final size = (from.findRenderObject()! as RenderBox).size;
      return ClipRRect(
        borderRadius: Corner.card,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox.fromSize(size: size, child: _photo),
        ),
      );
    },
    child: _photo,
  );

  Widget get _photo => ProducePhoto(url: url, label: label);
}
