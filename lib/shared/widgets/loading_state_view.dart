import 'package:flutter/material.dart';

import 'premium_feedback_and_tiles.dart';

class LoadingStateView extends StatelessWidget {
  const LoadingStateView({
    super.key,
    this.message = 'Loading...',
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        const Expanded(child: LoadingShimmer(itemCount: 4, showHero: true)),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
