# Test Cases (Draft — execute on the target build and record actual results)

| ID | Scenario | Steps | Expected Result | Actual Result | Status |
|---|---|---|---|---|---|
| TC-01 | Add a valid task | Open Tasks, Add task, enter title, choose course/type/date, Save | Task appears in task list | Record after run | Not Executed |
| TC-02 | Empty task title | Add task, leave title empty, Save | Validation message appears; task is not saved | Record after run | Not Executed |
| TC-03 | Complete a task | Toggle checkbox on a task | Task becomes completed and dashboard count updates | Record after run | Not Executed |
| TC-04 | Delete a task | Long-press a task and confirm deletion | Task disappears from list | Record after run | Not Executed |
| TC-05 | Cancel deletion | Long-press a task and cancel | Task remains in list | Record after run | Not Executed |
| TC-06 | View courses | Open Courses | Courses and pending-task counts appear | Record after run | Not Executed |
| TC-07 | Due-date ordering | Create tasks with different due dates | Tasks are shown in ascending due-date order | Record after run | Not Executed |
| TC-08 | Authentication gate | Sign out, then open the app | Sign-in screen appears; planner data is not shown | Record after run | Not Executed |
| TC-09 | Email verification gate | Sign in with an unverified account | Verification screen appears; planner remains unavailable | Record after run | Not Executed |
| TC-10 | Role-scoped tasks | Create tasks in two role workspaces for one account | Each role shows only its own task collection | Record after run | Not Executed |
| TC-11 | Teacher approval | Attempt classroom creation as pending, then approved teacher | Pending account is denied; approved account can create a classroom | Approved teacher created classroom `fdsf` (`sdf`) in emulator | Passed |
| TC-12 | Classroom invitation | Join with a valid code, then try an invalid code | Valid code creates membership; invalid code is rejected | Valid code joined the classroom; invalid 16-character input showed a clear rejection message without a Flutter error screen | Passed |
| TC-13 | PDF upload failure cleanup | Cause metadata save to fail after upload in a controlled test environment | Newly uploaded object is cleaned up; failure is reported | Record after run | Not Executed |
| TC-14 | Sign-out session cleanup | Sign out while online and while Appwrite is unavailable | Firebase signs out in both cases; stale storage session is not reused on next login | Record after run | Not Executed |
| TC-15 | Open classroom | Tap a classroom card as an active member | Classroom workspace opens with Stream and Materials tabs | Joined classroom opened with Stream and Materials tabs | Passed |
| TC-16 | Publish announcement | As the approved classroom owner, publish a title and message | Announcement appears in Stream for active members | Teacher published `Test announcement`; student confirmed it appeared in Stream | Passed |
| TC-17 | Share material link | As the approved classroom owner, share a title and HTTPS link | Link appears in Materials and can be copied by members | Record after run | Not Executed |
| TC-18 | Restrict classroom posting | Attempt to publish as a student or inactive member | Firestore Rules deny the write | Record after run | Not Executed |
| TC-19 | Restrict approval console | Sign in as a non-admin account | Admin approval screen and admin callables remain inaccessible | Record after run | Not Executed |
| TC-20 | Approve teacher | Sign in as admin, approve a pending teacher | Backend records approval and teacher account can enter teacher workspace | Admin approval opened the teacher workspace | Passed |
| TC-21 | Reject teacher | Sign in as admin, reject a pending teacher | Backend records rejection and teacher account sees the rejected status | Record after run | Not Executed |
| TC-22 | Course major and phase | Add or edit a course with a major and academic phase | Major and phase appear on the course card and major search finds the course | Record after run | Not Executed |
| TC-23 | Premium extra semester | Save a regular semester without Premium; try Extra semester without Premium, with active Premium, and after Premium expires | Regular semesters remain available; Extra semester is allowed only while Premium is active | Firestore Emulator: regular semester allowed, Extra semester denied without Premium, allowed while active, and denied after expiry; command exited with code 0 | Passed |
| TC-24 | Paid PDF test purchase | Seed a published priced PDF, simulate purchase as a student, and open it through Storage Rules | Test flow charges nothing, creates a server-side entitlement, and grants download access | Firestore and Storage Emulator: callable created a `source=test` entitlement with `charged=false`; buyer downloaded, unentitled user was denied, repeat purchase was idempotent, and active Premium included the file | Passed |
| TC-25 | Paid PDF access control | Try downloading without a purchase or active Premium; repeat with access | Storage Rules deny the first download and allow the entitled download | Emulator rules test denied access with no entitlement and allowed it with active Premium or individual purchase | Passed |
| TC-26 | Premium test trial is one-time | Start the 7-day test trial, request it again while active, expire it in the emulator, then request another trial | The first trial is granted for 7 days; an active request does not extend it; a second trial after expiry is rejected | Auth and Firestore Emulator: first grant was 7 days, active retry did not extend expiry, expired retry was rejected and the original trial start time remained unchanged | Passed |
| TC-27 | Test billing disabled by default | Call the PDF purchase and Premium trial functions without `TEST_BILLING_ENABLED=true` | Both calls are rejected before any entitlement write | Direct callable test: both functions returned `failed-precondition` with test billing unset | Passed |
| TC-28 | Premium access expires | Give a test account an expired Premium entitlement and attempt to download an unpurchased paid PDF | Storage Rules deny the download after the Premium expiry | Emulator rules test denied download with an expired Premium claim | Passed |
| TC-29 | Individual purchase survives Premium expiry | Purchase a PDF individually, allow Premium to expire, then attempt to download that PDF | Download remains allowed because the individual purchase entitlement remains active | Emulator rules test allowed download using an individual purchase entitlement without an active Premium claim | Passed |

The statuses above record manual emulator runs. The existing `test/widget_test.dart` still contains an old app-start smoke test and should be replaced with tests using initialized/mock Firebase dependencies before treating it as automated evidence; no automated test run is claimed here.
