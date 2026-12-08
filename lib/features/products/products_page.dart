import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'scanner_page.dart';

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

  void _searchByBarcode(String barcode) {
    final product = _products.firstWhere(
          (p) => p['barcode'] == barcode,
      orElse: () => {},
    );

    if (product.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Товар со штрихкодом $barcode не найден')),
      );
      return;
    }

    final balances = (product['stock_balances'] as List? ?? []).cast<Map<String, dynamic>>();
    _showOperationDialog(product, balances);
  }

  void _showOperationDialog(Map<String, dynamic> product, List<Map<String, dynamic>> balances) async {
    if (balances.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Нет остатков на складах')));
      return;
    }
    if (_isProcessing) return;

    final operationType = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('Операция: ${product['name']}'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'receipt'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                children: [
                  Icon(Icons.add_circle, color: Colors.green),
                  SizedBox(width: 12),
                  Text('Приход (увеличить остаток)'),
                ],
              ),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'issue'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                children: [
                  Icon(Icons.remove_circle, color: Colors.red),
                  SizedBox(width: 12),
                  Text('Расход (уменьшить остаток)'),
                ],
              ),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'transfer'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                children: [
                  Icon(Icons.swap_horiz, color: Colors.blue),
                  SizedBox(width: 12),
                  Text('Перемещение (между складами)'),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (operationType == null) return;

    final controller = TextEditingController();
    String? selectedFromWarehouse;
    String? selectedToWarehouse;

    List<Map<String, dynamic>> warehouseList = [];
    if (operationType == 'transfer') {
      final warehouses = await supabase.from('warehouses').select();
      warehouseList = List<Map<String, dynamic>>.from(warehouses);
      if (!mounted) return;
      if (warehouseList.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Нет складов')));
        return;
      }
    }

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          operationType == 'receipt' ? 'Приход: ${product['name']}' :
          operationType == 'issue' ? 'Расход: ${product['name']}' : 'Перемещение: ${product['name']}',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (operationType == 'transfer') ...[
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Откуда (склад)'),
                items: warehouseList.map((w) => DropdownMenuItem(
                  value: w['id'] as String,
                  child: Text(w['name']),
                )).toList(),
                onChanged: (val) => selectedFromWarehouse = val,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Куда (склад)'),
                items: warehouseList.map((w) => DropdownMenuItem(
                  value: w['id'] as String,
                  child: Text(w['name']),
                )).toList(),
                onChanged: (val) => selectedToWarehouse = val,
              ),
              const SizedBox(height: 12),
            ] else ...[
              Text('Склад: ${balances.first['warehouses']?['name'] ?? 'Неизвестен'}'),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Количество (${product['unit']})',
                hintText: 'Введите число',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Выполнить'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (result == null || result.isEmpty) return;

    final qty = double.tryParse(result);
    if (qty == null || qty <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Неверное количество')));
      return;
    }

    if (mounted) setState(() => _isProcessing = true);

    try {
      if (operationType == 'transfer') {
        if (selectedFromWarehouse == null || selectedToWarehouse == null) {
          throw Exception('Выберите склады для перемещения');
        }
        if (selectedFromWarehouse == selectedToWarehouse) {
          throw Exception('Склады должны быть разными');
        }

        await supabase.rpc('transfer_stock', params: {
          'p_product_id': product['id'],
          'p_from_warehouse_id': selectedFromWarehouse,
          'p_to_warehouse_id': selectedToWarehouse,
          'p_quantity': qty,
          'p_author_id': supabase.auth.currentUser?.id,
        });
      } else {
        final selectedBalance = balances.first;
        final balanceId = selectedBalance['id'];
        final currentQty = (selectedBalance['quantity'] as num).toDouble();
        final warehouseId = selectedBalance['warehouse_id'];

        if (operationType == 'issue' && qty > currentQty) {
          throw Exception('Недостаточно товара на складе!');
        }

        final newQty = operationType == 'receipt' ? currentQty + qty : currentQty - qty;
        await supabase
            .from('stock_balances')
            .update({'quantity': newQty})
            .eq('id', balanceId);

        await supabase.from('stock_movements').insert({
          'operation_id': const Uuid().v4(),
          'type': operationType,
          'product_id': product['id'],
          'from_warehouse_id': operationType == 'issue' ? warehouseId : null,
          'to_warehouse_id': operationType == 'receipt' ? warehouseId : null,
          'quantity': qty,
          'author_id': supabase.auth.currentUser?.id,
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Операция выполнена!'),
        backgroundColor: Colors.green,
      ));
      _fetchProducts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Ошибка: $e'),
        backgroundColor: Colors.red,
      ));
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
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              final barcode = await Navigator.push<String>(
                context,
                MaterialPageRoute(builder: (context) => const ScannerPage()),
              );
              if (barcode != null && mounted) {
                _searchByBarcode(barcode);
              }
            },
            tooltip: 'Сканировать',
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchProducts),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => Supabase.instance.client.auth.signOut()),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Ошибка: $_error'))
          : _products.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text(
              'Список товаров пуст',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
          ],
        ),
      )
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
            margin: const EdgeInsets.only(bottom: 12),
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
                        Text('Артикул: ${product['sku']}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              isLowStock ? Icons.warning_amber_rounded : Icons.check_circle,
                              size: 16,
                              color: isLowStock ? Colors.red : Colors.green,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Остаток: $totalStock ${product['unit']}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isLowStock ? Colors.red : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.swap_horiz, color: Colors.blue),
                    onPressed: () => _showOperationDialog(product, balances),
                    tooltip: 'Операция',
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