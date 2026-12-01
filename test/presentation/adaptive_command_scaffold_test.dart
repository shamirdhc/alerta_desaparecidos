import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alerta_desaparecidos/common/styles/app_colors.dart';
import 'package:alerta_desaparecidos/common/styles/app_theme.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/adaptive_command_scaffold.dart';
import 'package:alerta_desaparecidos/presentation/common_widgets/altoque_elevated_bottom_nav.dart';
import 'package:alerta_desaparecidos/presentation/citizen/widgets/citizen_user_hub_sheet.dart';
import 'package:alerta_desaparecidos/services/language_service.dart';
import 'package:alerta_desaparecidos/services/theme_service.dart';

void main() {
  Widget buildSubject(Size viewportSize) {
    return MediaQuery(
      data: MediaQueryData(size: viewportSize),
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: AdaptiveCommandScaffold(
          eyebrow: 'INDICADORES',
          pageTitle: 'Dashboard Operativo',
          brandTitle: 'ALERTA PNP',
          brandSubtitle: 'Red Nacional',
          navSections: [
            CommandNavSection(
              title: 'Principal',
              items: [
                CommandNavItem(
                  id: 'amber',
                  label: 'Alertas AMBER',
                  icon: Icons.campaign_rounded,
                  isSelected: true,
                  onTap: () {},
                ),
              ],
            ),
          ],
          body: const Center(child: Text('BODY_OK')),
          mobileBottomBar: Container(
            key: const Key('mobile_bottom_bar'),
            height: 60,
            color: Colors.white,
            child: const Text('MOBILE_NAV'),
          ),
        ),
      ),
    );
  }

  testWidgets('Desktop PC (>=900px) renders fixed sidebar and omits mobile bottom bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildSubject(const Size(1280, 800)));

    expect(find.text('ALERTA PNP'), findsOneWidget);
    expect(find.text('Alertas AMBER'), findsOneWidget);
    expect(find.text('BODY_OK'), findsOneWidget);
    expect(find.byKey(const Key('mobile_bottom_bar')), findsNothing);
  });

  testWidgets('Mobile (<900px) renders mobile bottom bar and hides desktop fixed sidebar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildSubject(const Size(390, 844)));

    expect(find.byKey(const Key('mobile_bottom_bar')), findsOneWidget);
    expect(find.text('Dashboard Operativo'), findsOneWidget);
    expect(find.text('ALERTA PNP'), findsNothing);
  });

  testWidgets('AlToqueElevatedBottomNav renders floating capsule items and switches active index', (
    tester,
  ) async {
    int selected = 1;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 800)),
          child: Scaffold(
            body: const SizedBox.shrink(),
            bottomNavigationBar: StatefulBuilder(
              builder: (context, setState) => AlToqueElevatedBottomNav(
                selectedIndex: selected,
                onItemSelected: (idx) => setState(() => selected = idx),
                items: const [
                  AlToqueNavItem(
                    label: 'AMBER',
                    activeIcon: Icons.campaign_rounded,
                    inactiveIcon: Icons.campaign_outlined,
                    activeColor: AppColors.errorColor,
                  ),
                  AlToqueNavItem(
                    label: 'Buscar',
                    activeIcon: Icons.person_search_rounded,
                    inactiveIcon: Icons.person_search_outlined,
                    activeColor: AppColors.accentColor,
                  ),
                  AlToqueNavItem(
                    label: 'Mi Familia',
                    activeIcon: Icons.family_restroom_rounded,
                    inactiveIcon: Icons.family_restroom_outlined,
                    activeColor: AppColors.accentColor,
                  ),
                  AlToqueNavItem(
                    label: 'Comisaría',
                    activeIcon: Icons.local_police_rounded,
                    inactiveIcon: Icons.local_police_outlined,
                    activeColor: AppColors.accentColor,
                  ),
                  AlToqueNavItem(
                    label: 'Directorio',
                    activeIcon: Icons.contact_phone_rounded,
                    inactiveIcon: Icons.contact_phone_outlined,
                    activeColor: AppColors.accentColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('AMBER'), findsOneWidget);
    expect(find.text('Buscar'), findsOneWidget);
    expect(find.text('Mi Familia'), findsOneWidget);
    expect(find.text('Comisaría'), findsOneWidget);
    expect(find.text('Directorio'), findsOneWidget);

    await tester.tap(find.text('Directorio'));
    await tester.pumpAndSettle();
    expect(selected, equals(4));
  });

  testWidgets('Narrow mobile top bar shows full title cleanly when actions are grouped in profile chip', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(360, 800)),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: AdaptiveCommandScaffold(
            eyebrow: 'RED CIUDADANA PNP',
            pageTitle: 'Alerta AMBER',
            brandTitle: 'ALERTA PNP',
            brandSubtitle: 'Búsqueda Temprana',
            navSections: const [],
            topBarActions: const [],
            profileChip: const CircleAvatar(radius: 19, child: Text('SD')),
            body: const SizedBox.shrink(),
          ),
        ),
      ),
    );

    expect(find.text('Alerta AMBER'), findsOneWidget);
    expect(find.text('SD'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CitizenUserHubSheet displays grouped actions and triggers callbacks', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    bool sosTapped = false;
    bool profileTapped = false;
    bool installTapped = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => LanguageService()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: CitizenUserHubSheet(
              userName: 'Shamir Diaz',
              userLocation: 'Lima, LIMA',
              userInitials: 'SD',
              isLoadingUserData: false,
              isSpectator: false,
              showInstallPwa: true,
              isIOS: false,
              showDownloadApk: true,
              onOpenProfile: () => profileTapped = true,
              onOpenSos: () => sosTapped = true,
              onOpenQuickSettings: () {},
              onInstallPwa: () => installTapped = true,
              onDownloadApk: () {},
              onCheckUpdates: () {},
              onOpenDiagnostics: () {},
              onLogoutOrLogin: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Shamir Diaz'), findsOneWidget);
    expect(find.text('SD'), findsOneWidget);
    expect(find.text('Central de Auxilio SOS 114'), findsOneWidget);
    expect(find.text('Tema e Idioma'), findsOneWidget);
    expect(find.text('Instalar App Web (PWA)'), findsOneWidget);
    expect(find.text('Descargar APK Android Directo'), findsOneWidget);

    await tester.tap(find.text('Central de Auxilio SOS 114'));
    await tester.tap(find.text('Mi Perfil'));
    await tester.tap(find.text('Instalar App Web (PWA)'));
    await tester.pump();

    expect(sosTapped, isTrue);
    expect(profileTapped, isTrue);
    expect(installTapped, isTrue);
  });
}
