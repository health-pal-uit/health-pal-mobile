import 'package:da1/src/config/theme/app_colors.dart';
import 'package:da1/src/config/theme/typography.dart';
import 'package:da1/src/core/bloc/auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:sign_in_button/sign_in_button.dart';

class LoginScreen extends StatefulWidget {
  final Map<String, dynamic>? extraData;

  const LoginScreen({super.key, this.extraData});

  @override
  LoginScreenState createState() => LoginScreenState();
}

class LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordObscured = true;
  String? _authErrorMessage;

  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _emailFocusNode.addListener(() {
      setState(() {});
    });
    _passwordFocusNode.addListener(() {
      setState(() {});
    });
    _emailController.addListener(_clearAuthError);
    _passwordController.addListener(_clearAuthError);
  }

  void _clearAuthError() {
    if (_authErrorMessage != null) {
      setState(() {
        _authErrorMessage = null;
      });
    }
  }

  String _formatFriendlyAuthError(String rawMessage) {
    final lower = rawMessage.toLowerCase();
    if (lower == 'incorrect email or password.' ||
        lower == 'unable to sign in. please try again.') {
      return rawMessage;
    }
    if (lower.contains('401') ||
        lower.contains('invalid login credentials') ||
        lower.contains('invalid email or password') ||
        lower.contains('unauthorized') ||
        lower.contains('validatestatus')) {
      return 'Incorrect email or password. Please try again.';
    }
    if (lower.contains('network') ||
        lower.contains('connection') ||
        lower.contains('socket') ||
        lower.contains('timeout')) {
      return 'Unable to connect to the server. Please check your connection and try again.';
    }
    return 'Sign in failed. Please check your credentials and try again.';
  }

  @override
  void dispose() {
    _emailController.removeListener(_clearAuthError);
    _passwordController.removeListener(_clearAuthError);
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  void _onSignInPressed(BuildContext context, bool isLoading) {
    if (isLoading) return;
    setState(() {
      _authErrorMessage = null;
    });

    if (_formKey.currentState!.validate()) {
      context.read<AuthBloc>().add(
        SignInRequested(
          _emailController.text.trim(),
          _passwordController.text.trim(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) async {
        if (state is AuthFailure) {
          setState(() {
            _authErrorMessage = _formatFriendlyAuthError(state.message);
          });
        }
        if (state is Authenticated) {
          final router = GoRouter.of(context);
          final messenger = ScaffoldMessenger.of(context);

          messenger.showSnackBar(
            SnackBar(
              content: Text("Login Successful! Welcome, ${state.user.email}"),
              backgroundColor: Colors.green,
            ),
          );

          // ✅ Navigate to root to trigger redirect logic based on role
          // The redirect() in routes.dart will handle all routing
          await Future.delayed(const Duration(milliseconds: 300));
          if (mounted) {
            router.go('/');
          }
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          final isLoading = state is AuthLoading;

          return Scaffold(
            resizeToAvoidBottomInset: true,
            body: Stack(
              children: [
                SafeArea(
                  child: Form(
                    key: _formKey,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(context),
                          const SizedBox(height: 40),
                          _buildEmailField(),
                          const SizedBox(height: 20),
                          _buildPasswordField(),
                          const SizedBox(height: 10),
                          _buildForgotPasswordButton(),
                          const SizedBox(height: 12),
                          _buildAuthErrorBanner(),
                          const SizedBox(height: 8),
                          _buildSignInButton(context, isLoading),
                          const SizedBox(height: 20),
                          _buildSignUpLink(context),
                          const SizedBox(height: 10),
                          _buildSwitchToExpertLink(context),
                          const SizedBox(height: 10),
                          _buildDivider(),
                          const SizedBox(height: 20),
                          _buildGoogleSignInButton(),
                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ),
                if (isLoading)
                  Container(
                    color: Colors.black.withValues(alpha: 0.5),
                    child: const Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 30),
        Align(
          alignment: Alignment.topRight,
          child: IconButton(
            alignment: Alignment.topRight,
            icon: const Icon(Icons.close),
            onPressed: () => context.go('/welcome'),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                "Sign In",
                style: AppTypography.headline,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmailField() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextFormField(
        key: const Key('email_field'),
        controller: _emailController,
        focusNode: _emailFocusNode,
        style: AppTypography.body,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
          filled: true,
          fillColor:
              _emailFocusNode.hasFocus
                  ? AppColors.backgroundDark
                  : AppColors.backgroundLight,
          prefixIcon: const Icon(Icons.email_outlined),
          hintText: "Enter your email",
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.textSecondary),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Colors.blue, width: 2),
          ),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your email';
          }
          if (!value.contains('@')) {
            return 'Please enter a valid email';
          }
          return null;
        },
      ),
    );
  }

  Widget _buildPasswordField() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextFormField(
        key: const Key('password_field'),
        controller: _passwordController,
        focusNode: _passwordFocusNode,
        obscureText: _isPasswordObscured,
        style: AppTypography.body,
        decoration: InputDecoration(
          filled: true,
          fillColor:
              _passwordFocusNode.hasFocus
                  ? AppColors.backgroundDark
                  : AppColors.backgroundLight,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            icon: Icon(
              _isPasswordObscured ? Icons.visibility_off : Icons.visibility,
              color: AppColors.textSecondary,
            ),
            onPressed: () {
              setState(() {
                _isPasswordObscured = !_isPasswordObscured;
              });
            },
          ),
          hintText: "Enter your password",
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.textSecondary),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.blue, width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.red),
          ),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your password';
          }
          return null;
        },
      ),
    );
  }

  Widget _buildForgotPasswordButton() {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: () => context.push('/forgot-password'),
        child: Text("Forgot password?", style: AppTypography.captionLink),
      ),
    );
  }

  Widget _buildAuthErrorBanner() {
    if (_authErrorMessage == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF2F0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFCCC7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFCF1322),
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _authErrorMessage!,
                  style: AppTypography.body.copyWith(
                    color: const Color(0xFF820014),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: const Icon(Icons.close, size: 18, color: Color(0xFF820014)),
            onPressed: _clearAuthError,
          ),
        ],
      ),
    );
  }

  Widget _buildSignInButton(BuildContext context, bool isLoading) {
    return ElevatedButton(
      key: const Key('login_btn'),
      onPressed: () => _onSignInPressed(context, isLoading),
      style: ElevatedButton.styleFrom(
        backgroundColor: isLoading ? Colors.grey : AppColors.primary,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      child: Text(
        isLoading ? "Signing In..." : "Sign In",
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildSignUpLink(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text("Don’t have an account?", style: AppTypography.caption),
        TextButton(
          onPressed: () => context.push('/signup'),
          child: Text("Sign up", style: AppTypography.captionLink),
        ),
      ],
    );
  }

  Widget _buildSwitchToExpertLink(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text("Are you an expert?", style: AppTypography.caption),
        TextButton(
          onPressed: () => context.go('/expert/login'),
          child: Text("Sign in here", style: AppTypography.captionLink),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Row(
      children: const [
        Expanded(child: Divider()),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text("OR"),
        ),
        Expanded(child: Divider()),
      ],
    );
  }

  Widget _buildGoogleSignInButton() {
    return SignInButton(
      Buttons.google,
      text: "Sign in with Google",
      onPressed: () {
        context.read<AuthBloc>().add(GoogleSignInRequested());
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
    );
  }
}
