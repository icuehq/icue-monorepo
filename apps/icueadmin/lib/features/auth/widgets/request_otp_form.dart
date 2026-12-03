import 'package:auth/auth.dart';
import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class RequestOtpForm extends StatefulWidget {
  const RequestOtpForm({
    required this.usernameController,
    required this.primaryColor,
    required this.onSubmit,
    required this.isLoading,
    this.errorMessage,
    super.key,
  });

  final TextEditingController usernameController;
  final Color primaryColor;
  final VoidCallback onSubmit;
  final bool isLoading;
  final String? errorMessage;

  @override
  State<RequestOtpForm> createState() => _RequestOtpFormState();
}

class _RequestOtpFormState extends State<RequestOtpForm> {
  String? _localError;
  String? _lastServerErrorMessage;

  @override
  void initState() {
    super.initState();
    _lastServerErrorMessage = widget.errorMessage;
  }

  @override
  void didUpdateWidget(covariant RequestOtpForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.errorMessage != oldWidget.errorMessage) {
      _lastServerErrorMessage = widget.errorMessage;
    }
  }

  void _handleSubmit() {
    final validationError = IndianPhoneValidator.validate(
      widget.usernameController.text,
    );
    if (validationError != null) {
      setState(() => _localError = validationError);
      return;
    }
    final normalized = IndianPhoneValidator.normalize(
      widget.usernameController.text,
    );
    if (widget.usernameController.text != normalized) {
      widget.usernameController.text = normalized;
    }
    setState(() {
      _localError = null;
      _lastServerErrorMessage = null;
    });
    widget.onSubmit();
  }

  void _onChanged(String _) {
    if (_localError != null || _lastServerErrorMessage != null) {
      setState(() {
        _localError = null;
        _lastServerErrorMessage = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveError = _localError ?? _lastServerErrorMessage;

    return Column(
      children: [
        Text(
          'Login',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w400,
            color: widget.primaryColor,
          ),
        ),
        const SizedBox(height: 24),
        IcueTextField(
          controller: widget.usernameController,
          keyboardType: TextInputType.phone,
          maxLength: 10,
          errorText: effectiveError,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          hintText: 'Enter Mobile Number',
          icon: Icons.phone,
          onChanged: _onChanged,
          onFieldSubmitted: (_) => _handleSubmit(),
        ),
        const SizedBox(height: 20),
        IcueButton(
          label: 'Generate OTP',
          size: IcueButtonSize.large,
          isFullWidth: true,
          isLoading: widget.isLoading,
          onPressed: widget.isLoading ? null : _handleSubmit,
        ),
      ],
    );
  }
}
