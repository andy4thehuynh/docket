import XCTest
@testable import Docket

final class TaskItemTests: XCTestCase {
    func testNewTaskStartsInInbox() {
        let task = TaskItem.new(title: "Buy milk")
        XCTAssertTrue(task.id.hasPrefix("task::"))
        XCTAssertEqual(task.status, .inbox)
        XCTAssertEqual(task.createdAt, task.updatedAt)
        XCTAssertFalse(task.createdAt.isEmpty)
    }

    func testDocumentRoundTripLocksShape() {
        let task = TaskItem.new(title: "Write report")
        let data = task.documentData
        XCTAssertEqual(
            Set(data.keys),
            [
                "id", "title", "description", "project", "area", "tags",
                "attachments", "status", "scheduled", "due", "completed",
                "createdAt", "updatedAt",
            ]
        )
        XCTAssertTrue(data["project"] is NSNull)
        XCTAssertTrue(data["area"] is NSNull)
        XCTAssertEqual(data["tags"] as? [String], [])
        XCTAssertEqual(data["attachments"] as? [String], [])
        XCTAssertEqual(TaskItem(documentData: data), task)
    }

    func testSchedulingMovesInboxToActive() {
        var task = TaskItem.new(title: "Plan trip")
        task.setScheduled("2026-07-20")
        XCTAssertEqual(task.status, .active)
        task.setScheduled(nil)
        // Clearing does not send it back to inbox.
        XCTAssertEqual(task.status, .active)
    }

    func testToggleCompletedFlipsBetweenLogbookAndActive() {
        var task = TaskItem.new(title: "Ship it")
        task.toggleCompleted()
        XCTAssertEqual(task.status, .logbook)
        XCTAssertNotNil(task.completed)
        task.toggleCompleted()
        XCTAssertEqual(task.status, .active)
        XCTAssertNil(task.completed)
    }

    func testOverdueIsIndependentOfStatus() {
        var task = TaskItem.new(title: "Pay rent")
        task.due = "2026-07-10"
        XCTAssertTrue(task.isOverdue(today: "2026-07-19"))
        XCTAssertFalse(task.isOverdue(today: "2026-07-10"))
        task.due = nil
        XCTAssertFalse(task.isOverdue(today: "2026-07-19"))
    }

    func testMalformedDocumentIsRejectedNotCrashed() {
        XCTAssertNil(TaskItem(documentData: ["id": "task::x", "title": "no status"]))
    }

    func testDayStringsRoundTrip() {
        let day = "2026-07-19"
        let date = DateStrings.date(fromDay: day)
        XCTAssertNotNil(date)
        XCTAssertEqual(DateStrings.day(from: date!), day)
    }
}
