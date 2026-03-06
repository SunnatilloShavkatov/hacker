import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Nested Sliver Demo',
    theme: ThemeData(primarySwatch: Colors.blue),
    home: const HomeScreen(),
  );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tabs = ['Tab 1', 'Tab 2', 'Tab 3'];

    return DefaultTabController(
      length: tabs.length, // Tablar soni
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverAppBar(
              title: const Text('Sliver + Tabs Demo'),
              pinned: true,
              // Header tepada qoladi
              floating: true,
              // Scroll chekinishida qaytadi
              expandedHeight: 200,
              flexibleSpace: const FlexibleSpaceBar(background: FlutterLogo(size: 150), title: Text('Welcome!')),
              bottom: TabBar(tabs: tabs.map((t) => Tab(text: t)).toList()),
            ),
          ],
          body: TabBarView(
            children: tabs
                .map(
                  (tab) => ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: 10,
                    itemBuilder: (context, index) => Card(child: ListTile(title: Text('$tab — Item ${index + 1}'))),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}
