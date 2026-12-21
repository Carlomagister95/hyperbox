import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"
import "../../../ui/tests/support/reveal.js" as Scroll

// Run by crates/app/tests/qml.rs. Drag handles on Settings › Accounts:
// - each account row shows a drag handle when 2+ accounts exist;
// - clicking a handle does not open the account page, while clicking the row body still does;
// - dragging a handle reorders accounts and propagates immediately to MailService, Settings,
//   the mail sidebar, Compose "From" accounts, G 1 shortcut, and Calendar;
// - keyboard Up/Down on a focused handle reorders and preserves focus on that account's handle;
// - pressing Escape during a drag cancels without changing order;
// - with 1 account left, the drag handle is hidden.
Item {
    id: test
    readonly property bool busy: driver.busy

    function check(ok, what) {
        if (!ok) console.error("FAIL: " + what)
    }
    function findBy(item, match) {
        for (const c of item.children) {
            if (c.visible && match(c)) return c
            const found = findBy(c, match)
            if (found) return found
        }
        return null
    }
    function findAll(item, match, out = []) {
        for (const c of item.children) {
            if (c.visible && match(c)) out.push(c)
            findAll(c, match, out)
        }
        return out
    }
    function find(item, text) {
        return findBy(item, c => c.clicked !== undefined && (c.text === text || c.Accessible.name === text))
    }
    function click(item) {
        check(item !== null && item !== undefined, "a control to click")
        if (item) Scroll.reveal(item)
        if (item) events.mouseClick(item, item.width / 2, item.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
    }
    function accounts() {
        return JSON.parse(MailService.accountsJson)
    }
    function accountIds() {
        return accounts().map(a => a.id)
    }
    function accountRows() {
        return test.pages.accountList.children[0].children.filter(c => c.objectName === "accountRow")
    }
    function dragHandles() {
        return findAll(test.pages.accountList, c => c.objectName === "accountDragHandle")
    }
    function dragHandleOf(row) {
        return findBy(row, c => c.objectName === "accountDragHandle")
    }
    function sameIds(a, b) {
        return JSON.stringify(a) === JSON.stringify(b)
    }

    Main {
        id: main
        width: 1280
        height: 800
        TestEvent { id: events }
    }

    readonly property var shell: main.contentItem.children[0].children.find(c => c.item && c.item.compose)?.item ?? null
    readonly property var settings: main.contentItem.children[0].children.find(c => c.item && c.item.removeDialog)?.item ?? null
    readonly property var calendar: main.contentItem.children[0].children.find(c => c.item && c.item.objectName === "calendarWeekPage")?.item
        ?? main.contentItem.children[0].children.find(c => c.item && c.item.weekModel !== undefined)?.item ?? null
    readonly property var pages: settings ? settings.pages : null
    readonly property var page: pages ? pages.accountPage : null
    property var initialIds: []
    property var draggedIds: []
    property var keyboardIds: []

    StepDriver {
        id: driver
        windows: [main]
        timeout: 4000
        steps: [
            { what: "the inbox loads with 3 demo accounts",
              until: () => test.shell !== null && main.visible && test.accounts().length >= 3 && test.shell.sidebarAccounts.length >= 3,
              then: () => {
                  test.initialIds = test.accountIds()
                  test.click(test.find(main.contentItem, "Settings"))
              } },
            { what: "Settings opens",
              until: () => test.settings !== null && test.settings.visible && !test.pages.stack.busy,
              then: () => test.click(test.find(test.settings.nav, "Accounts")) },
            { what: "Accounts shows drag handles on every row",
              until: () => test.pages.accountList.visible && !test.pages.stack.busy && test.accountRows().length >= 3,
              then: () => {
                  const handles = test.dragHandles()
                  check(handles.length === test.initialIds.length, "one drag handle per account, got " + handles.length)
                  // Clicking the drag handle without moving must not open the account page.
                  test.click(handles[0])
              } },
            { what: "clicking a drag handle does not open the account page",
              until: () => test.pages.accountList.visible && !test.page.visible,
              then: () => {
                  check(!test.page.visible, "account page stayed closed after clicking handle")
                  // Clicking the row body still opens the account page.
                  const row = test.accountRows()[0]
                  events.mouseClick(row, 160, row.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
              } },
            { what: "clicking the row body still opens its account page",
              until: () => test.page.visible && !test.pages.stack.busy,
              then: () => test.click(test.findBy(test.page, c => c.clicked !== undefined && c.title === undefined && c.text === "Accounts")) },
            { what: "back on Accounts, drag row 0 below row 2",
              until: () => test.pages.accountList.visible && !test.page.visible && !test.pages.stack.busy,
              then: () => {
                  const rows = test.accountRows()
                  const handle = test.dragHandleOf(rows[0])
                  check(handle !== null, "first row drag handle exists")
                  const start = handle.mapToItem(main.contentItem, handle.width / 2, handle.height / 2)
                  const target = rows[2].mapToItem(main.contentItem, handle.width / 2, rows[2].height * 0.8)
                  test.draggedIds = [test.initialIds[1], test.initialIds[2], test.initialIds[0]]
                  events.mousePress(main.contentItem, start.x, start.y, Qt.LeftButton, Qt.NoModifier, -1)
                  events.mouseMove(main.contentItem, start.x, start.y + 10, -1, Qt.LeftButton, Qt.NoModifier)
                  events.mouseMove(main.contentItem, start.x, (start.y + target.y) / 2, -1, Qt.LeftButton, Qt.NoModifier)
                  events.mouseMove(main.contentItem, start.x, target.y, -1, Qt.LeftButton, Qt.NoModifier)
                  events.mouseRelease(main.contentItem, start.x, target.y, Qt.LeftButton, Qt.NoModifier, -1)
              } },
            { what: "drag reorder propagates to MailService, Settings, sidebar, and Compose",
              until: () => test.sameIds(test.accountIds(), test.draggedIds)
                  && test.sameIds(test.shell.sidebarAccounts.map(a => a.id), test.draggedIds)
                  && test.sameIds(test.shell.compose.accounts.map(a => a.id), test.draggedIds),
              then: () => {
                  const rowIds = test.accountRows().map(r => r.modelData.id)
                  check(test.sameIds(rowIds, test.draggedIds), "Settings rows match dragged order: " + JSON.stringify(rowIds))
                  // Keyboard reorder: focus row 2's handle and press Up to move it to index 1.
                  const handle = test.dragHandleOf(test.accountRows()[2])
                  check(handle !== null, "third row drag handle exists")
                  test.keyboardIds = [test.draggedIds[0], test.draggedIds[2], test.draggedIds[1]]
                  handle.forceActiveFocus(Qt.TabFocusReason)
                  events.keyClick(Qt.Key_Up, Qt.NoModifier, -1)
              } },
            { what: "keyboard Up reorders and preserves focus on the moved handle",
              until: () => test.sameIds(test.accountIds(), test.keyboardIds)
                  && test.sameIds(test.shell.sidebarAccounts.map(a => a.id), test.keyboardIds)
                  && main.activeFocusItem === test.dragHandleOf(test.accountRows()[1]),
              then: () => {
                  check(test.accountRows()[1].modelData.id === test.keyboardIds[1], "moved row is at index 1")
                  // Keyboard Down on row 1 moves it back down to index 2, preserving focus.
                  events.keyClick(Qt.Key_Down, Qt.NoModifier, -1)
              } },
            { what: "keyboard Down reorders back and preserves focus",
              until: () => test.sameIds(test.accountIds(), test.draggedIds)
                  && main.activeFocusItem === test.dragHandleOf(test.accountRows()[2]),
              then: () => {
                  // Drag row 1 UP above row 0 so the final order is completely reversed from initial.
                  const rows = test.accountRows()
                  const handle = test.dragHandleOf(rows[1])
                  const start = handle.mapToItem(main.contentItem, handle.width / 2, handle.height / 2)
                  const target = rows[0].mapToItem(main.contentItem, handle.width / 2, rows[0].height * 0.2)
                  test.keyboardIds = [test.draggedIds[1], test.draggedIds[0], test.draggedIds[2]]
                  check(!test.sameIds(test.keyboardIds, test.initialIds), "final order differs from initial")
                  events.mousePress(main.contentItem, start.x, start.y, Qt.LeftButton, Qt.NoModifier, -1)
                  events.mouseMove(main.contentItem, start.x, start.y - 10, -1, Qt.LeftButton, Qt.NoModifier)
                  events.mouseMove(main.contentItem, start.x, target.y, -1, Qt.LeftButton, Qt.NoModifier)
                  events.mouseRelease(main.contentItem, start.x, target.y, Qt.LeftButton, Qt.NoModifier, -1)
              } },
            { what: "drag UP reorders row 1 to top, then test Escape cancel",
              until: () => test.sameIds(test.accountIds(), test.keyboardIds)
                  && test.sameIds(test.shell.sidebarAccounts.map(a => a.id), test.keyboardIds),
              then: () => {
                  // Drag row 0 down, then press Escape to cancel: order must stay unchanged.
                  const rows = test.accountRows()
                  const handle = test.dragHandleOf(rows[0])
                  const start = handle.mapToItem(main.contentItem, handle.width / 2, handle.height / 2)
                  const target = rows[2].mapToItem(main.contentItem, handle.width / 2, rows[2].height * 0.8)
                  handle.forceActiveFocus(Qt.TabFocusReason)
                  events.mousePress(main.contentItem, start.x, start.y, Qt.LeftButton, Qt.NoModifier, -1)
                  events.mouseMove(main.contentItem, start.x, target.y, -1, Qt.LeftButton, Qt.NoModifier)
                  events.keyClick(Qt.Key_Escape, Qt.NoModifier, -1)
                  events.mouseRelease(main.contentItem, start.x, target.y, Qt.LeftButton, Qt.NoModifier, -1)
              } },
            { what: "Escape cancels drag without changing order, then return to mail",
              until: () => test.sameIds(test.accountIds(), test.keyboardIds),
              then: () => {
                  check(test.sameIds(test.accountIds(), test.keyboardIds), "order unchanged after Esc cancel")
                  test.click(test.find(main.contentItem, "Back to mail"))
              } },
            { what: "mail returns and account 1 shortcut target opens the new first account",
              until: () => test.shell.visible && !test.settings.visible && test.shell.mailKeys,
              then: () => {
                  test.shell.goAccount(0)
              } },
            { what: "account 1 selects the reordered first account",
              until: () => test.shell.scope === test.keyboardIds[0],
              then: () => {
                  check(test.shell.scope === test.keyboardIds[0], "account 1 opened new first account " + test.keyboardIds[0] + ", got " + test.shell.scope)
                  test.click(test.find(main.contentItem, "Calendar"))
              } },
            { what: "Calendar sidebar reflects the reordered account order",
              until: () => {
                  const side = test.findBy(main.contentItem, c => c.objectName === "calendarWeekSidebar")
                  if (!side || !side.visible) return false
                  const keys = side.accounts.map(a => a.key)
                  const expected = test.keyboardIds.map(id => "a:" + id)
                  return JSON.stringify(keys) === JSON.stringify(expected)
              },
              then: () => {
                  test.click(test.find(main.contentItem, "Settings"))
              } },
            { what: "Settings reopens on Accounts, remove two demo accounts to verify single-account hiding",
              until: () => test.settings.visible && test.pages.accountList.visible,
              then: () => {
                  MailService.removeAccount(test.keyboardIds[2])
                  MailService.removeAccount(test.keyboardIds[1])
              } },
            { what: "drag handle hides when fewer than two accounts remain",
              until: () => test.accounts().length === 1 && test.accountRows().length === 1 && test.dragHandles().length === 0,
              then: () => {
                  check(test.dragHandles().length === 0, "no drag handle with 1 account")
                  check(!test.accountRows()[0].dragHandleVisible, "dragHandleVisible is false with 1 account")
              } },
        ]
    }
}
