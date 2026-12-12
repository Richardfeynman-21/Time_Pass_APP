import 'package:material_ui/material_ui.dart';

/// Portal modes supported during Trashly Google sign-in.
enum AuthPortalMode { student, alumni }

/// Live validation states for the user's chosen anonymous campus handle.
enum HandleAvailability { available, tooShort, invalid, taken }

/// Immutable verified credentials derived from Google OAuth.
@immutable
class VerifiedCampusProfile {
  const VerifiedCampusProfile({
    required this.genderLabel,
    required this.domainLabel,
    required this.cohortBadge,
    required this.mode,
    this.email,
    this.isNitwStudent = false,
    this.genderRawValue,
    this.genderSource,
    this.genderDiagnostic,
    this.grantedScopes = const <String>[],
  });

  final String genderLabel;
  final String domainLabel;
  final String cohortBadge;
  final AuthPortalMode mode;
  final String? email;
  final bool isNitwStudent;
  final String? genderRawValue;
  final String? genderSource;
  final String? genderDiagnostic;
  final List<String> grantedScopes;

  factory VerifiedCampusProfile.fromJson(Map<String, dynamic> json) {
    final modeStr = json['mode'] as String?;
    final resolvedMode = modeStr == AuthPortalMode.alumni.name
        ? AuthPortalMode.alumni
        : AuthPortalMode.student;
    final scopesRaw =
        json['granted_scopes'] as List<dynamic>? ?? const <dynamic>[];
    return VerifiedCampusProfile(
      genderLabel: json['gender_label'] as String? ?? 'Not shared by Google',
      domainLabel: json['domain_label'] as String? ?? '@student.nitw.ac.in',
      cohortBadge: json['cohort_badge'] as String? ?? 'Permanently locked',
      mode: resolvedMode,
      email: json['email'] as String?,
      isNitwStudent: json['is_nitw_student'] as bool? ?? false,
      genderRawValue: json['gender_raw_value'] as String?,
      genderSource: json['gender_source'] as String?,
      genderDiagnostic: json['gender_diagnostic'] as String?,
      grantedScopes:
          scopesRaw.map((item) => item.toString()).toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'gender_label': genderLabel,
        'domain_label': domainLabel,
        'cohort_badge': cohortBadge,
        'mode': mode.name,
        if (email != null) 'email': email,
        'is_nitw_student': isNitwStudent,
        if (genderRawValue != null) 'gender_raw_value': genderRawValue,
        if (genderSource != null) 'gender_source': genderSource,
        if (genderDiagnostic != null) 'gender_diagnostic': genderDiagnostic,
        'granted_scopes': grantedScopes,
      };

  VerifiedCampusProfile copyWith({
    String? genderLabel,
    String? domainLabel,
    String? cohortBadge,
    AuthPortalMode? mode,
    String? email,
    bool? isNitwStudent,
    String? genderRawValue,
    String? genderSource,
    String? genderDiagnostic,
    List<String>? grantedScopes,
  }) {
    return VerifiedCampusProfile(
      genderLabel: genderLabel ?? this.genderLabel,
      domainLabel: domainLabel ?? this.domainLabel,
      cohortBadge: cohortBadge ?? this.cohortBadge,
      mode: mode ?? this.mode,
      email: email ?? this.email,
      isNitwStudent: isNitwStudent ?? this.isNitwStudent,
      genderRawValue: genderRawValue ?? this.genderRawValue,
      genderSource: genderSource ?? this.genderSource,
      genderDiagnostic: genderDiagnostic ?? this.genderDiagnostic,
      grantedScopes: grantedScopes ?? this.grantedScopes,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! VerifiedCampusProfile) return false;
    if (grantedScopes.length != other.grantedScopes.length) return false;
    for (var i = 0; i < grantedScopes.length; i++) {
      if (grantedScopes[i] != other.grantedScopes[i]) return false;
    }
    return other.genderLabel == genderLabel &&
        other.domainLabel == domainLabel &&
        other.cohortBadge == cohortBadge &&
        other.mode == mode &&
        other.email == email &&
        other.isNitwStudent == isNitwStudent &&
        other.genderRawValue == genderRawValue &&
        other.genderSource == genderSource &&
        other.genderDiagnostic == genderDiagnostic;
  }

  @override
  int get hashCode => Object.hash(
        genderLabel,
        domainLabel,
        cohortBadge,
        mode,
        email,
        isNitwStudent,
        genderRawValue,
        genderSource,
        genderDiagnostic,
        Object.hashAll(grantedScopes),
      );
}

/// Immutable state for the auth and onboarding flow.
@immutable
class AuthState {
  const AuthState({
    required this.selectedMode,
    required this.isSigningIn,
    required this.isAuthenticated,
    this.verifiedProfile,
    required this.handle,
    required this.availability,
    required this.quickPickHandles,
    this.isCheckingHandle = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final AuthPortalMode selectedMode;
  final bool isSigningIn;
  final bool isAuthenticated;
  final VerifiedCampusProfile? verifiedProfile;
  final String handle;
  final HandleAvailability availability;
  final List<String> quickPickHandles;
  final bool isCheckingHandle;
  final bool isSubmitting;
  final String? errorMessage;

  bool get canEnterCampus =>
      !isSigningIn &&
      !isCheckingHandle &&
      !isSubmitting &&
      handle.isNotEmpty &&
      availability == HandleAvailability.available;

  AuthState copyWith({
    AuthPortalMode? selectedMode,
    bool? isSigningIn,
    bool? isAuthenticated,
    VerifiedCampusProfile? verifiedProfile,
    bool clearVerifiedProfile = false,
    String? handle,
    HandleAvailability? availability,
    List<String>? quickPickHandles,
    bool? isCheckingHandle,
    bool? isSubmitting,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return AuthState(
      selectedMode: selectedMode ?? this.selectedMode,
      isSigningIn: isSigningIn ?? this.isSigningIn,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      verifiedProfile: clearVerifiedProfile
          ? null
          : (verifiedProfile ?? this.verifiedProfile),
      handle: handle ?? this.handle,
      availability: availability ?? this.availability,
      quickPickHandles: quickPickHandles ?? this.quickPickHandles,
      isCheckingHandle: isCheckingHandle ?? this.isCheckingHandle,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AuthState) return false;
    if (quickPickHandles.length != other.quickPickHandles.length) return false;
    for (var i = 0; i < quickPickHandles.length; i++) {
      if (quickPickHandles[i] != other.quickPickHandles[i]) return false;
    }
    return other.selectedMode == selectedMode &&
        other.isSigningIn == isSigningIn &&
        other.isAuthenticated == isAuthenticated &&
        other.verifiedProfile == verifiedProfile &&
        other.handle == handle &&
        other.availability == availability &&
        other.isCheckingHandle == isCheckingHandle &&
        other.isSubmitting == isSubmitting &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
        selectedMode,
        isSigningIn,
        isAuthenticated,
        verifiedProfile,
        handle,
        availability,
        Object.hashAll(quickPickHandles),
        isCheckingHandle,
        isSubmitting,
        errorMessage,
      );
}
