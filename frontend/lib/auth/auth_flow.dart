import 'package:material_ui/material_ui.dart';

import '../screens/catalog_screen.dart';
import '../screens/admin_categories_screen.dart';
import '../screens/item_detail_screen.dart';
import '../screens/login_screen.dart';
import '../screens/my_items_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/rental_requests_screen.dart';
import '../screens/rental_request_detail_screen.dart';
import '../screens/rental_transactions_screen.dart';
import '../screens/rental_transaction_detail_screen.dart';
import 'auth_service.dart';

class AuthFlow extends StatefulWidget {
  const AuthFlow({super.key, required this.authService});

  final AuthService authService;

  @override
  State<AuthFlow> createState() => _AuthFlowState();
}

class _AuthFlowState extends State<AuthFlow> {
  AuthenticatedUser? _user;
  String? _errorMessage;
  bool _isRestoring = true;
  bool _isSubmitting = false;
  bool _showProfile = false;
  bool _showRentalRequests = false;
  bool _showRentalTransactions = false;
  bool _showNotifications = false;
  bool _showMyItems = false;
  bool _showAdminCategories = false;
  String? _selectedItemId;
  String? _selectedRentalRequestId;
  String? _selectedRentalTransactionId;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final user = await widget.authService.restoreSession();
      if (!mounted) return;
      setState(() {
        _user = user;
        _showProfile = false;
        _showRentalRequests = false;
        _showRentalTransactions = false;
        _showNotifications = false;
        _showMyItems = false;
        _showAdminCategories = false;
        _selectedItemId = null;
        _selectedRentalRequestId = null;
        _selectedRentalTransactionId = null;
        _isRestoring = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _userFacingError(error);
        _isRestoring = false;
      });
    }
  }

  Future<void> _login(String email, String password) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final user = await widget.authService.login(
        email: email,
        password: password,
      );
      if (!mounted) return;
      setState(() {
        _user = user;
        _showProfile = false;
        _showRentalRequests = false;
        _showRentalTransactions = false;
        _showNotifications = false;
        _showMyItems = false;
        _showAdminCategories = false;
        _selectedItemId = null;
        _selectedRentalRequestId = null;
        _selectedRentalTransactionId = null;
        _isSubmitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _userFacingError(error);
        _isSubmitting = false;
      });
    }
  }

  Future<void> _register(StudentRegistration registration) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final user = await widget.authService.register(
        registration: registration,
      );
      if (!mounted) return;
      setState(() {
        _user = user;
        _showProfile = false;
        _showRentalRequests = false;
        _showRentalTransactions = false;
        _showNotifications = false;
        _showMyItems = false;
        _showAdminCategories = false;
        _selectedItemId = null;
        _selectedRentalRequestId = null;
        _selectedRentalTransactionId = null;
        _isSubmitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _userFacingError(error);
        _isSubmitting = false;
      });
    }
  }

  Future<void> _logout() async {
    String? errorMessage;
    try {
      await widget.authService.logout();
    } catch (_) {
      errorMessage =
          'Sesi lokal dihapus, tetapi server belum mengonfirmasi logout.';
    }

    if (!mounted) return;
    setState(() {
      _user = null;
      _showProfile = false;
      _showRentalRequests = false;
      _showRentalTransactions = false;
      _showNotifications = false;
      _showMyItems = false;
      _showAdminCategories = false;
      _selectedItemId = null;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
      _errorMessage = errorMessage;
    });
  }

  void _openProfile() {
    setState(() {
      _showProfile = true;
      _showRentalRequests = false;
      _showRentalTransactions = false;
      _showNotifications = false;
      _showMyItems = false;
      _selectedItemId = null;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
    });
  }

  void _closeProfile() {
    setState(() {
      _showProfile = false;
      _showRentalRequests = false;
      _showRentalTransactions = false;
      _showNotifications = false;
      _showMyItems = false;
      _selectedItemId = null;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
    });
  }

  void _openItem(String itemId) {
    setState(() {
      _showProfile = false;
      _showRentalRequests = false;
      _showRentalTransactions = false;
      _showNotifications = false;
      _selectedItemId = itemId;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
    });
  }

  void _openRentalRequests() {
    if (_user?.role != 'student') return;
    setState(() {
      _showProfile = false;
      _showRentalRequests = true;
      _showRentalTransactions = false;
      _showNotifications = false;
      _showMyItems = false;
      _selectedItemId = null;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
    });
  }

  void _openRentalTransactions() {
    if (_user?.role != 'student') return;
    setState(() {
      _showProfile = false;
      _showRentalRequests = false;
      _showRentalTransactions = true;
      _showNotifications = false;
      _showMyItems = false;
      _selectedItemId = null;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
    });
  }

  void _openRentalRequest(String rentalRequestId) {
    if (_user?.role != 'student' || !_showRentalRequests) return;
    setState(() => _selectedRentalRequestId = rentalRequestId);
  }

  void _openRentalTransaction(String transactionId) {
    if (_user?.role != 'student' || !_showRentalTransactions) return;
    setState(() => _selectedRentalTransactionId = transactionId);
  }

  void _openNotifications() {
    setState(() {
      _showProfile = false;
      _showRentalRequests = false;
      _showRentalTransactions = false;
      _showNotifications = true;
      _showMyItems = false;
      _showAdminCategories = false;
      _selectedItemId = null;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
    });
  }

  void _openAdminCategories() {
    if (_user?.role != 'admin') return;
    setState(() {
      _showProfile = false;
      _showRentalRequests = false;
      _showRentalTransactions = false;
      _showNotifications = false;
      _showMyItems = false;
      _showAdminCategories = true;
      _selectedItemId = null;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
    });
  }

  void _closeAdminCategories() {
    setState(() => _showAdminCategories = false);
  }

  void _openMyItems() {
    if (_user?.role != 'student') return;
    setState(() {
      _showProfile = false;
      _showRentalRequests = false;
      _showRentalTransactions = false;
      _showNotifications = false;
      _showMyItems = true;
      _selectedItemId = null;
      _selectedRentalRequestId = null;
      _selectedRentalTransactionId = null;
    });
  }

  void _closeMyItems() {
    setState(() => _showMyItems = false);
  }

  void _closeNotifications() {
    setState(() => _showNotifications = false);
  }

  void _closeRentalRequest() {
    setState(() => _selectedRentalRequestId = null);
  }

  void _closeRentalTransaction() {
    setState(() => _selectedRentalTransactionId = null);
  }

  void _closeRentalRequests() {
    setState(() {
      _showRentalRequests = false;
      _selectedRentalRequestId = null;
    });
  }

  void _closeRentalTransactions() {
    setState(() {
      _showRentalTransactions = false;
      _selectedRentalTransactionId = null;
    });
  }

  void _closeItem() {
    setState(() => _selectedItemId = null);
  }

  String _userFacingError(Object error) {
    if (error is AuthFailure) {
      return error.message;
    }
    return 'Terjadi kendala. Silakan coba lagi.';
  }

  @override
  Widget build(BuildContext context) {
    if (_isRestoring) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF8DB9F0),
            semanticsLabel: 'Memeriksa sesi',
          ),
        ),
      );
    }

    final user = _user;
    if (user != null) {
      if (_showAdminCategories && user.role == 'admin') {
        return AdminCategoriesScreen(
          user: user,
          authService: widget.authService,
          onBack: _closeAdminCategories,
        );
      }

      if (_showMyItems && user.role == 'student') {
        return MyItemsScreen(
          user: user,
          authService: widget.authService,
          onBack: _closeMyItems,
        );
      }

      if (_showNotifications) {
        return NotificationsScreen(
          authService: widget.authService,
          onBack: _closeNotifications,
        );
      }

      if (_showProfile) {
        return ProfileScreen(
          user: user,
          authService: widget.authService,
          onBack: _closeProfile,
          onLogout: _logout,
          onProfilePhotoChanged: _updateProfilePhoto,
        );
      }

      if (_showRentalRequests && user.role == 'student') {
        final selectedRentalRequestId = _selectedRentalRequestId;
        if (selectedRentalRequestId != null) {
          return RentalRequestDetailScreen(
            rentalRequestId: selectedRentalRequestId,
            user: user,
            authService: widget.authService,
            onBack: _closeRentalRequest,
          );
        }
        return RentalRequestsScreen(
          authService: widget.authService,
          onBack: _closeRentalRequests,
          onOpenRequest: _openRentalRequest,
        );
      }

      if (_showRentalTransactions && user.role == 'student') {
        final selectedTransactionId = _selectedRentalTransactionId;
        if (selectedTransactionId != null) {
          return RentalTransactionDetailScreen(
            transactionId: selectedTransactionId,
            user: user,
            authService: widget.authService,
            onBack: _closeRentalTransaction,
          );
        }
        return RentalTransactionsScreen(
          authService: widget.authService,
          onBack: _closeRentalTransactions,
          onOpenTransaction: _openRentalTransaction,
        );
      }

      final selectedItemId = _selectedItemId;
      if (selectedItemId != null) {
        return ItemDetailScreen(
          itemId: selectedItemId,
          user: user,
          authService: widget.authService,
          onBack: _closeItem,
        );
      }

      return CatalogScreen(
        authService: widget.authService,
        onOpenProfile: _openProfile,
        onOpenItem: _openItem,
        onOpenMyItems: user.role == 'student' ? _openMyItems : null,
        onOpenNotifications: _openNotifications,
        onOpenRentalRequests: user.role == 'student'
            ? _openRentalRequests
            : null,
        onOpenRentalTransactions: user.role == 'student'
            ? _openRentalTransactions
            : null,
        onOpenAdminCategories: user.role == 'admin'
            ? _openAdminCategories
            : null,
      );
    }

    return LoginScreen(
      errorMessage: _errorMessage,
      isLoading: _isSubmitting,
      onSubmit: _login,
      onRegister: _register,
    );
  }

  void _updateProfilePhoto(String? photoUrl) {
    final user = _user;
    if (user == null) return;
    setState(() => _user = user.withProfilePhotoUrl(photoUrl));
  }
}
