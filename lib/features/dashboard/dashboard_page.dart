import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final supabase = Supabase.instance.client;
  bool _isLoading = true;
  String? _error;

  double _totalValue = 0;
  int _totalProducts = 0;
  int _lowStockCount = 0;
  int _outOfStockCount = 0;

  List<double> _receipts = List.filled(7, 0);
  List<double> _issues = List.filled(7, 0);
  List<String> _days = [];

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await supabase
          .from('products')
          .select('*, stock_balances(quantity), product_costs(cost)');

      if (!mounted) return;

      double totalValue = 0;
      int lowStock = 0;
      int outOfStock = 0;

      for (var p in response) {
        final balances = p['stock_balances'] as List? ?? [];
        final costObj = p['product_costs'];
        double cost = 0;
        if (costObj != null && costObj is List && costObj.isNotEmpty) {
          cost = (costObj[0]['cost'] as num).toDouble();
        } else if (costObj is Map) {
          cost = (costObj['cost'] as num).toDouble();
        }

        double totalQty = 0;
        for (var b in balances) {
          totalQty += (b['quantity'] as num).toDouble();
        }

        totalValue += totalQty * cost;

        final minStock = (p['min_stock'] as num).toDouble();
        if (totalQty == 0) {
          outOfStock++;
        } else if (totalQty < minStock) {
          lowStock++;
        }
      }

      final now = DateTime.now();
      final startDate = now.subtract(const Duration(days: 7));

      final movements = await supabase
          .from('stock_movements')
          .select('type, quantity, created_at')
          .gte('created_at', startDate.toIso8601String());

      List<double> receipts = List.filled(7, 0);
      List<double> issues = List.filled(7, 0);
      List<String> days = [];

      for (int i = 0; i < 7; i++) {
        final day = now.subtract(Duration(days: 6 - i));
        days.add('${day.day}.${day.month}');
      }

      for (var m in movements) {
        final date = DateTime.parse(m['created_at']).toLocal();
        final diff = now.difference(date).inDays;
        if (diff >= 0 && diff < 7) {
          final index = 6 - diff;
          final qty = (m['quantity'] as num).toDouble();
          if (m['type'] == 'receipt') {
            receipts[index] += qty;
          } else if (m['type'] == 'issue') {
            issues[index] += qty;
          }
        }
      }

      setState(() {
        _totalValue = totalValue;
        _totalProducts = response.length;
        _lowStockCount = lowStock;
        _outOfStockCount = outOfStock;
        _receipts = receipts;
        _issues = issues;
        _days = days;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Дашборд'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchStats),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => Supabase.instance.client.auth.signOut()),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Ошибка: $_error'))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildStatCard(
              'Общая стоимость запасов',
              '${_totalValue.toStringAsFixed(0)} ₽',
              Icons.monetization_on,
              Colors.green,
            ),
            const SizedBox(height: 12),
            _buildStatCard(
              'Всего позиций',
              '$_totalProducts',
              Icons.inventory,
              Colors.blue,
            ),
            const SizedBox(height: 12),
            _buildStatCard(
              'Дефицит (ниже минимума)',
              '$_lowStockCount',
              Icons.warning,
              Colors.orange,
            ),
            const SizedBox(height: 12),
            _buildStatCard(
              'Отсутствуют (0 остаток)',
              '$_outOfStockCount',
              Icons.error,
              Colors.red,
            ),
            const SizedBox(height: 24),
            const Text(
              'Движение товаров за неделю',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              height: 250,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: _getMaxY(),
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          if (value.toInt() >= 0 && value.toInt() < _days.length) {
                            return Text(
                              _days[value.toInt()],
                              style: const TextStyle(fontSize: 10, color: Colors.grey),
                            );
                          }
                          return const Text('');
                        },
                      ),
                    ),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: true, reservedSize: 30),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: false),
                  gridData: const FlGridData(show: false),
                  barGroups: List.generate(7, (index) {
                    return BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: _receipts[index],
                          color: Colors.green,
                          width: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: _issues[index],
                          color: Colors.red,
                          width: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegendItem(Colors.green, 'Приход'),
                const SizedBox(width: 20),
                _buildLegendItem(Colors.red, 'Расход'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  double _getMaxY() {
    double maxVal = 0;
    for (var v in _receipts) {
      if (v > maxVal) maxVal = v;
    }
    for (var v in _issues) {
      if (v > maxVal) maxVal = v;
    }
    return maxVal > 0 ? maxVal * 1.2 : 10;
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14, color: Colors.grey)),
                  const SizedBox(height: 6),
                  Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}