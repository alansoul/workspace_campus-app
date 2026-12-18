# Academics State, Timetable Matrix & Sync (`campus_mobile`)

Summary of client-side academic state management, curriculum credit helpers, and Gmail/Drive synchronization in the Flutter application.

## Architecture Overview

- **`AcademicsService` & `academicsServiceProvider`** (`lib/features/academics/data/services/academics_service.dart`):
  - `ChangeNotifier` exposed via Riverpod that coordinates all university endpoints: timetables, attendance tracking, campus notices, assignments, lab practicals, exams, notes, Lost & Found, and the 10-section student profile.
  - Tracks active matrix filters (`selectedBranch`, `selectedSemester`, `selectedBatch`, and `roomNo`, defaulting to `CSE`, semester `1`, `All`).
- **Cached Domain Collections**:
  - Holds typed lists (`TimetableDayModel`, `AttendanceSubjectModel`, `CampusNoticeModel`, `AssignmentModel`, `PracticalModel`, `ExamModel`, `DriveNoteModel`) hydrated on `fetchAll()` and refreshed when background sync completes.
- **Timetable, Credits & Authorized Media Verification**:
  - `TimetableDayModel.fromJson` filters out break/lunch entries cleanly, caps daily weekday lecture periods cleanly (`<= 8` periods), and computes dynamic `isToday` markers.
  - `computeIiitSubjectCredits` normalizes IIIT Semester-1 course credits to the `22`-credit baseline across reloads.
  - `buildAuthorizedFileUrl` routes external PDFs and attachments through the authenticated backend `/proxy-file` endpoint so mobile and desktop previews open reliably.
