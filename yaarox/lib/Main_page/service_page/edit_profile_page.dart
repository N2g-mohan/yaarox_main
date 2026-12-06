import 'package:flutter/material.dart';
import 'package:yaarox_app/theme/app_colors.dart';
import '../../Api_services/auth_service.dart';

class EditProfilePage extends StatefulWidget {
  final Map<String, dynamic> userProfile;

  const EditProfilePage({super.key, required this.userProfile});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late TextEditingController _usernameController;
  late TextEditingController _fullNameController;
  late TextEditingController _bioController;
  late TextEditingController _dobController;

  String? _selectedGender;

  bool _isLoading = false;
  final AuthService authService = AuthService();

  @override
  void initState() {
    super.initState();

    _usernameController = TextEditingController(
      text: widget.userProfile['username'] ?? '',
    );

    _fullNameController = TextEditingController(
      text: widget.userProfile['fullName']?.toString().trim().isNotEmpty == true
          ? widget.userProfile['fullName'].toString().trim()
          : 'Yaarox Member',
    );

    _bioController = TextEditingController(
      text: widget.userProfile['bio'] ?? '',
    );

    _dobController = TextEditingController(
      text: widget.userProfile['dateOfBirth']?.toString().trim() ?? '',
    );

    _selectedGender =
        widget.userProfile['gender']?.toString().trim().isNotEmpty == true
        ? widget.userProfile['gender'].toString().trim()
        : null;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _fullNameController.dispose();
    _bioController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (_usernameController.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Username is required')));
      return;
    }

    final fullNameValue = _fullNameController.text.trim().isEmpty
        ? 'Yaarox Member'
        : _fullNameController.text.trim();

    setState(() => _isLoading = true);

    final result = await authService.updateProfile(
      username: _usernameController.text.trim(),
      fullName: fullNameValue,
      bio: _bioController.text.trim(),
      gender: _selectedGender?.trim().isNotEmpty == true
          ? _selectedGender!.trim()
          : null,
      dateOfBirth: _dobController.text.trim().isNotEmpty
          ? _dobController.text.trim()
          : null,
    );

    setState(() => _isLoading = false);

    if (mounted) {
      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully! ✅'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: ${result.error}')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.darkGoldBackground,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned.fill(child: _LuxuryBackground()),

          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildLuxuryAppBar(),

                Expanded(
                  child: ScrollConfiguration(
                    behavior: const _NoStretchScrollBehavior(),
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        12,
                        20,
                        bottomInset + 32,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildHeaderSection(),
                              const SizedBox(height: 22),
                              _buildProfileFormCard(),
                              const SizedBox(height: 18),
                              _buildInformationNotice(),
                              const SizedBox(height: 24),
                              _buildActionButtons(),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLuxuryAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: SizedBox(
        height: 58,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _isLoading ? null : () => Navigator.pop(context),
                  borderRadius: BorderRadius.circular(18),
                  child: Ink(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.darkGoldSurface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.darkGoldGold.withValues(alpha: 0.18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppColors.darkGoldTextPrimaryAlt,
                      size: 19,
                    ),
                  ),
                ),
              ),
            ),

            const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'EDIT PROFILE',
                  style: TextStyle(
                    color: AppColors.darkGoldTextPrimaryAlt,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.7,
                  ),
                ),
                SizedBox(height: 4),
                _GoldIndicator(),
              ],
            ),

            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.darkGoldSurface.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.darkGoldBorderAlt.withValues(alpha: 0.65),
                  ),
                ),
                child: const Icon(
                  Icons.manage_accounts_rounded,
                  color: AppColors.darkGoldGold,
                  size: 21,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.darkGoldSurfaceLight.withValues(alpha: 0.96),
            AppColors.darkGoldSurface.withValues(alpha: 0.94),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: AppColors.darkGoldGold.withValues(alpha: 0.18),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: AppColors.darkGoldGold.withValues(alpha: 0.035),
            blurRadius: 28,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.darkGoldGoldLight,
                  AppColors.darkGoldGold.withValues(alpha: 0.82),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(21),
              boxShadow: [
                BoxShadow(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.24),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              color: AppColors.cameraControlsIconDeepBlack,
              size: 29,
            ),
          ),
          const SizedBox(width: 17),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Personal information',
                  style: TextStyle(
                    color: AppColors.darkGoldTextPrimaryAlt,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Keep your profile polished and let people know more about you.',
                  style: TextStyle(
                    color: AppColors.darkGoldTextSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileFormCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
      decoration: BoxDecoration(
        color: AppColors.darkGoldSurface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.darkGoldBorderAlt.withValues(alpha: 0.78),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildTextFieldSection(
            label: 'Username',
            description: 'Your unique identity on the platform',
            controller: _usernameController,
            hintText: 'Enter username',
            icon: Icons.alternate_email_rounded,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.text,
          ),
          const SizedBox(height: 23),
          _buildDivider(),
          const SizedBox(height: 23),
          _buildTextFieldSection(
            label: 'Full name',
            description: 'The name displayed on your profile',
            controller: _fullNameController,
            hintText: 'Enter full name',
            icon: Icons.badge_outlined,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.name,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 23),
          _buildDivider(),
          const SizedBox(height: 23),
          _buildGenderFieldSection(),
          const SizedBox(height: 23),
          _buildDivider(),
          const SizedBox(height: 23),
          _buildDateOfBirthFieldSection(),
          const SizedBox(height: 23),
          _buildDivider(),
          const SizedBox(height: 23),
          _buildTextFieldSection(
            label: 'Bio',
            description: 'Share a short introduction about yourself',
            controller: _bioController,
            hintText: 'Tell us about yourself',
            icon: Icons.edit_note_rounded,
            maxLines: 5,
            maxLength: 500,
            textInputAction: TextInputAction.newline,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
          ),
        ],
      ),
    );
  }

  Widget _buildTextFieldSection({
    required String label,
    required String description,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required TextInputAction textInputAction,
    required TextInputType keyboardType,
    int maxLines = 1,
    int? maxLength,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    final bool isMultiline = maxLines > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.darkGoldGold.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.16),
                ),
              ),
              child: Icon(icon, color: AppColors.darkGoldGold, size: 18),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.darkGoldTextPrimaryAlt,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: TextStyle(
                      color: AppColors.darkGoldTextSecondary.withValues(
                        alpha: 0.78,
                      ),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        TextField(
          controller: controller,
          enabled: !_isLoading,
          maxLines: maxLines,
          maxLength: maxLength,
          textInputAction: textInputAction,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          cursorColor: AppColors.darkGoldGold,
          cursorRadius: const Radius.circular(10),
          style: const TextStyle(
            color: AppColors.darkGoldTextPrimaryAlt,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
              color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.55),
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            counterStyle: TextStyle(
              color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.70),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
            filled: true,
            fillColor: AppColors.darkGoldBackground.withValues(alpha: 0.58),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 17,
              vertical: isMultiline ? 17 : 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: BorderSide(
                color: AppColors.darkGoldBorderAlt.withValues(alpha: 0.92),
                width: 1,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: const BorderSide(
                color: AppColors.darkGoldGold,
                width: 1.35,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: BorderSide(
                color: AppColors.darkGoldBorderAlt.withValues(alpha: 0.45),
                width: 1,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: const BorderSide(
                color: AppColors.editProfileBorderRed,
                width: 1,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: const BorderSide(
                color: AppColors.editProfileBorderRed,
                width: 1.35,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGenderFieldSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.darkGoldGold.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.16),
                ),
              ),
              child: const Icon(
                Icons.wc_rounded,
                color: AppColors.darkGoldGold,
                size: 18,
              ),
            ),
            const SizedBox(width: 11),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gender',
                    style: TextStyle(
                      color: AppColors.darkGoldTextPrimaryAlt,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Optional detail for your profile',
                    style: TextStyle(
                      color: AppColors.darkGoldTextSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        DropdownButtonFormField<String>(
          initialValue: _selectedGender,
          isExpanded: true,
          decoration: InputDecoration(
            hintText: 'Select gender',
            hintStyle: TextStyle(
              color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.55),
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: AppColors.darkGoldBackground.withValues(alpha: 0.58),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 17,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: BorderSide(
                color: AppColors.darkGoldBorderAlt.withValues(alpha: 0.92),
                width: 1,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: const BorderSide(
                color: AppColors.darkGoldGold,
                width: 1.35,
              ),
            ),
          ),
          dropdownColor: AppColors.darkGoldSurfaceLight,
          style: const TextStyle(
            color: AppColors.darkGoldTextPrimaryAlt,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
          ),
          iconEnabledColor: AppColors.darkGoldGold,
          items: const [
            DropdownMenuItem(value: 'Male', child: Text('Male')),
            DropdownMenuItem(value: 'Female', child: Text('Female')),
            DropdownMenuItem(value: 'Non-binary', child: Text('Non-binary')),
            DropdownMenuItem(
              value: 'Prefer not to say',
              child: Text('Prefer not to say'),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _selectedGender = value;
            });
          },
        ),
      ],
    );
  }

  Widget _buildDateOfBirthFieldSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.darkGoldGold.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.16),
                ),
              ),
              child: const Icon(
                Icons.cake_rounded,
                color: AppColors.darkGoldGold,
                size: 18,
              ),
            ),
            const SizedBox(width: 11),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Date of birth',
                    style: TextStyle(
                      color: AppColors.darkGoldTextPrimaryAlt,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Optional detail kept private in your profile',
                    style: TextStyle(
                      color: AppColors.darkGoldTextSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        TextField(
          controller: _dobController,
          readOnly: true,
          enabled: !_isLoading,
          cursorColor: AppColors.darkGoldGold,
          style: const TextStyle(
            color: AppColors.darkGoldTextPrimaryAlt,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
          decoration: InputDecoration(
            hintText: 'Select date of birth',
            hintStyle: TextStyle(
              color: AppColors.darkGoldTextSecondary.withValues(alpha: 0.55),
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: AppColors.darkGoldBackground.withValues(alpha: 0.58),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 17,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: BorderSide(
                color: AppColors.darkGoldBorderAlt.withValues(alpha: 0.92),
                width: 1,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(17),
              borderSide: const BorderSide(
                color: AppColors.darkGoldGold,
                width: 1.35,
              ),
            ),
            suffixIcon: IconButton(
              onPressed: _isLoading ? null : _pickDateOfBirth,
              icon: const Icon(
                Icons.calendar_today_rounded,
                color: AppColors.darkGoldGold,
              ),
            ),
          ),
          onTap: _isLoading ? null : _pickDateOfBirth,
        ),
      ],
    );
  }

  Future<void> _pickDateOfBirth() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.darkGoldGold,
              onPrimary: AppColors.cameraControlsIconDeepBlack,
              surface: AppColors.darkGoldSurface,
              onSurface: AppColors.darkGoldTextPrimaryAlt,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: AppColors.darkGoldSurface,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      setState(() {
        _dobController.text =
            '${pickedDate.year.toString().padLeft(4, '0')}-${pickedDate.month.toString().padLeft(2, '0')}-${pickedDate.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Widget _buildDivider() {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            AppColors.darkGoldBorderAlt.withValues(alpha: 0.90),
            Colors.transparent,
          ],
        ),
      ),
    );
  }

  Widget _buildInformationNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.darkGoldGold.withValues(alpha: 0.095),
            AppColors.darkGoldSurface.withValues(alpha: 0.92),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: AppColors.darkGoldGold.withValues(alpha: 0.20),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.darkGoldGold.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.darkGoldGold,
              size: 19,
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile insights',
                  style: TextStyle(
                    color: AppColors.darkGoldTextPrimaryAlt,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Followers, Following, and Posts are auto-managed by the system.',
                  style: TextStyle(
                    color: AppColors.darkGoldTextSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool useVerticalLayout = constraints.maxWidth < 380;

        if (useVerticalLayout) {
          return Column(
            children: [
              _buildSaveButton(),
              const SizedBox(height: 12),
              _buildCancelButton(),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: _buildCancelButton()),
            const SizedBox(width: 13),
            Expanded(flex: 2, child: _buildSaveButton()),
          ],
        );
      },
    );
  }

  Widget _buildCancelButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: OutlinedButton(
        onPressed: _isLoading ? null : () => Navigator.pop(context),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkGoldTextPrimaryAlt,
          disabledForegroundColor: AppColors.darkGoldTextSecondary.withValues(
            alpha: 0.45,
          ),
          backgroundColor: AppColors.darkGoldSurface.withValues(alpha: 0.72),
          disabledBackgroundColor: AppColors.darkGoldSurface.withValues(
            alpha: 0.40,
          ),
          side: BorderSide(
            color: AppColors.darkGoldBorderAlt.withValues(alpha: 0.95),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
        child: const Text(
          'Cancel',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        gradient: _isLoading
            ? LinearGradient(
                colors: [
                  AppColors.darkGoldGold.withValues(alpha: 0.45),
                  AppColors.darkGoldGoldLight.withValues(alpha: 0.35),
                ],
              )
            : const LinearGradient(
                colors: [AppColors.darkGoldGold, AppColors.darkGoldGoldLight],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: _isLoading
            ? []
            : [
                BoxShadow(
                  color: AppColors.darkGoldGold.withValues(alpha: 0.24),
                  blurRadius: 24,
                  offset: const Offset(0, 11),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isLoading ? null : _saveProfile,
          borderRadius: BorderRadius.circular(18),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _isLoading
                  ? const Row(
                      key: ValueKey('loading'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 19,
                          height: 19,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.cameraControlsIconDeepBlack,
                            ),
                          ),
                        ),
                        SizedBox(width: 11),
                        Text(
                          'Saving...',
                          style: TextStyle(
                            color: AppColors.cameraControlsIconDeepBlack,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    )
                  : const Row(
                      key: ValueKey('save'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          color: AppColors.cameraControlsIconDeepBlack,
                          size: 20,
                        ),
                        SizedBox(width: 9),
                        Text(
                          'Save Changes',
                          style: TextStyle(
                            color: AppColors.cameraControlsIconDeepBlack,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LuxuryBackground extends StatelessWidget {
  const _LuxuryBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.darkGoldBackground,
                AppColors.editProfileAccentDeepBlack,
                AppColors.darkGoldBackground,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SizedBox.expand(),
        ),

        Positioned(
          top: -110,
          right: -90,
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.darkGoldGold.withValues(alpha: 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),

        Positioned(
          bottom: 30,
          left: -130,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.chatAccentBlue.withValues(alpha: 0.075),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GoldIndicator extends StatelessWidget {
  const _GoldIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 3,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.darkGoldGold, AppColors.darkGoldGoldLight],
        ),
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGoldGold.withValues(alpha: 0.35),
            blurRadius: 8,
          ),
        ],
      ),
    );
  }
}

class _NoStretchScrollBehavior extends ScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}
