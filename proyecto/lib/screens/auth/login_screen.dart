import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/apugo_ui.dart';
import '../../widgets/button_3d.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _isLogin = true;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _authenticate() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      } else {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Error de autenticacion'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final wide = MediaQuery.of(context).size.width >= 900;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: context.scaffoldBg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
                child: Row(children: [ApuLogo(size: wide ? 36 : 30)]),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.pageMargin,
                        vertical: AppSpacing.lg),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 1040 : 480),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(child: _buildHero(wide: true)),
                                const SizedBox(width: AppSpacing.section),
                                SizedBox(
                                    width: 440, child: _buildLoginCard(isDark)),
                              ],
                            )
                          : Column(
                              children: [
                                _buildHero(wide: false),
                                const SizedBox(height: AppSpacing.lg),
                                _buildLoginCard(isDark),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Marca a la izquierda (web) o arriba (móvil): mascota cóndor, saludo en
  /// quechua y propuesta de valor.
  Widget _buildHero({required bool wide}) {
    final text = Theme.of(context).textTheme;
    final chips = [
      (Icons.bolt_rounded, 'Lecciones cortas'),
      (Icons.record_voice_over_rounded, 'Pronunciación'),
      (Icons.emoji_events_rounded, 'Ranking semanal'),
    ];
    final align = wide ? CrossAxisAlignment.start : CrossAxisAlignment.center;
    final textAlign = wide ? TextAlign.left : TextAlign.center;

    return Column(
      crossAxisAlignment: align,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.94, end: 1),
          duration: AppMotion.surfaceEnter,
          curve: AppMotion.enterCurve,
          builder: (context, value, child) =>
              Transform.scale(scale: value, child: child),
          child: ApuMascot(size: wide ? 160 : 112),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 4, vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            color: context.selectedBg,
            borderRadius: BorderRadius.circular(AppRadii.full),
          ),
          child: Text('Allillanchu · Bienvenido a APUGO',
              style: text.labelMedium?.copyWith(color: context.primaryAction)),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Aprende quechua a tu ritmo',
          textAlign: textAlign,
          style: wide ? text.displayLarge : text.displayMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Lecciones breves con audio, práctica guiada y progreso gamificado.',
          textAlign: textAlign,
          style: text.bodyLarge?.copyWith(color: context.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: wide ? WrapAlignment.start : WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final chip in chips)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm + 4, vertical: 6),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                  border: Border.all(color: context.borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(chip.$1, size: 16, color: context.primaryAction),
                    const SizedBox(width: 6),
                    Text(chip.$2, style: text.labelMedium),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoginCard(bool isDark) {
    final text = Theme.of(context).textTheme;
    final textColor = context.textPrimary;
    final subtextColor = context.textSecondary;
    final fieldColor = context.cardColor;

    return Container(
      decoration: BoxDecoration(
        color: context.subtleBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildModeSwitch(),
                const SizedBox(height: 24),
                Text(
                  _isLogin ? 'Retoma tu progreso' : 'Crea tu perfil en minutos',
                  style: text.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  _isLogin
                      ? 'Entra para seguir tus lecciones, practica y ranking semanal.'
                      : 'Guarda tu XP, desbloquea unidades y vuelve cuando quieras.',
                  style: text.bodyMedium?.copyWith(color: subtextColor),
                ),
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email
                  ],
                  style: TextStyle(color: textColor),
                  decoration: _buildInputDecoration(
                    label: 'Correo electronico',
                    hint: 'tu@email.com',
                    icon: Icons.alternate_email_rounded,
                    fillColor: fieldColor,
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (email.isEmpty) return 'Ingresa tu correo';
                    if (!email.contains('@')) return 'Correo invalido';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: _isLogin
                      ? const [AutofillHints.password]
                      : const [AutofillHints.newPassword],
                  onFieldSubmitted: (_) => _isLoading ? null : _authenticate(),
                  style: TextStyle(color: textColor),
                  decoration: _buildInputDecoration(
                    label: 'Contrasena',
                    hint: _isLogin ? 'Tu contrasena' : 'Minimo 6 caracteres',
                    icon: Icons.lock_outline_rounded,
                    fillColor: fieldColor,
                    trailing: IconButton(
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                    ),
                  ),
                  validator: (value) {
                    final password = value ?? '';
                    if (password.isEmpty) return 'Ingresa tu contrasena';
                    if (password.length < 6) return 'Minimo 6 caracteres';
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.selectedBg,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: context.cardColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.flash_on_rounded,
                          color: context.primaryAction,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _isLogin
                              ? 'Tu progreso y racha se restauran automaticamente.'
                              : 'Tu cuenta guardara XP, unidades y sesiones de practica.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: subtextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: Button3D(
                    text: _isLogin ? 'Entrar y continuar' : 'Crear mi cuenta',
                    color: AppColors.primary,
                    onPressed: _isLoading ? null : _authenticate,
                    isLoading: _isLoading,
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton(
                    onPressed: () {
                      setState(() {
                        _isLogin = !_isLogin;
                      });
                    },
                    child: Text(
                      _isLogin
                          ? 'Todavia no tienes cuenta? Registrate'
                          : 'Ya tienes cuenta? Inicia sesion',
                      style: text.labelLarge
                          ?.copyWith(color: context.primaryAction),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeSwitch() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.isDark
            ? AppColors.darkSurfaceHigh
            : AppColors.lightSurfaceContainer,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildModeChip(
              label: 'Ingresar',
              selected: _isLogin,
              onTap: () => setState(() => _isLogin = true),
            ),
          ),
          Expanded(
            child: _buildModeChip(
              label: 'Crear cuenta',
              selected: !_isLogin,
              onTap: () => setState(() => _isLogin = false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: selected ? context.cardColor : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.base),
        border:
            Border.all(color: selected ? AppColors.brand : Colors.transparent),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: selected
                        ? context.primaryAction
                        : context.textSecondary,
                  ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    required Color fillColor,
    Widget? trailing,
  }) {
    return InputDecoration(
      filled: true,
      fillColor: fillColor,
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      suffixIcon: trailing,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  }
}
