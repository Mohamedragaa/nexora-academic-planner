import 'package:student_academic_planner/app/app_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/study_task.dart';

/// Personal workspace calendar.
///
/// This screen intentionally has its own Sage & Cream visual identity.
/// It does not reuse CalendarScreen, so the Student and Teacher calendars
/// can keep their existing appearance and behavior untouched.
class PersonalCalendarScreen extends StatefulWidget {
  const PersonalCalendarScreen({
    super.key,
    required this.tasks,
    required this.onAddTask,
    required this.onViewTasks,
    this.onEditTask,
    this.onToggleTaskCompletion,
  });

  final List<StudyTask> tasks;
  final Future<void> Function(DateTime date) onAddTask;
  final VoidCallback onViewTasks;
  final Future<void> Function(StudyTask task)? onEditTask;
  final Future<void> Function(StudyTask task, bool isDone)?
      onToggleTaskCompletion;

  @override
  State<PersonalCalendarScreen> createState() => _PersonalCalendarScreenState();
}

enum _PersonalCalendarView { week, month }

class _PersonalCalendarScreenState extends State<PersonalCalendarScreen> {
  static const List<String> _weekdays = [
    'SAT',
    'SUN',
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
  ];

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  late DateTime _selectedDate;
  late DateTime _visibleMonth;
  _PersonalCalendarView _view = _PersonalCalendarView.week;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _selectedDate = DateUtils.dateOnly(DateTime.now());
    _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

// Personal Calendar uses one mature Sage / Forest Green color family.
// Status indicators also stay within this palette instead of using red/orange.
  Color get _pageColor =>
      _isDark ? const Color(0xFF151E17) : const Color(0xFFF4F5EE);
  Color get _cardColor =>
      _isDark ? const Color(0xFF202B22) : const Color(0xFFFFFEFA);
  Color get _sage =>
      _isDark ? const Color(0xFF9AB69B) : const Color(0xFF6F8C72);
  Color get _deepSage =>
      _isDark ? const Color(0xFF2E4433) : const Color(0xFF2F4936);
  Color get _softSage =>
      _isDark ? const Color(0xFF2A3B2D) : const Color(0xFFE4EBDD);
  Color get _paleSage =>
      _isDark ? const Color(0xFF263429) : const Color(0xFFF0F4EC);
  Color get _textColor =>
      _isDark ? const Color(0xFFF0F3EC) : const Color(0xFF27352A);
  Color get _mutedColor =>
      _isDark ? const Color(0xFFB3BEB1) : const Color(0xFF758175);
  Color get _lineColor =>
      _isDark ? const Color(0xFF3A493B) : const Color(0xFFDDE5D9);
  Color get _completedGreen =>
      _isDark ? const Color(0xFFB1C8AF) : const Color(0xFFAAC0A5);
  Color get _overdueGreen =>
      _isDark ? const Color(0xFF8EAD92) : const Color(0xFF49684F);

  DateTime get _today => DateUtils.dateOnly(DateTime.now());
  DateTime get _firstOfMonth =>
      DateTime(_visibleMonth.year, _visibleMonth.month, 1);
  int get _daysInMonth =>
      DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;

// Dart weekday: Monday=1, ... Saturday=6, Sunday=7.
// This offset deliberately makes Saturday the first day of the week.
  int get _monthStartOffset => (_firstOfMonth.weekday + 1) % 7;

  DateTime _startOfWeek(DateTime date) {
    final normalized = DateUtils.dateOnly(date);
    final daysSinceSaturday = (normalized.weekday + 1) % 7;
    return normalized.subtract(Duration(days: daysSinceSaturday));
  }

  List<StudyTask> _tasksOn(DateTime date) {
    final day = DateUtils.dateOnly(date);
    final result = widget.tasks
        .where((task) => DateUtils.dateOnly(task.dueDate) == day)
        .toList();
    result.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return result;
  }

  List<StudyTask> get _selectedDayTasks {
    final tasks = _tasksOn(_selectedDate);
    switch (_filter) {
      case 'Open':
        return tasks.where((task) => !task.isDone).toList();
      case 'Done':
        return tasks.where((task) => task.isDone).toList();
      case 'All':
      default:
        return tasks;
    }
  }

  int _openCount(DateTime date) =>
      _tasksOn(date).where((task) => !task.isDone).length;

  int _doneCount(DateTime date) =>
      _tasksOn(date).where((task) => task.isDone).length;

  int get _overdueCount =>
      widget.tasks.where((task) => task.isOverdue && !task.isDone).length;

  void _selectDate(DateTime date) {
    setState(() {
      _selectedDate = DateUtils.dateOnly(date);
      _visibleMonth = DateTime(date.year, date.month);
    });
  }

  void _goToday() => _selectDate(_today);

  void _goPrevious() {
    setState(() {
      if (_view == _PersonalCalendarView.week) {
        _selectedDate = _selectedDate.subtract(const Duration(days: 7));
        _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
      } else {
        _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1);
        final lastDay = DateTime(
          _visibleMonth.year,
          _visibleMonth.month + 1,
          0,
        ).day;
        _selectedDate = DateTime(
          _visibleMonth.year,
          _visibleMonth.month,
          _selectedDate.day > lastDay ? lastDay : _selectedDate.day,
        );
      }
    });
  }

  void _goNext() {
    setState(() {
      if (_view == _PersonalCalendarView.week) {
        _selectedDate = _selectedDate.add(const Duration(days: 7));
        _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
      } else {
        _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
        final lastDay = DateTime(
          _visibleMonth.year,
          _visibleMonth.month + 1,
          0,
        ).day;
        _selectedDate = DateTime(
          _visibleMonth.year,
          _visibleMonth.month,
          _selectedDate.day > lastDay ? lastDay : _selectedDate.day,
        );
      }
    });
  }

  String _monthTitle(DateTime date) =>
      '${_months[date.month - 1]} ${date.year}';

  String _fullDate(DateTime date) =>
      '${_weekdays[(date.weekday + 1) % 7].toLowerCase()}, '
      '${_months[date.month - 1]} ${date.day}';

  void _addTask() => unawaited(widget.onAddTask(_selectedDate));

  @override
  Widget build(BuildContext context) {
    final totalOpen = widget.tasks.where((task) => !task.isDone).length;
    final totalDone = widget.tasks.where((task) => task.isDone).length;

    return Container(
      color: _pageColor,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 18),
                _buildOverviewStrip(
                  totalOpen: totalOpen,
                  totalDone: totalDone,
                ),
                const SizedBox(height: 22),
                _buildMonthControls(),
                const SizedBox(height: 14),
                _buildCalendarCard(),
                const SizedBox(height: 22),
                _buildSelectedDayHeader(),
                const SizedBox(height: 12),
                _buildFilters(),
                const SizedBox(height: 12),
                _buildTaskList(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: _deepSage,
            borderRadius: BorderRadius.circular(17),
          ),
          child: const Icon(
            Icons.calendar_month_rounded,
            color: Colors.white,
            size: 28,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                'Personal calendar',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: _textColor,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.65,
                    ),
              ),
              const SizedBox(height: 4),
              AppText(
                'Make time for what matters.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _mutedColor,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: _cardColor,
          shape: CircleBorder(side: BorderSide(color: _lineColor)),
          child: IconButton(
            tooltip: localizeUiText('Show all tasks'),
            onPressed: widget.onViewTasks,
            icon: Icon(Icons.view_list_rounded, color: _deepSage),
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewStrip({
    required int totalOpen,
    required int totalDone,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      decoration: BoxDecoration(
        color: _softSage,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _lineColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildOverviewMetric(
              label: 'TO DO',
              value: '$totalOpen',
              icon: Icons.radio_button_unchecked_rounded,
            ),
          ),
          Container(width: 1, height: 38, color: _lineColor),
          Expanded(
            child: _buildOverviewMetric(
              label: 'COMPLETED',
              value: '$totalDone',
              icon: Icons.check_circle_outline_rounded,
            ),
          ),
          Container(width: 1, height: 38, color: _lineColor),
          Expanded(
            child: _buildOverviewMetric(
              label: 'OVERDUE',
              value: '$_overdueCount',
              icon: Icons.schedule_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewMetric({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: _deepSage),
              const SizedBox(width: 5),
              Expanded(
                child: AppText(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _mutedColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.45,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          AppText(
            value,
            style: TextStyle(
              color: _deepSage,
              fontSize: 25,
              height: 1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthControls() {
    final label = _view == _PersonalCalendarView.month
        ? _monthTitle(_visibleMonth)
        : _monthTitle(_selectedDate);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                label,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: _textColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.35,
                    ),
              ),
              const SizedBox(height: 3),
              AppText(
                _view == _PersonalCalendarView.week
                    ? 'Saturday start  ·  Weekly overview'
                    : 'Monthly overview  ·  Select a day',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _mutedColor,
                    ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: localizeUiText(
            _view == _PersonalCalendarView.week
                ? 'Previous week'
                : 'Previous month',
          ),
          visualDensity: VisualDensity.compact,
          onPressed: _goPrevious,
          icon: Icon(Icons.chevron_left_rounded, color: _deepSage, size: 27),
        ),
        IconButton(
          tooltip: localizeUiText(
            _view == _PersonalCalendarView.week ? 'Next week' : 'Next month',
          ),
          visualDensity: VisualDensity.compact,
          onPressed: _goNext,
          icon: Icon(Icons.chevron_right_rounded, color: _deepSage, size: 27),
        ),
        const SizedBox(width: 3),
        TextButton(
          onPressed: _goToday,
          style: TextButton.styleFrom(
            foregroundColor: _deepSage,
            backgroundColor: _softSage,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const AppText('Today'),
        ),
      ],
    );
  }

  Widget _buildCalendarCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 17, 16, 17),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _lineColor),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _paleSage,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                _buildViewButton('Week view', _PersonalCalendarView.week),
                _buildViewButton('Month view', _PersonalCalendarView.month),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (_view == _PersonalCalendarView.month) ...[
            Row(
              children: _weekdays
                  .map(
                    (day) => Expanded(
                      child: Center(
                        child: AppText(
                          day,
                          style: TextStyle(
                            color: _mutedColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.15,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
          ],
          if (_view == _PersonalCalendarView.week)
            _buildWeekGrid()
          else
            _buildMonthGrid(),
          const SizedBox(height: 18),
          Divider(height: 1, color: _lineColor),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 8,
            children: [
              _buildLegendDot(_sage, 'To do'),
              _buildLegendDot(_completedGreen, 'Completed'),
              _buildLegendDot(_overdueGreen, 'Overdue'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildViewButton(String label, _PersonalCalendarView view) {
    final selected = _view == view;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () => setState(() => _view = view),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: selected ? _deepSage : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(
            child: AppText(
              label,
              style: TextStyle(
                color: selected ? Colors.white : _mutedColor,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeekGrid() {
    final start = _startOfWeek(_selectedDate);

// This Row is inside a vertically scrolling page, whose height is
// unbounded. Do not use CrossAxisAlignment.stretch here: stretching on
// the vertical axis can create an infinite-height layout constraint and
// make the calendar fail to render.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(7, (index) {
        final day = start.add(Duration(days: index));
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: _buildDayCell(day, monthCell: false),
          ),
        );
      }),
    );
  }

  Widget _buildMonthGrid() {
    final cellCount = ((_monthStartOffset + _daysInMonth + 6) ~/ 7) * 7;

    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - 18) / 7;
        final tileHeight = (tileWidth * 0.86).clamp(64.0, 82.0).toDouble();

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cellCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: tileWidth / tileHeight,
            mainAxisSpacing: 6,
            crossAxisSpacing: 3,
          ),
          itemBuilder: (context, index) {
            final dayNumber = index - _monthStartOffset + 1;
            if (dayNumber < 1 || dayNumber > _daysInMonth) {
              return const SizedBox.shrink();
            }
            final date = DateTime(
              _visibleMonth.year,
              _visibleMonth.month,
              dayNumber,
            );
            return _buildDayCell(date, monthCell: true);
          },
        );
      },
    );
  }

  Widget _buildDayCell(DateTime date, {required bool monthCell}) {
    final day = DateUtils.dateOnly(date);
    final selected = day == _selectedDate;
    final isToday = day == _today;
    final open = _openCount(day);
    final done = _doneCount(day);
    final overdue = _tasksOn(day).any((task) => task.isOverdue && !task.isDone);
    final total = open + done;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dayCircleSize = monthCell
        ? (screenWidth < 360
            ? 25.0
            : screenWidth < 420
                ? 28.0
                : 36.0)
        : (screenWidth < 360
            ? 27.0
            : screenWidth < 420
                ? 30.0
                : 42.0);
    final dayFontSize = monthCell
        ? (screenWidth < 420 ? 11.0 : 15.0)
        : (screenWidth < 420 ? 14.0 : 18.0);

    final fill = selected
        ? _deepSage
        : isToday
            ? _softSage
            : Colors.transparent;
    final numberColor = selected
        ? Colors.white
        : isToday
            ? _deepSage
            : _textColor;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      margin: EdgeInsets.symmetric(horizontal: monthCell ? 1 : 2, vertical: 1),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(monthCell ? 13 : 17),
        border: Border.all(
          color: selected
              ? _deepSage
              : isToday
                  ? _sage
                  : Colors.transparent,
          width: isToday && !selected ? 1.2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(monthCell ? 13 : 17),
          onTap: () => _selectDate(day),
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: monthCell ? 9 : 15,
              horizontal: 1,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                if (!monthCell) ...[
                  AppText(
                    _weekdays[(day.weekday + 1) % 7],
                    style: TextStyle(
                      color: selected ? Colors.white70 : _mutedColor,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 11),
                ],
                Container(
                  width: dayCircleSize,
                  height: dayCircleSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? _sage
                        : isToday
                            ? _cardColor
                            : Colors.transparent,
                    shape: BoxShape.circle,
                    border: isToday && !selected
                        ? Border.all(color: _sage, width: 1.3)
                        : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AppText(
                      '${day.day}',
                      style: TextStyle(
                        color: selected ? Colors.white : numberColor,
                        fontSize: dayFontSize,
                        fontWeight: (selected || isToday)
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: monthCell ? 7 : 10),
                if (total > 0)
                  Container(
                    constraints: BoxConstraints(
                      minWidth: monthCell ? 6 : 18,
                      minHeight: 5,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: monthCell ? 0 : 4,
                      vertical: monthCell ? 0 : 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.16)
                          : _paleSage,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: monthCell
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (overdue) _tinyDot(_overdueGreen),
                              if (open > 0) _tinyDot(_sage),
                              if (done > 0) _tinyDot(_completedGreen),
                            ],
                          )
                        : AppText(
                            '$total',
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: TextStyle(
                              color: selected ? Colors.white : _deepSage,
                              fontSize: 8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  )
                else
                  const SizedBox(height: 5),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tinyDot(Color color) => Container(
        width: 4,
        height: 4,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        AppText(
          label,
          style: TextStyle(color: _mutedColor, fontSize: 10),
        ),
      ],
    );
  }

  Widget _buildSelectedDayHeader() {
    final allDayTasks = _tasksOn(_selectedDate);
    final open = allDayTasks.where((task) => !task.isDone).length;
    final done = allDayTasks.where((task) => task.isDone).length;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                _fullDate(_selectedDate),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: _textColor,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.35,
                    ),
              ),
              const SizedBox(height: 4),
              AppText(
                '$open open · $done completed',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _mutedColor,
                    ),
              ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: _addTask,
          style: FilledButton.styleFrom(
            backgroundColor: _deepSage,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const AppText('Add task'),
        ),
      ],
    );
  }

  Widget _buildFilters() {
    return Wrap(
      spacing: 8,
      children: ['All', 'Open', 'Done'].map((filter) {
        final selected = _filter == filter;
        return ChoiceChip(
          label: AppText(filter),
          selected: selected,
          showCheckmark: false,
          selectedColor: _softSage,
          backgroundColor: _cardColor,
          side: BorderSide(color: selected ? _sage : _lineColor),
          labelStyle: TextStyle(
            color: selected ? _deepSage : _mutedColor,
            fontWeight: FontWeight.w700,
          ),
          onSelected: (_) => setState(() => _filter = filter),
        );
      }).toList(),
    );
  }

  Widget _buildTaskList() {
    final tasks = _selectedDayTasks;
    if (tasks.isEmpty) {
      final message = _filter == 'Done'
          ? 'Completed plans for this day will appear here.'
          : _filter == 'Open'
              ? 'You have no open plans for this day. Enjoy the breathing room.'
              : 'Nothing planned for this day yet. Keep it light, or add a task.';

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 25, 22, 25),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: _lineColor),
        ),
        child: Column(
          children: [
            Container(
              width: 51,
              height: 51,
              decoration: BoxDecoration(
                color: _softSage,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.spa_outlined, color: _deepSage, size: 26),
            ),
            const SizedBox(height: 12),
            AppText(
              'A little space in your day',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textColor,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            AppText(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: _mutedColor, height: 1.4, fontSize: 12),
            ),
            const SizedBox(height: 15),
            OutlinedButton.icon(
              onPressed: _addTask,
              style: OutlinedButton.styleFrom(
                foregroundColor: _deepSage,
                side: BorderSide(color: _sage),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const AppText('Plan something'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: tasks.map(_buildTaskCard).toList(),
    );
  }

  Widget _buildTaskCard(StudyTask task) {
    final overdue = task.isOverdue && !task.isDone;
    final marker = task.isDone
        ? _completedGreen
        : overdue
            ? _overdueGreen
            : _sage;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _lineColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: widget.onEditTask == null
            ? null
            : () => unawaited(widget.onEditTask!(task)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 49,
                decoration: BoxDecoration(
                  color: marker,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        decoration:
                            task.isDone ? TextDecoration.lineThrough : null,
                        decorationColor: _mutedColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 7,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (task.course.trim().isNotEmpty)
                          _buildMetaPill(
                            Icons.book_outlined,
                            task.course,
                            _softSage,
                            _deepSage,
                          ),
                        _buildMetaPill(
                          Icons.sell_outlined,
                          task.type,
                          _pageColor,
                          _mutedColor,
                        ),
                        if (overdue)
                          _buildMetaPill(
                            Icons.schedule_rounded,
                            'Overdue',
                            _softSage,
                            _overdueGreen,
                          ),
                      ],
                    ),
                    if (task.notes.trim().isNotEmpty) ...[
                      const SizedBox(height: 7),
                      AppText(
                        task.notes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _mutedColor,
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 5),
              if (widget.onToggleTaskCompletion != null)
                Checkbox(
                  value: task.isDone,
                  activeColor: _deepSage,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  onChanged: (value) {
                    if (value == null) return;
                    unawaited(widget.onToggleTaskCompletion!(task, value));
                  },
                )
              else
                Icon(
                  task.isDone
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: marker,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaPill(
    IconData icon,
    String label,
    Color background,
    Color foreground,
  ) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 180),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: AppText(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                color: foreground,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
