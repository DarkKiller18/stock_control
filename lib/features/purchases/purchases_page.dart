import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PurchasesPage extends StatefulWidget {
  const PurchasesPage({super.key});

  @override
  State<PurchasesPage> createState() => _PurchasesPageState();
}

class _PurchasesPageState extends State<PurchasesPage> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _suppliers = [];
  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;
  String? _error;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final orders = await supabase
          .from('purchase_orders')
          .select('*, suppliers(name), purchase_items(quantity, price, products(name, unit))')
          .order('created_at', ascending: false);
      final suppliers = await supabase.from('suppliers').select('id, name');
      final products = await supabase.from('products').select('id, name, sku');

      if (!mounted) return;
      setState(() {
        _orders = List<Map<String, dynamic>>.from(orders);
        _suppliers = List<Map<String, dynamic>>.from(suppliers);
        _products = List<Map<String, dynamic>>.from(products);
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

  void _showCreateOrderDialog() async {
    if (_isProcessing) return;
    if (_suppliers.isEmpty || _products.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Нет поставщиков или товаров')));
      return;
    }

    String? selectedSupplierId;
    String? selectedProductId;
    final quantityController = TextEditingController();
    final priceController = TextEditingController();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новый заказ'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Поставщик'),
                items: _suppliers.map((s) => DropdownMenuItem(
                  value: s['id'] as String,
                  child: Text(s['name']),
                )).toList(),
                onChanged: (val) => selectedSupplierId = val,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Товар'),
                items: _products.map((p) => DropdownMenuItem(
                  value: p['id'] as String,
                  child: Text('${p['name']} (${p['sku']})'),
                )).toList(),
                onChanged: (val) => selectedProductId = val,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: quantityController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Количество'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Цена за единицу'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          ElevatedButton(
            onPressed: () {
              final qty = double.tryParse(quantityController.text);
              final price = double.tryParse(priceController.text);
              if (selectedSupplierId == null || selectedProductId == null || qty == null || price == null) return;
              Navigator.pop(context, {
                'supplier_id': selectedSupplierId,
                'product_id': selectedProductId,
                'quantity': qty,
                'price': price,
              });
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );

    if (result == null || !mounted) return;

    if (mounted) setState(() => _isProcessing = true);

    try {
      final order = await supabase.from('purchase_orders').insert({
        'supplier_id': result['supplier_id'],
        'status': 'ordered',
        'expected_date': DateTime.now().add(const Duration(days: 7)).toIso8601String(),
      }).select().single();

      await supabase.from('purchase_items').insert({
        'order_id': order['id'],
        'product_id': result['product_id'],
        'quantity': result['quantity'],
        'price': result['price'],
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Заказ создан!')));
      _fetchData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Закупки'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchData),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => Supabase.instance.client.auth.signOut()),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Ошибка: $_error'))
          : _orders.isEmpty
          ? const Center(child: Text('Нет заказов'))
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _orders.length,
        itemBuilder: (context, index) {
          final o = _orders[index];
          final supplier = o['suppliers']?['name'] ?? 'Неизвестный поставщик';
          final items = o['purchase_items'] as List? ?? [];
          final status = o['status'];

          Color statusColor;
          switch (status) {
            case 'ordered': statusColor = Colors.blue; break;
            case 'received': statusColor = Colors.green; break;
            case 'cancelled': statusColor = Colors.red; break;
            default: statusColor = Colors.grey;
          }

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Заказ #${o['id'].toString().substring(0, 8)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                        child: Text(status, style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  Text('Поставщик: $supplier', style: const TextStyle(color: Colors.grey)),
                  const Divider(),
                  ...items.map((item) {
                    final product = item['products']?['name'] ?? 'Товар';
                    return Text('• $product — ${item['quantity']} шт (${item['price']} ₽)');
                  }),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateOrderDialog,
        icon: const Icon(Icons.add),
        label: const Text('Новый заказ'),
      ),
    );
  }
}