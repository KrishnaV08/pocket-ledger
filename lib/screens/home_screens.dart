import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../app/category_meta.dart';
import '../app/format.dart';
import '../app/palette.dart';
import '../cubits/expenses_cubit.dart';
import '../expense.dart';
import '../widgets/animated_amount.dart';
import '../widgets/glass_card.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ExpensesCubit, List<Expense>>(
      builder: (context, items) {
        final now = DateTime.now();
        bool sameDay(DateTime a, DateTime b) =>
            a.year == b.year && a.month == b.month && a.day == b.day;

        final month = items
            .where((e) => e.date.year == now.year && e.date.month == now.month)
            .toList();
        final monthTotal = month.fold<double>(0, (s, e) => s + e.amount);

        final week = List.generate(7, (i) {
          final d = DateTime(now.year, now.month, now.day - (6 - i));
          return items
              .where((e) => sameDay(e.date, d))
              .fold<double>(0, (s, e) => s + e.amount);
        });

        final byCat = <String, double>{};
        for (final e in month) {
          byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
        }
        final top = byCat.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        final recent = items.take(6).toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
            children: [
              _Header(greeting: _greeting()),
              const SizedBox(height: 22),
              _HeroCard(total: monthTotal, count: month.length, week: week)
                  .animate()
                  .fadeIn(duration: 600.ms)
                  .slideY(begin: .08, curve: Curves.easeOutCubic),
              if (top.isNotEmpty) ...[
                const SizedBox(height: 26),
                const _SectionTitle('Top categories'),
                const SizedBox(height: 12),
                _CategoryCard(top: top.take(4).toList(), total: monthTotal)
                    .animate()
                    .fadeIn(delay: 150.ms, duration: 600.ms)
                    .slideY(begin: .08, curve: Curves.easeOutCubic),
              ],
              const SizedBox(height: 26),
              const _SectionTitle('Recent'),
              const SizedBox(height: 12),
              if (recent.isEmpty)
                const _EmptyState()
              else
                for (var i = 0; i < recent.length; i++)
                  Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ExpenseRow(expense: recent[i]),
                      )
                      .animate(key: ValueKey(recent[i].id), delay: (80 * i).ms)
                      .fadeIn(duration: 450.ms)
                      .slideX(begin: .08, curve: Curves.easeOutCubic),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.greeting});
  final String greeting;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Palette.glassFill,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Palette.glassBorder),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_rounded, size: 12, color: Palette.teal),
                    SizedBox(width: 5),
                    Text(
                      'ON-DEVICE AI',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700,
                        color: Palette.textDim,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                greeting,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Here is where your money went.',
                style: TextStyle(color: Palette.textDim),
              ),
            ],
          ),
        ),
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: Palette.brand,
          ),
          child: const Icon(
            Icons.account_balance_wallet_rounded,
            color: Colors.white,
          ),
        ),
      ],
    ).animate().fadeIn(duration: 500.ms);
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.total,
    required this.count,
    required this.week,
  });
  final double total;
  final int count;
  final List<double> week;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 30,
      glow: const Color.fromARGB(255, 233, 255, 236),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Spent in ${DateFormat('MMMM').format(DateTime.now())}',
                style: const TextStyle(color: Palette.textDim),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x1AFFFFFF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$count expense${count == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedAmount(
            total,
            style: const TextStyle(
              fontSize: 46,
              height: 1.1,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.5,
              fontFeatures: tabularFigures,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(height: 84, child: _Sparkline(values: week)),
          const SizedBox(height: 6),
          const Text(
            'Last 7 days',
            style: TextStyle(fontSize: 12, color: Palette.textDim),
          ),
        ],
      ),
    );
  }
}

class _Sparkline extends StatelessWidget {
  const _Sparkline({required this.values});
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<double>(0, (m, v) => v > m ? v : m);
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxV == 0 ? 1 : maxV * 1.25,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < values.length; i++)
                FlSpot(i.toDouble(), values[i]),
            ],
            isCurved: true,
            curveSmoothness: .3,
            barWidth: 3,
            gradient: Palette.brand,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Palette.violet.withAlpha(90),
                  Palette.violet.withAlpha(0),
                ],
              ),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      letterSpacing: -.2,
    ),
  );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.top, required this.total});
  final List<MapEntry<String, double>> top;
  final double total;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        children: [
          for (var i = 0; i < top.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            _CategoryRow(
              meta: metaFor(top[i].key),
              amount: top[i].value,
              fraction: total == 0 ? 0 : top[i].value / total,
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.meta,
    required this.amount,
    required this.fraction,
  });
  final CategoryMeta meta;
  final double amount;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: meta.color.withAlpha(45),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(meta.icon, size: 20, color: meta.color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    meta.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  Text(
                    rupees.format(amount),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: fraction),
                duration: 900.ms,
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 6,
                    backgroundColor: const Color(0x1AFFFFFF),
                    valueColor: AlwaysStoppedAnimation(meta.color),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _dateLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(DateTime(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat('d MMM').format(d);
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({required this.expense});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final meta = metaFor(expense.category);
    final d = expense.description;
    final title = d.isEmpty ? d : d[0].toUpperCase() + d.substring(1);

    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: meta.color.withAlpha(45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(meta.icon, color: meta.color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${meta.label} · ${_dateLabel(expense.date)}',
                  style: const TextStyle(fontSize: 13, color: Palette.textDim),
                ),
              ],
            ),
          ),
          Text(
            rupees.format(expense.amount),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              fontFeatures: tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      child: Column(
        children: [
          const Icon(
                Icons.auto_awesome_rounded,
                size: 34,
                color: Palette.violet,
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scale(
                begin: const Offset(.9, .9),
                end: const Offset(1.15, 1.15),
                duration: 1200.ms,
                curve: Curves.easeInOut,
              ),
          const SizedBox(height: 14),
          const Text(
            'Tell me what you spent',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap the glowing button and type something like\n'
            '"450 groceries and 200 cab yesterday".',
            textAlign: TextAlign.center,
            style: TextStyle(color: Palette.textDim, height: 1.4),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms);
  }
}
