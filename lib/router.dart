import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lastanswer/app_scaffold.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/ui_documents/project_route.dart';
import 'package:lastanswer/ui_documents/project_view.dart';
import 'package:lastanswer/ui_sharing/join_session_page.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_inspector/app_world_trace_source.dart';
import 'package:lastanswer/ui_inspector/world_inspector_page.dart';
import 'package:lastanswer/ui_onboarding/intro_screen.dart';
import 'package:lastanswer/ui_paywall/paywall_flow.dart';
import 'package:lastanswer/ui_paywall/paywall_screen.dart';
import 'package:lastanswer/ui_root/loading_screen.dart';
import 'package:lastanswer/ui_shell/app_shell.dart';
import 'package:lastanswer/ui_workbench/workbench_screen.dart';

final appRouter = GoRouter(
  redirect: _handleRootRedirect,
  routes: [
    ShellRoute(
      builder: (final context, final router, final navigator) =>
          AppScaffold(navigator: navigator),
      routes: [
        AppRoute(ScreenPaths.bootstrap, (final _) => const LoadingScreen()),
        AppRoute(ScreenPaths.intro, (final _) => const IntroScreen()),
        ShellRoute(
          builder: (final context, final state, final navigator) =>
              ScreenScaffold(navigator: AppShell(child: navigator)),
          routes: [
            // ADR 0024 §4 — no home face: the route body is the center
            // tab strip the shell owns; the rail (in AppShell) is the
            // chrome.
            AppRoute(ScreenPaths.home, (final _) => const CenterTabsArea()),
            AppRoute(
              '/home/workbench',
              (final state) => WorkbenchScreen(
                project: state.uri.queryParameters['project'],
                collaboration: true,
              ),
            ),
            AppRoute(
              '/home/inspector',
              (final _) => const _InspectorRoutePage(),
            ),
            AppRoute(
              '/home/d/:docId',
              (final state) => ProjectRoute(
                projectId: state.pathParameters['docId']!,
                projectType: ProjectTypes.doc,
                builder: (_, project) => ProjectView(project: project),
              ),
            ),
            AppRoute(
              '/home/join',
              (final state) => JoinSessionPage(
                initialUrl: state.uri.queryParameters['url'],
              ),
            ),
            AppRoute(ScreenPaths.changelog, (final _) => const ProjectView()),
            AppRoute(
              PaywallFlow.paywallPath,
              (final _) => const PaywallScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

/// The fullscreen inspector reads the shell's service providers through
/// its OWN context — GoRouterState carries no BuildContext in this version.
final class _InspectorRoutePage extends StatelessWidget {
  const _InspectorRoutePage();

  @override
  Widget build(final BuildContext context) {
    final world = context.read<WorldStateService?>();
    final chat = context.read<RealmChatService?>();
    return WorldInspectorFullScreenPage(
      embeddedSource: world == null || chat == null
          ? null
          : AppWorldTraceSource(world: world, chat: chat),
    );
  }
}

/// Custom GoRoute sub-class to make the router declaration easier to read
class AppRoute extends GoRoute {
  AppRoute(
    final String path,
    final Widget Function(GoRouterState s) builder, {
    final List<GoRoute> routes = const [],
    this.useFade = false,
  }) : super(
         path: path,
         routes: routes,
         pageBuilder: (final context, final state) {
           final pageContent = LaScaffold(
             body: builder(state),
             safeArea: false,
           );
           if (useFade) {
             return CustomTransitionPage(
               key: state.pageKey,
               child: pageContent,
               transitionsBuilder:
                   (
                     final context,
                     final animation,
                     final secondaryAnimation,
                     final child,
                   ) => FadeTransition(opacity: animation, child: child),
             );
           }
           return CupertinoPage(child: pageContent);
         },
       );
  final bool useFade;
}

String? _handleRootRedirect(
  final BuildContext context,
  final GoRouterState state,
) {
  final appStatus = context.read<AppNotifier>().value.status;
  final location = state.uri.toString();
  // Prevent anyone from navigating away from `/` if app is starting up.
  if (appStatus == AppStatus.loading && location != ScreenPaths.bootstrap) {
    return ScreenPaths.bootstrap;
  }

  debugPrint('Navigate to: ${state.uri}');
  return null; // do nothing
}
