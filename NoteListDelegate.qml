import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ItemDelegate {
    id: root

    required property string noteId
    required property string title
    required property string preview
    required property date modified
    required property bool pinned
    required property bool selected

    // Clicked with the left button. `modifiers` are the keys held, for
    // Ctrl+click and Shift+click selection; ItemDelegate's clicked() doesn't
    // say.
    signal selectRequested(string noteId, int modifiers)
    signal contextMenuRequested(string noteId, string title)

    width: ListView.view.width
    // The list keeps the focus, for its keys, rather than the clicked note.
    focusPolicy: Qt.NoFocus
    highlighted: selected

    function formatModified(when) {
        const now = new Date()
        if (when.toDateString() === now.toDateString())
            return Qt.formatTime(when, Locale.ShortFormat)
        return Qt.formatDate(when, Locale.ShortFormat)
    }

    contentItem: ColumnLayout {
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Label {
                Layout.fillWidth: true
                text: root.title
                elide: Text.ElideRight
            }
            Label {
                visible: root.pinned
                text: "📌"
                Accessible.name: qsTr("Pinned")
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Label {
                text: root.formatModified(root.modified)
                opacity: 0.7
            }
            Label {
                Layout.fillWidth: true
                text: root.preview
                elide: Text.ElideRight
                opacity: 0.7
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: root.selectRequested(root.noteId, point.modifiers)
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: root.contextMenuRequested(root.noteId, root.title)
    }
}
