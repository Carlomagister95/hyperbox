import QtQuick
import QtQuick.Layouts
import Hyperbox.Ui

// Settings › Keyboard (artboards Settings2Keyboard*): every action of the keymap in groups, its
// built-in keys and the person's own. The person adds a key with the recorder under a row (Enter
// on the row, or its +), removes one with its ×, searches by name or by pressed keys, removes
// saved keys that did not load, and resets all. Every remove, move, replace and reset shows a
// toast with Undo (one level: KeymapEngine.undo).
ColumnLayout {
    id: root

    // The section page: the toast and the dialog sit over it.
    required property Item overlay
    property bool narrow: false

    readonly property alias words: words
    KeyboardWords { id: words }
    // The type of the caps and of "or" and "then", for the rows' line breaks (one pair for all).
    readonly property alias monoMetrics: monoMetrics
    readonly property alias captionMetrics: captionMetrics
    FontMetrics { id: monoMetrics; font: Theme.text.monoQuery.font }
    FontMetrics { id: captionMetrics; font: Theme.text.caption.font }
    readonly property var problems: Keymap.problems
    readonly property int ownCount: {
        let count = 0
        for (const id in Keymap.actions) count += Keymap.actions[id].keys.filter(k => !k.builtIn).length
        return count
    }
    readonly property bool wholeProblem: problems.length === 1
        && (problems[0].reason === "saved_unreadable" || problems[0].reason === "saved_too_long")

    // The action whose row records a key; "" for none.
    property string recordingAction: ""
    // Key search: the field takes pressed keys.
    property bool keySearch: false
    readonly property string query: keySearch ? "" : search.text.trim()
    readonly property string keyQuery: keySearch ? searchRecorder.keysText : ""
    // A key that a key search found no action for, after "Clear search": the next recorder starts
    // with it ([{ keys, hint }]).
    property var waiting: []
    // Esc is the page's: it ends a recording, a key search or a waiting key.
    readonly property bool wantsEsc: recordingAction !== "" || keySearch || waiting.length > 0 || resetDialog.visible

    readonly property alias search: search
    readonly property alias searchRecorder: searchRecorder
    readonly property alias toast: toast
    readonly property alias resetDialog: resetDialog
    readonly property alias problemsCard: problemsCard
    // Every row by its action, for the focus moves.
    property var rowFor: ({})
    property var rowOrder: []

    spacing: 0

    function register(row, order) {
        rowFor[row.action] = row
        const list = rowOrder.filter(r => r.row !== row)
        list.push({ row, order })
        list.sort((a, b) => a.order - b.order)
        rowOrder = list
    }
    function unregister(row) {
        if (rowFor[row.action] === row) delete rowFor[row.action]
        rowOrder = rowOrder.filter(r => r.row !== row)
    }

    // Text search: the start of a word of the label, or the start of a key's text. Key search:
    // a key that is the same press.
    function matches(action) {
        const keys = Keymap.actions[action]?.keys
        if (!keys) return false
        if (keySearch) return keyQuery === "" || keys.some(k => k.keys === keyQuery)
        if (query === "") return true
        const q = query.toLowerCase()
        const label = words.label(action).toLowerCase()
        return label.startsWith(q) || label.includes(" " + q) || keys.some(k => k.hint.toLowerCase().startsWith(q))
    }
    // The first group with a row on show: it sits 32 px under the search.
    readonly property int firstGroup: words.groups.findIndex(g => g.actions.some(a => matches(a)))
    readonly property int shownCount: {
        let count = 0
        for (const group of words.groups) count += group.actions.filter(a => matches(a)).length
        return count
    }

    // Up, Down, Home and End move between the rows on show, across the groups.
    function moveFocus(row, key) {
        const rows = rowOrder.map(r => r.row).filter(r => r.visible)
        const at = rows.indexOf(row)
        const target = key === Qt.Key_Home ? rows[0] : key === Qt.Key_End ? rows[rows.length - 1]
            : key === Qt.Key_Up ? rows[Math.max(0, at - 1)] : rows[Math.min(rows.length - 1, at + 1)]
        if (target) target.forceActiveFocus(Qt.TabFocusReason)
    }

    // Opens the recorder under `row`; only one is open at a time.
    function record(row, viaKeyboard) {
        if (recordingAction === row.action) return
        recordingAction = row.action
        const start = waiting
        waiting = []
        Qt.callLater(() => row.recorder.start(start))
    }
    // Ends a recording. `viaKeyboard`: true (Esc) or false (Cancel) moves the focus to the row;
    // undefined (another row was clicked, the page changed) leaves it.
    function cancelRecording(viaKeyboard) {
        if (recordingAction === "") return
        const row = rowFor[recordingAction]
        recordingAction = ""
        if (row && viaKeyboard !== undefined) row.forceActiveFocus(viaKeyboard ? Qt.TabFocusReason : Qt.MouseFocusReason)
    }
    // Enter kept a key: no toast; the focus goes to the row, never to a × (one more Enter must
    // not remove the key just saved).
    function keep(row, keys) {
        const answer = Keymap.add(row.action, keys)
        if (!answer.ok) return
        toast.close()
        recordingAction = ""
        row.forceActiveFocus(Qt.TabFocusReason)
    }
    // Move it here, Replace it, Replace them.
    function replace(row, keys) {
        const status = row.recorder.status
        const answer = Keymap.add(row.action, keys, true)
        if (!answer.ok) return
        recordingAction = ""
        const key = words.capOf(keys)
        if (status.offer === "move" && answer.removed.length === 1) {
            showToast(qsTr("Hyperbox moved %1 to %2").arg(key).arg(words.label(row.action)),
                      { action: answer.removed[0].action, keys: answer.removed[0].keys })
        } else {
            const parts = answer.removed.map(r => qsTr("%1 from %2").arg(words.cap(r.presses)).arg(words.label(r.action)))
            const removed = parts.length < 2 ? parts.join("") : parts.slice(0, -1).join(", ") + " " + qsTr("and") + " " + parts[parts.length - 1]
            showToast(qsTr("Hyperbox added %1 to %2 and removed %3").arg(key).arg(words.label(row.action)).arg(removed),
                      { action: answer.removed[0]?.action ?? "", keys: answer.removed[0]?.keys ?? "" })
        }
        row.forceActiveFocus(Qt.TabFocusReason)
    }
    function removeKey(row, keys, presses, index, viaKeyboard) {
        const answer = Keymap.remove(row.action, keys)
        if (!answer.ok) return
        showToast(qsTr("Hyperbox removed %1 from %2").arg(words.cap(presses)).arg(words.label(row.action)),
                  { action: row.action, row: true })
        const reason = viaKeyboard ? Qt.TabFocusReason : Qt.MouseFocusReason
        Qt.callLater(() => row.focusAfterRemove(index, reason))
    }
    function rowSettled(row) {}

    // The toast of the last act, and where its Undo puts the focus: { action, keys } (a key's ×),
    // { action, row } (the row), { problem } (a problem line's ×), { button } (an item).
    property var undoFocus: null
    function showToast(text, focus) {
        undoFocus = focus
        toast.keyMessage = text
        toast.message = words.plain(text)
        toast.show()
    }
    function undo(viaKeyboard) {
        if (!Keymap.undo()) return
        const focus = undoFocus
        const reason = viaKeyboard ? Qt.TabFocusReason : Qt.MouseFocusReason
        Qt.callLater(() => focusAfterUndo(focus, reason))
    }
    function focusAfterUndo(focus, reason) {
        if (!focus) return
        if (focus.button) {
            focus.button().forceActiveFocus(reason)
            return
        }
        if (focus.problem !== undefined) {
            problemsCard.removeButtonAt(focus.problem)?.forceActiveFocus(reason)
            return
        }
        const row = rowFor[focus.action]
        if (!row) return
        if (focus.row || !focus.keys) {
            row.forceActiveFocus(reason)
            return
        }
        // The restored key's × on its row, once the row shows it.
        Qt.callLater(() => row.focusKey(focus.keys, reason))
    }

    function removeProblem(position) {
        const problem = problems[position]
        const presses = problem.presses ?? []
        if (!Keymap.removeProblem(position)) return
        const text = presses.length > 0 ? qsTr("Hyperbox removed %1, a key that did not load").arg(words.cap(presses))
            : qsTr("Hyperbox removed a key that did not load")
        showToast(text, { problem: position })
        Qt.callLater(() => {
            const next = problemsCard.removeButtonAt(Math.min(position, problems.length - 1))
            if (next && problems.length > 0) next.forceActiveFocus(Qt.TabFocusReason)
            else search.input.forceActiveFocus(Qt.TabFocusReason)
        })
    }
    function clearProblems() {
        const count = problems.length
        Keymap.clearProblems()
        showToast(count === 1 ? qsTr("Hyperbox removed 1 key that did not load") : qsTr("Hyperbox removed %1 keys that did not load").arg(count),
                  { button: () => problemsCard.button })
        search.input.forceActiveFocus(Qt.TabFocusReason)
    }

    // Reset all: the dialog, then a toast with Undo.
    property Item resetButton: null
    function askReset(button) {
        resetButton = button
        resetDialog.open()
    }
    function resetAll() {
        const own = ownCount
        const kept = wholeProblem ? 0 : problems.length
        const whole = wholeProblem
        Keymap.resetAll()
        const text = whole && own === 0 ? qsTr("Hyperbox removed your saved keys")
            : kept > 0 ? qsTr("Hyperbox removed %1 keys").arg(own + kept)
            : own === 1 ? qsTr("Hyperbox removed 1 key of your own") : qsTr("Hyperbox removed %1 keys of your own").arg(own)
        const button = resetButton
        showToast(text, { button: () => whole && own === 0 ? problemsCard.button : button })
        search.input.forceActiveFocus(Qt.TabFocusReason)
    }
    // The reset dialog's list: each key of one's own, then the keys that did not load.
    readonly property var resetList: {
        // The person's keys in the order they were added (the saved form starts with them).
        const saved = KeymapEngine.saved === "" ? [] : JSON.parse(KeymapEngine.saved).slice(0, ownCount)
        const list = saved.map(entry => ({ presses: Keymap.pressesOf(entry.keys), text: words.label(entry.action) }))
        if (!wholeProblem)
            for (const problem of problems)
                list.push({ presses: problem.presses ?? [], text: problem.reason === "unknown_action" || !Keymap.actions[problem.action]
                    ? qsTr("An action this version of Hyperbox does not have (did not load)")
                    : qsTr("%1 (did not load)").arg(words.label(problem.action)) })
        return list
    }

    // Key search: the field claims keys as the recorder does; Esc ends it, the focus stays.
    function setKeySearch(on) {
        if (keySearch === on) return
        keySearch = on
        if (on) {
            cancelRecording()
            waiting = []
            searchRecorder.start([])
        } else {
            search.input.forceActiveFocus(Qt.OtherFocusReason)
        }
    }
    // "Clear search": the field is empty and has the focus; a key search with no match leaves
    // its key waiting for the next recorder.
    function clearSearch() {
        if (keySearch && shownCount === 0 && searchRecorder.presses.length > 0) waiting = searchRecorder.presses
        searchRecorder.presses = []
        search.text = ""
        keySearch = false
        search.input.forceActiveFocus(Qt.OtherFocusReason)
    }

    // A page change or a hidden page ends a recording with no line.
    onVisibleChanged: if (!visible) cancelRecording()

    KeyboardProblems {
        id: problemsCard
        visible: root.problems.length > 0
        Layout.topMargin: root.narrow ? 24 : 28
        problems: root.problems
        words: root.words
        onRemoveOne: position => root.removeProblem(position)
        onRemoveAll: root.clearProblems()
        onResetAll: root.askReset(problemsCard.button)
    }

    SearchField {
        id: search
        Layout.fillWidth: true
        Layout.topMargin: 28
        placeholderText: qsTr("Search actions and keys")
        clearable: true
        insetButtons: true
        keyMode: root.keySearch
        keyPresses: root.searchRecorder.pressHints
        forceState: root.keySearch && searchRecorder.activeFocus ? "focus" : ""
        onCleared: root.clearSearch()
        // Esc with a waiting key clears it; the focus stays.
        keyFilter: event => {
            if (event.key === Qt.Key_Escape && root.waiting.length > 0) {
                root.waiting = []
                return true
            }
            return false
        }
        trailing: [
            IconButton {
                id: keyButton
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                size: "sm"
                icon.name: "keyboard"
                text: qsTr("Search by keys")
                // On: the kit's pressed fill, the icon in fg.
                active: root.keySearch
                forceState: root.keySearch ? "active" : ""
                Accessible.checkable: true
                Accessible.checked: root.keySearch
                onClicked: root.setKeySearch(!root.keySearch)
            }
        ]

        KeyRecorder {
            id: searchRecorder
            refusals: false
            showField: false
            enabled: root.keySearch
            onCancelled: root.setKeySearch(false)
        }
    }

    KeyHint {
        visible: root.keySearch || root.waiting.length > 0
        Layout.fillWidth: true
        Layout.topMargin: 8
        text: root.keySearch ? qsTr("Press keys to find the actions that use them. %1 ends the key search.").arg(root.words.cap(["Esc"]))
            : qsTr("Select an action and press %1 to add %2. %3 clears this key.").arg(root.words.cap(["Enter"]))
                .arg(root.words.cap(root.waiting.map(p => p.hint))).arg(root.words.cap(["Esc"]))
    }

    // The groups: heading, sub line, then one card of rows. A group with no row on show hides.
    Repeater {
        model: root.words.groups.length
        delegate: ColumnLayout {
            id: group
            required property int index
            readonly property var data_: root.words.groups[index]
            readonly property var rows: data_.actions.filter(a => Keymap.actions[a] !== undefined)
            readonly property var shown: rows.filter(a => root.matches(a))
            visible: shown.length > 0
            Layout.fillWidth: true
            // 32 px under the search (its hint), 48 px between groups.
            Layout.topMargin: index === root.firstGroup ? 32 : 48
            spacing: 0
            Accessible.role: Accessible.Grouping
            Accessible.name: data_.name

            // The Settings group heading (17/24 at 500), its sub line 2 px under it (it names keys),
            // then the card 12 px under that.
            Label {
                Layout.fillWidth: true
                style: Theme.text.subtitle
                font.pixelSize: Theme.px(17)
                font.weight: 500
                lineHeight: Theme.px(24)
                color: Theme.fg
                text: group.data_.name
                Accessible.role: Accessible.Heading
            }
            KeyText {
                Layout.fillWidth: true
                Layout.maximumWidth: implicitWidth
                Layout.topMargin: 2
                style: Theme.text.row
                lineHeight: Theme.px(18)
                color: Theme.fgSubtle
                text: root.words.groupSub(group.data_)
            }
            SettingCard {
                Layout.topMargin: 12
                Repeater {
                    model: group.rows.length
                    delegate: KeyboardRow {
                        id: row
                        required property int index
                        action: group.rows[index]
                        page: root
                        words: root.words
                        visible: root.matches(action)
                        first: group.shown[0] === action
                        query: root.query
                        matchKeys: root.keyQuery
                        Component.onCompleted: root.register(row, group.index * 1000 + index)
                        Component.onDestruction: root.unregister(row)
                    }
                }
            }
        }
    }

    // No match: by name, or by keys (with Clear search, which keeps the key waiting). The kit
    // EmptyState's look, with keys in its words.
    SettingCard {
        visible: root.shownCount === 0
        Layout.topMargin: 32
        Item {
            Layout.fillWidth: true
            implicitHeight: empty.implicitHeight + 96
            ColumnLayout {
                id: empty
                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 48; leftMargin: 24; rightMargin: 24 }
                spacing: 8
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: 6
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: Theme.radiusLg
                    color: Theme.surfaceSelected
                    Icon {
                        anchors.centerIn: parent
                        name: root.keySearch ? "keyboard" : "search"
                        size: 20
                    }
                }
                KeyText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    Layout.maximumWidth: implicitWidth
                    horizontalAlignment: Text.AlignHCenter
                    style: Theme.text.heading
                    color: Theme.fg
                    keyTextColor: Theme.fg
                    text: root.keySearch ? qsTr("No action uses %1").arg(root.words.cap(root.searchRecorder.pressHints))
                        : qsTr("No action matches “%1”").arg(root.query)
                }
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: root.keySearch ? -1 : 360
                    spacing: 0
                    Repeater {
                        model: root.keySearch
                            ? [qsTr("Clear the search, then select an action and press %1.").arg(root.words.cap(["Enter"])),
                               qsTr("Hyperbox puts %1 in the recorder.").arg(root.words.cap(root.searchRecorder.pressHints))]
                            : [qsTr("Search by the action's name or by a key such as %1, or select the keyboard button and press the keys.").arg(root.words.cap(Keymap.presses("mail.selectDown")))]
                        delegate: KeyText {
                            required property string modelData
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillWidth: true
                            Layout.maximumWidth: implicitWidth
                            horizontalAlignment: Text.AlignHCenter
                            style: Theme.text.row
                            lineHeight: Theme.px(22)
                            color: Theme.fgMuted
                            text: modelData
                        }
                    }
                }
                Button {
                    visible: root.keySearch
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    size: "sm"
                    text: qsTr("Clear search")
                    onClicked: root.clearSearch()
                }
            }
        }
    }

    Toast {
        id: toast
        parent: root.overlay
        action: qsTr("Undo")
        onActionClicked: root.undo(toast.actionItem.visualFocus)
        onClosed: if (KeymapEngine.canUndo) Keymap.dropUndo()
    }

    Dialog {
        id: resetDialog
        parent: root.overlay
        danger: true
        readonly property int count: root.resetList.length
        readonly property bool unreadable: root.wholeProblem && root.ownCount === 0
        title: unreadable ? qsTr("Remove your saved keys?")
            : root.wholeProblem || root.problems.length === 0
                ? (root.ownCount === 1 ? qsTr("Remove your key?") : qsTr("Remove your %1 keys?").arg(root.ownCount))
            : qsTr("Remove your %1 keys and the %2 that did not load?").arg(root.ownCount).arg(root.problems.length)
        body: unreadable ? qsTr("Hyperbox cannot read them, so it cannot list them. Every action keeps its built-in keys.")
            : qsTr("Every action keeps its built-in keys.")
        confirmText: unreadable ? qsTr("Remove saved keys") : count === 1 ? qsTr("Remove 1 key") : qsTr("Remove %1 keys").arg(count)
        onAccepted: root.resetAll()
        onRejected: root.resetButton?.forceActiveFocus(Qt.TabFocusReason)
        fields: [
            GridLayout {
                visible: !resetDialog.unreadable && root.resetList.length > 0
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 16
                rowSpacing: 8
                Repeater {
                    model: resetDialog.unreadable ? 0 : root.resetList.length
                    delegate: KeyCaps {
                        required property int index
                        Layout.row: index
                        Layout.column: 0
                        Layout.minimumWidth: 64
                        presses: root.resetList[index]?.presses ?? []
                    }
                }
                Repeater {
                    model: resetDialog.unreadable ? 0 : root.resetList.length
                    delegate: Label {
                        required property int index
                        Layout.row: index
                        Layout.column: 1
                        Layout.fillWidth: true
                        style: Theme.text.row
                        lineHeight: Theme.px(20)
                        color: Theme.fgMuted
                        wrapMode: Text.WordWrap
                        text: root.resetList[index]?.text ?? ""
                    }
                }
            }
        ]
    }
}
