import 'package:flutter/material.dart';
import '../../../core/models/app_models.dart';

class FlashcardDeck extends StatefulWidget {
  final List<FlashcardItem> flashcards;

  const FlashcardDeck({
    super.key,
    required this.flashcards,
  });

  @override
  State<FlashcardDeck> createState() => _FlashcardDeckState();
}

class _FlashcardDeckState extends State<FlashcardDeck> {
  int _currentIndex = 0;
  bool _showBack = false;

  @override
  void didUpdateWidget(covariant FlashcardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flashcards != widget.flashcards) {
      _currentIndex = 0;
      _showBack = false;
    }
  }

  void _previousCard() {
    if (_currentIndex <= 0) return;
    setState(() {
      _currentIndex--;
      _showBack = false;
    });
  }

  void _nextCard() {
    if (_currentIndex >= widget.flashcards.length - 1) return;
    setState(() {
      _currentIndex++;
      _showBack = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.flashcards.isEmpty) {
      return Container(
        height: 180,
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Text(
          'No flashcards available for this topic yet.',
          style: TextStyle(color: Colors.black54),
        ),
      );
    }

    final card = widget.flashcards[_currentIndex];

    return Column(
      children: [
        GestureDetector(
          onTap: () => setState(() => _showBack = !_showBack),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 200,
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _showBack ? const Color(0xFFFCE4EC) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _showBack
                    ? const Color(0xFFF06292)
                    : Colors.grey.shade300,
                width: 1.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 6,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _showBack ? 'ANSWER / DEFINITION' : 'TERM / CONCEPT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Text(
                        _showBack ? card.back : card.front,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tap card to flip',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: _currentIndex > 0 ? _previousCard : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              '${_currentIndex + 1} / ${widget.flashcards.length}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            IconButton(
              onPressed: _currentIndex < widget.flashcards.length - 1
                  ? _nextCard
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }
}