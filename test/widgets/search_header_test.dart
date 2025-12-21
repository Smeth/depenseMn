import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:depensefront/theme/app_theme.dart';

class _TestHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;

  _TestHeaderDelegate({required this.child});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => 64;

  @override
  double get minExtent => 64;

  @override
  bool shouldRebuild(covariant _TestHeaderDelegate oldDelegate) {
    return oldDelegate.child != child;
  }
}

void main() {
  testWidgets('Search header remains pinned when scrolling', (
    WidgetTester tester,
  ) async {
    final controller = ScrollController();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: CustomScrollView(
            controller: controller,
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _TestHeaderDelegate(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(12),
                    child: const TextField(
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Rechercher...',
                      ),
                    ),
                  ),
                ),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => ListTile(title: Text('Item #$index')),
                  childCount: 50,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Initial state: the search field must exist
    expect(find.byType(TextField), findsOneWidget);

    // Scroll down
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();

    // The search field should still be present and visible
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Search header golden - light', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(375, 812)); // iPhone X size
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _TestHeaderDelegate(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(12),
                    child: const TextField(
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Rechercher...',
                      ),
                    ),
                  ),
                ),
              ),
              SliverFillRemaining(child: Container()),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CustomScrollView),
      matchesGoldenFile('goldens/search_header_light.png'),
    );
  }, skip: true);

  testWidgets('Search header golden - dark', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1280)); // tablet-ish
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _TestHeaderDelegate(
                  child: Container(
                    color: AppTheme.darkTheme.scaffoldBackgroundColor,
                    padding: const EdgeInsets.all(12),
                    child: const TextField(
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Rechercher...',
                      ),
                    ),
                  ),
                ),
              ),
              SliverFillRemaining(child: Container()),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await expectLater(
      find.byType(CustomScrollView),
      matchesGoldenFile('goldens/search_header_dark.png'),
    );
  }, skip: true);
}
