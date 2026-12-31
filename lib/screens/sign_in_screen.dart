import 'package:material_ui/material_ui.dart';
import 'package:stocklite/screens/loading_screen.dart';
import 'package:stocklite/state/stock_store.dart';

class SignInScreen extends StatelessWidget {
  final StockStore store;
  const SignInScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return LaunchAuthScreen(
      store: store,
      playIntroSplash: false,
    );
  }
}
