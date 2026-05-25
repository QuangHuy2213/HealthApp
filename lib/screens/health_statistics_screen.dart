import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:async';
import '../database/database_helper.dart';
import '../services/pedometer_service.dart';

class HealthStatisticsScreen extends StatefulWidget {
  final int userId;
  final int currentTabIndex;
  const HealthStatisticsScreen({
    super.key,
    required this.userId,
    this.currentTabIndex = 0,
  });

  @override
  State<HealthStatisticsScreen> createState() => _HealthStatisticsScreenState();
}

class _HealthStatisticsScreenState extends State<HealthStatisticsScreen> {
  bool _isLoading = true;
  double _currentValue = 0;
  double _initialValue = 0;
  double _heightCm = 0;
  double _targetWeight = 0;
  String _goal = 'Giữ dáng';

  List<FlSpot> _chartData = [];
  List<String> _dateLabels = [];
  List<Map<String, dynamic>> _rawLogs = [];
  int _selectedDays = 30;
  String _selectedCategory = 'weight';
  StreamSubscription<int>? _stepsSubscription;
  Timer? _liveRefreshDebounce;

  @override
  void didUpdateWidget(HealthStatisticsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentTabIndex == 2 && oldWidget.currentTabIndex != 2) {
      _loadData();
    }
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    _stepsSubscription = PedometerService().stepsStream.listen((_) {
      if (!mounted) return;
      if (_selectedCategory == 'steps' || _selectedCategory == 'calories') {
        _liveRefreshDebounce?.cancel();
        _liveRefreshDebounce = Timer(const Duration(milliseconds: 1200), () {
          if (!mounted) return;
          _loadData();
        });
      }
    });
  }

  @override
  void dispose() {
    _stepsSubscription?.cancel();
    _liveRefreshDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final profile = await DatabaseHelper().getUserProfile(widget.userId);

    if (_selectedCategory == 'weight') {
      _rawLogs = await DatabaseHelper().getWeightLogs(widget.userId);
    } else if (_selectedCategory == 'steps') {
      _rawLogs = await DatabaseHelper().getStepsLogs(widget.userId);
    } else {
      _rawLogs = await DatabaseHelper().getCaloriesLogs(widget.userId);
    }

    if (profile != null) {
      _heightCm = (profile['height_cm'] as num?)?.toDouble() ?? 175.0;
      _targetWeight = (profile['target_weight_kg'] as num?)?.toDouble() ?? 0;
      _goal = profile['goal'] ?? 'Giữ dáng';
      if (_selectedCategory == 'weight') {
        _currentValue = (profile['current_weight_kg'] as num?)?.toDouble() ?? 0;
      }
    }

    if (_targetWeight == 0 && _heightCm > 0) {
      _targetWeight = 22 * (_heightCm / 100) * (_heightCm / 100);
    }

    _filterChartData();

    setState(() {
      _isLoading = false;
    });
  }

  void _filterChartData() {
    List<FlSpot> spots = [];
    List<String> labels = [];

    double initialVal = 0;
    double currentVal = 0;

    if (_rawLogs.isNotEmpty) {
      DateTime now = DateTime.now();
      DateTime cutoffDate = _selectedDays == 0
          ? DateTime(2000)
          : now.subtract(Duration(days: _selectedDays));

      var filteredLogs = _rawLogs.where((log) {
        DateTime date = DateTime.parse(log['recorded_date']);
        return date.isAfter(cutoffDate) || date.isAtSameMomentAs(cutoffDate);
      }).toList();

      if (filteredLogs.isEmpty && _rawLogs.isNotEmpty) {
        filteredLogs = [_rawLogs.last];
      }

      if (filteredLogs.isNotEmpty) {
        String key = _selectedCategory == 'weight'
            ? 'weight_kg'
            : (_selectedCategory == 'steps' ? 'step_count' : 'value');

        initialVal = (filteredLogs.first[key] as num).toDouble();
        currentVal = (filteredLogs.last[key] as num).toDouble();

        for (int i = 0; i < filteredLogs.length; i++) {
          double val = (filteredLogs[i][key] as num).toDouble();
          spots.add(FlSpot(i.toDouble(), val));

          String rawDate = filteredLogs[i]['recorded_date'];
          List<String> parts = rawDate.split('-');
          if (parts.length == 3) {
            labels.add('${parts[2]}/${parts[1]}');
          } else {
            labels.add(rawDate);
          }
        }
      }
    } else {
      spots.add(FlSpot(0, _currentValue));
      labels.add('Hôm nay');
    }

    setState(() {
      _chartData = spots;
      _dateLabels = labels;
      _initialValue = initialVal;
      _currentValue = currentVal;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF00C47E)),
      );
    }

    double heightM = _heightCm / 100;
    double bmi =
        (_heightCm > 0 && _selectedCategory == 'weight' && _currentValue > 0)
        ? (_currentValue / (heightM * heightM))
        : 0;

    String bmiStatus = 'Chưa rõ';
    Color bmiColor = Colors.grey;
    if (bmi > 0) {
      if (bmi < 18.5) {
        bmiStatus = 'Thiếu cân';
        bmiColor = Colors.blue;
      } else if (bmi < 25.0) {
        bmiStatus = 'Bình thường';
        bmiColor = const Color(0xFF00C47E);
      } else if (bmi < 30.0) {
        bmiStatus = 'Thừa cân';
        bmiColor = Colors.orange;
      } else {
        bmiStatus = 'Béo phì';
        bmiColor = Colors.red;
      }
    }

    double diff = _currentValue - _initialValue;
    String unit = _selectedCategory == 'weight'
        ? 'kg'
        : (_selectedCategory == 'steps' ? 'bước' : 'kcal');
    String trendText = diff > 0
        ? '+${diff.toStringAsFixed(_selectedCategory == 'weight' ? 1 : 0)} $unit'
        : '${diff.toStringAsFixed(_selectedCategory == 'weight' ? 1 : 0)} $unit';

    Color trendColor = Colors.grey;
    IconData trendIcon = Icons.drag_handle;

    if (_selectedCategory == 'weight') {
      if (_goal == 'Tăng cân' || _goal == 'Tăng cơ') {
        trendColor = diff > 0
            ? const Color(0xFF00C47E)
            : (diff < 0 ? Colors.red : Colors.grey);
        trendIcon = diff > 0 ? Icons.arrow_upward : Icons.arrow_downward;
      } else if (_goal == 'Giảm cân') {
        trendColor = diff < 0
            ? const Color(0xFF00C47E)
            : (diff > 0 ? Colors.red : Colors.grey);
        trendIcon = diff < 0 ? Icons.arrow_downward : Icons.arrow_upward;
      } else {
        trendColor = diff == 0 ? const Color(0xFF00C47E) : Colors.orange;
      }
    } else {
      trendColor = diff >= 0 ? const Color(0xFF00C47E) : Colors.orange;
      trendIcon = diff >= 0 ? Icons.arrow_upward : Icons.arrow_downward;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Thống kê Sức khỏe',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: const Color(0xFF00C47E),
        onRefresh: () async {
          await _loadData();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    _buildCategoryTab(
                      'Cân nặng',
                      'weight',
                      Icons.monitor_weight_outlined,
                    ),
                    _buildCategoryTab(
                      'Bước chân',
                      'steps',
                      Icons.directions_walk,
                    ),
                    _buildCategoryTab(
                      'Calo',
                      'calories',
                      Icons.local_fire_department_outlined,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    _buildTimeTab('7 ngày', 7),
                    _buildTimeTab('30 ngày', 30),
                    _buildTimeTab('Tất cả', 0),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _selectedDays == 0
                              ? 'Toàn bộ thời gian'
                              : 'Trong $_selectedDays ngày qua',
                          style: const TextStyle(color: Colors.grey),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: trendColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            trendText,
                            style: TextStyle(
                              color: trendColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_currentValue.toStringAsFixed(_selectedCategory == 'weight' ? 1 : 0)} $unit',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 30),

                    SizedBox(
                      height: 180,
                      child: _chartData.isEmpty
                          ? const Center(child: Text('Chưa có dữ liệu'))
                          : LineChart(
                              LineChartData(
                                minX: 0,
                                maxX:
                                    (_chartData.length > 1
                                            ? _chartData.length - 1
                                            : 1)
                                        .toDouble(),
                                gridData: FlGridData(
                                  show: true,
                                  drawVerticalLine: false,
                                  getDrawingHorizontalLine: (value) => FlLine(
                                    color: Colors.grey.shade100,
                                    strokeWidth: 1,
                                  ),
                                ),
                                titlesData: FlTitlesData(
                                  rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  leftTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      getTitlesWidget: (value, meta) {
                                        int index = value.toInt();
                                        if (index >= 0 &&
                                            index < _dateLabels.length) {
                                          if (_chartData.length < 8 ||
                                              index == 0 ||
                                              index == _dateLabels.length - 1 ||
                                              index ==
                                                  _dateLabels.length ~/ 2) {
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                top: 8.0,
                                              ),
                                              child: Text(
                                                _dateLabels[index],
                                                style: const TextStyle(
                                                  color: Colors.grey,
                                                  fontSize: 10,
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                        return const Text('');
                                      },
                                    ),
                                  ),
                                ),
                                borderData: FlBorderData(show: false),
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: _chartData.length == 1
                                        ? [
                                            FlSpot(0, _chartData[0].y),
                                            FlSpot(1, _chartData[0].y),
                                          ]
                                        : _chartData,
                                    isCurved: true,
                                    color: const Color(0xFF00C47E),
                                    barWidth: 4,
                                    isStrokeCapRound: true,
                                    dotData: FlDotData(
                                      show: _chartData.length < 15,
                                      getDotPainter:
                                          (spot, percent, barData, index) =>
                                              FlDotCirclePainter(
                                                radius: 4,
                                                color: Colors.white,
                                                strokeWidth: 2,
                                                strokeColor: const Color(
                                                  0xFF00C47E,
                                                ),
                                              ),
                                    ),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      gradient: LinearGradient(
                                        colors: [
                                          const Color(
                                            0xFF00C47E,
                                          ).withValues(alpha: 0.3),
                                          const Color(
                                            0xFF00C47E,
                                          ).withValues(alpha: 0.0),
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                    ),
                                  ),
                                ],
                                lineTouchData: LineTouchData(
                                  touchTooltipData: LineTouchTooltipData(
                                    tooltipBgColor: const Color(0xFF1E293B),
                                    getTooltipItems:
                                        (List<LineBarSpot> touchedBarSpots) {
                                          return touchedBarSpots.map((barSpot) {
                                            return LineTooltipItem(
                                              '${barSpot.y.toStringAsFixed(_selectedCategory == 'weight' ? 1 : 0)} $unit\n${_dateLabels[barSpot.x.toInt()]}',
                                              const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            );
                                          }).toList();
                                        },
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              if (_selectedCategory == 'weight') ...[
                _buildWeightStats(
                  bmi,
                  bmiStatus,
                  bmiColor,
                  diff,
                  trendIcon,
                  trendColor,
                ),
              ] else if (_selectedCategory == 'steps') ...[
                _buildStepsStats(diff, trendIcon, trendColor),
              ] else ...[
                _buildCaloriesStats(diff, trendIcon, trendColor),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryTab(String title, String category, IconData icon) {
    bool isActive = _selectedCategory == category;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedCategory = category);
          _loadData();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive
                ? const Color(0xFF00C47E).withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isActive ? const Color(0xFF00C47E) : Colors.grey,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                  color: isActive ? const Color(0xFF00C47E) : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeTab(String title, int daysValue) {
    bool isActive = _selectedDays == daysValue;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedDays = daysValue);
          _filterChartData();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 2,
                    ),
                  ]
                : [],
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isActive ? const Color(0xFF00C47E) : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeightStats(
    double bmi,
    String bmiStatus,
    Color bmiColor,
    double diff,
    IconData trendIcon,
    Color trendColor,
  ) {
    double progress = 0;
    if (_initialValue != _targetWeight && _chartData.isNotEmpty) {
      double rootWeight = (_rawLogs.isNotEmpty)
          ? (_rawLogs.first['weight_kg'] as num).toDouble()
          : _currentValue;
      progress = (_currentValue - rootWeight) / (_targetWeight - rootWeight);
      if (progress < 0) progress = 0;
      if (progress > 1) progress = 1;
    } else {
      progress = 1;
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                'Hiện tại',
                '${_currentValue.toStringAsFixed(1)} kg',
                diff,
                trendIcon,
                trendColor,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(child: _buildBMIWeightCard(bmi, bmiStatus, bmiColor)),
          ],
        ),
        const SizedBox(height: 16),
        _buildProgressCard(progress),
      ],
    );
  }

  Widget _buildStepsStats(double diff, IconData trendIcon, Color trendColor) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                'Trung bình',
                '${_chartData.isEmpty ? 0 : (_chartData.fold(0.0, (sum, item) => sum + item.y) / _chartData.length).toInt()} bước',
                diff,
                trendIcon,
                trendColor,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildStatCard(
                'Tổng cộng',
                '${_chartData.fold(0.0, (sum, item) => sum + item.y).toInt()} bước',
                null,
                null,
                null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCaloriesStats(
    double diff,
    IconData trendIcon,
    Color trendColor,
  ) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                'Trung bình',
                '${_chartData.isEmpty ? 0 : (_chartData.fold(0.0, (sum, item) => sum + item.y) / _chartData.length).toInt()} kcal',
                diff,
                trendIcon,
                trendColor,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildStatCard(
                'Tổng cộng',
                '${_chartData.fold(0.0, (sum, item) => sum + item.y).toInt()} kcal',
                null,
                null,
                null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    double? diff,
    IconData? icon,
    Color? color,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          if (diff != null && icon != null && color != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(icon, color: color, size: 16),
                Text(
                  ' ${diff.abs().toStringAsFixed(_selectedCategory == 'weight' ? 1 : 0)}',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBMIWeightCard(double bmi, String bmiStatus, Color bmiColor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Chỉ số BMI', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          Text(
            bmi.toStringAsFixed(1),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: bmiColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              bmiStatus,
              style: TextStyle(
                color: bmiColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressCard(double progress) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.emoji_events, color: Color(0xFF00C47E)),
              SizedBox(width: 8),
              Text(
                'Tiến độ mục tiêu',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Bạn đang phấn đấu theo mục tiêu "$_goal". Cân nặng mục tiêu: ${_targetWeight.toStringAsFixed(1)} kg.',
            style: const TextStyle(color: Colors.grey, height: 1.5),
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.grey.shade200,
            color: const Color(0xFF00C47E),
            minHeight: 8,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${(progress * 100).toInt()}%',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF00C47E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
