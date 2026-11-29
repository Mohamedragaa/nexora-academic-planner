# UML / Design Diagrams (updated conceptual drafts; verify against deployed rules)

These drafts can help prepare the formal diagrams in a UML drawing tool such as Visio or diagrams.net. Confirm and update them against the final implemented scope.

## Use Case Diagram (conceptual)
```mermaid
flowchart LR
  Student([Student])
  Teacher([Teacher])
  Personal([Personal user])
  Admin([Administrator])
  Auth((Authenticate and verify email))
  Tasks((Manage role-scoped tasks))
  Courses((Manage courses and PDFs))
  Calendar((View schedules and reminders))
  AI((Use AI study or teaching tools))
  Classrooms((Create or join classrooms))
  Approval((Approve teacher accounts))
  Student --- Auth
  Student --- Tasks
  Student --- Courses
  Student --- Calendar
  Student --- AI
  Student --- Classrooms
  Teacher --- Auth
  Teacher --- Tasks
  Teacher --- Courses
  Teacher --- Calendar
  Teacher --- AI
  Teacher --- Classrooms
  Personal --- Auth
  Personal --- Tasks
  Personal --- Calendar
  Admin --- Approval
```

## Context Diagram (conceptual)
```mermaid
flowchart TB
  User[Student / Teacher / Personal user]
  System((Nexora / StudyFlow Flutter app))
  Firebase[(Firebase Auth and Firestore)]
  Appwrite[(Appwrite file storage)]
  AI[Firebase AI]
  Local[Device notifications and preferences]
  Admin[Trusted administrator]
  User -->|Authentication and planner actions| System
  System -->|User-scoped profile and planner data| Firebase
  System -->|Course PDF operations| Appwrite
  System -->|AI requests on supported platforms| AI
  System -->|Local reminders and settings| Local
  Admin -->|Teacher approval through protected function| Firebase
```

## High-Level Design
```mermaid
flowchart LR
  UI[Flutter screens and widgets] --> Logic[Screen and service logic]
  Logic --> Models[Task, lesson, and classroom models]
  Logic --> Auth[Firebase Authentication]
  Logic --> DB[(Firestore role-scoped data)]
  Logic --> Files[Appwrite PDF storage]
  Logic --> Local[Local notifications and preferences]
  Logic --> AI[Firebase AI on supported platforms]
  Admin[Admin callable function] --> DB
```

## Draft Data Model
```mermaid
classDiagram
  class UserProfile {
    +String uid
    +String userType
    +String teacherStatus
  }
  class Course {
    +String id
    +String name
  }
  class StudyTask {
    +String id
    +String title
    +DateTime dueDate
    +String type
    +TaskPriority priority
    +bool isDone
  }
  class LessonSchedule {
    +String id
    +String title
    +DateTime startsAt
    +DateTime endsAt
  }
  UserProfile "1" --> "0..*" Course : role workspace
  UserProfile "1" --> "0..*" StudyTask : role workspace
  UserProfile "1" --> "0..*" LessonSchedule : teacher workspace
  Course "1" --> "0..*" StudyTask : optional course link
```
