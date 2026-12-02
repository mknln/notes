import QtQuick
import QtQuick.Controls

// A note's Markdown, as it's saved, in a window of its own. It's read-only:
// notes are only edited in the editor, so they only hold the Markdown the app
// writes.
ApplicationWindow {
    id: root

    required property var notes
    property string noteId

    // Shows the note `id`, at half the size of `parentWindow`, over its middle.
    function showNote(id: string, parentWindow: Window) {
        noteId = id
        refresh()
        if (!visible) {
            transientParent = parentWindow
            width = parentWindow.width / 2
            height = parentWindow.height / 2
            x = parentWindow.x + (parentWindow.width - width) / 2
            y = parentWindow.y + (parentWindow.height - height) / 2
        }
        show()
        raise()
        requestActivate()
    }

    function refresh() {
        // Replacing the text would otherwise scroll back to the top.
        const contentY = flickable.contentY
        markdownText.text = notes.text(noteId)
        title = qsTr("%1 – Markdown").arg(notes.title(noteId))
        flickable.contentY = Math.min(contentY, Math.max(0, flickable.contentHeight - flickable.height))
    }

    // Follows the note as it's edited, and closes if it's deleted.
    Connections {
        target: root.notes
        enabled: root.visible

        function onDataChanged() {
            root.refresh()
        }
        function onRowsRemoved() {
            if (root.notes.indexOf(root.noteId) < 0)
                root.close()
        }
        function onModelReset() {
            if (root.notes.indexOf(root.noteId) < 0)
                root.close()
        }
    }

    Shortcut {
        sequences: [StandardKey.Close, "Esc"]
        onActivated: root.close()
    }

    Flickable {
        id: flickable
        anchors.fill: parent
        ScrollBar.vertical: ScrollBar {}

        TextArea.flickable: TextArea {
            id: markdownText
            readOnly: true
            selectByMouse: true
            textFormat: TextEdit.PlainText
            wrapMode: TextArea.Wrap
            padding: 12
            font.family: Qt.platform.os === "windows" ? "Consolas"
                       : Qt.platform.os === "osx" ? "Menlo" : "monospace"
        }
    }
}
