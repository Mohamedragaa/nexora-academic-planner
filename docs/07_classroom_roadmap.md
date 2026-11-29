# Academic Classrooms Roadmap

## Current classroom features

- Approved teachers can create classrooms and share a high-entropy join code.
- Students can join with a valid code; membership records are indexed under each user's profile.
- Classroom cards open a workspace with a live announcement stream and a materials tab.
- Classroom owners can publish announcements and share HTTPS material links.
- Active classroom members can read classroom posts. Firestore Rules must be merged and deployed before these operations work against Firebase.

## Recommended next phases

1. Assignments: teacher instructions, due date, attachments, draft/published state.
2. Student work: submit text/files, resubmit, and see submitted/returned/late status.
3. Review and grades: rubric or points, teacher feedback, return work to student.
4. People: roster, remove member, and teacher controls.
5. Class lifecycle: rotate/revoke invitation code, archive/restore classroom.
6. Notifications: new post, assignment, approaching deadline, and returned work.

## Data and access principles

- Keep existing `academicClassrooms/{classroomId}`, `members`, `classroomJoinCodes`, and per-user `classroomMemberships` paths.
- Keep new stream content under `academicClassrooms/{classroomId}/posts`.
- Keep assignment and submission data under the classroom so Firestore Rules can compare the classroom owner and the signed-in student.
- Never trust client role checks as authorization; enforce owner/member/student access in Firestore Rules.
- Store actual uploaded files in a storage service with per-classroom read permissions. Do not make teacher uploads public just to share them with students.

## Not included yet

The current materials tab shares HTTPS links only. Direct PDF upload, assignment submission, comments, grading, roster management, and classroom notifications are future phases.
