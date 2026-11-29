import 'package:flutter/material.dart';
import '../data/warmup_mock_data.dart';

class FlashcardDeck extends StatefulWidget {
  const FlashcardDeck({super.key});

  @override
  State<FlashcardDeck> createState() => _FlashcardDeckState();
}

class _FlashcardDeckState extends State<FlashcardDeck> {
  int currentIndex = 0;
  bool showAnswer = false;

  @override
  Widget build(BuildContext context) {
    final card = flashcards[currentIndex];

    return Center(
      child: SizedBox(
        width: 500,
        child: GestureDetector(
          onTap: () {
            setState(() {
              showAnswer = !showAnswer;
            });
          },
          child: Card(
            elevation: 4,
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Flashcard ${currentIndex + 1}/${flashcards.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: showAnswer
                          ? Colors.green.shade100
                          : Colors.blue.shade100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      showAnswer ? 'Answer' : 'Question',
                      style: TextStyle(
                        color: showAnswer
                            ? Colors.green.shade800
                            : Colors.blue.shade800,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    showAnswer ? card.back : card.front,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    showAnswer
                        ? 'Tap card to show question'
                        : 'Tap card to reveal answer',
                    style: const TextStyle(
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton(
                        onPressed: currentIndex > 0
                            ? () {
                                setState(() {
                                  currentIndex--;
                                  showAnswer = false;
                                });
                              }
                            : null,
                        child: const Text('⬅ Previous'),
                      ),

                      const SizedBox(width: 10),

                      ElevatedButton(
                        onPressed: currentIndex < flashcards.length - 1
                            ? () {
                                setState(() {
                                  currentIndex++;
                                  showAnswer = false;
                                });
                              }
                            : null,
                        child: const Text('Next ➡'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}