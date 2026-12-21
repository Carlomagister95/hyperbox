import QtQuick
import Hyperbox.Ui

// One key of one or more presses, as a row of keys shows it: each press its caps (Kbd), "then"
// between the presses (Settings › Keyboard):
//     KeyCaps { presses: ["G", "U"] }          // [G] then [U]
//     KeyCaps { presses: ["Ctrl Shift L"] }    // [Ctrl] [Shift] [L], or [⇧⌘L] on macOS
// `presses` are the keymap's hints of each press (the table's `presses`).
Row {
    id: root

    property var presses: []
    // 20: in a row of keys; 18: in a sentence.
    property int size: 20
    property color keyColor: Theme.surface
    property color textColor: size === 20 ? Theme.fg : Theme.fgMuted
    property color edgeColor: Theme.lineStrong
    property bool flat: false
    // The word between presses.
    property color thenColor: Theme.fgSubtle

    spacing: 0
    Accessible.role: Accessible.StaticText
    Accessible.name: presses.map(p => KeyLabel.text(p)).join(" " + qsTr("then") + " ")

    Repeater {
        model: root.presses
        delegate: Row {
            id: press
            required property string modelData
            required property int index
            spacing: 0
            // "then": 12 px, a 20 px line, 4 px on each side.
            Label {
                visible: press.index > 0
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: 4
                rightPadding: 4
                style: Theme.text.caption
                lineHeight: Theme.px(20)
                color: root.thenColor
                text: qsTr("then")
                Accessible.ignored: true
            }
            Kbd {
                anchors.verticalCenter: parent.verticalCenter
                keys: press.modelData
                size: root.size
                keyColor: root.keyColor
                textColor: root.textColor
                edgeColor: root.edgeColor
                flat: root.flat
                Accessible.ignored: true
            }
        }
    }
}
