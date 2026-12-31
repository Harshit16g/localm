import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../shared/widgets/app_components.dart';
import '../../../../shared/widgets/custom_form_field.dart';
import '../../../../shared/widgets/glass_app_bar.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../domain/entities/user_profile.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/events/profile_event.dart';
import '../bloc/states/profile_state.dart';

class ProfileEditScreen extends StatefulWidget {
  final UserProfile profile;

  const ProfileEditScreen({super.key, required this.profile});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  late final TextEditingController _bioController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _fullNameController = TextEditingController(text: widget.profile.fullName);
    _bioController = TextEditingController(text: widget.profile.bio);
    _phoneController = TextEditingController(text: widget.profile.phoneNumber);
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _bioController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _saveProfile() {
    if (!_formKey.currentState!.validate()) return;
    final updatedProfile = widget.profile.copyWith(
      fullName: _fullNameController.text.trim(),
      bio: _bioController.text.trim(),
      phoneNumber: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      updatedAt: DateTime.now(),
    );
    context.read<ProfileBloc>().add(ProfileUpdateRequested(updatedProfile));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: const GlassAppBar(title: 'Edit Profile'),
      body: SafeArea(
        child: BlocConsumer<ProfileBloc, ProfileState>(
          listener: (context, state) {
            if (state.errorMessage != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(backgroundColor: AppColors.error, content: Text(state.errorMessage!)),
              );
            } else if (!state.isUpdating && state.profile != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Profile updated successfully')),
              );
              Navigator.pop(context);
            }
          },
          builder: (context, state) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Stack(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [AppColors.emerald, AppColors.amber],
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 52,
                                  backgroundColor: AppColors.bgElevated,
                                  backgroundImage: widget.profile.avatarUrl != null
                                      ? NetworkImage(widget.profile.avatarUrl!)
                                      : null,
                                  child: widget.profile.avatarUrl == null
                                      ? const Icon(Icons.person_rounded, size: 52, color: AppColors.textMuted)
                                      : null,
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: IconButton.filled(
                                  tooltip: 'Change photo',
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.emerald,
                                    foregroundColor: const Color(0xFF042F2E),
                                  ),
                                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Image upload coming soon')),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        AppSurfaceCard(
                          child: Column(
                            children: [
                              CustomFormField(
                                controller: _fullNameController,
                                labelText: 'Full Name',
                                hintText: 'Your display name',
                                prefixIcon: Icons.person_outline_rounded,
                                validator: (value) =>
                                    value == null || value.trim().isEmpty ? 'Enter your name' : null,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              CustomFormField(
                                controller: _bioController,
                                labelText: 'Bio',
                                hintText: 'Share your farming or local business focus',
                                prefixIcon: Icons.info_outline_rounded,
                                maxLines: 4,
                                validator: (value) => value != null && value.length > 500
                                    ? 'Bio must be under 500 characters'
                                    : null,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              CustomFormField(
                                controller: _phoneController,
                                labelText: 'Phone Number (optional)',
                                hintText: '+91 98765 43210',
                                prefixIcon: Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                                validator: (value) {
                                  if (value != null &&
                                      value.trim().isNotEmpty &&
                                      value.trim().length < 10) {
                                    return 'Enter a valid phone number';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              CustomFormField(
                                initialValue: widget.profile.email,
                                labelText: 'Email',
                                prefixIcon: Icons.email_outlined,
                                enabled: false,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        PrimaryButton(
                          onPressed: _saveProfile,
                          text: 'Save Changes',
                          isLoading: state.isUpdating,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
