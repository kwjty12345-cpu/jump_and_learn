import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';

enum _StageSortOrder {
  recent('Recent'),
  alphabetical('A–Z'),
  mostCards('Most cards');

  final String label;
  const _StageSortOrder(this.label);
}

class SubjectSelector extends StatefulWidget {
  final List<TopicModel> topics;
  final String selectedDiscipline;
  final String selectedTopicId;
  final bool isMobile;
  final ValueChanged<String> onDisciplineChanged;
  final ValueChanged<String> onTopicChanged;

  const SubjectSelector({
    super.key,
    required this.topics,
    required this.selectedDiscipline,
    required this.selectedTopicId,
    required this.onDisciplineChanged,
    required this.onTopicChanged,
    this.isMobile = false,
  });

  @override
  State<SubjectSelector> createState() => _SubjectSelectorState();
}

class _SubjectSelectorState extends State<SubjectSelector> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _disciplineSearchController =
      TextEditingController();
  final FocusNode _disciplineFocus = FocusNode();

  Timer? _debounce;
  String _debouncedQuery = '';
  _StageSortOrder _sortOrder = _StageSortOrder.recent;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _disciplineSearchController.dispose();
    _disciplineFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() => _debouncedQuery = raw.trim().toLowerCase());
    });
    setState(() {});
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() => _debouncedQuery = '');
  }

  String _cleanSubtitle(TopicModel topic) {
    final raw = topic.summaryMarkdown.trim();
    if (raw.isEmpty) {
      return 'Study notes and interactive jump checkpoints.';
    }
    final firstLine = raw
        .split('\n')
        .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '')
        .replaceAll(RegExp(r'^[#>*\-\s]+'), '')
        .trim();
    return firstLine.isEmpty
        ? 'Study notes and interactive jump checkpoints.'
        : firstLine;
  }

  List<TopicModel> _sortStages(List<TopicModel> list) {
    final copy = List<TopicModel>.from(list);
    switch (_sortOrder) {
      case _StageSortOrder.recent:
        copy.sort((a, b) {
          final aDate = a.updatedAt;
          final bDate = b.updatedAt;
          if (aDate != null && bDate != null) return bDate.compareTo(aDate);
          if (bDate != null) return 1;
          if (aDate != null) return -1;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
      case _StageSortOrder.alphabetical:
        copy.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case _StageSortOrder.mostCards:
        copy.sort((a, b) => b.flashcards.length.compareTo(a.flashcards.length));
    }
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    if (widget.topics.isEmpty) {
      return const ArcadeEmptyState(
        icon: Symbols.menu_book_rounded,
        title: 'No stages published yet',
        subtitle:
            'Published study stages will appear here once approved by an instructor.',
      );
    }

    final List<String> disciplines =
        widget.topics.map((t) => t.discipline).toSet().toList()..sort();
    final bool showSubjectStep = disciplines.length > 1;
    final String activeDiscipline =
        disciplines.contains(widget.selectedDiscipline)
            ? widget.selectedDiscipline
            : disciplines.first;

    final List<TopicModel> disciplineTopics = widget.topics
        .where((t) => t.discipline == activeDiscipline)
        .toList();

    // Average card count in this discipline — "Short set" only shown when
    // a stage has significantly fewer cards than the discipline average.
    final double disciplineAvgCards = disciplineTopics.isEmpty
        ? 0.0
        : disciplineTopics.fold<int>(
              0,
              (sum, t) => sum + t.flashcards.length,
            ) /
            disciplineTopics.length;

    final List<TopicModel> filteredStages = _sortStages(
      disciplineTopics.where((topic) {
        if (_debouncedQuery.isEmpty) return true;
        return topic.title.toLowerCase().contains(_debouncedQuery) ||
            topic.summaryMarkdown.toLowerCase().contains(_debouncedQuery);
      }).toList(),
    );

    final bool hasStageSelected =
        disciplineTopics.any((t) => t.id == widget.selectedTopicId);
    final int stageStepNumber = showSubjectStep ? 2 : 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // STEP 1: Subject (hidden when only 1 subject exists)
        if (showSubjectStep) ...[
          StepHeader(
            stepNumber: 1,
            title: 'Subject',
            isCompleted: activeDiscipline.isNotEmpty,
            trailing: Text(
              disciplines.length == 1
                  ? '1 subject'
                  : '${disciplines.length} subjects',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          disciplines.length <= 6
              ? _buildSubjectChips(disciplines, activeDiscipline)
              : _buildSubjectDropdown(disciplines, activeDiscipline),
          const SizedBox(height: AppSpacing.s24),
        ],

        // STEP 2: Stage
        StepHeader(
          stepNumber: stageStepNumber,
          title: 'Stage',
          isCompleted: hasStageSelected,
          trailing: _buildCountAndSort(context, count: filteredStages.length),
        ),
        const SizedBox(height: AppSpacing.s12),

        ArcadeInput(
          controller: _searchController,
          height: 48,
          hintText: 'Search stages...',
          prefixIcon: Symbols.search_rounded,
          textInputAction: TextInputAction.search,
          onChanged: _onSearchChanged,
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: _clearSearch,
                  icon: Icon(
                    Symbols.close_rounded,
                    weight: 500,
                    size: 18,
                    color: tokens.textSecondary,
                  ),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.s16),

        if (filteredStages.isEmpty)
          ArcadeEmptyState(
            icon: Symbols.search_off_rounded,
            title: 'No stages found',
            subtitle: 'No stages match "${_searchController.text.trim()}".',
            actionLabel: 'Clear search',
            onAction: _clearSearch,
          )
        else
          _buildStageGrid(
            context,
            filteredStages,
            disciplineAvgCards: disciplineAvgCards,
            canShowShortSet: disciplineTopics.length >= 2,
          ),
      ],
    );
  }

  Widget _buildSubjectChips(
    List<String> disciplines,
    String activeDiscipline,
  ) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    Widget scrollRow = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 4, right: 16),
      child: Row(
        children: disciplines.map((name) {
          final bool isSelected = name == activeDiscipline;
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: 'Subject $name',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    if (name != activeDiscipline) {
                      HapticFeedback.selectionClick();
                      _clearSearch();
                      widget.onDisciplineChanged(name);
                    }
                  },
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: AnimatedContainer(
                        duration: reduceMotion
                            ? AppMotion.reducedMotionFade
                            : const Duration(milliseconds: 160),
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: isSelected ? tokens.sun : tokens.surface,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(
                            color: isSelected ? tokens.outline : tokens.line,
                            width: 2.0,
                          ),
                          boxShadow: isSelected
                              ? tokens.chipHardShadow
                              : const <BoxShadow>[],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          name,
                          style: textTheme.labelMedium?.copyWith(
                            color: isSelected ? tokens.ink : tokens.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );

    if (widget.isMobile) {
      scrollRow = ShaderMask(
        shaderCallback: (Rect rect) {
          return const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            stops: <double>[0.0, 0.88, 1.0],
            colors: <Color>[Colors.white, Colors.white, Colors.transparent],
          ).createShader(rect);
        },
        blendMode: BlendMode.dstIn,
        child: scrollRow,
      );
    }

    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final int idx = disciplines.indexOf(activeDiscipline);
        if (idx == -1) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          _clearSearch();
          widget.onDisciplineChanged(
            disciplines[(idx + 1) % disciplines.length],
          );
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          _clearSearch();
          widget.onDisciplineChanged(
            disciplines[(idx - 1 + disciplines.length) % disciplines.length],
          );
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: scrollRow,
    );
  }

  Widget _buildSubjectDropdown(
    List<String> disciplines,
    String activeDiscipline,
  ) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    if (_disciplineSearchController.text != activeDiscipline &&
        !_disciplineFocus.hasFocus) {
      _disciplineSearchController.text = activeDiscipline;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return RawAutocomplete<String>(
          textEditingController: _disciplineSearchController,
          focusNode: _disciplineFocus,
          optionsBuilder: (value) {
            final q = value.text.trim().toLowerCase();
            if (q.isEmpty || q == activeDiscipline.toLowerCase()) {
              return disciplines;
            }
            return disciplines.where((d) => d.toLowerCase().contains(q));
          },
          onSelected: (selected) {
            _disciplineSearchController.text = selected;
            _clearSearch();
            widget.onDisciplineChanged(selected);
            _disciplineFocus.unfocus();
          },
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
            return ArcadeInput(
              controller: controller,
              focusNode: focusNode,
              height: 48,
              hintText: 'Select subject...',
              prefixIcon: Symbols.school_rounded,
              suffixIcon: Icon(
                Symbols.keyboard_arrow_down_rounded,
                weight: 500,
                size: 20,
                color: tokens.textSecondary,
              ),
              onSubmitted: (_) => onSubmitted(),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            final items = options.toList();
            if (items.isEmpty) return const SizedBox.shrink();
            return Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Material(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth,
                      maxHeight: 240,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(AppRadii.input),
                      border: Border.all(color: tokens.outline, width: 2.0),
                      boxShadow: tokens.hardShadow,
                    ),
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: tokens.line),
                      itemBuilder: (context, idx) {
                        final item = items[idx];
                        return InkWell(
                          onTap: () => onSelected(item),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  item,
                                  style: textTheme.bodyMedium
                                      ?.copyWith(color: tokens.text),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCountAndSort(BuildContext context, {required int count}) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final String countText = count == 1 ? '1 stage' : '$count stages';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          countText,
          style: textTheme.bodySmall?.copyWith(
            color: tokens.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<_StageSortOrder>(
          tooltip: 'Sort stages',
          initialValue: _sortOrder,
          elevation: 0,
          color: tokens.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.input),
            side: BorderSide(color: tokens.outline, width: 2.0),
          ),
          onSelected: (order) => setState(() => _sortOrder = order),
          itemBuilder: (_) => _StageSortOrder.values.map((order) {
            final selected = order == _sortOrder;
            return PopupMenuItem<_StageSortOrder>(
              value: order,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      order.label,
                      style: textTheme.bodyMedium?.copyWith(
                        color: selected ? tokens.primaryText : tokens.text,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(
                      Symbols.check_rounded,
                      weight: 700,
                      size: 18,
                      color: tokens.primaryText,
                    ),
                ],
              ),
            );
          }).toList(),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(AppRadii.pill),
              border: Border.all(color: tokens.line, width: 2.0),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Sort: ${_sortOrder.label}',
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Symbols.keyboard_arrow_down_rounded,
                  weight: 600,
                  size: 16,
                  color: tokens.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStageGrid(
    BuildContext context,
    List<TopicModel> stages, {
    required double disciplineAvgCards,
    required bool canShowShortSet,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool twoColumns = !widget.isMobile && constraints.maxWidth >= 540;
        const double gap = 14.0;

        if (!twoColumns) {
          return Column(
            children: stages.map((stage) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildStageCard(
                  context,
                  stage,
                  disciplineAvgCards: disciplineAvgCards,
                  canShowShortSet: canShowShortSet,
                ),
              );
            }).toList(),
          );
        }

        final int rowCount = (stages.length / 2).ceil();
        return Column(
          children: List<Widget>.generate(rowCount, (rowIdx) {
            final int left = rowIdx * 2;
            final int right = left + 1;
            return Padding(
              padding: EdgeInsets.only(bottom: rowIdx < rowCount - 1 ? gap : 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildStageCard(
                      context,
                      stages[left],
                      disciplineAvgCards: disciplineAvgCards,
                      canShowShortSet: canShowShortSet,
                    ),
                  ),
                  const SizedBox(width: gap),
                  Expanded(
                    child: right < stages.length
                        ? _buildStageCard(
                            context,
                            stages[right],
                            disciplineAvgCards: disciplineAvgCards,
                            canShowShortSet: canShowShortSet,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildStageCard(
    BuildContext context,
    TopicModel topic, {
    required double disciplineAvgCards,
    required bool canShowShortSet,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool isSelected = topic.id == widget.selectedTopicId;
    final int cardCount = topic.flashcards.length;
    final String cardsLabel = cardCount == 1 ? '1 card' : '$cardCount cards';
    // Only mark "Short set" when noticeably below the discipline's average
    final bool isShortSet = canShowShortSet &&
        disciplineAvgCards > 0 &&
        cardCount < disciplineAvgCards * 0.7;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ArcadeCard(
          selected: isSelected,
          selectedFill: tokens.sunSoft,
          height: widget.isMobile ? 88 : 112,
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: widget.isMobile ? 12 : 14,
          ),
          semanticsLabel: 'Stage ${topic.title}, $cardsLabel, 10 tiles',
          onTap: () => widget.onTopicChanged(topic.id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 26),
                    child: Text(
                      topic.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        fontSize: widget.isMobile ? 16 : 18,
                        color: tokens.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (!widget.isMobile) ...[
                    const SizedBox(height: 2),
                    Text(
                      _cleanSubtitle(topic),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
              Row(
                children: [
                  Text(
                    cardsLabel,
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (isShortSet) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.surfaceAlt,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(color: tokens.line, width: 1.5),
                      ),
                      child: Text(
                        'Short set',
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: tokens.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 10),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: TileStrip(
                          totalTiles: 10,
                          highlightOnSelect: isSelected,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Selected top-right check badge (lime circle + ink check)
        if (isSelected)
          Positioned(
            top: 10,
            right: 10,
            child: IgnorePointer(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: tokens.lime,
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.outline, width: 2.0),
                ),
                child: Icon(
                  Symbols.check_rounded,
                  weight: 700,
                  size: 14,
                  color: tokens.ink,
                ),
              ),
            ),
          ),
      ],
    );
  }
}