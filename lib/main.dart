import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'providers/item_provider.dart';

void main() async {
	WidgetsFlutterBinding.ensureInitialized();
	runApp(const MyApp());
}

class MyApp extends StatelessWidget {
	const MyApp({super.key});

	@override
	Widget build(BuildContext context) {
		return MultiProvider(
			providers: [
				ChangeNotifierProvider(create: (_) => ItemProvider()),
			],
			child: MaterialApp(
				title: 'Toko Assalam Elektronik',
				theme: ThemeData(
					useMaterial3: true,
					colorSchemeSeed: Colors.teal,
				),
				initialRoute: '/login',
				routes: {
					'/login': (_) => const LoginScreen(),
					'/dashboard': (_) => const DashboardScreen(),
				},
			),
		);
	}
}
