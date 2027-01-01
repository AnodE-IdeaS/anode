import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hiddify/core/localization/translations.dart';
import 'package:hiddify/core/model/failures.dart';
import 'package:hiddify/core/model/region.dart';
import 'package:hiddify/core/notification/in_app_notification_controller.dart';
import 'package:hiddify/core/preferences/preferences_provider.dart';
import 'package:hiddify/core/router/bottom_sheets/bottom_sheets_notifier.dart';
import 'package:hiddify/core/router/dialog/dialog_notifier.dart';
import 'package:hiddify/features/connection/model/connection_status.dart';
import 'package:hiddify/features/connection/notifier/connection_notifier.dart';
import 'package:hiddify/features/profile/data/profile_data_providers.dart';
import 'package:hiddify/features/profile/model/profile_entity.dart';
import 'package:hiddify/features/profile/notifier/active_profile_notifier.dart';
import 'package:hiddify/features/profile/notifier/profile_notifier.dart';
import 'package:hiddify/features/profile/overview/profiles_notifier.dart';
import 'package:hiddify/features/profile/overview/profiles_update_dialog.dart';
import 'package:hiddify/features/proxy/data/single_proxy_config.dart';
import 'package:hiddify/features/proxy/overview/proxies_overview_notifier.dart';
import 'package:hiddify/features/rocket/rocket_providers.dart';
import 'package:hiddify/features/rocket/rocket_server_parser.dart';
import 'package:hiddify/features/rocket/rocket_serverless.dart';
import 'package:hiddify/features/rocket/rocket_ui.dart';
import 'package:hiddify/features/settings/data/config_option_repository.dart';
import 'package:hiddify/features/stats/notifier/stats_notifier.dart';
import 'package:hiddify/hiddifycore/generated/v2/hcore/hcore.pb.dart';
import 'package:hiddify/utils/number_formatters.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Home, laid out like Shadowrocket: the connect switch (showing the chosen proxy even before
/// connecting), Global Routing, and Connectivity Test on top; then a live search & sort toolbar;
/// then every subscription unfolded in front with all of its proxy inbounds ready to pick before
/// or during a connection.
class RocketHomePage extends HookConsumerWidget {
  const RocketHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep pre-connect proxy selections synchronized whenever the core connects or switches.
    ref.watch(rocketProxySyncProvider);

    final t = ref.watch(translationsProvider).requireValue;
    final profiles = ref.watch(profilesNotifierProvider);
    final running = ref.watch(connectionNotifierProvider.select((s) => s.value?.isRunning ?? false));
    final group = ref.watch(proxiesOverviewNotifierProvider).value;

    // Shadowrocket style: EVERY subscription is open in front by default unless folded by the user.
    final folded = useState<Set<String>>(const {});
    final sortByPing = useState(false);
    final testing = useState(false);
    final query = useState('');
    final searchCtrl = useTextEditingController();

    Future<void> testAll() async {
      if (testing.value) return;
      testing.value = true;
      try {
        await runConnectivityTest(ref);
      } finally {
        if (context.mounted) testing.value = false;
      }
    }

    final profileList = profiles.value ?? const <ProfileEntity>[];
    final allFolded = profileList.isNotEmpty && profileList.every((p) => folded.value.contains(p.id));

    void toggleFoldAll() {
      if (allFolded) {
        folded.value = const {};
      } else {
        folded.value = {for (final p in profileList) p.id};
      }
    }

    final list = <Widget>[
      _ControlGroup(testing: testing.value, onTest: testAll),
      _Toolbar(
        searchController: searchCtrl,
        query: query.value,
        onQueryChanged: (v) => query.value = v,
        sortByPing: sortByPing.value,
        allFolded: allFolded,
        hasProfiles: profileList.isNotEmpty,
        onToggleFoldAll: toggleFoldAll,
        onSort: () => sortByPing.value = !sortByPing.value,
        onTest: testAll,
      ),
    ];

    switch (profiles) {
      case AsyncData(:final value) when value.isEmpty:
        list.add(const _EmptyHint());
      case AsyncData(:final value):
        for (final profile in value) {
          // While searching, always keep sections open so matches are immediately visible.
          final open = query.value.trim().isNotEmpty || !folded.value.contains(profile.id);
          list.add(
            _SubscriptionSection(
              key: ValueKey(profile.id),
              profile: profile,
              group: profile.active && running ? group : null,
              expanded: open,
              sortByPing: sortByPing.value,
              query: query.value,
              onToggle: () {
                final s = {...folded.value};
                if (!s.remove(profile.id)) s.add(profile.id);
                folded.value = s;
              },
            ),
          );
        }
      case AsyncError(:final error):
        list.add(Padding(padding: const EdgeInsets.all(16), child: Text(t.presentShortError(error))));
      default:
        list.add(const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())));
    }

    final sheets = ref.read(bottomSheetsNotifierProvider.notifier);
    return RocketPage(
      title: t.common.appTitle,
      leading: IconButton(
        tooltip: t.pages.profiles.add,
        icon: const Icon(Icons.qr_code_scanner_rounded),
        onPressed: () => sheets.showAddProfile(),
      ),
      actions: [
        IconButton(
          tooltip: 'Serverless & Panel Rescue',
          icon: const Icon(Icons.bolt_rounded),
          onPressed: () => showRocketServerlessSheet(context, ref),
        ),
        IconButton(
          tooltip: t.pages.profiles.add,
          icon: const Icon(Icons.add_rounded),
          onPressed: () => sheets.showAddProfile(),
        ),
        const SizedBox(width: 4),
      ],
      children: list,
    );
  }
}

/// Tests every server: through the core while connected (its URL test, the real path), else a
/// TCP connection to each server of every profile.
Future<void> runConnectivityTest(WidgetRef ref) async {
  final running = ref.read(connectionNotifierProvider).value?.isRunning ?? false;
  final group = ref.read(proxiesOverviewNotifierProvider).value;
  if (running && group != null) {
    await ref.read(proxiesOverviewNotifierProvider.notifier).urlTest(group.tag);
  }
  final profiles = ref.read(profilesNotifierProvider).value ?? const <ProfileEntity>[];
  final paths = ref.read(profilePathResolverProvider);
  final pings = ref.read(rocketPingsProvider.notifier);
  await Future.wait([
    for (final profile in profiles)
      if (!(running && profile.active))
        () async {
          final file = paths.file(profile.id);
          if (!file.existsSync()) return;
          final servers = await parseRocketServersInBackground(await file.readAsString());
          await pings.test(profile.id, servers);
        }(),
  ]);
}

/// Tests one subscription's servers.
Future<void> runSubscriptionTest(WidgetRef ref, ProfileEntity profile, OutboundGroup? group) async {
  if (group != null) {
    await ref.read(proxiesOverviewNotifierProvider.notifier).urlTest(group.tag);
    return;
  }
  final file = ref.read(profilePathResolverProvider).file(profile.id);
  if (!file.existsSync()) return;
  final servers = await parseRocketServersInBackground(await file.readAsString());
  await ref.read(rocketPingsProvider.notifier).test(profile.id, servers);
}

/// The connect switch (with pre-selected / active proxy subtitle), Global Routing, and
/// Connectivity Test.
class _ControlGroup extends ConsumerWidget {
  const _ControlGroup({required this.testing, required this.onTest});

  final bool testing;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(translationsProvider).requireValue;
    final status = ref.watch(connectionNotifierProvider);
    final holdToStop = ref.watch(ConfigOptions.killSwitchHoldToStop);
    final region = ref.watch(ConfigOptions.region);
    final outbound = ref.watch(statsNotifierProvider.select((s) => s.value?.currentOutbound ?? ''));
    final activeProfile = ref.watch(activeProfileProvider).value;
    final selections = ref.watch(rocketSelectionProvider);
    final activeServers = activeProfile == null
        ? null
        : ref.watch(rocketServersProvider((activeProfile.id, activeProfile.lastUpdate.millisecondsSinceEpoch))).value;
    final notifier = ref.read(connectionNotifierProvider.notifier);

    final value = status.value;
    final on = switch (value) {
      Connected() || Waiting() || NoAvailableProxies() || HotReloading() || Connecting() => true,
      _ => false,
    };
    final label = switch (status) {
      AsyncError() => 'Connection failed',
      AsyncData(value: Disconnected(connectionFailure: _?)) => 'Connection failed',
      AsyncData(value: Disconnected()) => 'Not Connected',
      AsyncData(value: Connected()) => 'Connected',
      AsyncData(:final value) => value.present(t),
      _ => '…',
    };
    final failure = switch (status) {
      AsyncError(:final error) => t.presentShortError(error),
      AsyncData(value: Disconnected(connectionFailure: final f?)) => t.presentShortError(f),
      _ => null,
    };

    // Show the chosen server right in the connection card even before connecting!
    String? chosenSummary;
    if (activeProfile != null) {
      final wanted = selections[activeProfile.id];
      if (wanted == null || wanted == rocketAutoTag) {
        chosenSummary = '${activeProfile.name} · Auto';
      } else {
        final match = activeServers?.where((s) => rocketTagMatches(s.tag, wanted)).firstOrNull;
        if (match != null) {
          final prefix = match.flag != null ? '${match.flag} ' : '';
          chosenSummary = '$prefix${match.name} · ${match.detail}';
        } else {
          chosenSummary = stripCoreSuffix(wanted);
        }
      }
    }

    final subtitle = failure ??
        (value is Connected && outbound.isNotEmpty
            ? stripCoreSuffix(outbound)
            : chosenSummary);

    Future<void> toggle() async {
      switch (status) {
        case AsyncData(value: Disconnected()) || AsyncError():
          final dialogs = ref.read(dialogNotifierProvider.notifier);
          if (ref.read(activeProfileProvider).value == null) {
            await dialogs.showNoActiveProfile();
            await ref.read(bottomSheetsNotifierProvider.notifier).showAddProfile();
            return;
          }
          if (await dialogs.showExperimentalFeatureNotice()) await notifier.toggleConnection();
        case AsyncData(value: Disconnecting()) || AsyncLoading():
          return;
        default:
          if (holdToStop) {
            ref.read(inAppNotificationControllerProvider).showInfoToast(t.pages.killSwitch.stopHint);
            return;
          }
          await notifier.toggleConnection();
      }
    }

    final busy = value == null || value is Disconnecting;
    return RocketGroup(
      children: [
        RocketRow(
          icon: Icons.rocket_launch_rounded,
          iconColor: on ? Rocket.good : Rocket.accent,
          title: label,
          subtitle: subtitle,
          chevron: false,
          onTap: busy ? null : toggle,
          onLongPress: holdToStop && on ? notifier.toggleConnection : null,
          trailing: Switch(value: on, onChanged: busy ? null : (_) => toggle()),
        ),
        RocketRow(
          icon: Icons.public_rounded,
          title: 'Global Routing',
          value: region == Region.other ? 'Proxy' : 'Rule',
          subtitle: region == Region.other
              ? 'Everything through the server'
              : '${region.presentName(t)} sites direct, the rest through the server',
          onTap: () => showRoutingSheet(context),
        ),
        RocketRow(
          icon: Icons.bolt_rounded,
          iconColor: Rocket.accent,
          title: 'Serverless & Cloudflare MASQUE',
          subtitle: 'Direct free internet, MASQUE (H3/H2), or reach proxy server via Serverless',
          onTap: () => showRocketServerlessSheet(context, ref),
        ),
        RocketRow(
          icon: Icons.speed_rounded,
          title: 'Connectivity Test',
          subtitle: on ? 'Through the connection, every server' : 'TCP connect time to every server',
          chevron: false,
          onTap: testing ? null : onTest,
          trailing: testing
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.play_circle_outline_rounded, color: Rocket.accent),
        ),
      ],
    );
  }
}

/// Shadowrocket-style search bar and quick actions right above the subscriptions.
class _Toolbar extends ConsumerWidget {
  const _Toolbar({
    required this.searchController,
    required this.query,
    required this.onQueryChanged,
    required this.sortByPing,
    required this.allFolded,
    required this.hasProfiles,
    required this.onToggleFoldAll,
    required this.onSort,
    required this.onTest,
  });

  final TextEditingController searchController;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final bool sortByPing;
  final bool allFolded;
  final bool hasProfiles;
  final VoidCallback onToggleFoldAll;
  final VoidCallback onSort;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(translationsProvider).requireValue;
    final muted = Rocket.muted(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          if (hasProfiles)
            Expanded(
              child: SizedBox(
                height: 36,
                child: TextField(
                  controller: searchController,
                  onChanged: onQueryChanged,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Search proxies, protocols…',
                    hintStyle: TextStyle(color: muted, fontSize: 13.5),
                    prefixIcon: Icon(Icons.search_rounded, size: 18, color: muted),
                    prefixIconConstraints: const BoxConstraints(minWidth: 34),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            padding: EdgeInsets.zero,
                            icon: Icon(Icons.close_rounded, size: 16, color: muted),
                            onPressed: () {
                              searchController.clear();
                              onQueryChanged('');
                            },
                          ),
                    filled: true,
                    fillColor: Rocket.field(context),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: 4),
          if (hasProfiles)
            IconButton(
              tooltip: allFolded ? 'Expand all subscriptions' : 'Collapse all subscriptions',
              visualDensity: VisualDensity.compact,
              icon: Icon(allFolded ? Icons.unfold_more_rounded : Icons.unfold_less_rounded, color: muted),
              onPressed: onToggleFoldAll,
            ),
          IconButton(
            tooltip: sortByPing ? 'In subscription order' : 'Fastest first',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.sort_rounded, color: sortByPing ? Rocket.accent : muted),
            onPressed: onSort,
          ),
          IconButton(
            tooltip: t.pages.profiles.updateSubscriptions,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.sync_rounded, color: muted),
            onPressed: () => startProfilesUpdate(ref),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, color: muted),
            onSelected: (choice) {
              switch (choice) {
                case 'test':
                  onTest();
                case 'proxies':
                  context.goNamed('proxies');
                case 'connections':
                  context.goNamed('connections');
                case 'network':
                  context.goNamed('networkCheck');
                case 'leak':
                  context.goNamed('leakTest');
                case 'quick':
                  ref.read(bottomSheetsNotifierProvider.notifier).showQuickSettings();
                case 'health':
                  ref.read(bottomSheetsNotifierProvider.notifier).showConnectionHealth();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'test', child: Text('Test all servers')),
              PopupMenuItem(value: 'proxies', child: Text(t.pages.proxies.title)),
              PopupMenuItem(value: 'connections', child: Text(t.pages.connections.title)),
              PopupMenuItem(value: 'quick', child: Text(t.pages.home.quickSettings)),
              const PopupMenuItem(value: 'health', child: Text('Connection health')),
              const PopupMenuItem(value: 'network', child: Text('Network check')),
              PopupMenuItem(value: 'leak', child: Text(t.pages.leakTest.title)),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends ConsumerWidget {
  const _EmptyHint();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RocketGroup(
      footer:
          'A subscription link, a QR code, a config file, or a single server link '
          '(vless://, sudoku://, mieru://, tt://, hy2://, soar://, ...).',
      children: [
        RocketRow(
          icon: Icons.add_circle_outline_rounded,
          title: 'Add a subscription',
          onTap: () => ref.read(bottomSheetsNotifierProvider.notifier).showAddProfile(),
        ),
        RocketRow(
          icon: Icons.bolt_rounded,
          iconColor: Rocket.accent,
          title: 'Connect via Serverless or Cloudflare MASQUE',
          subtitle: 'No server needed — direct free internet or unblock your Panel',
          onTap: () => showRocketServerlessSheet(context, ref),
        ),
      ],
    );
  }
}

/// A subscription: its name, server count, Karing-style usage bar, and all of its proxy inbounds
/// right below it ready to pick before or during a connection.
class _SubscriptionSection extends ConsumerWidget {
  const _SubscriptionSection({
    super.key,
    required this.profile,
    required this.group,
    required this.expanded,
    required this.sortByPing,
    required this.query,
    required this.onToggle,
  });

  final ProfileEntity profile;

  /// The core's group while this profile runs, with its pings and its selected server.
  final OutboundGroup? group;
  final bool expanded;
  final bool sortByPing;
  final String query;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servers = ref.watch(rocketServersProvider((profile.id, profile.lastUpdate.millisecondsSinceEpoch)));
    final pings = ref.watch(rocketPingsProvider);
    final savedSelection = ref.watch(rocketSelectionProvider)[profile.id];
    final selectedTag = group?.selected ?? savedSelection;
    final trimmedQuery = query.trim();

    int? pingOf(RocketServer s) {
      final item = group?.items.where((e) => rocketTagMatches(e.tag, s.tag)).firstOrNull;
      if (item != null) {
        final delay = item.urlTestDelay;
        if (delay > 0 && delay < 65000) return delay;
        if (delay >= 65000) return pingTimeout;
      }
      return pings[RocketPings.key(profile.id, s.tag)];
    }

    final allServers = servers.value;
    final filteredServers = allServers == null
        ? null
        : (trimmedQuery.isEmpty ? allServers : allServers.where((s) => s.matchesQuery(trimmedQuery)).toList());

    // Hide a subscription completely while searching if none of its servers match.
    if (trimmedQuery.isNotEmpty && filteredServers != null && filteredServers.isEmpty) {
      return const SizedBox.shrink();
    }

    final rows = <Widget>[
      _SubscriptionHeader(
        profile: profile,
        serverCount: allServers?.length,
        expanded: expanded,
        group: group,
        onToggle: onToggle,
      ),
    ];

    if (expanded) {
      final autoItems = (group?.items ?? const <OutboundInfo>[]).where((e) => e.isGroup).toList();
      if (trimmedQuery.isEmpty) {
        if (autoItems.isNotEmpty) {
          for (final item in autoItems) {
            rows.add(
              _AutoRow(
                item: item,
                selected: profile.active && item.tag == selectedTag,
                onTap: () async {
                  await ref.read(rocketSelectionProvider.notifier).select(profile.id, item.tag);
                  await ref.read(proxiesOverviewNotifierProvider.notifier).changeProxy(group!.tag, item.tag);
                },
              ),
            );
          }
        } else if ((allServers?.length ?? 0) > 1) {
          // Offer Auto (Lowest Ping) before connecting too, so the user can choose Auto or any node.
          final isAutoSelected = profile.active && (savedSelection == null || savedSelection == rocketAutoTag);
          rows.add(
            RocketRow(
              leading: _Lead(
                selected: isAutoSelected,
                child: const Icon(Icons.auto_awesome_rounded, size: 20, color: Rocket.accent),
              ),
              title: 'Auto (Lowest Ping)',
              subtitle: 'Let the engine pick the fastest server on connect',
              chevron: false,
              backgroundColor: isAutoSelected ? Rocket.accent.withValues(alpha: 0.08) : null,
              onTap: () async {
                await ref.read(rocketSelectionProvider.notifier).select(profile.id, rocketAutoTag);
                if (!profile.active) {
                  await ref.read(profilesNotifierProvider.notifier).selectActiveProfile(profile.id);
                }
              },
            ),
          );
        }
      }

      switch (servers) {
        case AsyncData():
          final ordered = [...(filteredServers ?? const <RocketServer>[])];
          if (sortByPing) {
            int rank(RocketServer s) {
              final p = pingOf(s);
              return p != null && p > 0 ? p : 1 << 30;
            }

            ordered.sort((a, b) => rank(a).compareTo(rank(b)));
          }
          if (ordered.isEmpty) {
            rows.add(const RocketRow(title: 'No servers', subtitle: 'Update the subscription, or open its details'));
          }
          for (final server in ordered) {
            final isSelected =
                profile.active &&
                selectedTag != null &&
                selectedTag != rocketAutoTag &&
                rocketTagMatches(server.tag, selectedTag);
            rows.add(
              _ServerRow(
                profile: profile,
                server: server,
                ping: pingOf(server),
                selected: isSelected,
                group: group,
              ),
            );
          }
        case AsyncError(:final error):
          rows.add(RocketRow(title: 'Can not read the servers', subtitle: '$error'));
        case _:
          rows.add(const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())));
      }
    }
    return RocketGroup(children: rows);
  }
}

String _expireText(SubscriptionInfo info) {
  final expire = info.expire;
  if (expire.year >= 2100 || expire.year <= 1971) return '∞';
  final days = info.remaining.inDays;
  final date = '${expire.year}-${expire.month.toString().padLeft(2, '0')}-${expire.day.toString().padLeft(2, '0')}';
  if (info.isExpired) return 'expired $date';
  return '$date ($days d)';
}

String _ago(DateTime time) {
  final d = DateTime.now().difference(time);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inDays < 1) return '${d.inHours} h ago';
  return '${d.inDays} d ago';
}

class _SubscriptionHeader extends HookConsumerWidget {
  const _SubscriptionHeader({
    required this.profile,
    required this.serverCount,
    required this.expanded,
    required this.group,
    required this.onToggle,
  });

  final ProfileEntity profile;
  final int? serverCount;
  final bool expanded;
  final OutboundGroup? group;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = Rocket.muted(context);
    final remote = profile is RemoteProfileEntity ? profile as RemoteProfileEntity : null;
    final info = remote?.subInfo;
    final updating = remote != null && ref.watch(updateProfileNotifierProvider(profile.id)).isLoading;
    final testing = useState(false);

    final String usage;
    double? ratio;
    var warn = false;
    if (info != null) {
      final total = info.total <= 0 || info.total.isInfinitSize() ? '∞' : info.total.size();
      usage = '↑ ${info.upload.size()}  ↓ ${info.download.size()}  ·  $total  ·  ${_expireText(info)}';
      if (total != '∞') ratio = info.ratio;
      warn = info.isExpired || (ratio != null && ratio > 0.9);
    } else {
      usage = remote != null ? 'Updated ${_ago(profile.lastUpdate)}' : 'Local config';
    }

    Future<void> testThis() async {
      if (testing.value) return;
      testing.value = true;
      try {
        await runSubscriptionTest(ref, profile, group);
      } finally {
        if (context.mounted) testing.value = false;
      }
    }

    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedRotation(
                  turns: expanded ? 0 : -0.25,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more_rounded, color: Rocket.accent),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (serverCount != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: Rocket.field(context),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text('$serverCount', style: TextStyle(color: muted, fontSize: 11)),
                            ),
                          ],
                          if (profile.active) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.check_circle_rounded, size: 15, color: Rocket.accent),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        usage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: warn ? Rocket.bad : muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Test subscription servers',
                  visualDensity: VisualDensity.compact,
                  onPressed: testing.value ? null : testThis,
                  icon: testing.value
                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.bolt_rounded, size: 20, color: Rocket.accent),
                ),
                if (remote != null)
                  IconButton(
                    tooltip: 'Update',
                    visualDensity: VisualDensity.compact,
                    onPressed: updating
                        ? null
                        : () => ref.read(updateProfileNotifierProvider(profile.id).notifier).updateProfile(remote),
                    icon: updating
                        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh_rounded, size: 20, color: Rocket.accent),
                  ),
                IconButton(
                  tooltip: 'Details',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => context.goNamed('profileDetails', pathParameters: {'id': profile.id}),
                  icon: const Icon(Icons.info_outline_rounded, size: 20, color: Rocket.accent),
                ),
              ],
            ),
            if (ratio != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 6, 12, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 3,
                    backgroundColor: Rocket.divider(context),
                    color: warn ? Rocket.bad : Rocket.accent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The core's automatic choice in a running profile: lowest ping, balance.
class _AutoRow extends StatelessWidget {
  const _AutoRow({required this.item, required this.selected, required this.onTap});

  final OutboundInfo item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = item.tagDisplay.isNotEmpty ? item.tagDisplay : item.tag;
    final picked = item.groupSelectedTagDisplay.isNotEmpty ? item.groupSelectedTagDisplay : item.groupSelectedTag;
    return RocketRow(
      leading: _Lead(selected: selected, child: const Icon(Icons.auto_awesome_rounded, size: 20, color: Rocket.accent)),
      title: name,
      subtitle: picked.isNotEmpty ? 'AUTO → $picked' : 'AUTO',
      chevron: false,
      backgroundColor: selected ? Rocket.accent.withValues(alpha: 0.08) : null,
      onTap: onTap,
      trailing: _PingText(ping: item.urlTestDelay > 0 && item.urlTestDelay < 65000 ? item.urlTestDelay : null),
    );
  }
}

/// The dot of the selected server beside the flag, as Shadowrocket marks it.
class _Lead extends StatelessWidget {
  const _Lead({required this.selected, required this.child});

  final bool selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 26,
      height: 26,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          child,
          if (selected)
            const Positioned(
              left: -10,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Rocket.fair, shape: BoxShape.circle),
                child: SizedBox.square(dimension: 7),
              ),
            ),
        ],
      ),
    );
  }
}

class _PingText extends StatelessWidget {
  const _PingText({required this.ping});

  final int? ping;

  @override
  Widget build(BuildContext context) {
    final p = ping;
    if (p == null) return const SizedBox(width: 8);
    if (p == pingTesting) {
      return const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 1.6));
    }
    final (text, color) = switch (p) {
      pingTimeout => ('Timeout', Rocket.bad),
      pingDns => ('DNS', Rocket.muted(context)),
      pingUdp => ('UDP', Rocket.muted(context)),
      _ => ('${p}ms', Rocket.ping(p)),
    };
    return Text(text, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w500));
  }
}

class _ServerRow extends ConsumerWidget {
  const _ServerRow({
    required this.profile,
    required this.server,
    required this.ping,
    required this.selected,
    required this.group,
  });

  final ProfileEntity profile;
  final RocketServer server;
  final int? ping;
  final bool selected;
  final OutboundGroup? group;

  Future<void> _select(WidgetRef ref) async {
    await ref.read(rocketSelectionProvider.notifier).select(profile.id, server.tag);
    if (!profile.active) {
      // Switch active profile immediately; if disconnected it stays ready for connect, if
      // connected the core reloads onto this profile and rocketProxySyncProvider picks server.tag.
      await ref.read(profilesNotifierProvider.notifier).selectActiveProfile(profile.id);
    } else if (group != null) {
      final target =
          group!.items.where((e) => e.tag == server.tag).firstOrNull?.tag ??
          group!.items.where((e) => !e.isGroup && rocketTagMatches(e.tag, server.tag)).firstOrNull?.tag ??
          server.tag;
      await ref.read(proxiesOverviewNotifierProvider.notifier).changeProxy(group!.tag, target);
    }
  }

  Future<void> _share(WidgetRef ref) async {
    final file = ref.read(profilePathResolverProvider).file(profile.id);
    if (!file.existsSync()) return;
    final raw = await file.readAsString();
    final extracted = singleProxyConfig(server.tag, raw);
    if (extracted == null) return;
    await ref.read(dialogNotifierProvider.notifier).showShareProxy(
      name: server.name,
      loadConfig: () async => extracted,
      title: server.name,
      configHint: server.detail,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flag = server.flag;
    final lead = flag != null
        ? Text(flag, style: const TextStyle(fontSize: 20))
        : CircleAvatar(
            radius: 12,
            backgroundColor: Rocket.accent.withValues(alpha: .15),
            child: Text(
              server.protocolLabel.isEmpty ? '?' : server.protocolLabel.substring(0, 1),
              style: const TextStyle(fontSize: 12, color: Rocket.accent, fontWeight: FontWeight.w700),
            ),
          );
    return RocketRow(
      leading: _Lead(selected: selected, child: lead),
      title: server.name,
      subtitle: server.detail,
      chevron: false,
      backgroundColor: selected ? Rocket.accent.withValues(alpha: 0.08) : null,
      onTap: () => _select(ref),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PingText(ping: ping),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.info_outline_rounded, color: Rocket.accent, size: 21),
            onPressed: () => _showDetails(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _showDetails(BuildContext context, WidgetRef ref) {
    final address = server.host == null ? '—' : '${server.host}${server.port != null ? ':${server.port}' : ''}';
    final running = ref.read(connectionNotifierProvider).value?.isRunning ?? false;
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 98, child: Text(label, style: TextStyle(color: Rocket.muted(context)))),
          Expanded(child: SelectableText(value)),
        ],
      ),
    );
    return showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(server.flag != null ? '${server.flag} ${server.name}' : server.name),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              line('Protocol', server.protocolLabel),
              line('Transport', server.transportLabel),
              line(server.dnsTunnel ? 'Domain' : 'Address', address),
              for (final entry in server.extras.entries) line(entry.key, entry.value),
              line('Profile', profile.name),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialog).pop();
              _share(ref);
            },
            child: const Text('Share'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialog).pop();
              if (group != null) {
                final target =
                    group!.items.where((e) => rocketTagMatches(e.tag, server.tag)).firstOrNull?.tag ?? server.tag;
                ref.read(proxiesOverviewNotifierProvider.notifier).urlTestProxies([target]);
              } else {
                ref.read(rocketPingsProvider.notifier).test(profile.id, [server]);
              }
            },
            child: const Text('Test'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialog).pop();
              await _select(ref);
              if (!running) {
                final dialogs = ref.read(dialogNotifierProvider.notifier);
                if (await dialogs.showExperimentalFeatureNotice()) {
                  await ref.read(connectionNotifierProvider.notifier).toggleConnection();
                }
              }
            },
            child: Text(running ? 'Use' : 'Connect'),
          ),
        ],
      ),
    );
  }
}

/// Global Routing: Rule (the region's sites go direct) or Proxy (everything through the server),
/// and the region of the rules.
Future<void> showRoutingSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: Rocket.background(context),
  builder: (_) => const _RoutingSheet(),
);

class _RoutingSheet extends ConsumerWidget {
  const _RoutingSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(translationsProvider).requireValue;
    final region = ref.watch(ConfigOptions.region);
    final prefs = ref.watch(sharedPreferencesProvider).requireValue;
    final ruleRegion = region == Region.other ? rocketRuleRegion(prefs) : region;
    const check = Icon(Icons.check_rounded, color: Rocket.accent);

    Future<void> set(Region r) async {
      await saveRocketRuleRegion(prefs, r);
      await ref.read(ConfigOptions.region.notifier).update(r);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Global Routing',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
            RocketGroup(
              children: [
                RocketRow(
                  icon: Icons.alt_route_rounded,
                  title: 'Rule',
                  subtitle: '${ruleRegion.presentName(t)} sites direct, the rest through the server',
                  trailing: region != Region.other ? check : null,
                  chevron: false,
                  onTap: () => set(ruleRegion),
                ),
                RocketRow(
                  icon: Icons.public_rounded,
                  title: 'Proxy',
                  subtitle: 'Everything through the server',
                  trailing: region == Region.other ? check : null,
                  chevron: false,
                  onTap: () => set(Region.other),
                ),
              ],
            ),
            RocketGroup(
              header: 'Region of the rules',
              children: [
                for (final r in Region.values)
                  if (r != Region.other)
                    RocketRow(
                      title: r.present(t),
                      trailing: r == ruleRegion ? check : null,
                      chevron: false,
                      onTap: () => set(r),
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
