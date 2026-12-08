import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class DriverPersonalInfoForm extends StatelessWidget {
  const DriverPersonalInfoForm({
    super.key,
    required this.firstNameController,
    required this.middleNameController,
    required this.lastNameController,
    required this.dobController,
    required this.dojController,
    required this.mobileController,
    required this.altMobileController,
    required this.emailController,
    required this.aadharController,
    required this.onSelectDob,
    required this.onSelectDoj,
  });

  final TextEditingController firstNameController;
  final TextEditingController middleNameController;
  final TextEditingController lastNameController;
  final TextEditingController dobController;
  final TextEditingController dojController;
  final TextEditingController mobileController;
  final TextEditingController altMobileController;
  final TextEditingController emailController;
  final TextEditingController aadharController;
  final VoidCallback onSelectDob;
  final VoidCallback onSelectDoj;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Personal Information',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        IcueTextField(
          controller: firstNameController,
          hintText: 'First Name *',
          textInputAction: TextInputAction.next,
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'First name is required';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: IcueTextField(
                controller: middleNameController,
                hintText: 'Middle Name',
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: IcueTextField(
                controller: lastNameController,
                hintText: 'Last Name',
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onSelectDob,
                child: IgnorePointer(
                  child: IcueTextField(
                    controller: dobController,
                    hintText: 'Date of Birth',
                    icon: Icons.cake_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: onSelectDoj,
                child: IgnorePointer(
                  child: IcueTextField(
                    controller: dojController,
                    hintText: 'Date of Joining',
                    icon: Icons.event_outlined,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        IcueTextField(
          controller: mobileController,
          hintText: 'Mobile Number *',
          keyboardType: TextInputType.phone,
          maxLength: 10,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          icon: Icons.phone_outlined,
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Mobile number is required';
            }
            if (v.trim().length != 10) {
              return 'Enter a valid 10-digit mobile number';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
        IcueTextField(
          controller: altMobileController,
          hintText: 'Alternate Mobile Number',
          keyboardType: TextInputType.phone,
          maxLength: 10,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          icon: Icons.phone_android_outlined,
        ),
        const SizedBox(height: 12),
        IcueTextField(
          controller: emailController,
          hintText: 'Email',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          icon: Icons.email_outlined,
        ),
        const SizedBox(height: 12),
        IcueTextField(
          controller: aadharController,
          hintText: 'Aadhar Number (12 digits)',
          keyboardType: TextInputType.number,
          maxLength: 12,
          icon: Icons.badge_outlined,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
      ],
    );
  }
}
