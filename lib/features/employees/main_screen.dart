import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../dashboard/dashboard_page.dart';
import '../movements/history_page.dart';
import '../products/products_page.dart';
import '../purchases/purchases_page.dart';
import '../requests/requests_page.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final supabase = Supabase.instance.client;
  int _currentIndex = 0;
  String? _userRole;
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _fetchUserRole();
  }

  Future<void> _fetchUserRole() async {
    try {
      final user = supabase.auth.currentUser;
      if (user != null) {
        final profile = await supabase
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .maybeSingle();
        if (mounted) {
          setState(() {
            _userRole = profile?['role'] ?? 'employee';
            _isLoadingRole = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingRole = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingRole = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingRole) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    List<Widget> pages;
    List<BottomNavigationBarItem> bottomItems;
    List<NavigationRailDestination> railItems;

    if (_userRole == 'manager') {
      pages = [const HistoryPage(), const DashboardPage()];
      bottomItems = const [
        BottomNavigationBarItem(icon: Icon(Icons.history), label: 'История'),
        BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Дашборд'),
      ];
      railItems = const [
        NavigationRailDestination(icon: Icon(Icons.history), label: Text('История')),
        NavigationRailDestination(icon: Icon(Icons.dashboard), label: Text('Дашборд')),
      ];
    } else if (_userRole == 'storekeeper') {
      pages = [const ProductsPage(), const HistoryPage()];
      bottomItems = const [
        BottomNavigationBarItem(icon: Icon(Icons.inventory_2), label: 'Товары'),
        BottomNavigationBarItem(icon: Icon(Icons.history), label: 'История'),
      ];
      railItems = const [
        NavigationRailDestination(icon: Icon(Icons.inventory_2), label: Text('Товары')),
        NavigationRailDestination(icon: Icon(Icons.history), label: Text('История')),
      ];
    } else if (_userRole == 'procurement') {
      pages = [const PurchasesPage()];
      bottomItems = const [
        BottomNavigationBarItem(icon: Icon(Icons.shopping_cart), label: 'Закупки'),
      ];
      railItems = const [
        NavigationRailDestination(icon: Icon(Icons.shopping_cart), label: Text('Закупки')),
      ];
    } else if (_userRole == 'employee') {
      pages = [const RequestsPage()];
      bottomItems = const [
        BottomNavigationBarItem(icon: Icon(Icons.assignment), label: 'Заявки'),
      ];
      railItems = const [
        NavigationRailDestination(icon: Icon(Icons.assignment), label: Text('Заявки')),
      ];
    } else {
      pages = [const Center(child: Text('Раздел в разработке'))];
      bottomItems = const [BottomNavigationBarItem(icon: Icon(Icons.construction), label: 'В разработке')];
      railItems = const [NavigationRailDestination(icon: Icon(Icons.construction), label: Text('В разработке'))];
    }

    final isWide = MediaQuery.of(context).size.width > 800;

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _currentIndex,
              onDestinationSelected: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              labelType: NavigationRailLabelType.all,
              destinations: railItems,
            ),
            const VerticalDivider(width: 1),
            Expanded(child: pages[_currentIndex]),
          ],
        ),
      );
    } else {
      return Scaffold(
        body: pages[_currentIndex],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          items: bottomItems,
        ),
      );
    }
  }
}