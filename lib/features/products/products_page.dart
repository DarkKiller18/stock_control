import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;
  String? _error;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  Future<void> _fetchProducts() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await supabase
          .from('products')
          .select('*, stock_balances(id, quantity, warehouse_id, warehouses(name))');

      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(response);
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

  void _showOperationDialog(Map<String, dynamic> product, List<Map<String, dynamic>> balances, bool isReceipt) async {
    if (balances.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Нет остатков на складах')));
      return;
    }
    if (_isProcessing) return;

    final selectedBalance = balances.first;
    final warehouseId = selectedBalance['warehouse_id'];
    final balanceId = selectedBalance['id'];
    final currentQty = (selectedBalance['quantity'] as num).toDouble();

    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isReceipt ? 'Приход: ${product['name']}' : 'Расход: ${product['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Склад: ${selectedBalance['warehouses']?['name'] ?? 'Неизвестен'}'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Количество (${product['unit']})',
                hintText: 'Введите число',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(isReceipt ? 'Принять' : 'Выдать'),
          ),
        ],
      ),
    );

    if (result == null || result.isEmpty) return;

    final qty = double.tryParse(result);
    if (qty == null || qty <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Неверное количество')));
      return;
    }

    if (!isReceipt && qty > currentQty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Недостаточно товара на складе!')));
      return;
    }

    if (mounted) setState(() => _isProcessing = true);

    try {
      final newQty = isReceipt ? currentQty + qty : currentQty - qty;
      await supabase
          .from('stock_balances')
          .update({'quantity': newQty})
          .eq('id', balanceId);

      await supabase.from('stock_movements').insert({
        'operation_id': const Uuid().v4(),
        'type': isReceipt ? 'receipt' : 'issue',
        'product_id': product['id'],
        'from_warehouse_id': isReceipt ? null : warehouseId,
        'to_warehouse_id': isReceipt ? warehouseId : null,
        'quantity': qty,
        'author_id': supabase.auth.currentUser?.id,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Операция выполнена!')));
      _fetchProducts();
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
        title: const Text('Товары'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchProducts),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => Supabase.instance.client.auth.signOut()),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Ошибка: $_error'))
          : _products.isEmpty
          ? const Center(child: Text('Список товаров пуст'))
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _products.length,
        itemBuilder: (context, index) {
          final product = _products[index];
          final balances = (product['stock_balances'] as List? ?? []).cast<Map<String, dynamic>>();

          double totalStock = 0;
          for (var b in balances) {
            totalStock += (b['quantity'] as num).toDouble();
          }

          bool isLowStock = totalStock < (product['min_stock'] as num).toDouble();

          return Card(
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isLowStock ? Colors.red.withValues(alpha: 0.1) : Colors.green.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.inventory_2,
                      color: isLowStock ? Colors.red : Colors.green,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product['name'] ?? 'Без названия',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text('Артикул: ${product['sku']}', style: const TextStyle(color: Colors.grey)),
                        const SizedBox(height: 4),
                        Text(
                          'Остаток: $totalStock ${product['unit']}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isLowStock ? Colors.red : Colors.black87,
                          ),
                        ),
                        if (isLowStock)
                          const Text('Дефицит!', style: TextStyle(color: Colors.red, fontSize: 12)),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.add_circle, color: Colors.green),
                        onPressed: () => _showOperationDialog(product, balances, true),
                        tooltip: 'Принять товар',
                      ),
                      IconButton(
                        icon: const Icon(Icons.remove_circle, color: Colors.red),
                        onPressed: () => _showOperationDialog(product, balances, false),
                        tooltip: 'Выдать товар',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}