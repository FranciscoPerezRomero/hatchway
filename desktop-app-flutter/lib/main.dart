import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'api/api_client.dart';
import 'api/client_api.dart';
import 'api/payment_api.dart';
import 'api/post_api.dart';
import 'api/price_catalog_api.dart';
import 'api/project_api.dart';
import 'api/quote_api.dart';
import 'app/app_shell.dart';
import 'state/client_store.dart';
import 'state/payment_store.dart';
import 'state/post_store.dart';
import 'state/price_catalog_store.dart';
import 'state/project_store.dart';
import 'state/quote_store.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const HatchwayApp());
}

class HatchwayApp extends StatelessWidget {
  const HatchwayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ProjectApi>(create: (_) => ProjectApi(buildDio())),
        ChangeNotifierProxyProvider<ProjectApi, ProjectStore>(
          create: (context) => ProjectStore(context.read<ProjectApi>())..fetchProjects(),
          update: (context, api, previous) => previous ?? (ProjectStore(api)..fetchProjects()),
        ),
        Provider<PostApi>(create: (_) => PostApi(buildDio())),
        ChangeNotifierProxyProvider<PostApi, PostStore>(
          create: (context) => PostStore(context.read<PostApi>())..fetchPosts(),
          update: (context, api, previous) => previous ?? (PostStore(api)..fetchPosts()),
        ),
        Provider<PriceCatalogApi>(create: (_) => PriceCatalogApi(buildDio())),
        ChangeNotifierProxyProvider<PriceCatalogApi, PriceCatalogStore>(
          create: (context) => PriceCatalogStore(context.read<PriceCatalogApi>()),
          update: (context, api, previous) => previous ?? PriceCatalogStore(api),
        ),
        Provider<QuoteApi>(create: (_) => QuoteApi(buildDio())),
        ChangeNotifierProxyProvider<QuoteApi, QuoteStore>(
          create: (context) => QuoteStore(context.read<QuoteApi>())..fetchQuotes(),
          update: (context, api, previous) => previous ?? (QuoteStore(api)..fetchQuotes()),
        ),
        Provider<ClientApi>(create: (_) => ClientApi(buildDio())),
        ChangeNotifierProxyProvider<ClientApi, ClientStore>(
          create: (context) => ClientStore(context.read<ClientApi>())..fetchClients(),
          update: (context, api, previous) => previous ?? (ClientStore(api)..fetchClients()),
        ),
        Provider<PaymentApi>(create: (_) => PaymentApi(buildDio())),
        ChangeNotifierProxyProvider<PaymentApi, PaymentStore>(
          create: (context) => PaymentStore(context.read<PaymentApi>())..fetchPayments(),
          update: (context, api, previous) => previous ?? (PaymentStore(api)..fetchPayments()),
        ),
      ],
      child: MaterialApp(
        title: 'Hatchway',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: const AppShell(),
      ),
    );
  }
}
