import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _movements = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await supabase
          .from('stock_movements')
          .select('*, products(name, unit), profiles(full_name)')
          .order('created_at', ascending: false);

      if (!mounted) return;
      setState(() {
        _movements = List<Map<String, dynamic>>.from(response);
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

  String _formatDate(String isoString) {
    try {
      final date = DateTime.parse(isoString).toLocal();
      return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} '
          '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return isoString;
    }
  }

  String _getOperationName(String type) {
    switch (type) {
      case 'receipt': return 'Приход';
      case 'issue': return 'Расход';
      case 'write_off': return 'Списание';
      case 'return': return 'Возврат';
      case 'transfer': return 'Перемещение';
      case 'adjustment': return 'Корректировка';
      default: return type;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('История операций'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchHistory),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => Supabase.instance.client.auth.signOut()),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text('Ошибка: $_error'))
          : _movements.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text(
              'История операций пуста',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _movements.length,
        itemBuilder: (context, index) {
          final m = _movements[index];
          final productName = m['products']?['name'] ?? 'Неизвестный товар';
          final unit = m['products']?['unit'] ?? '';
          final author = m['profiles']?['full_name'] ?? 'Неизвестный автор';
          final type = m['type'] as String;
          final isReceipt = type == 'receipt';
          final isTransfer = type == 'transfer';

          Color iconColor;
          IconData iconData;
          if (isTransfer) {
            iconColor = Colors.blue;
            iconData = Icons.swap_horiz;
          } else if (isReceipt) {
            iconColor = Colors.green;
            iconData = Icons.arrow_downward;
          } else {
            iconColor = Colors.red;
            iconData = Icons.arrow_upward;
          }

          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: iconColor.withValues(alpha: 0.1),
                child: Icon(iconData, color: iconColor),
              ),
              title: Text('${_getOperationName(type)}: $productName', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text('Кол-во: ${m['quantity']} $unit'),
                  Text('Автор: $author'),
                  Text('Дата: ${_formatDate(m['created_at'])}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}