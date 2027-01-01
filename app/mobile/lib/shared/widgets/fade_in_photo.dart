import 'package:flutter/widgets.dart';

/// For `Image.frameBuilder`: a photo that is still on its way fades in instead of popping up.
/// One that is already there shows at once.
Widget fadeInPhoto(BuildContext context, Widget photo, int? frame, bool alreadyThere) => alreadyThere
    ? photo
    : AnimatedOpacity(
        opacity: frame == null ? 0 : 1,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        child: photo,
      );
