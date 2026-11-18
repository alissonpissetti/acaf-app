import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/associates_repository.dart';
import '../data/connect_plans.dart';
import '../models/company_enrollment.dart';
import '../models/connect_product_plan.dart';
import '../models/daily_pass_offer.dart';
import '../models/gym.dart';
import '../services/check_in_location.dart';
import '../services/connect_api.dart';
import '../utils/payment_input_formatters.dart';
import '../models/member_check_in_history.dart';
import '../models/primary_gym.dart';
import '../models/user_account.dart';
import '../models/member_session.dart';
import '../services/biometric_session_store.dart';
import '../services/member_auth_api.dart';
import '../services/member_session_store.dart';
import '../services/pending_company_code_store.dart';
import '../services/profile_avatar_store.dart';
import '../utils/avatar_display_url.dart';
import 'app_state_persistence.dart';

class AppState extends ChangeNotifier {
  AppState({
    AppStatePersistence? persistence,
    AssociatesRepository? associatesRepository,
    BiometricSessionStore? biometricSessionStore,
    PendingCompanyCodeStore? pendingCompanyCodeStore,
    MemberSessionStore? memberSessionStore,
    MemberAuthApi? memberAuthApi,
    ProfileAvatarStore? profileAvatarStore,
  })  : _persistence = persistence ?? AppStatePersistence(),
        _associates = associatesRepository,
        _biometricSessionStore = biometricSessionStore ?? BiometricSessionStore(),
        _injectedPendingCompanyCodeStore = pendingCompanyCodeStore,
        _memberSessionStore = memberSessionStore ?? MemberSessionStore(),
        _memberAuthApi = memberAuthApi ?? MemberAuthApi(),
        _profileAvatarStore = profileAvatarStore ?? ProfileAvatarStore();

  final AppStatePersistence _persistence;
  final AssociatesRepository? _associates;
  final BiometricSessionStore _biometricSessionStore;
  final MemberSessionStore _memberSessionStore;
  final MemberAuthApi _memberAuthApi;
  final ProfileAvatarStore _profileAvatarStore;
  final PendingCompanyCodeStore? _injectedPendingCompanyCodeStore;
  PendingCompanyCodeStore? _lazyPendingCompanyCodeStore;

  MemberSession? _memberSession;
  String? _profileAvatarPath;
  int _profileAvatarRevision = 0;

  /// Sempre não-nulo; lazy init evita crash em hot reload após adicionar o store.
  PendingCompanyCodeStore get _pendingCompanyCodeStore =>
      _injectedPendingCompanyCodeStore ??
      (_lazyPendingCompanyCodeStore ??= PendingCompanyCodeStore());

  final List<WalletItem> _wallet = [];
  final List<SavedPaymentCard> _savedCards = [];
  final List<BillingEntry> _billingEntries = [];
  final List<MemberCheckInHistoryItem> _checkInHistory = [];
  int homeTabIndex = 0;

  String? _selectedConnectPlanId;
  ActiveConnectSubscription? _activeConnectSubscription;
  ActiveGymSubscription? _activeGymSubscription;
  PrimaryGymChoice? _primaryGym;
  CompanyEnrollment? _companyEnrollment;

  String? _pendingCompanyCode;
  bool _companyCodeEntryPromptDone = false;

  bool _persistReady = false;
  bool _guestPrefsLoaded = false;
  Future<void>? _sessionSyncFuture;
  DateTime? _sessionSyncCompletedAt;

  List<WalletItem> get wallet => List.unmodifiable(_wallet);

  List<SavedPaymentCard> get savedCards => List.unmodifiable(_savedCards);

  List<BillingEntry> get billingEntries => List.unmodifiable(_billingEntries);

  List<MemberCheckInHistoryItem> get checkInHistory => List.unmodifiable(_checkInHistory);

  String? get selectedConnectPlanId => _selectedConnectPlanId;

  ActiveConnectSubscription? get activeConnectSubscription => _activeConnectSubscription;

  ActiveGymSubscription? get activeGymSubscription => _activeGymSubscription;

  PrimaryGymChoice? get primaryGym => _primaryGym;

  bool get hasPrimaryGym => _primaryGym != null;

  String? get primaryGymId => _primaryGym?.gymId;

  String? get primaryGymName => _primaryGym?.gymName ?? _activeGymSubscription?.gymName;

  bool get isEmployeeIdentified => _companyEnrollment != null;

  CompanyEnrollment? get companyEnrollment => _companyEnrollment;

  MemberSession? get memberSession => _memberSession;

  bool get isLoggedIn => _memberSession != null;

  MemberUserProfile? get memberUser => _memberSession?.user;

  String? get profileAvatarPath => _profileAvatarPath;

  int get profileAvatarRevision => _profileAvatarRevision;

  String? get profileAvatarRemoteUrl {
    final raw = memberUser?.avatarUrl?.trim();
    if (raw == null || raw.isEmpty) return null;
    return withAvatarCacheBust(raw, _profileAvatarRevision);
  }

  bool get hasMemberProfileAvatar =>
      (_profileAvatarPath != null && _profileAvatarPath!.trim().isNotEmpty) ||
      (memberUser?.avatarUrl?.trim().isNotEmpty ?? false);

  /// Nome para iniciais/foto nos cabeçalhos (conta ou colaborador corporativo).
  String get profileHeaderDisplayName {
    final memberName = memberUser?.name.trim();
    if (memberName != null && memberName.isNotEmpty) return memberName;
    final label = _companyEnrollment?.collaboratorLabel?.trim();
    if (label != null && label.isNotEmpty) return label;
    return '';
  }

  bool get shouldShowProfileAvatarInHeader =>
      !isGuestGuideMode && (isLoggedIn || hasMemberProfileAvatar || isEmployeeIdentified);

  String? get pendingCompanyCode => _pendingCompanyCode;

  /// Sem cadastro corporativo concluído e sem sessão de membro (carteira/plano local).
  bool get isGuestGuideMode => !isEmployeeIdentified && !hasEstablishedSession;

  /// Modal na abertura quando não há sessão e o usuário ainda não concluiu o fluxo inicial.
  bool get shouldShowCompanyCodeEntry {
    if (!_guestPrefsLoaded) return false;
    if (hasEstablishedSession || isEmployeeIdentified) return false;
    return !_companyCodeEntryPromptDone;
  }

  /// Sessão local com vínculo, plano, carteira, cartões ou conta Movly (base para desbloqueio biométrico).
  bool get hasEstablishedSession =>
      isLoggedIn ||
      _companyEnrollment != null ||
      _activeConnectSubscription != null ||
      _activeGymSubscription != null ||
      _wallet.isNotEmpty ||
      _savedCards.isNotEmpty;

  /// Plano Movly com cartão cadastrado, assinatura em unidade ou equivalente.
  bool get hasActiveMembership =>
      _activeConnectSubscription != null ||
      _activeGymSubscription != null;

  /// Plano Movly ativo na sessão local (UI); confirme na API antes de operações na unidade.
  bool get hasActiveMovlyPlan => _activeConnectSubscription != null;

  bool get hasConnectPlanPendingCheckout =>
      _selectedConnectPlanId != null &&
      _companyEnrollment != null &&
      _activeConnectSubscription == null;

  bool get canUseMemberCheckIn =>
      _activeConnectSubscription != null && _primaryGym != null;

  bool _confirmedCheckInToday = false;
  bool _pendingCheckInToday = false;

  /// Entrada já confirmada na recepção hoje (bloqueia novo check-in do plano).
  bool get confirmedCheckInToday => _confirmedCheckInToday;

  /// Solicitação enviada ao app aguardando confirmação do parceiro.
  bool get pendingCheckInToday => _pendingCheckInToday;

  List<WalletItem> get activeDailyPasses =>
      _wallet.where((w) => w.type == PurchaseType.dailyPass && w.isActiveDailyPass).toList();

  WalletItem? walletItemById(String id) {
    for (final item in _wallet) {
      if (item.id == id) return item;
    }
    return null;
  }

  WalletItem? activeDailyPassForGym(String gymId) {
    for (final item in _wallet) {
      if (item.type == PurchaseType.dailyPass &&
          item.gym.id == gymId &&
          item.isActiveDailyPass) {
        return item;
      }
    }
    return null;
  }

  Future<void> loadPersistedState() async {
    final snapshot = await _persistence.load();
    if (snapshot != null) {
      _applySnapshot(snapshot);
    }
    await loadGuestEntryPreferences();
    await restoreMemberSession();
    _persistReady = true;
    notifyListeners();
    unawaited(_syncSessionFromApiAfterLaunch());
  }

  Future<void> _syncSessionFromApiAfterLaunch() async {
    try {
      await _coalescedSyncSessionFromApi();
      notifyListeners();
    } catch (e, st) {
      debugPrint('App: sync da sessão após abertura falhou: $e');
      debugPrint('$st');
    }
  }

  /// Uma única sincronização completa por vez (abertura, check-in, pull-to-refresh).
  Future<void> _coalescedSyncSessionFromApi() {
    return _sessionSyncFuture ??= _syncSessionFromApi().whenComplete(() {
      _sessionSyncCompletedAt = DateTime.now();
      _sessionSyncFuture = null;
    });
  }

  static const Duration _memberSessionRestoreTimeout = Duration(seconds: 12);

  Future<void> restoreMemberSession() async {
    try {
      final token = await _memberSessionStore
          .loadAccessToken()
          .timeout(_memberSessionRestoreTimeout, onTimeout: () => null);
      if (token == null || token.isEmpty) {
        _clearMemberTokenHolder();
        return;
      }
      MemberAccessTokenHolder.token = token;
      final session = await _memberAuthApi
          .me(accessToken: token)
          .timeout(_memberSessionRestoreTimeout, onTimeout: () => null);
      if (session == null) {
        await _memberSessionStore.clear();
        _memberSession = null;
        _clearMemberTokenHolder();
        return;
      }
      await _applyMemberSession(session);
    } on TimeoutException {
      debugPrint('App: timeout ao restaurar sessão do membro na abertura.');
      _memberSession = null;
      _clearMemberTokenHolder();
      unawaited(_memberSessionStore.clear());
    }
  }

  Future<String?> loginMember({required String login, required String password}) async {
    final enrollment = _companyEnrollment;
    final result = await _memberAuthApi.login(
      login: login,
      password: password,
      enrollmentCode: enrollment?.code,
    );
    if (!result.ok || result.session == null) {
      return result.errorMessage ?? 'Não foi possível entrar.';
    }
    await _applyMemberSession(result.session!);
    await _syncSessionFromApi();
    _emit();
    return null;
  }

  Future<String?> signupMember({
    required String name,
    required String email,
    required String password,
    String? cpf,
    String? mobilePhone,
  }) async {
    final enrollment = _companyEnrollment;
    final result = await _memberAuthApi.signup(
      name: name,
      email: email,
      password: password,
      cpf: cpf,
      mobilePhone: mobilePhone,
      enrollmentCode: enrollment?.code,
    );
    if (!result.ok || result.session == null) {
      return result.errorMessage ?? 'Não foi possível criar a conta.';
    }
    await _applyMemberSession(result.session!);
    await _syncSessionFromApi();
    _emit();
    return null;
  }

  Future<void> logoutMember() async {
    _memberSession = null;
    _profileAvatarPath = null;
    _clearMemberTokenHolder();
    await _memberSessionStore.clear();
    await _biometricSessionStore.clearBoundSession();
    _emit();
  }

  Future<void> _reloadProfileAvatar() async {
    await _reconcileProfileAvatarWithServer();
  }

  Future<String?> _uploadAvatarWithRetry(String token, List<int> bytes) async {
    var url = await _memberAuthApi.uploadAvatar(accessToken: token, bytes: bytes);
    if (url != null) return url;
    return _memberAuthApi.uploadAvatar(accessToken: token, bytes: bytes);
  }

  Future<void> _tryFlushPendingAvatarUpload() async {
    final session = _memberSession;
    if (session == null) return;
    final userId = session.user.id;
    final token = session.accessToken;
    if (userId.isEmpty || token.isEmpty) return;

    final pending = await _profileAvatarStore.loadPendingBytes(userId);
    if (pending == null || pending.isEmpty) return;

    final avatarUrl = await _uploadAvatarWithRetry(token, pending);
    if (avatarUrl == null) return;

    _memberSession = session.copyWithUser(session.user.copyWith(avatarUrl: avatarUrl));
    _profileAvatarPath = await _profileAvatarStore.saveAvatarFile(userId: userId, bytes: pending);
    await _profileAvatarStore.saveSyncedRemoteUrl(userId, avatarUrl);
    await _profileAvatarStore.clearPendingUpload(userId);
    _profileAvatarRevision++;
  }

  /// Atualiza usuário (`avatarUrl`) e alinha cache local com o storage.
  Future<void> _syncMemberProfileFromApi() async {
    final session = _memberSession;
    if (session == null) return;
    final token = session.accessToken;
    if (token.isEmpty) return;

    await _tryFlushPendingAvatarUpload();

    final fresh = await _memberAuthApi.me(accessToken: token);
    if (fresh == null) return;

    _memberSession = MemberSession(
      accessToken: token,
      user: fresh.user,
      connectProfile: fresh.connectProfile ?? session.connectProfile,
    );
    await _reconcileProfileAvatarWithServer();
    await _backfillServerAvatarFromLocalIfNeeded();
  }

  /// Usuários que só tinham foto local (legado) enviam ao storage na próxima sincronização.
  Future<void> _backfillServerAvatarFromLocalIfNeeded() async {
    final session = _memberSession;
    if (session == null) return;
    final userId = session.user.id;
    if (userId.isEmpty) return;
    if (session.user.avatarUrl?.trim().isNotEmpty ?? false) return;

    final token = session.accessToken.trim();
    if (token.isEmpty) return;

    final pending = await _profileAvatarStore.loadPendingBytes(userId);
    if (pending != null && pending.isNotEmpty) return;

    final localPath = await _profileAvatarStore.loadPathForUser(userId);
    if (localPath == null || localPath.isEmpty) return;

    final file = File(localPath);
    if (!file.existsSync()) return;

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;

    final avatarUrl = await _uploadAvatarWithRetry(token, bytes);
    if (avatarUrl == null) {
      await _profileAvatarStore.savePendingUpload(userId: userId, bytes: bytes);
      return;
    }

    _memberSession = session.copyWithUser(session.user.copyWith(avatarUrl: avatarUrl));
    await _profileAvatarStore.saveSyncedRemoteUrl(userId, avatarUrl);
    _profileAvatarRevision++;
  }

  Future<void> _reconcileProfileAvatarWithServer() async {
    final userId = _memberSession?.user.id;
    if (userId == null || ProfileAvatarStore.normalizeUserId(userId).isEmpty) {
      _profileAvatarPath = null;
      return;
    }

    final remote = _memberSession?.user.avatarUrl?.trim() ?? '';
    if (remote.isEmpty) {
      final hadLocal = await _profileAvatarStore.loadPathForUser(userId);
      if (hadLocal != null) {
        await _profileAvatarStore.clearForUser(userId);
        await _profileAvatarStore.clearSyncedRemoteUrl(userId);
      }
      if (_profileAvatarPath != null) {
        _profileAvatarPath = null;
        _profileAvatarRevision++;
      }
      return;
    }

    final lastSynced = await _profileAvatarStore.loadSyncedRemoteUrl(userId);
    final local = await _profileAvatarStore.loadPathForUser(userId);

    if (lastSynced == remote && local != null) {
      _profileAvatarPath = local;
      return;
    }

    final path = await _profileAvatarStore.downloadFromUrl(userId: userId, url: remote);
    if (path != null) {
      _profileAvatarPath = path;
      _profileAvatarRevision++;
    } else if (local != null) {
      _profileAvatarPath = local;
    } else {
      _profileAvatarPath = null;
      _profileAvatarRevision++;
    }
  }

  /// Envia ao storage primeiro; cache local só após confirmação.
  Future<String?> saveMemberProfileAvatar(List<int> bytes) async {
    final session = _memberSession;
    final userId = session?.user.id;
    if (userId == null || userId.isEmpty) {
      return 'Faça login para atualizar a foto.';
    }
    final token = session!.accessToken.trim();
    if (token.isEmpty) {
      return 'Faça login para sincronizar a foto com o servidor.';
    }

    final avatarUrl = await _uploadAvatarWithRetry(token, bytes);
    if (avatarUrl == null) {
      await _profileAvatarStore.savePendingUpload(userId: userId, bytes: bytes);
      return 'Não foi possível enviar a foto ao servidor. Verifique a conexão e tente de novo.';
    }

    _memberSession = session.copyWithUser(session.user.copyWith(avatarUrl: avatarUrl));
    _profileAvatarPath = await _profileAvatarStore.saveAvatarFile(userId: userId, bytes: bytes);
    await _profileAvatarStore.saveSyncedRemoteUrl(userId, avatarUrl);
    await _profileAvatarStore.clearPendingUpload(userId);
    _profileAvatarRevision++;
    _emit();
    return null;
  }

  /// Remove no storage e, em seguida, no aparelho.
  Future<String?> clearMemberProfileAvatar() async {
    final session = _memberSession;
    final userId = session?.user.id;
    if (userId == null || userId.isEmpty) return null;

    final token = session!.accessToken.trim();
    if (token.isNotEmpty) {
      final ok = await _memberAuthApi.removeAvatar(accessToken: token);
      if (!ok) {
        return 'Não foi possível remover a foto no servidor. Tente de novo.';
      }
      _memberSession = session.copyWithUser(session.user.copyWith(avatarUrl: null));
    }

    await _profileAvatarStore.clearForUser(userId);
    await _profileAvatarStore.clearSyncedRemoteUrl(userId);
    await _profileAvatarStore.clearPendingUpload(userId);
    _profileAvatarPath = null;
    _profileAvatarRevision++;
    _emit();
    return null;
  }

  Future<void> _applyMemberSession(MemberSession session) async {
    _memberSession = session;
    MemberAccessTokenHolder.token = session.accessToken;
    await _memberSessionStore.saveAccessToken(session.accessToken);
    await _reloadProfileAvatar();
    final profile = session.connectProfile;
    if (profile != null && profile.active) {
      _applyConnectMemberProfile(profile);
    }
  }

  void _clearMemberTokenHolder() {
    MemberAccessTokenHolder.token = null;
  }

  Future<void> loadGuestEntryPreferences() async {
    _pendingCompanyCode = await _pendingCompanyCodeStore.loadPendingCode();
    _companyCodeEntryPromptDone = await _pendingCompanyCodeStore.isEntryPromptCompleted();
    _guestPrefsLoaded = true;
  }

  Future<void> savePendingCompanyCode(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return;
    _pendingCompanyCode = trimmed;
    await _pendingCompanyCodeStore.savePendingCode(trimmed);
    notifyListeners();
  }

  Future<void> completeCompanyCodeEntry(CompanyCodeEntryChoice? choice) async {
    await _pendingCompanyCodeStore.markEntryPromptCompleted();
    _companyCodeEntryPromptDone = true;
    if (choice == CompanyCodeEntryChoice.exploreOnly) {
      homeTabIndex = 0;
    }
    notifyListeners();
  }

  /// Limpa cache local da sessão (vínculo, plano, carteira, cartões e extrato).
  Future<void> clearLocalSession({bool devSimulatorFullWipe = false}) async {
    if (devSimulatorFullWipe) {
      try {
        await _profileAvatarStore.clearAllStoredAvatars();
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        const secure = FlutterSecureStorage();
        await secure.deleteAll();
      } catch (e, st) {
        debugPrint('App: falha ao apagar storage do simulador: $e');
        debugPrint('$st');
      }
    }
    _profileAvatarPath = null;
    _wallet.clear();
    _savedCards.clear();
    _billingEntries.clear();
    homeTabIndex = 0;
    _selectedConnectPlanId = null;
    _activeConnectSubscription = null;
    _activeGymSubscription = null;
    _primaryGym = null;
    _companyEnrollment = null;
    await _persistence.clear();
    await logoutMember();
    await _biometricSessionStore.setBiometricUnlockEnabled(false);
    await _biometricSessionStore.clearBoundSession();
    await _pendingCompanyCodeStore.clearPendingCode();
    await _pendingCompanyCodeStore.clearEntryPromptCompleted();
    _pendingCompanyCode = null;
    _companyCodeEntryPromptDone = false;
    notifyListeners();
  }

  AppStateSnapshot _toSnapshot() {
    return AppStateSnapshot(
      homeTabIndex: homeTabIndex,
      selectedConnectPlanId: _selectedConnectPlanId,
      enrollment: _companyEnrollment,
      activeConnect: _activeConnectSubscription,
      activeGymSubscription: _activeGymSubscription,
      primaryGym: _primaryGym,
      wallet: List.of(_wallet),
      savedCards: List.of(_savedCards),
      billingEntries: List.of(_billingEntries),
    );
  }

  void _applySnapshot(AppStateSnapshot snapshot) {
    homeTabIndex = snapshot.homeTabIndex;
    _selectedConnectPlanId = snapshot.selectedConnectPlanId;
    _companyEnrollment = snapshot.enrollment;
    _activeConnectSubscription = snapshot.activeConnect;
    _activeGymSubscription = snapshot.activeGymSubscription;
    _primaryGym = snapshot.primaryGym;
    _wallet
      ..clear()
      ..addAll(snapshot.wallet);
    _savedCards
      ..clear()
      ..addAll(snapshot.savedCards);
    _billingEntries
      ..clear()
      ..addAll(snapshot.billingEntries);
  }

  void _emit() {
    notifyListeners();
    if (!_persistReady) return;
    unawaited(_persistence.save(_toSnapshot()));
  }

  /// Valida código de adesão da empresa via API. Retorna mensagem de erro ou null se OK.
  Future<String?> redeemEnrollmentCode(
    String code, {
    required String cpf,
    String? collaboratorName,
  }) async {
    final result = await ConnectApi().validateEnrollmentCode(code, cpf: cpf);
    if (!result.ok) {
      return result.errorMessage ??
          'Código inválido ou expirado. Verifique com o RH da sua empresa.';
    }
    final apiName = result.collaboratorName?.trim();
    final manualName = collaboratorName?.trim();
    final label = (apiName != null && apiName.isNotEmpty)
        ? apiName
        : (manualName != null && manualName.isNotEmpty ? manualName : null);
    final cpfDigits = paymentDigitsOnly(cpf);
    final enrollmentEmail = result.collaboratorEmail?.trim();
    _companyEnrollment = CompanyEnrollment(
      companyName: result.companyName ?? 'Empresa',
      code: result.code ?? code.trim(),
      collaboratorLabel: label,
      collaboratorCpf: cpfDigits.length == 11 ? cpfDigits : null,
      collaboratorEmail:
          enrollmentEmail != null && enrollmentEmail.contains('@') ? enrollmentEmail : null,
    );
    await _pendingCompanyCodeStore.clearPendingCode();
    _pendingCompanyCode = null;
    _emit();
    return null;
  }

  void clearEnrollment() {
    _companyEnrollment = null;
    _selectedConnectPlanId = null;
    _activeConnectSubscription = null;
    _savedCards.clear();
    _billingEntries.clear();
    _emit();
  }

  void openPlanTab() {
    if (isGuestGuideMode) {
      homeTabIndex = 0;
      _emit();
      return;
    }
    homeTabIndex = 1;
    _emit();
  }

  void openGuideTab() {
    homeTabIndex = 0;
    _emit();
  }

  @Deprecated('Use openPlanTab')
  void openWalletTab() => openPlanTab();

  void selectConnectPlan(String planId) {
    _selectedConnectPlanId = planId;
    _emit();
  }

  /// Troca de plano com cobrança (upgrade) ou apenas confirmação (downgrade). Retorna erro ou `null`.
  Future<String?> tryChangeConnectPlan(String planId) async {
    final plan = connectPlanById(planId);
    if (plan == null) return 'Plano não encontrado.';

    final current = _activeConnectSubscription;
    if (current == null) {
      return 'Você ainda não tem um plano ativo. Escolha um plano e confirme o pagamento para começar.';
    }

    final profileBefore = await _fetchActiveConnectMemberProfile();
    if (profileBefore == null || !profileBefore.active) {
      if (_activeConnectSubscription != null) {
        _activeConnectSubscription = null;
        _emit();
      }
      return 'Não encontramos um plano ativo nesta conta. '
          'Escolha e confirme um plano abaixo ou fale com o RH se o benefício ainda não foi liberado.';
    }

    final holder = profileBefore.holderName.trim().isNotEmpty
        ? profileBefore.holderName.trim()
        : _holderNameForConnectApi(profileBefore);

    final api = await ConnectApi().changeConnectSubscriptionPlan(
      holderName: holder,
      connectPlanId: planId,
    );
    if (!api.ok) {
      return api.errorMessage ?? 'Não foi possível alterar o plano.';
    }

    final outcome = api.paymentOutcome?.trim().toLowerCase();
    if (outcome == 'pending_payment') {
      await _syncSessionFromApi();
      _emit();
      return 'Pagamento do upgrade ainda em processamento no cartão. '
          'O plano só será alterado após a confirmação — acompanhe em faturamento ou tente novamente em instantes.';
    }
    if (outcome == 'failed') {
      return 'Cobrança do upgrade não foi autorizada. Verifique o cartão cadastrado.';
    }

    final profile = api.profile;
    if (profile == null || !profile.active) {
      return 'Não foi possível confirmar a troca de plano.';
    }
    if (profile.connectPlanId != planId) {
      return 'A troca de plano ainda não foi confirmada no gateway de pagamento.';
    }

    final previous = _activeConnectSubscription;
    _selectedConnectPlanId = planId;
    _activeConnectSubscription = ActiveConnectSubscription(
      planId: plan.id,
      planName: plan.name,
      pricePerMonth: plan.pricePerMonth,
      since: DateTime.tryParse(profile.since) ?? previous?.since ?? DateTime.now(),
      cardBrand: previous?.cardBrand ?? 'Cartão',
      cardLastFour: profile.cardLastFour ?? previous?.cardLastFour ?? '0000',
      apiHolderName: _resolvedApiHolderName(
        profileHolderName: profile.holderName,
        previous: previous?.apiHolderName,
        fallbackCardHolder: holder,
      ),
    );

    if (api.kind == 'upgrade' && (api.upgradeChargeNow ?? 0) > 0) {
      _appendBilling(
        description: 'Upgrade Movly — ${plan.name}',
        amount: api.upgradeChargeNow!,
        kind: BillingEntryKind.connectSubscription,
        cardLastFour: profile.cardLastFour ?? previous?.cardLastFour,
      );
    }

    await _syncSessionFromApi();
    _emit();
    return null;
  }

  Future<void> ensureSavedPaymentMethodsLoaded() async {
    if (!isLoggedIn) return;
    final token = _memberSession?.accessToken.trim();
    if (token != null && token.isNotEmpty) {
      await _memberAuthApi.syncConnectProfile(accessToken: token);
    }
    final profile = await ConnectApi().fetchConnectMemberMe();
    if (profile == null) {
      _savedCards.clear();
      _emit();
      return;
    }
    _replaceSavedCardsFromConnectProfile(profile);
    _emit();
  }

  /// Cobrança no Asaas e confirma assinatura. Retorna mensagem de erro ou `null` se ok.
  Future<String?> activateConnectPlan({
    required String planId,
    String? savedPaymentMethodId,
    String? cardNumber,
    String? cardHolderName,
    String? expiryLabel,
    String? cvv,
    String? holderCpf,
    String? holderPhone,
  }) async {
    final plan = connectPlanById(planId);
    if (plan == null) return 'Plano não encontrado.';

    if (savedPaymentMethodId != null) {
      await ensureSavedPaymentMethodsLoaded();
    }

    final savedCard = savedPaymentMethodId != null
        ? _savedCards.where((c) => c.id == savedPaymentMethodId).firstOrNull
        : null;
    if (savedPaymentMethodId != null && savedCard == null) {
      return 'Cartão salvo não encontrado. Atualize a lista ou cadastre o cartão de novo.';
    }

    var brand = savedCard?.brand ?? 'Cartão';
    var lastFour = savedCard?.lastFour ?? '0000';
    String? expiryMonth;
    String? expiryYear;
    String? digits;

    if (savedCard == null) {
      final pan = (cardNumber ?? '').replaceAll(RegExp(r'\D'), '');
      if (pan.length < 13) return 'Número do cartão inválido.';
      digits = pan;
      brand = inferCardBrand(pan);
      lastFour = pan.length >= 4 ? pan.substring(pan.length - 4) : pan;
      final expiryDigits = (expiryLabel ?? '').replaceAll(RegExp(r'\D'), '');
      if (expiryDigits.length != 4) {
        return 'Validade do cartão inválida.';
      }
      expiryMonth = expiryDigits.substring(0, 2);
      expiryYear = expiryDigits.substring(2);
      if ((cvv ?? '').trim().length < 3) return 'CVV inválido.';
    }

    final fallbackHolder = cardHolderName ?? savedCard?.holderName ?? '';
    final holderForApi = _holderNameForConnectCheckout(fallbackCardHolder: fallbackHolder);
    if (holderForApi.trim().isEmpty) {
      return 'Informe o nome do titular no cadastro ou no cartão.';
    }
    final api = await ConnectApi().checkoutConnectSubscription(
      holderName: holderForApi,
      connectPlanId: planId,
      paymentMethodId: savedPaymentMethodId?.trim().isNotEmpty == true
          ? savedPaymentMethodId!.trim()
          : null,
      cardHolderName: savedCard == null ? cardHolderName : null,
      cardNumber: digits,
      expiryMonth: expiryMonth,
      expiryYear: expiryYear,
      cvv: cvv,
      companyName: _companyEnrollment?.companyName,
      holderCpf: holderCpf ?? memberUser?.cpf,
      holderEmail: memberUser?.email,
      holderPhone: holderPhone ?? memberUser?.mobilePhone,
    );

    if (!api.ok) {
      final raw = api.errorMessage ?? 'Não foi possível cadastrar o cartão.';
      if (savedPaymentMethodId != null &&
          raw.toLowerCase().contains('checkout incompletos')) {
        return 'O servidor ainda não aceita assinatura só com cartão salvo. '
            'Reinicie a API com a versão mais recente ou use «Cadastrar outro cartão».';
      }
      return raw;
    }

    final subscriptionId = api.asaasSubscriptionId?.trim();
    if (subscriptionId == null || subscriptionId.isEmpty) {
      return 'Cobrança não confirmada no gateway. Tente novamente.';
    }

    final profile = api.profile;
    if (profile == null || !profile.active) {
      return 'Não foi possível confirmar a assinatura.';
    }

    final confirmedLastFour = profile.cardLastFour ?? api.cardLastFour ?? lastFour;
    if (savedCard != null) {
      brand = savedCard.brand;
      lastFour = confirmedLastFour;
    }
    final since = DateTime.tryParse(profile.since) ?? DateTime.now();
    final holder = fallbackHolder.trim().isNotEmpty ? fallbackHolder.trim() : 'Titular';

    final checkoutHolder = _connectSubscriptionHolderName(fallbackCardHolder: fallbackHolder);
    _selectedConnectPlanId = planId;
    _activeConnectSubscription = ActiveConnectSubscription(
      planId: plan.id,
      planName: plan.name,
      pricePerMonth: plan.pricePerMonth,
      since: since,
      cardBrand: brand,
      cardLastFour: confirmedLastFour,
      apiHolderName: _resolvedApiHolderName(
        profileHolderName: profile.holderName,
        fallbackCardHolder: checkoutHolder,
      ),
    );

    if (savedCard == null) {
      registerPaymentCard(
        brand: brand,
        lastFour: confirmedLastFour,
        holderName: holder,
        expiryLabel: expiryLabel ?? '',
        makeDefault: true,
        persist: false,
      );
    }

    await _syncSessionFromApi();
    final firstPaymentId = api.firstPaymentId?.trim();
    if (firstPaymentId != null && firstPaymentId.isNotEmpty) {
      _upsertConnectBillingRow(
        paymentId: firstPaymentId,
        description: 'Movly — ${plan.name}',
        amount: plan.pricePerMonth,
        status: api.firstPaymentStatus,
        cardLastFour: confirmedLastFour,
      );
    }
    _emit();
    return null;
  }

  void registerPaymentCard({
    required String brand,
    required String lastFour,
    required String holderName,
    required String expiryLabel,
    bool makeDefault = false,
    bool persist = true,
  }) {
    final now = DateTime.now();
    if (makeDefault) {
      for (var i = 0; i < _savedCards.length; i++) {
        final c = _savedCards[i];
        if (c.isDefault) {
          _savedCards[i] = SavedPaymentCard(
            id: c.id,
            brand: c.brand,
            lastFour: c.lastFour,
            holderName: c.holderName,
            expiryLabel: c.expiryLabel,
            addedAt: c.addedAt,
          );
        }
      }
    }

    final existing = _savedCards.indexWhere((c) => c.lastFour == lastFour && c.brand == brand);
    if (existing >= 0) {
      final c = _savedCards[existing];
      _savedCards[existing] = SavedPaymentCard(
        id: c.id,
        brand: c.brand,
        lastFour: c.lastFour,
        holderName: holderName,
        expiryLabel: expiryLabel,
        addedAt: c.addedAt,
        isDefault: makeDefault || c.isDefault,
      );
    } else {
      _savedCards.insert(
        0,
        SavedPaymentCard(
          id: 'card-${now.millisecondsSinceEpoch}',
          brand: brand,
          lastFour: lastFour,
          holderName: holderName,
          expiryLabel: expiryLabel,
          addedAt: now,
          isDefault: makeDefault || _savedCards.isEmpty,
        ),
      );
    }
    if (persist) {
      _emit();
    }
  }

  void setDefaultPaymentCard(String cardId) {
    _savedCards.replaceRange(
      0,
      _savedCards.length,
      _savedCards.map(
        (c) => SavedPaymentCard(
          id: c.id,
          brand: c.brand,
          lastFour: c.lastFour,
          holderName: c.holderName,
          expiryLabel: c.expiryLabel,
          addedAt: c.addedAt,
          isDefault: c.id == cardId,
          usedForSubscription: c.usedForSubscription,
          hasAsaasToken: c.hasAsaasToken,
        ),
      ),
    );
    _emit();
  }

  void removePaymentCard(String cardId) {
    if (_activeConnectSubscription != null) {
      final sub = _activeConnectSubscription!;
      final card = _savedCards.where((c) => c.id == cardId).firstOrNull;
      if (card != null && card.lastFour == sub.cardLastFour) {
        return;
      }
    }
    _savedCards.removeWhere((c) => c.id == cardId);
    if (_savedCards.isNotEmpty && !_savedCards.any((c) => c.isDefault)) {
      final first = _savedCards.first;
      _savedCards[0] = SavedPaymentCard(
        id: first.id,
        brand: first.brand,
        lastFour: first.lastFour,
        holderName: first.holderName,
        expiryLabel: first.expiryLabel,
        addedAt: first.addedAt,
        isDefault: true,
      );
    }
    _emit();
  }

  Future<String?> tryAddPaymentCard({
    required String cardNumber,
    required String cardHolderName,
    required String expiryLabel,
    required String cvv,
    required String brand,
    required bool useForSubscription,
    String? holderCpf,
    String? holderPhone,
  }) async {
    final expiryDigits = expiryLabel.replaceAll(RegExp(r'\D'), '');
    if (expiryDigits.length != 4) {
      return 'Validade do cartão inválida.';
    }
    final expiryMonth = expiryDigits.substring(0, 2);
    final expiryYear = expiryDigits.substring(2);
    final digits = cardNumber.replaceAll(RegExp(r'\D'), '');
    final lastFour = digits.length >= 4 ? digits.substring(digits.length - 4) : digits;

    if (!isLoggedIn) {
      return 'Faça login para salvar cartões na sua conta Movly.';
    }
    final holder = _holderNameForConnectCheckout(fallbackCardHolder: cardHolderName);
    final api = await ConnectApi().addConnectPaymentMethod(
      holderName: holder,
      cardHolderName: cardHolderName,
      cardNumber: digits,
      expiryMonth: expiryMonth,
      expiryYear: expiryYear,
      cvv: cvv,
      useForSubscription: useForSubscription && _activeConnectSubscription != null,
      brand: brand,
      holderCpf: holderCpf ?? memberUser?.cpf,
      holderEmail: memberUser?.email,
      holderPhone: holderPhone ?? memberUser?.mobilePhone,
    );
    if (!api.ok) {
      return api.errorMessage ?? 'Não foi possível salvar o cartão.';
    }
    if (api.profile != null) {
      _replaceSavedCardsFromConnectProfile(api.profile!);
      if (useForSubscription && _activeConnectSubscription != null) {
        final sub = _activeConnectSubscription!;
        _activeConnectSubscription = ActiveConnectSubscription(
          planId: sub.planId,
          planName: sub.planName,
          pricePerMonth: sub.pricePerMonth,
          since: sub.since,
          cardBrand: brand,
          cardLastFour: api.profile!.cardLastFour ?? lastFour,
          apiHolderName: sub.apiHolderName,
        );
      }
    }
    _emit();
    return null;
  }

  bool _isPersistedLocalPaymentCardId(String id) {
    final trimmed = id.trim();
    return trimmed.startsWith('card-');
  }

  /// Resolve o `paymentMethodId` da API quando o app ainda guarda id local (`card-*`).
  String? _resolveConnectPaymentMethodId(
    SavedPaymentCard card,
    ConnectMemberProfile profile,
  ) {
    final id = card.id.trim();
    if (id.startsWith('pm-')) return id;

    final methods = profile.savedPaymentMethods;
    final byId = methods.where((m) => m.id.isNotEmpty && m.id == id).firstOrNull;
    if (byId != null) return byId.id;

    final byFingerprint = methods
        .where(
          (m) =>
              m.id.isNotEmpty &&
              m.lastFour == card.lastFour &&
              m.brand.toLowerCase() == card.brand.toLowerCase(),
        )
        .firstOrNull;
    if (byFingerprint != null) return byFingerprint.id;

    if (_isPersistedLocalPaymentCardId(id)) return null;
    return id.isNotEmpty ? id : null;
  }

  Future<String?> trySetDefaultPaymentCard(
    String cardId, {
    bool applyToSubscription = false,
    String? cardNumber,
    String? cvv,
  }) async {
    final card = _savedCards.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return 'Cartão não encontrado na carteira.';
    if (!applyToSubscription && card.isDefault) return null;

    final profile = await _fetchActiveConnectMemberProfile();
    if (profile != null && profile.active) {
      final paymentMethodId = _resolveConnectPaymentMethodId(card, profile);
      if (paymentMethodId == null) {
        if (applyToSubscription) {
          return 'Sincronize os cartões salvos e tente de novo.';
        }
        setDefaultPaymentCard(cardId);
        return null;
      }

      final billingLastFour = profile.cardLastFour ?? _activeConnectSubscription?.cardLastFour;
      final canReuseGatewayToken = card.usedForSubscription || card.hasAsaasToken;
      final needsGateway = applyToSubscription &&
          _activeConnectSubscription != null &&
          billingLastFour != null &&
          billingLastFour != card.lastFour &&
          !canReuseGatewayToken;
      if (needsGateway && (cardNumber == null || cvv == null)) {
        return 'NEEDS_CARD_CONFIRM';
      }

      final expiryDigits = card.expiryLabel.replaceAll(RegExp(r'\D'), '');
      final expiryMonth = expiryDigits.length >= 2 ? expiryDigits.substring(0, 2) : '';
      final expiryYear = expiryDigits.length >= 4 ? expiryDigits.substring(2) : '';

      final holder = _holderNameForConnectApi(profile);
      final api = await ConnectApi().setDefaultConnectPaymentMethod(
        holderName: holder,
        paymentMethodId: paymentMethodId,
        applyToSubscription: applyToSubscription,
        holderCpf: memberUser?.cpf,
        holderEmail: memberUser?.email,
        holderPhone: memberUser?.mobilePhone,
        cardNumber: needsGateway ? cardNumber?.replaceAll(RegExp(r'\D'), '') : null,
        cardCvv: needsGateway ? cvv : null,
        cardHolderName: card.holderName,
        expiryMonth: needsGateway ? expiryMonth : null,
        expiryYear: needsGateway ? expiryYear : null,
        brand: card.brand,
      );
      if (!api.ok) {
        return applyToSubscription
            ? (api.errorMessage ?? 'Não foi possível usar este cartão na mensalidade.')
            : (api.errorMessage ?? 'Não foi possível definir o cartão principal.');
      }
      if (api.profile != null) {
        _applySavedPaymentMethodsFromProfile(api.profile!);
        _syncActiveSubscriptionCardFromProfile(api.profile!, preferredCard: card);
      }
      _emit();
      return null;
    }

    setDefaultPaymentCard(cardId);
    return null;
  }

  void _syncActiveSubscriptionCardFromProfile(
    ConnectMemberProfile profile, {
    SavedPaymentCard? preferredCard,
  }) {
    if (_activeConnectSubscription == null) return;
    final sub = _activeConnectSubscription!;
    final lastFour = profile.cardLastFour ?? sub.cardLastFour;
    final brand = preferredCard != null && preferredCard.lastFour == lastFour
        ? preferredCard.brand
        : sub.cardBrand;
    _activeConnectSubscription = ActiveConnectSubscription(
      planId: sub.planId,
      planName: sub.planName,
      pricePerMonth: sub.pricePerMonth,
      since: sub.since,
      cardBrand: brand,
      cardLastFour: lastFour,
      apiHolderName: sub.apiHolderName,
    );
  }

  Future<String?> tryRemovePaymentCard(String cardId) async {
    final card = _savedCards.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return 'Cartão não encontrado na carteira.';

    if (_activeConnectSubscription != null) {
      final sub = _activeConnectSubscription!;
      if (card.lastFour == sub.cardLastFour) {
        return 'Não é possível remover o cartão usado na assinatura ativa.';
      }
    }

    final profile = await _fetchActiveConnectMemberProfile();
    if (profile != null && profile.active) {
      final billingLastFour = profile.cardLastFour ?? _activeConnectSubscription?.cardLastFour;
      if (billingLastFour != null && card.lastFour == billingLastFour.trim()) {
        return 'Não é possível remover o cartão usado na assinatura ativa.';
      }

      final paymentMethodId = _resolveConnectPaymentMethodId(card, profile);
      if (paymentMethodId == null) {
        removePaymentCard(cardId);
        return null;
      }

      final holder = _holderNameForConnectApi(profile);
      final api = await ConnectApi().removeConnectPaymentMethod(
        holderName: holder,
        paymentMethodId: paymentMethodId,
      );
      if (!api.ok) {
        final message = api.errorMessage ?? 'Não foi possível remover o cartão.';
        if (message.contains('Cartão não encontrado')) {
          return 'Não encontramos este cartão no servidor. Atualize a lista e tente novamente.';
        }
        return message;
      }
      if (api.profile != null) {
        _applySavedPaymentMethodsFromProfile(api.profile!);
      } else {
        removePaymentCard(cardId);
        return null;
      }
      _emit();
      return null;
    }

    removePaymentCard(cardId);
    return null;
  }

  void _replaceSavedCardsFromConnectProfile(ConnectMemberProfile profile) {
    final remote = profile.savedPaymentMethods;
    _savedCards
      ..clear()
      ..addAll(
        remote.map((m) {
          final yearShort = m.expiryYear.length >= 4
              ? m.expiryYear.substring(m.expiryYear.length - 2)
              : m.expiryYear;
          return SavedPaymentCard(
            id: m.id.isNotEmpty ? m.id : 'card-${m.lastFour}',
            brand: m.brand,
            lastFour: m.lastFour,
            holderName: m.holderName,
            expiryLabel: '${m.expiryMonth.padLeft(2, '0')}/$yearShort',
            addedAt: DateTime.tryParse(m.addedAt) ?? DateTime.now(),
            isDefault: m.isDefault,
            usedForSubscription: m.usedForSubscription,
            hasAsaasToken: m.hasAsaasToken,
          );
        }),
      );
  }

  void _applySavedPaymentMethodsFromProfile(ConnectMemberProfile profile) {
    final remote = profile.savedPaymentMethods;
    if (remote.isEmpty) return;

    _savedCards
      ..clear()
      ..addAll(
        remote.map((m) {
          final yearShort = m.expiryYear.length >= 4
              ? m.expiryYear.substring(m.expiryYear.length - 2)
              : m.expiryYear;
          return SavedPaymentCard(
            id: m.id.isNotEmpty ? m.id : 'card-${m.lastFour}',
            brand: m.brand,
            lastFour: m.lastFour,
            holderName: m.holderName,
            expiryLabel: '${m.expiryMonth.padLeft(2, '0')}/$yearShort',
            addedAt: DateTime.tryParse(m.addedAt) ?? DateTime.now(),
            isDefault: m.isDefault,
            usedForSubscription: m.usedForSubscription,
            hasAsaasToken: m.hasAsaasToken,
          );
        }),
      );
  }

  void _appendBilling({
    required String description,
    required double amount,
    required BillingEntryKind kind,
    String? cardLastFour,
  }) {
    final now = DateTime.now();
    _billingEntries.insert(
      0,
      BillingEntry(
        id: 'bill-${now.millisecondsSinceEpoch}',
        occurredAt: now,
        description: description,
        amount: amount,
        kind: kind,
        status: BillingEntryStatus.paid,
        cardLastFour: cardLastFour,
      ),
    );
  }

  /// Assina plano na unidade via API. Retorna mensagem de erro ou `null` se OK.
  Future<String?> tryAddGymSubscription({
    required Gym gym,
    required SubscriptionPlan plan,
  }) async {
    if (_activeConnectSubscription != null) {
      await _syncSessionFromApi();
    }
    final localBlock = unitGymSubscriptionBlockReason(gymId: gym.id);
    if (localBlock != null) return localBlock;

    final connectProfile = await _fetchActiveConnectMemberProfile();
    if (connectProfile == null || !connectProfile.active) {
      return 'Ative um plano Movly em Minha conta antes de assinar nesta unidade.';
    }

    final holder = _holderNameForConnectApi(connectProfile);
    final connectPlanId = plan.connectPlanId?.trim();
    if (connectPlanId == null || connectPlanId.isEmpty) {
      return 'Plano da unidade inválido.';
    }

    final result = await ConnectApi().subscribeUnitGym(
      holderName: holder,
      unitId: gym.id,
      planId: plan.id,
      connectPlanId: connectPlanId,
      planName: plan.name,
      pricePerMonth: plan.pricePerMonth,
    );
    if (!result.ok) {
      return result.errorMessage ?? 'Não foi possível assinar na unidade.';
    }
    if (result.profile != null) {
      _applyConnectMemberProfile(result.profile!);
    }

    final now = DateTime.now();
    final since = result.profile?.unitSubscription?.since;
    final purchasedAt = since != null ? (DateTime.tryParse(since) ?? now) : now;
    _wallet.removeWhere(
      (w) => w.type == PurchaseType.subscription && w.gym.id == gym.id,
    );
    _wallet.insert(
      0,
      WalletItem(
        id: 'sub-${now.millisecondsSinceEpoch}',
        gym: gym,
        type: PurchaseType.subscription,
        title: 'Assinatura ${plan.name}',
        purchasedAt: purchasedAt,
        planName: plan.name,
        validUntil: DateTime(purchasedAt.year, purchasedAt.month + 1, purchasedAt.day),
      ),
    );
    _appendBilling(
      description: 'Assinatura ${plan.name} · ${gym.name}',
      amount: plan.pricePerMonth,
      kind: BillingEntryKind.gymSubscription,
    );
    _emit();
    return null;
  }

  /// Motivo pelo qual não dá para trocar/definir principal (null = pode confirmar).
  String? primaryGymChangeBlockReason({required String gymId}) {
    if (_activeConnectSubscription == null) {
      return 'Ative um plano app em Minha conta antes de escolher sua academia principal.';
    }

    final current = _primaryGym;
    if (current != null && current.gymId == gymId) {
      return 'Esta unidade já é sua academia principal.';
    }

    if (current != null && !current.canChangeToAnotherGym) {
      return '${current.switchProgressLabel} '
          'A troca e a assinatura em outra unidade ficam bloqueadas até concluir a meta na ${current.gymName}.';
    }

    return null;
  }

  /// Bloqueia assinatura de plano na unidade quando a academia principal é outra (null = pode assinar).
  String? unitGymSubscriptionBlockReason({required String gymId}) {
    if (_activeConnectSubscription == null) {
      return 'Ative um plano Movly em Minha conta antes de assinar nesta unidade.';
    }

    final current = _primaryGym;
    if (current == null || current.gymId == gymId) return null;

    if (!current.canChangeToAnotherGym) {
      return '${current.switchProgressLabel} '
          'Você só pode assinar plano na academia principal (${current.gymName}) até liberar a troca.';
    }

    return 'Sua academia principal é ${current.gymName}. '
        'Defina esta unidade como principal no app antes de assinar o plano aqui.';
  }

  /// Define a academia principal via API. Retorna mensagem de erro ou null se OK.
  Future<String?> trySetPrimaryGym({required String gymId, required String gymName}) async {
    final block = primaryGymChangeBlockReason(gymId: gymId);
    if (block != null) return block;

    final connectProfile = await _fetchActiveConnectMemberProfile();
    final holder = connectProfile != null
        ? _holderNameForConnectApi(connectProfile)
        : _connectSubscriptionHolderName();
    final result = await ConnectApi().setConnectPrimaryGym(
      holderName: holder,
      unitId: gymId,
    );
    if (!result.ok) {
      return result.errorMessage ?? 'Não foi possível definir a academia principal.';
    }
    if (result.profile != null) {
      _applyConnectMemberProfile(result.profile!);
    } else {
      _primaryGym = PrimaryGymChoice(
        gymId: gymId,
        gymName: gymName,
        chosenAt: DateTime.now(),
      );
    }
    _emit();
    return null;
  }

  void _applyConnectMemberProfile(ConnectMemberProfile profile) {
    if (!profile.active) return;
    _confirmedCheckInToday = profile.confirmedCheckInToday;
    _pendingCheckInToday = profile.pendingCheckInToday;
    if (profile.primaryUnitId != null && profile.primaryUnitName != null) {
      _primaryGym = PrimaryGymChoice(
        gymId: profile.primaryUnitId!,
        gymName: profile.primaryUnitName!,
        chosenAt: profile.primaryChosenAt != null
            ? DateTime.tryParse(profile.primaryChosenAt!) ?? DateTime.now()
            : DateTime.now(),
        firstCheckInAt: profile.primaryFirstCheckInAt != null
            ? DateTime.tryParse(profile.primaryFirstCheckInAt!)
            : null,
        checkInsSinceFirst: profile.primaryCheckInsSinceFirst,
        minCheckInsToChange: profile.minCheckInsToChange,
      );
    }

    final unitSub = profile.unitSubscription;
    if (unitSub != null && unitSub.unitId.isNotEmpty) {
      _activeGymSubscription = ActiveGymSubscription(
        gymId: unitSub.unitId,
        gymName: unitSub.unitName,
        planId: unitSub.planId,
        planName: unitSub.planName,
        pricePerMonth: unitSub.pricePerMonth,
        since: DateTime.tryParse(unitSub.since) ?? DateTime.now(),
      );
    }
  }

  Future<void> _syncSessionFromApi() async {
    if (_memberSession != null) {
      await _syncMemberProfileFromApi();
      final token = _memberSession!.accessToken.trim();
      if (token.isNotEmpty) {
        await _memberAuthApi.syncConnectProfile(accessToken: token);
      }
    }
    await _syncCheckInHistoryFromApi();
    final profile = await _fetchActiveConnectMemberProfile();
    final holder = _holderNameForConnectApi(profile);
    if (holder.trim().isEmpty) return;

    if (profile != null && profile.active) {
      final plan = connectPlanById(profile.connectPlanId);
      final previous = _activeConnectSubscription;
      _activeConnectSubscription = ActiveConnectSubscription(
        planId: profile.connectPlanId,
        planName: plan?.name ?? profile.connectPlanId,
        pricePerMonth: plan?.pricePerMonth ?? previous?.pricePerMonth ?? 0,
        since: DateTime.tryParse(profile.since) ?? previous?.since ?? DateTime.now(),
        cardBrand: previous?.cardBrand ?? 'Cartão',
        cardLastFour: profile.cardLastFour ?? previous?.cardLastFour ?? '0000',
        apiHolderName: _resolvedApiHolderName(
          profileHolderName: profile.holderName,
          previous: previous?.apiHolderName,
        ),
      );
      _selectedConnectPlanId = profile.connectPlanId;
      _applyConnectMemberProfile(profile);
      _applySavedPaymentMethodsFromProfile(profile);
    } else if (isLoggedIn) {
      _activeConnectSubscription = null;
      _confirmedCheckInToday = false;
      _pendingCheckInToday = false;
      final walletProfile = await ConnectApi().fetchConnectMemberMe();
      if (walletProfile != null) {
        _replaceSavedCardsFromConnectProfile(walletProfile);
      } else {
        _savedCards.clear();
      }
    }

    await _syncConnectBillingFromApi(profile: profile);
    await _syncWalletFromApi(holder);
  }

  /// Atualiza apenas o extrato da assinatura (Asaas) — útil ao abrir Minha conta.
  Future<void> refreshConnectBillingStatement() async {
    final inFlight = _sessionSyncFuture;
    if (inFlight != null) {
      await inFlight;
      return;
    }
    final syncedAt = _sessionSyncCompletedAt;
    if (syncedAt != null &&
        DateTime.now().difference(syncedAt) < const Duration(seconds: 20)) {
      return;
    }
    await _syncConnectBillingFromApi();
    await _syncCheckInHistoryFromApi();
    _emit();
  }

  Future<void> _syncCheckInHistoryFromApi() async {
    if (!isLoggedIn) {
      _checkInHistory.clear();
      return;
    }
    final items = await ConnectApi().fetchConnectMemberCheckInsMe();
    _checkInHistory
      ..clear()
      ..addAll(items);
  }

  /// Extrato da assinatura a partir do Asaas (remove lançamentos locais fictícios).
  Future<void> _syncConnectBillingFromApi({ConnectMemberProfile? profile}) async {
    profile ??= await _fetchActiveConnectMemberProfile();
    if (profile == null || !profile.active) return;

    final subscriptionId = profile.asaasSubscriptionId?.trim();
    if (subscriptionId == null || subscriptionId.isEmpty) return;

    final holder = _holderNameForConnectApi(profile);
    if (holder.trim().isEmpty) return;

    final rows = isLoggedIn
        ? await ConnectApi().fetchConnectBillingStatementMe()
        : await ConnectApi().fetchConnectBillingStatement(holder);
    _billingEntries.removeWhere((e) => e.kind == BillingEntryKind.connectSubscription);

    final sub = _activeConnectSubscription;
    final fallbackLastFour = profile.cardLastFour ?? sub?.cardLastFour;

    for (final row in rows) {
      if (row.id.isEmpty) continue;
      _billingEntries.add(
        BillingEntry(
          id: 'bill-asaas-${row.id}',
          occurredAt: DateTime.tryParse(row.occurredAt) ?? DateTime.now(),
          description: row.description,
          amount: row.amount,
          kind: BillingEntryKind.connectSubscription,
          status: _billingStatusFromApiRow(row.status),
          cardLastFour: row.cardLastFour ?? fallbackLastFour,
        ),
      );
    }

    _billingEntries.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  }

  Future<ConnectMemberProfile?> _fetchActiveConnectMemberProfile() async {
    if (isLoggedIn) {
      var profile = await ConnectApi().fetchConnectMemberMe();
      if (profile == null || !profile.active) {
        final token = _memberSession?.accessToken.trim();
        if (token != null && token.isNotEmpty) {
          await _memberAuthApi.syncConnectProfile(accessToken: token);
          profile = await ConnectApi().fetchConnectMemberMe();
        }
      }
      if (profile != null && profile.active) {
        return profile;
      }
      // Com conta logada, não usar busca só por nome (evita plano “fantasma” no check-in).
      return null;
    }
    for (final holder in _connectMemberHolderCandidates()) {
      final profile = await ConnectApi().fetchConnectMember(holder);
      if (profile != null && profile.active) {
        return profile;
      }
    }
    return null;
  }

  List<String> _connectMemberHolderCandidates() {
    final seen = <String>{};
    final out = <String>[];

    void add(String? raw) {
      final trimmed = raw?.trim() ?? '';
      if (trimmed.isEmpty || trimmed == 'Associado') return;
      final key = trimmed.toLowerCase();
      if (seen.add(key)) out.add(trimmed);
    }

    add(memberUser?.name);
    add(_sessionHolderName());
    add(_defaultHolderName());
    if (_activeConnectSubscription != null) {
      add(_activeConnectSubscription!.apiHolderName);
      add(_connectSubscriptionHolderName());
      for (final card in _savedCards) {
        add(card.holderName);
      }
    }
    return out;
  }

  String? _resolvedApiHolderName({
    String? profileHolderName,
    String? previous,
    String? fallbackCardHolder,
  }) {
    final fromProfile = profileHolderName?.trim();
    if (fromProfile != null && fromProfile.isNotEmpty) {
      return fromProfile;
    }
    final fromPrevious = previous?.trim();
    if (fromPrevious != null && fromPrevious.isNotEmpty) {
      return fromPrevious;
    }
    final fromCheckout = _connectSubscriptionHolderName(fallbackCardHolder: fallbackCardHolder);
    if (fromCheckout != 'Associado') {
      return fromCheckout;
    }
    return null;
  }

  String _holderNameForConnectApi(ConnectMemberProfile? profile) {
    final fromProfile = profile?.holderName.trim();
    if (fromProfile != null && fromProfile.isNotEmpty) {
      return fromProfile;
    }
    final candidates = _connectMemberHolderCandidates();
    if (candidates.isNotEmpty) return candidates.first;
    return _sessionHolderName();
  }

  void _upsertConnectBillingRow({
    required String paymentId,
    required String description,
    required double amount,
    required String? status,
    required String? cardLastFour,
  }) {
    final id = 'bill-asaas-$paymentId';
    _billingEntries.removeWhere((e) => e.id == id);
    _billingEntries.insert(
      0,
      BillingEntry(
        id: id,
        occurredAt: DateTime.now(),
        description: description,
        amount: amount,
        kind: BillingEntryKind.connectSubscription,
        status: _billingStatusFromApiRow(status ?? 'pending'),
        cardLastFour: cardLastFour,
      ),
    );
  }

  BillingEntryStatus _billingStatusFromApiRow(String status) {
    switch (ConnectBillingStatementRow.normalizedStatus(status)) {
      case 'paid':
        return BillingEntryStatus.paid;
      case 'failed':
        return BillingEntryStatus.failed;
      default:
        return BillingEntryStatus.pending;
    }
  }

  Future<void> _syncWalletFromApi(String holderName) async {
    final associates = _associates;
    if (associates == null) return;

    final passes = await ConnectApi().fetchActiveDailyPasses(holderName);
    final subscriptions = _wallet.where((w) => w.type == PurchaseType.subscription).toList();
    final dailyItems = <WalletItem>[];

    for (final pass in passes) {
      final gym = associates.gymById(pass.unitId);
      if (gym == null) continue;
      final validUntil = DateTime.tryParse(pass.validUntil);
      final occurrence = pass.occurrenceDate;
      final purchasedAt = occurrence != null
          ? DateTime.tryParse(occurrence) ?? DateTime.now()
          : DateTime.now();
      dailyItems.add(
        WalletItem(
          id: 'daily-api-${pass.code}',
          gym: gym,
          type: PurchaseType.dailyPass,
          title: 'Diária',
          purchasedAt: purchasedAt,
          validUntil: validUntil,
          checkInCode: pass.code,
          pricePaid: pass.pricePaid,
          validWindowStart: pass.validWindowStart,
          validWindowEnd: pass.validWindowEnd,
          allowedModalities: pass.allowedModalities,
        ),
      );
    }

    _wallet
      ..clear()
      ..addAll(dailyItems)
      ..addAll(subscriptions);
  }

  Future<void> refreshConnectProfile() async {
    final startedSync = _sessionSyncFuture == null;
    await _coalescedSyncSessionFromApi();
    if (startedSync) {
      _emit();
    }
  }

  /// Atualiza só flags de check-in do dia (polling na recepção).
  Future<void> refreshCheckInPartnerStatus() async {
    ConnectMemberProfile? profile;
    if (isLoggedIn) {
      profile = await ConnectApi().fetchConnectMemberMe();
    } else {
      final holder = _connectCheckInHolderName();
      if (holder.trim().isNotEmpty) {
        profile = await ConnectApi().fetchConnectMember(holder);
      }
    }
    if (profile == null) return;
    _confirmedCheckInToday = profile.confirmedCheckInToday;
    _pendingCheckInToday = profile.pendingCheckInToday;
    if (profile.active) {
      _applyConnectMemberProfile(profile);
    }
    _emit();
  }

  /// Registra check-in na academia principal (conta local; API é fonte de verdade).
  void recordPrimaryGymCheckIn(String gymId) {
    final current = _primaryGym;
    if (current == null || current.gymId != gymId) return;

    final now = DateTime.now();
    if (!current.hasStartedCheckIns) {
      _primaryGym = current.copyWith(firstCheckInAt: now, checkInsSinceFirst: 1);
    } else {
      _primaryGym = current.copyWith(checkInsSinceFirst: current.checkInsSinceFirst + 1);
    }
    _emit();
  }

  String _sessionHolderName() {
    final memberName = memberUser?.name.trim();
    if (memberName != null && memberName.isNotEmpty) {
      return memberName;
    }
    final enrollment = _companyEnrollment;
    if (enrollment?.collaboratorLabel != null &&
        enrollment!.collaboratorLabel!.trim().isNotEmpty) {
      return enrollment.collaboratorLabel!.trim();
    }
    return _defaultHolderName();
  }

  /// Titular no POST checkout — prioriza conta logada e cadastro na API.
  String _holderNameForConnectCheckout({String? fallbackCardHolder}) {
    final memberName = memberUser?.name.trim();
    if (memberName != null && memberName.isNotEmpty) {
      return memberName;
    }
    final fromApi = _activeConnectSubscription?.apiHolderName?.trim();
    if (fromApi != null && fromApi.isNotEmpty && fromApi != 'Associado') {
      return fromApi;
    }
    return _connectSubscriptionHolderName(fallbackCardHolder: fallbackCardHolder);
  }

  /// Titular usado em cobrança/assinatura (prioriza nome do colaborador corporativo).
  String _connectSubscriptionHolderName({String? fallbackCardHolder}) {
    final enrollment = _companyEnrollment;
    final collaborator = enrollment?.collaboratorLabel?.trim();
    if (collaborator != null && collaborator.isNotEmpty) {
      return collaborator;
    }
    final card = fallbackCardHolder?.trim();
    if (card != null && card.isNotEmpty) {
      return card;
    }
    final fromSession = _sessionHolderName();
    if (fromSession != 'Associado') {
      return fromSession;
    }
    return _dailyPassHolderName();
  }

  String _defaultHolderName() {
    for (final card in _savedCards) {
      if (card.isDefault && card.holderName.trim().isNotEmpty) {
        return card.holderName.trim();
      }
    }
    if (_savedCards.isNotEmpty && _savedCards.first.holderName.trim().isNotEmpty) {
      return _savedCards.first.holderName.trim();
    }
    return 'Associado';
  }

  /// Nome do titular usado no check-in — alinha com o cadastro resolvido em /connect/member/me.
  String _connectCheckInHolderName() {
    final fromApi = _activeConnectSubscription?.apiHolderName?.trim();
    if (fromApi != null && fromApi.isNotEmpty && fromApi != 'Associado') {
      return fromApi;
    }
    final session = _sessionHolderName();
    if (session != 'Associado') return session;
    final fromEnrollment = _connectSubscriptionHolderName();
    if (fromEnrollment != 'Associado') return fromEnrollment;
    return _defaultHolderName();
  }

  static String connectCheckInCodeForUnit(String unitId) {
    final token = unitId.toUpperCase().replaceAll('-', '_');
    return 'CHK-$token-${DateTime.now().day}';
  }

  /// Check-in automático via GPS (raio configurável na API) + validação no servidor.
  Future<String?> performGeoCheckIn({
    required Gym gym,
    String? checkInCode,
    String? holderName,
  }) async {
    if (_activeConnectSubscription != null && !isLoggedIn) {
      return 'Entre na sua conta Movly para check-in com o plano mensal. Sem login o app não vincula sua assinatura.';
    }

    if (isLoggedIn) {
      await _coalescedSyncSessionFromApi();
    }

    final code = checkInCode ?? connectCheckInCodeForUnit(gym.id);
    final sessionName = memberUser?.name.trim();
    final name = holderName?.trim().isNotEmpty == true
        ? holderName!.trim()
        : (sessionName != null && sessionName.isNotEmpty
            ? sessionName
            : _connectCheckInHolderName());

    try {
      final validationRadiusKm = CheckInLocationService.checkInValidationRadiusKm;
      final position = await CheckInLocationService().resolvePositionForCheckIn(
        gymLatitude: gym.latitude,
        gymLongitude: gym.longitude,
      );

      if (validationRadiusKm > 0 &&
          gym.latitude != null &&
          gym.longitude != null &&
          CheckInLocationService.distanceKm(
            position.latitude,
            position.longitude,
            gym.latitude!,
            gym.longitude!,
          ) > validationRadiusKm) {
        final km = CheckInLocationService.distanceKm(
          position.latitude,
          position.longitude,
          gym.latitude!,
          gym.longitude!,
        );
        return 'Você está ${km.toStringAsFixed(1).replaceAll('.', ',')} km de ${gym.name}. '
            'O check-in só funciona dentro de ${validationRadiusKm.toStringAsFixed(1).replaceAll('.', ',')} km da unidade principal.';
      }

      final result = await ConnectApi().requestGeoCheckIn(
        unitId: gym.id,
        code: code,
        holderName: name,
        latitude: position.latitude,
        longitude: position.longitude,
      );

      if (!result.ok) return ConnectApi.userFacingMessage(result.message);

      await _syncSessionFromApi();
      _emit();
      return null;
    } on CheckInLocationException catch (e) {
      return e.message;
    } catch (_) {
      return 'Não foi possível completar o check-in.';
    }
  }

  Future<bool> addDailyPass({
    required Gym gym,
    required DailyPassOffer offer,
    required String paymentLabel,
    String? cardLastFour,
  }) async {
    final now = DateTime.now();
    final occurrenceDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final existing = activeDailyPassForGym(gym.id);
    if (existing != null) {
      _wallet.remove(existing);
      _wallet.insert(0, existing);
      _appendBilling(
        description: 'Diária · ${gym.name} · $paymentLabel',
        amount: offer.price,
        kind: BillingEntryKind.dailyPass,
        cardLastFour: cardLastFour,
      );
      _emit();
      return true;
    }

    final code = 'PASS-${now.millisecondsSinceEpoch.toRadixString(36).toUpperCase()}-${gym.id.toUpperCase()}';
    final validUntil = DateTime(now.year, now.month, now.day, 23, 59);
    final holderName = _dailyPassHolderName();
    final issued = await ConnectApi().issueDailyPassCode(
      code: code,
      unitId: gym.id,
      holderName: holderName,
      validUntil: validUntil,
      offerId: offer.id,
      occurrenceDate: occurrenceDate,
      companyName: _companyEnrollment?.companyName,
    );
    if (!issued) return false;
    _wallet.insert(
      0,
      WalletItem(
        id: 'daily-${now.millisecondsSinceEpoch}',
        gym: gym,
        type: PurchaseType.dailyPass,
        title: offer.label,
        purchasedAt: now,
        validUntil: validUntil,
        checkInCode: code,
        pricePaid: offer.price,
        offerId: offer.id,
        validWindowStart: offer.startTime,
        validWindowEnd: offer.endTime,
        allowedModalities: offer.modalities,
      ),
    );
    _appendBilling(
      description: 'Diária · ${gym.name} · $paymentLabel',
      amount: offer.price,
      kind: BillingEntryKind.dailyPass,
      cardLastFour: cardLastFour,
    );
    _emit();
    return true;
  }

  String _dailyPassHolderName() {
    final enrollment = _companyEnrollment;
    if (enrollment?.collaboratorLabel != null &&
        enrollment!.collaboratorLabel!.trim().isNotEmpty) {
      return enrollment.collaboratorLabel!.trim();
    }
    return 'Colaborador';
  }
}
