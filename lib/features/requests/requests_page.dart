import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RequestsPage extends StatefulWidget {
  const RequestsPage({super.key});

  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _myRequests = [];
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
      final user = supabase.auth.currentUser;
      if (user == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _error = 'Пользователь не авторизован';
          });
        }
        return;
      }

      final products = await supabase.from('products').select('id, name, unit, sku');
      final requests = await supabase
          .from('requests')
          .select('*, request_items(quantity, products(name, unit))')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(products);
        _myRequests = List<Map<String, dynamic>>.from(requests);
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

  void _showCreateRequestDialog() async {
    if (_isProcessing) return;
    if (_products.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Нет товаров')));
      return;
    }

    String? selectedProductId;
    final quantityController = TextEditingController();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новая заявка'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          ElevatedButton(
            onPressed: () {
              final qty = double.tryParse(quantityController.text);
              if (selectedProductId == null || qty == null || qty <= 0) return;
              Navigator.pop(context, {'product_id': selectedProductId, 'quantity': qty});
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );

    if (result == null || !mounted) return;

    if (mounted) setState(() => _isProcessing = true);

    try {
      final request = await supabase.from('requests').insert({
        'user_id': supabase.auth.currentUser?.id,
        'status': 'new',
      }).select().single();

      await supabase.from('request_items').insert({
        'request_id': request['id'],
        'product_id': result['product_id'],
        'quantity': result['quantity'],
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Заявка создана!')));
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
        title: const Text('Мои заявки'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchData),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => Supabase.instance.client.auth.signOut()),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Ошибка: $_error'))
          : _myRequests.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text('У вас пока нет заявок', style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _myRequests.length,
        itemBuilder: (context, index) {
          final r = _myRequests[index];
          final status = r['status'];
          final items = r['request_items'] as List? ?? [];

          Color statusColor;
          String statusText;
          switch (status) {
            case 'new': statusColor = Colors.blue; statusText = 'Новая'; break;
            case 'approved': statusColor = Colors.green; statusText = 'Одобрена'; break;
            case 'rejected': statusColor = Colors.red; statusText = 'Отклонена'; break;
            case 'issued': statusColor = Colors.purple; statusText = 'Выдана'; break;
            default: statusColor = Colors.grey; statusText = status;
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
                      Text('Заявка #${r['id'].toString().substring(0, 8)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                        child: Text(statusText, style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const Divider(),
                  ...items.map((item) {
                    final productName = item['products']?['name'] ?? 'Товар';
                    final unit = item['products']?['unit'] ?? '';
                    return Text('• $productName — ${item['quantity']} $unit');
                  }),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateRequestDialog,
        icon: const Icon(Icons.add),
        label: const Text('Новая заявка'),
      ),
    );
  }
}