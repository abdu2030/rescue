enum UserRole { guest, citizen, volunteer, responder, coordinator }

extension UserRoleText on UserRole {
  String get label => switch (this) {
    UserRole.guest => 'Guest reporter',
    UserRole.citizen => 'Citizen',
    UserRole.volunteer => 'Volunteer',
    UserRole.responder => 'Responder',
    UserRole.coordinator => 'Field coordinator',
  };

  String get note => switch (this) {
    UserRole.guest => 'Emergency reporting and safety instructions only.',
    UserRole.citizen => 'Report emergencies and follow public alerts.',
    UserRole.volunteer => 'Citizen tools with volunteer assistance context.',
    UserRole.responder =>
      'Assignments, field updates, mesh status, and alerts.',
    UserRole.coordinator =>
      'Field map, incidents, teams, alerts, and coordination.',
  };
}
