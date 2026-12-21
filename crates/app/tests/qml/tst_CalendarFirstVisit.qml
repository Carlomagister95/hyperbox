import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// The calendar page is made at the first visit, not at start: hidden, its items were four fifths
// of the window's, and their memory stayed for the whole session of a person who reads mail only.
Item {
    id: test
    readonly property bool busy: driver.busy
    property var main
    property real ready: 0
    Component { id: windowComponent; Main {} }
    Component.onCompleted: main = windowComponent.createObject(test)

    function find(item, predicate) {
        if (!item) return null
        if (predicate(item)) return item
        for (const child of item.children) {
            const found = find(child, predicate)
            if (found) return found
        }
        return null
    }
    function loader() { return find(main.contentItem, item => item.objectName === "calendarLoader") }
    function shell() { return find(main.contentItem, item => item.item?.listPane)?.item }

    StepDriver {
        id: driver
        windows: test.main ? [test.main] : []
        timeout: 8000
        steps: [
            { what: "the mail shows", until: () => !!test.shell()?.mailboxChosen, then: () => test.ready = Date.now() },
            // Long after the mail showed: a page made "a moment later" is still made at start.
            { what: "three seconds of mail", until: () => Date.now() - test.ready >= 3000, then: () => {
                if (test.loader().item || test.loader().status !== Loader.Null)
                    driver.fail("the calendar page was made before its first visit")
                test.main.showWorkspace(true)
            } },
            { what: "the first visit makes the page and shows it", until: () => test.main.displayingCalendar && !!test.loader().item }
        ]
    }
}
