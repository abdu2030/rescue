import '../../l10n/texts.dart';

enum UserRole { guest, citizen, volunteer, responder, coordinator }

extension UserRoleText on UserRole {
  String label(RescueLocalizations texts) => switch (this) {
    UserRole.guest => texts.roleGuest,
    UserRole.citizen => texts.roleCitizen,
    UserRole.volunteer => texts.roleVolunteer,
    UserRole.responder => texts.roleResponder,
    UserRole.coordinator => texts.roleCoordinator,
  };

  String note(RescueLocalizations texts) => switch (this) {
    UserRole.guest => texts.roleGuestNote,
    UserRole.citizen => texts.roleCitizenNote,
    UserRole.volunteer => texts.roleVolunteerNote,
    UserRole.responder => texts.roleResponderNote,
    UserRole.coordinator => texts.roleCoordinatorNote,
  };
}
