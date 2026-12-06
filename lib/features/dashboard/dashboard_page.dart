import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

      setState(() {
        _totalValue = totalValue;
        _totalProducts = response.length;
        _lowStockCount = lowStock;
        _outOfStockCount = outOfStock;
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
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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