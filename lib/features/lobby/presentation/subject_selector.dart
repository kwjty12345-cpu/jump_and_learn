import 'package:flutter/material.dart';
import '../../../core/models/app_models.dart';

class SubjectSelector extends StatelessWidget {
  final List<TopicModel> topics;
  final String selectedDiscipline;
  final String selectedTopicId;
  final ValueChanged<String> onDisciplineChanged;
  final ValueChanged<String> onTopicChanged;

  const SubjectSelector({
    super.key,
    required this.topics,
    required this.selectedDiscipline,
    required this.selectedTopicId,
    required this.onDisciplineChanged,
    required this.onTopicChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (topics.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: const Column(
          children: [
            Icon(Icons.menu_book_outlined, size: 36, color: Colors.black38),
            SizedBox(height: 8),
            Text(
              'No approved topics available yet.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 4),
            Text(
              'Ask a Teacher to submit materials and an Admin to approve them.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      );
    }

    final disciplines = topics.map((t) => t.discipline).toSet().toList()..sort();
    final activeDiscipline = disciplines.contains(selectedDiscipline)
        ? selectedDiscipline
        : disciplines.first;
    final filteredTopics =
        topics.where((t) => t.discipline == activeDiscipline).toList();
    final activeTopicId = filteredTopics.any((t) => t.id == selectedTopicId)
        ? selectedTopicId
        : filteredTopics.first.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose your discipline',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey(activeDiscipline),
          initialValue: activeDiscipline,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.school_outlined),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
          items: disciplines.map((name) {
            return DropdownMenuItem<String>(
              value: name,
              child: Text(name),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              onDisciplineChanged(value);
            }
          },
        ),
        const SizedBox(height: 24),
        const Text(
          'Select a topic',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ...filteredTopics.map((topic) {
          final isSelected = topic.id == activeTopicId;
          final subtitle = topic.summaryMarkdown.trim().isNotEmpty
              ? topic.summaryMarkdown.trim().split('\n').first
              : '${topic.flashcards.length} flashcards · ${topic.difficulty.toUpperCase()}';

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onTopicChanged(topic.id),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFFCE4EC) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFFF06292)
                        : Colors.grey.shade300,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isSelected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: isSelected ? const Color(0xFFF06292) : Colors.grey,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            topic.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}