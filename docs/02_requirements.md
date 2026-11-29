# Requirements Engineering and Analysis (Draft; align final evidence with the delivered build)

## Functional Requirements
- FR-01: The system shall authenticate users with email and password and require email verification before opening the planner.
- FR-02: The system shall let each account select one supported experience: student, teacher, or personal.
- FR-03: The system shall create, edit, complete, filter, sort, and delete tasks in the signed-in user's selected role workspace.
- FR-04: The system shall let users manage courses and associate academic tasks and course materials with them.
- FR-05: The system shall provide role-appropriate dashboards, calendars, and navigation.
- FR-06: The system shall support local task reminders and, in the teacher experience, lesson schedules and reminders.
- FR-07: The system shall support uploading, listing, opening, and deleting course PDFs through authenticated file storage.
- FR-08: The system shall provide AI assistance and related study/teaching tools on platforms supported by the configured SDKs.
- FR-09: The system shall let approved teachers create academic classrooms and let users join with an invitation code, subject to server-side rules.
- FR-10: The system shall allow only an administrator-authorized backend operation to change teacher approval status.
- FR-11: The system shall show pending teacher applications only to accounts with the administrator custom claim and let those administrators approve or reject through protected callable functions.
- FR-12: The system shall keep non-approved teacher accounts on a status screen until the profile status changes to approved.
- FR-13: Users shall assign each course to a major and an academic phase; selecting the extra semester requires active Premium access.
- FR-14: Approved teachers shall publish PDF-only paid course materials with a major and EGP price; students shall need a purchase entitlement or active Premium access to download them.
- FR-15: The app shall support a one-time seven-day Premium test trial and simulated PDF purchases without collecting money; simulated billing shall be disabled unless explicitly enabled for a test deployment.
- FR-16: While a paid Premium subscription is active, students shall be able to access all published teacher PDFs and the extra semester; individually purchased PDF entitlements shall remain available after Premium expires.

## Non-Functional Requirements (to be finalized)
- NFR-01 Usability: Common task actions should be reachable through clear, labeled controls.
- NFR-02 Reliability: Invalid task titles should be rejected with a validation message.
- NFR-03 Maintainability: Keep persistence, authentication, notification, and file-storage operations in services, and split oversized screens as the feature set stabilizes.
- NFR-04 Privacy: Firestore and Appwrite access must be scoped to the signed-in identity and enforced by server-side rules/permissions, not client checks alone.
- NFR-05 Performance: Agree on a measurable response-time target with the supervisor and validate it during testing.
- NFR-06 Access control: Paid PDF downloads and Premium-only course phases shall be validated by Firebase Functions and Security Rules, not by client UI state alone.

## Stakeholders
- Primary: university students.
- Secondary: project supervisor and project development team.

## Assumptions
- Users have access to a compatible Android or iOS device.
- Users enter accurate course and deadline information.
- The repository contains a multi-role Firebase-backed implementation; the final deployment's rules and platform configuration must be verified separately.

## Known scope limits to confirm
- The AI assistant is disabled on web by the current platform guard.
- Notifications are local device notifications; no server push-notification workflow is present in the reviewed source.
- University timetable synchronization and grade/GPA calculation are not established by the reviewed implementation.
- Paid PDF purchases and Premium trials are test-only; no live payment provider or website is included. Future Premium benefits such as advanced AI tools are planned possibilities and are not included in the current implementation.
