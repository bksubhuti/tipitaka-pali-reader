import 'package:flutter/material.dart';

class EmptyResultView extends StatelessWidget {
  const EmptyResultView({super.key, required this.searchWord});
  final String searchWord;

  @override
  Widget build(BuildContext context) {
    // Centred as a block: a long phrase wraps, and its lines were left-aligned
    // against the edge, which read as off centre.
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text('Cannot find $searchWord.', textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
