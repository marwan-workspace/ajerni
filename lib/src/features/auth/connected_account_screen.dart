import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show TextInput;
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/ajerni_logo.dart';
import '../valuation/price_estimate_screen.dart' as prices;
import '../listing/connected_listing_gallery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../listing/connected_listing_reports.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/email_codes_repository.dart';
import '../../data/repositories/favorite_collections_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../listing/listing_prices.dart';
import '../moderation/listing_moderation_screen.dart';
import '../communication/connected_conversation_reports.dart';
import 'connected_email_codes_screen.dart';
import 'favorite_collections_screen.dart';
import 'simulated_verification_screen.dart';

class ConnectedAccount {
  const ConnectedAccount(this.profile);
  final ConnectedProfile? profile;
}

final connectedAccountProvider =
    NotifierProvider<ConnectedAccountController, ConnectedAccount?>(
      ConnectedAccountController.new,
    );

final connectedSessionRestoreProvider = FutureProvider<void>(
  (ref) => ref.read(connectedAccountProvider.notifier).restore(),
);

class ConnectedAccountController extends Notifier<ConnectedAccount?> {
  int _generation = 0;

  @override
  ConnectedAccount? build() {
    ref.onDispose(() => _generation++);
    return null;
  }

  ConnectedAccountRepository get _repository =>
      ref.read(connectedAccountRepositoryProvider);

  Future<void> restore() async {
    final generation = _generation;
    final restored = await _repository.restore();
    if (generation == _generation && restored != null) {
      state = ConnectedAccount(restored.profile);
    }
  }

  Future<void> signIn(String email, String password) async {
    final generation = ++_generation;
    final profile = await _repository.signIn(email, password);
    if (generation == _generation) state = ConnectedAccount(profile);
  }

  Future<void> signOut() {
    _generation++;
    state = null;
    return _repository.signOut();
  }

  Future<void> provision(String fullName) async {
    final generation = _generation;
    final profile = await runAuthenticated(
      () => _repository.provision(fullName),
    );
    if (generation == _generation) state = ConnectedAccount(profile);
  }

  Future<PrivateDetails> details(
    String actorId, [
    PrivateDetails? changes,
  ]) async {
    final profile = state?.profile;
    if (profile == null || actorId != profile.id) {
      throw const ConnectedApiException(401);
    }
    final result = await runAuthenticated(() => _repository.details(changes));
    if (state?.profile?.id != actorId) throw const ConnectedApiException(401);
    if (changes != null) {
      final current = state!.profile!;
      state = ConnectedAccount(
        ConnectedProfile(
          actorId,
          result.fullName,
          current.role,
          current.isVerified,
        ),
      );
    }
    return result;
  }

  Future<void> rename(String actorId, String fullName) async {
    if (state?.profile?.id != actorId) throw const ConnectedApiException(401);
    final generation = _generation;
    final profile = await runAuthenticated(() => _repository.rename(fullName));
    if (generation != _generation || profile.id != actorId) {
      throw const ConnectedApiException(401);
    }
    state = ConnectedAccount(profile);
  }

  Future<PublicListingPage> favorites(String? cursor) =>
      runAuthenticated(() => _repository.favorites(cursor: cursor));

  Future<void> setFavorite(String listingId, {required bool saved}) async {
    final account = state;
    await runAuthenticated(
      () => _repository.setFavorite(listingId, saved: saved),
    );
    if (state != account || account?.profile == null) return;
    final confirmed = ref.read(_confirmedFavorites.notifier);
    if (saved) {
      confirmed.confirm([listingId]);
    } else {
      confirmed.forget(listingId);
    }
  }

  Future<T> runAuthenticated<T>(Future<T> Function() action) async {
    final generation = _generation;
    try {
      final result = await action();
      // A late response belongs to the session that started the action.
      if (generation != _generation) throw const ConnectedApiException(401);
      return result;
    } on ConnectedApiException catch (error) {
      if (generation == _generation && error.status == 401) await signOut();
      rethrow;
    }
  }
}

class ConnectedAccountScreen extends ConsumerStatefulWidget {
  const ConnectedAccountScreen({super.key, this.onReturnHome});
  final VoidCallback? onReturnHome;

  @override
  ConsumerState<ConnectedAccountScreen> createState() =>
      _ConnectedAccountScreenState();
}

class _ConnectedAccountScreenState extends ConsumerState<ConnectedAccountScreen>
    with WidgetsBindingObserver {
  final _passwordFocus = FocusNode();
  bool _revealPassword = false;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;
  String? _errorKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _passwordFocus.addListener(() {
      if (!_passwordFocus.hasFocus) _maskPassword();
    });
  }

  void _maskPassword() {
    if (_revealPassword && mounted) setState(() => _revealPassword = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _maskPassword();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _passwordFocus.dispose();
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() operation, {
    bool signingIn = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      await operation();
      if (signingIn && mounted && ref.read(connectedAccountProvider) != null) {
        TextInput.finishAutofillContext();
      }
    } on ConnectedApiException catch (error) {
      if (mounted) {
        _errorKey = signingIn && (error.status == 400 || error.status == 401)
            ? 'connectedInvalidCredentials'
            : error.status == 429
            ? 'connectedTryLater'
            : 'connectedAccountError';
      }
    } catch (_) {
      if (mounted) _errorKey = 'connectedAccountError';
    } finally {
      if (mounted) {
        _password.clear();
        setState(() => _busy = false);
      }
    }
  }

  void _submit() {
    if (_busy) return;
    _maskPassword();
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorKey = 'connectedCredentialsRequired');
      return;
    }
    _run(
      () => ref.read(connectedAccountProvider.notifier).signIn(email, password),
      signingIn: true,
    );
  }

  Widget _signInForm(bool restoreFailed, bool emailCodes) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = MediaQuery.sizeOf(context).height < 680;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: AutofillGroup(
          onDisposeAction: AutofillContextAction.cancel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: compact ? 0 : 18),
              Center(
                child: AjerniLogo(
                  width: compact ? 94 : 134,
                  color: colors.primary,
                ),
              ),
              SizedBox(height: compact ? 8 : 20),
              Semantics(
                header: true,
                child: Text(
                  context.t('accountWelcome'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(height: compact ? 16 : 30),
              if (restoreFailed) ...[
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _busy
                      ? null
                      : () => ref.invalidate(connectedSessionRestoreProvider),
                  icon: const Icon(Icons.refresh),
                  label: Text(context.t('connectedRetryRestore')),
                ),
                const SizedBox(height: 12),
              ],
              _AccountSurfaceCard(
                children: [
                  TextField(
                    controller: _email,
                    enabled: !_busy,
                    autofillHints: const [
                      AutofillHints.username,
                      AutofillHints.email,
                    ],
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    onTap: _maskPassword,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.mail_outline),
                      labelText: context.t('connectedEmail'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _password,
                    focusNode: _passwordFocus,
                    enabled: !_busy,
                    obscureText: !_revealPassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    enableSuggestions: false,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: context.t('connectedPassword'),
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: context.t(
                          _revealPassword
                              ? 'accountMaskPassword'
                              : 'accountRevealPassword',
                        ),
                        icon: Icon(
                          _revealPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: _busy
                            ? null
                            : () => setState(
                                () => _revealPassword = !_revealPassword,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: _busy ? null : _submit,
                    child: Text(context.t('connectedSignIn')),
                  ),
                  if (_errorKey case final String key) ...[
                    const SizedBox(height: 12),
                    _AccountErrorBanner(message: context.t(key)),
                  ],
                ],
              ),
              if (emailCodes) const SizedBox(height: 12),
              if (emailCodes)
                for (final recovery in [false, true])
                  TextButton(
                    style: recovery
                        ? null
                        : TextButton.styleFrom(
                            side: BorderSide(color: colors.outlineVariant),
                            minimumSize: const Size(0, 48),
                          ),
                    onPressed: _busy
                        ? null
                        : () async {
                            _password.clear();
                            _maskPassword();
                            TextInput.finishAutofillContext(shouldSave: false);
                            final email = await Navigator.of(context)
                                .push<String>(
                                  MaterialPageRoute(
                                    builder: (_) => ConnectedEmailCodesScreen(
                                      recovery: recovery,
                                      initialEmail: _email.text.trim(),
                                    ),
                                  ),
                                );
                            if (mounted && email != null) {
                              _email.text = email;
                              _password.clear();
                              setState(() => _errorKey = null);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.t('emailCodesSignInReady'),
                                  ),
                                ),
                              );
                            }
                          },
                    child: Text(
                      context.t(
                        recovery ? 'emailCodesRecover' : 'emailCodesRegister',
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String key) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 18, 4, 8),
      child: Text(
        context.t(key),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // This route stays mounted across sign-out, including session expiry.
    ref.listen(connectedAccountProvider, (previous, next) {
      if (previous != null && next == null) {
        _email.clear();
        _password.clear();
        _name.clear();
        _revealPassword = false;
      }
    });
    final account = ref.watch(connectedAccountProvider);
    final restore = ref.watch(connectedSessionRestoreProvider);
    final emailCodes = ref.watch(connectedEmailCodesProvider);
    final actions = ref.read(connectedAccountProvider.notifier);
    final profile = account?.profile;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(
        leading: widget.onReturnHome == null
            ? null
            : BackButton(onPressed: widget.onReturnHome),
        title: context.t('connectedAccountTitle'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              if (account == null && restore.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (account == null) ...[
                _signInForm(restore.hasError, emailCodes),
              ] else ...[
                if (profile == null) ...[
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: _AccountSurfaceCard(
                        children: [
                          TextField(
                            controller: _name,
                            maxLength: 150,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.person_outline),
                              labelText: context.t('connectedFullName'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: _busy
                                ? null
                                : () {
                                    if (_name.text.trim().isEmpty) {
                                      setState(
                                        () =>
                                            _errorKey = 'connectedNameRequired',
                                      );
                                      return;
                                    }
                                    _run(() => actions.provision(_name.text));
                                  },
                            child: Text(context.t('connectedCreateProfile')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  _AccountProfileHeader(name: profile.fullName),
                  const SizedBox(height: 12),
                  _AccountGroupCard(
                    children: [
                      _ConnectedProfileEditor(
                        key: ValueKey(profile.id),
                        profile: profile,
                      ),
                    ],
                  ),
                  _heading('accountShortcuts'),
                  _AccountGroupCard(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.bookmark_border),
                        title: Text(context.t('connectedFavoritesTitle')),
                        onTap: () => context.push('/browse/account/saved'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.manage_search),
                        title: Text(context.t('savedSearchesTitle')),
                        onTap: () => context.push('/browse/account/searches'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.notifications_none),
                        title: Text(context.t('notificationsTitle')),
                        onTap: () =>
                            context.push('/browse/account/notifications'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.handshake_outlined),
                        title: Text(context.t('offersTab')),
                        onTap: () => context.push('/browse/account/offers'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: Text(context.t('connectedContracts')),
                        onTap: () => context.push('/browse/account/contracts'),
                      ),
                      if (widget.onReturnHome == null)
                        ListTile(
                          leading: const Icon(Icons.chat_bubble_outline),
                          title: Text(context.t('chatMessages')),
                          onTap: () => context.push('/browse/account/messages'),
                        ),
                      if (profile.isLessor)
                        ListTile(
                          leading: const Icon(Icons.home_work_outlined),
                          title: Text(context.t('myListings')),
                          onTap: () => context.push('/browse/account/listings'),
                        ),
                    ],
                  ),
                  _heading('accountTools'),
                  _AccountGroupCard(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.price_change_outlined),
                        title: Text(context.t('marketTitle')),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                prices.ValuationScreen(actor: profile.id),
                          ),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.auto_awesome),
                        title: Text(context.t('rentalLawTitle')),
                        onTap: () => context.push('/browse/account/copilot'),
                      ),
                    ],
                  ),
                  _heading('accountSafety'),
                  _AccountGroupCard(
                    children: [
                      if (profile.role == 'admin')
                        ListTile(
                          leading: const Icon(
                            Icons.admin_panel_settings_outlined,
                          ),
                          title: Text(context.t('adminArea')),
                          onTap: () => context.push('/browse/account/admin'),
                        ),
                      if (kDebugMode &&
                          const bool.fromEnvironment('AJERNI_DEMO_IDENTITY'))
                        ListTile(
                          leading: const Icon(Icons.badge_outlined),
                          title: Text(context.t('demoIdentityTitle')),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SimulatedVerificationScreen.identity(
                                    actor: profile.id,
                                  ),
                            ),
                          ),
                        ),
                      if (demoOwnershipEnabled && profile.role == 'admin')
                        ListTile(
                          leading: const Icon(Icons.rule_folder_outlined),
                          title: Text(context.t('demoOwnershipQueue')),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SimulatedVerificationScreen.ownershipQueue(
                                    actor: profile.id,
                                  ),
                            ),
                          ),
                        ),
                      const ConnectedListingReportsTile(),
                      ListTile(
                        leading: const Icon(Icons.flag_outlined),
                        title: Text(context.t('conversationReportsTitle')),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ConversationReportsScreen(actor: profile.id),
                          ),
                        ),
                      ),
                      const ListingModerationTile(),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _busy ? null : () => _run(actions.signOut),
                  icon: const Icon(Icons.logout),
                  label: Text(context.t('connectedSignOut')),
                ),
              ],
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (account != null && _errorKey != null) ...[
                const SizedBox(height: 16),
                _AccountErrorBanner(message: context.t(_errorKey!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ConnectedFavoritesScreen extends ConsumerWidget {
  const ConnectedFavoritesScreen({
    super.key,
    this.collection,
    this.collectionActorId,
  });
  final FavoriteCollection? collection;
  final String? collectionActorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final actorId = account?.profile?.id;
    final canOpen =
        actorId != null && (collection == null || actorId == collectionActorId);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(
        title: canOpen && collection != null
            ? collection!.name
            : context.t('connectedFavoritesTitle'),
        actions: [
          if (canOpen && collection == null)
            IconButton(
              tooltip: context.t('collectionsTitle'),
              icon: const Icon(Icons.folder_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FavoriteCollectionsScreen(actorId: actorId),
                ),
              ),
            ),
        ],
      ),
      body: canOpen
          ? _ConnectedFavoritesList(
              key: ObjectKey(account),
              collectionId: collection?.id,
              actorId: actorId,
            )
          : Center(
              child: FilledButton(
                onPressed: () => context.go('/browse/account'),
                child: Text(context.t('connectedAccountTitle')),
              ),
            ),
    );
  }
}

class _ConnectedFavoritesList extends ConsumerStatefulWidget {
  const _ConnectedFavoritesList({
    super.key,
    required this.actorId,
    this.collectionId,
  });
  final String actorId;
  final String? collectionId;

  @override
  ConsumerState<_ConnectedFavoritesList> createState() =>
      _ConnectedFavoritesScreenState();
}

class _ConnectedFavoritesScreenState
    extends ConsumerState<_ConnectedFavoritesList> {
  final _items = <PublicListing>[];
  String? _cursor;
  bool _busy = false;
  bool _failed = false;
  bool _loadedFirstPage = false;
  Set<String>? _lastConfirmation;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final actor = ref.read(connectedAccountProvider.notifier);
      final id = widget.collectionId;
      final before = ref.read(_confirmedFavorites);
      final page = await (id == null
          ? actor.favorites(_cursor)
          : actor.runAuthenticated(
              () => ref
                  .read(favoriteCollectionsProvider)
                  .listings(id, cursor: _cursor),
            ));
      if (!mounted ||
          ref.read(connectedAccountProvider)?.profile?.id != widget.actorId) {
        return;
      }
      // A delayed read must not undo a newer save or removal.
      if (identical(before, ref.read(_confirmedFavorites))) {
        final confirmed = ref.read(_confirmedFavorites.notifier);
        final ids = page.items.map((item) => item.id);
        if (id == null &&
            page.nextCursor == null &&
            (!_loadedFirstPage || identical(before, _lastConfirmation))) {
          confirmed.replace([..._items.map((item) => item.id), ...ids]);
        } else {
          confirmed.confirm(ids);
        }
        _lastConfirmation = ref.read(_confirmedFavorites);
      }
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _loadedFirstPage = true;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(String id) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final actor = ref.read(connectedAccountProvider.notifier);
      final collectionId = widget.collectionId;
      if (collectionId == null) {
        await actor.setFavorite(id, saved: false);
      } else {
        await actor.runAuthenticated(
          () => ref
              .read(favoriteCollectionsProvider)
              .setListing(collectionId, id, false),
        );
      }
      if (mounted) setState(() => _items.removeWhere((item) => item.id == id));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('connectedAccountError'))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            for (final item in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: colors.surface,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: colors.outlineVariant),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: () => context.push(
                          '/browse/${Uri.encodeComponent(item.id)}',
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (item.coverPhotoId case final String photoId)
                              AspectRatio(
                                aspectRatio: 16 / 9,
                                child: ListingCover(
                                  listingId: item.id,
                                  photoId: photoId,
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  if (item.neighborhood != null ||
                                      item.city.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        item.neighborhood,
                                        item.city,
                                      ].nonNulls.join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  DefaultTextStyle(
                                    style: theme.textTheme.bodyMedium!.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    child: ListingPrices(listing: item),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          8,
                          0,
                          8,
                          4,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (widget.collectionId == null)
                              IconButton(
                                tooltip: context.t('collectionsOrganize'),
                                icon: const Icon(Icons.drive_file_move_outline),
                                onPressed: _busy
                                    ? null
                                    : () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              FavoriteCollectionsScreen(
                                                actorId: widget.actorId,
                                                listingId: item.id,
                                              ),
                                        ),
                                      ),
                              ),
                            IconButton(
                              tooltip: context.t(
                                widget.collectionId == null
                                    ? 'connectedRemoveFavorite'
                                    : 'collectionsRemoveListing',
                              ),
                              onPressed: _busy ? null : () => _remove(item.id),
                              icon: const Icon(Icons.bookmark_remove_outlined),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_failed)
              ErrorState(message: context.t('publicLoadError'), onRetry: _load),
            if (!_busy && !_failed && _cursor != null)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _load,
                child: Text(context.t('publicLoadMore')),
              ),
            if (_loadedFirstPage && !_busy && !_failed && _items.isEmpty)
              EmptyState(
                icon: Icons.bookmark_border,
                title: context.t('connectedNoFavorites'),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConnectedProfileEditor extends ConsumerStatefulWidget {
  const _ConnectedProfileEditor({super.key, required this.profile});
  final ConnectedProfile profile;

  @override
  ConsumerState<_ConnectedProfileEditor> createState() =>
      _ConnectedProfileEditorState();
}

class _ConnectedProfileEditorState
    extends ConsumerState<_ConnectedProfileEditor> {
  late final _name = TextEditingController(text: widget.profile.fullName);
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await ref
          .read(connectedAccountProvider.notifier)
          .rename(widget.profile.id, _name.text);
      if (!mounted) return;
      _name.text = _name.text.trim();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.t('profileUpdated'))));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    leading: const Icon(Icons.edit_outlined),
    title: Text(context.t('editProfile')),
    maintainState: true,
    shape: const Border(),
    collapsedShape: const Border(),
    childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
    children: [
      TextField(
        controller: _name,
        maxLength: 150,
        enabled: !_saving,
        onChanged: (_) => setState(() => _failed = false),
        decoration: InputDecoration(
          labelText: context.t('connectedFullName'),
          errorText: _failed ? context.t('connectedAccountError') : null,
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed:
              _saving ||
                  _name.text.trim().isEmpty ||
                  _name.text.trim() == widget.profile.fullName
              ? null
              : _save,
          child: Text(context.t('save')),
        ),
      ),
    ],
  );
}

// Positive confirmations only. A missing entry may be on another page or
// saved on another device. The authenticated PUT is safe to repeat.
final _confirmedFavorites = NotifierProvider<_ConfirmedFavorites, Set<String>>(
  _ConfirmedFavorites.new,
);

class _ConfirmedFavorites extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(connectedAccountProvider);
    return const {};
  }

  void replace(Iterable<String> ids) => state = ids.toSet();

  void confirm(Iterable<String> ids) => state = {...state, ...ids};

  void forget(String id) => state = {...state}..remove(id);
}

class ConnectedSaveListingButton extends ConsumerWidget {
  const ConnectedSaveListingButton({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final actorId = account?.profile?.id;
    if (actorId == null) return const SizedBox.shrink();
    final saved = ref.watch(
      _confirmedFavorites.select((ids) => ids.contains(listingId)),
    );
    if (saved) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                const Icon(Icons.bookmark),
                const SizedBox(width: 8),
                Expanded(child: Text(context.t('connectedSaved'))),
              ],
            ),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.drive_file_move_outline),
            label: Text(context.t('collectionsOrganize')),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => FavoriteCollectionsScreen(
                  actorId: actorId,
                  listingId: listingId,
                ),
              ),
            ),
          ),
        ],
      );
    }
    return _SaveAction(
      key: ValueKey((account, listingId)),
      listingId: listingId,
    );
  }
}

class _SaveAction extends ConsumerStatefulWidget {
  const _SaveAction({required super.key, required this.listingId});
  final String listingId;

  @override
  ConsumerState<_SaveAction> createState() => _SaveActionState();
}

class _SaveActionState extends ConsumerState<_SaveAction> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref
          .read(connectedAccountProvider.notifier)
          .setFavorite(widget.listingId, saved: true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_failed)
        Semantics(
          liveRegion: true,
          child: Text(
            context.t('connectedAccountError'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      OutlinedButton.icon(
        onPressed: _busy ? null : _save,
        icon: _busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.bookmark_add_outlined),
        label: Text(context.t('connectedSaveListing')),
      ),
    ],
  );
}

class _AccountSurfaceCard extends StatelessWidget {
  const _AccountSurfaceCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _AccountGroupCard extends StatelessWidget {
  const _AccountGroupCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ConnectedSurface(child: Column(children: children));
  }
}

class _AccountProfileHeader extends StatelessWidget {
  const _AccountProfileHeader({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final trimmed = name.trim();
    final initial = trimmed.isEmpty
        ? ''
        : String.fromCharCode(trimmed.runes.first);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            if (initial.isNotEmpty) ...[
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: Text(
                    initial,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountErrorBanner extends StatelessWidget {
  const _AccountErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, color: colors.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
