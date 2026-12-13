import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import 'home_sections.dart';

class HomeHealthTips extends StatefulWidget {
  const HomeHealthTips({
    super.key,
    required this.onOpenAI,
    required this.onAskTip,
  });
  final VoidCallback onOpenAI;
  final ValueChanged<String> onAskTip;

  @override
  State<HomeHealthTips> createState() => _HomeHealthTipsState();
}

class _HomeHealthTipsState extends State<HomeHealthTips> {
  final _controller = PageController();
  int _current = 0;

  static const _tips = [
    (
      'Stay Hydrated',
      'Drink water regularly throughout the day, unless your clinician advises a fluid restriction.',
      'assets/images/home_tip_water.jpg',
      Icons.water_drop_outlined,
    ),
    (
      'Eat Well',
      'Enjoy a variety of vegetables, fruits and balanced meals.',
      'assets/images/home_tip_food.png',
      Icons.restaurant_outlined,
    ),
    (
      'Keep Moving',
      'Choose gentle daily activity that suits your health and ability.',
      'assets/images/home_tip_activity.png',
      Icons.directions_walk_rounded,
    ),
    (
      'Rest Well',
      'Make time for regular, restful sleep.',
      'assets/images/home_tip_sleep.png',
      Icons.nights_stay_outlined,
    ),
  ];

  void _showAllTips() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Health Tips for You', style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 10),
              for (final tip in _tips)
                Card(
                  child: ListTile(
                    leading: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset(
                      tip.$3, width: 64, height: 58, fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(tip.$4, color: green),
                    )),
                    title: Text(tip.$1),
                    subtitle: Text(tip.$2),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      widget.onAskTip('${tip.$1}: ${tip.$2}\nHow can I follow this health tip safely?');
                    },
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  widget.onOpenAI();
                },
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Ask AI a health question'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HomeCard(
    child: Column(
      children: [
        HomeSectionHeading(
          icon: Icons.lightbulb_outline_rounded,
          title: 'Health Tips for You',
          onViewAll: _showAllTips,
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(180),
          child: PageView.builder(
            controller: _controller,
            itemCount: _tips.length,
            clipBehavior: Clip.hardEdge,
            onPageChanged: (value) => setState(() => _current = value),
            itemBuilder: (context, index) {
              final tip = _tips[index];
              return Padding(
                padding: EdgeInsets.zero,
                child: Material(
                  color: mint,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => widget.onAskTip(
                      '${tip.$1}: ${tip.$2}\nCan you explain this health tip and how to follow it safely?',
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: tip.$3.isEmpty
                                ? Center(
                                    child: Icon(tip.$4, color: green, size: 38),
                                  )
                                : Image.asset(
                                    tip.$3,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => Center(
                                      child: Icon(
                                        tip.$4,
                                        color: green,
                                        size: 38,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tip.$1,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: navy,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Flexible(
                                  child: Text(
                                    tip.$2,
                                    maxLines: 6,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Ask AI',
                                        style: TextStyle(
                                          color: green,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      color: green,
                                      size: 15,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 9),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _tips.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: i == _current ? 13 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: i == _current ? green : cardBorder,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
