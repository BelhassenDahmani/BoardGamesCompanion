import 'package:flutter/material.dart';

import '../../common/app_language.dart';

class GenericErrorMessage extends StatelessWidget {
  const GenericErrorMessage({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      tr('Something went wrong. Please try again.', 'Un problème est survenu. Réessaie.'),
    );
  }
}
