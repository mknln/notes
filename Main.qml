pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

ApplicationWindow {
    id: window

    // Notes are tracked by id rather than row, because editing a note moves
    // it to the top of the list.
    property string currentId: notesModel.idAt(0)
    // The note shown on its own while "Isolate Note" is on, or empty. While
    // it's set, nothing shows other notes, e.g. while sharing the screen: the
    // note list only has this note, and searching and moving between notes
    // stay within it. It's set even if the note is deleted, until the user
    // shows all notes again.
    property string isolatedId
    // The notes that match the search and may be shown.
    readonly property var searchMatches: isolatedId
            ? notesModel.matchingIds.filter(id => id === isolatedId)
            : notesModel.matchingIds

    // The window is sized and shown in Component.onCompleted.
    title: qsTr("Notes")

    function newNote() {
        currentId = notesModel.createNote()
        // The new note is isolated in place of the old one, so the list
        // stays hidden.
        if (isolatedId)
            isolatedId = currentId
        editor.forceActiveFocus()
    }

    function isolateNote(id) {
        selectOnly(id)
        isolatedId = id
    }

    function showAllNotes() {
        isolatedId = ""
        noteList.positionViewAtIndex(notesModel.indexOf(currentId), ListView.Contain)
    }

    // Asks to delete the notes with `ids`, after confirming.
    function requestDelete(ids) {
        if (ids.length === 0)
            return
        deleteDialog.noteIds = ids
        deleteDialog.noteTitle = notesModel.title(ids[0])
        deleteDialog.open()
    }

    function noteCount(count) {
        return count === 1 ? qsTr("1 note") : qsTr("%1 notes").arg(count)
    }

    function showMessage(title, text) {
        messageDialog.title = title
        messageDialog.text = text
        messageDialog.open()
    }

    function exportNotes() {
        exportDialog.selectedFile = exportDialog.currentFolder + "/"
                + qsTr("Notes %1.zip").arg(Qt.formatDate(new Date(), "yyyy-MM-dd"))
        exportDialog.open()
    }

    function importNotes(file) {
        const result = notesModel.importNotes(file)
        if (result.error) {
            showMessage(qsTr("Import Failed"), result.error)
            return
        }
        if (!currentId && !isolatedId)
            currentId = notesModel.idAt(0)
        const lines = []
        if (result.added > 0)
            lines.push(qsTr("%1 added").arg(noteCount(result.added)))
        if (result.updated > 0)
            lines.push(qsTr("%1 updated").arg(noteCount(result.updated)))
        if (result.skipped > 0)
            lines.push(qsTr("%1 already up to date").arg(noteCount(result.skipped)))
        showMessage(qsTr("Import Complete"), lines.join("\n"))
    }

    // Moves to the note `step` rows away from the current one in the list, if
    // there is one, scrolling the list to show it.
    function selectAdjacentNote(step) {
        const row = notesModel.indexOf(currentId) + step
        if (row < 0 || row >= notesModel.count)
            return
        currentId = notesModel.idAt(row)
        noteList.positionViewAtIndex(row, ListView.Contain)
    }

    // The notes selected in the list, which Delete applies to. The current
    // note, shown in the editor, is always one of them. Any change of the
    // current note, other than by the functions below, selects only it.
    property var selectedIds: []
    // Where a Shift+click or Shift+arrow range starts: the last note clicked
    // or moved to without Shift.
    property string anchorId
    // Set while the functions below change the current note, so the
    // selection they set isn't reset.
    property bool keepSelection: false

    function setCurrentKeepingSelection(id) {
        keepSelection = true
        currentId = id
        keepSelection = false
    }

    // Selects only the note `id` and makes it current, as a plain click does.
    function selectOnly(id) {
        currentId = id
        selectedIds = id ? [id] : []
        anchorId = id
    }

    // Adds the note `id` to the selection, or removes it, as Ctrl+click does.
    // The last selected note can't be removed: something is always current.
    function toggleSelected(id) {
        const index = selectedIds.indexOf(id)
        if (index < 0) {
            selectedIds = selectedIds.concat([id])
            setCurrentKeepingSelection(id)
        } else if (selectedIds.length > 1) {
            const ids = selectedIds.filter(selected => selected !== id)
            selectedIds = ids
            if (id === currentId)
                setCurrentKeepingSelection(ids[ids.length - 1])
        }
        anchorId = id
    }

    // Selects the notes from the anchor to the note `id`, in list order, and
    // makes `id` current, as Shift+click does.
    function selectRange(id) {
        let from = notesModel.indexOf(anchorId)
        const to = notesModel.indexOf(id)
        if (from < 0) {
            from = to
            anchorId = id
        }
        const ids = []
        for (let row = Math.min(from, to); row <= Math.max(from, to); ++row)
            ids.push(notesModel.idAt(row))
        selectedIds = ids
        setCurrentKeepingSelection(id)
    }

    function clickNote(id, modifiers) {
        if (modifiers & Qt.ShiftModifier)
            selectRange(id)
        else if (modifiers & Qt.ControlModifier)
            toggleSelected(id)
        else
            selectOnly(id)
    }

    // Moves to the note at `row` in the list, or the nearest one there is,
    // scrolling the list to show it. With `extend`, selects the range from
    // the anchor to it, as with Shift+arrows; otherwise only it.
    function moveInList(row, extend) {
        if (notesModel.count === 0)
            return
        row = Math.max(0, Math.min(notesModel.count - 1, row))
        const id = notesModel.idAt(row)
        if (extend)
            selectRange(id)
        else
            selectOnly(id)
        noteList.positionViewAtIndex(row, ListView.Contain)
    }

    // Zooms the editor's text by `step`, e.g. 0.1 for 10% bigger, within the
    // zoom slider's range. Rounded to the slider's steps, so repeated steps
    // don't drift.
    function zoomBy(step) {
        const zoom = Math.round((settings.zoom + step) * 10) / 10
        settings.zoom = Math.max(zoomSlider.from, Math.min(zoomSlider.to, zoom))
    }

    // Moves to the next (step 1) or previous (step -1) note that contains the
    // search text, or stays on the current note if it's the only one, and
    // shows the first match in it.
    function findNote(step) {
        const id = isolatedId ? (searchMatches.length > 0 ? isolatedId : "")
                              : notesModel.adjacentMatch(currentId, step)
        if (!id)
            return
        currentId = id
        noteList.positionViewAtIndex(notesModel.indexOf(id), ListView.Contain)
        showFirstMatch()
    }

    // Puts the editor's cursor at the first match in the current note, which
    // scrolls it into view.
    function showFirstMatch() {
        const position = searchHighlighter.firstMatch()
        if (position >= 0)
            editor.cursorPosition = position
    }

    function setSearchText(text) {
        // Set here rather than bound, so both are up to date before the
        // current note is checked.
        notesModel.searchText = text
        searchHighlighter.searchText = text
        if (searchMatches.includes(currentId))
            showFirstMatch()
    }

    function isPinned(id) {
        return notesModel.pinnedIds.includes(id)
    }

    function deleteNotes(ids) {
        // The note that ends up in the first deleted note's row is selected
        // next.
        const row = Math.min(...ids.map(id => notesModel.indexOf(id)).filter(row => row >= 0))
        notesModel.removeNotes(ids)
        // The list has the focus afterwards, for Ctrl+Z, even if the note
        // was deleted from the menu while typing in it.
        noteList.forceActiveFocus()
        if (!ids.includes(currentId)) {
            selectedIds = selectedIds.filter(id => !ids.includes(id))
            return
        }
        // An isolated note isn't replaced by another one, which would show it.
        selectOnly(isolatedId ? "" : notesModel.idAt(Math.min(row, notesModel.count - 1)))
    }

    // Puts back the notes deleted last and selects them.
    function undoDelete() {
        const ids = notesModel.restoreRemoved()
        if (ids.length === 0)
            return
        noteList.forceActiveFocus()
        // Notes deleted before a note was isolated stay out of sight.
        if (isolatedId) {
            if (ids.includes(isolatedId))
                selectOnly(isolatedId)
            return
        }
        const rows = ids.map(id => notesModel.indexOf(id))
        const first = notesModel.idAt(Math.min(...rows))
        selectedIds = ids
        setCurrentKeepingSelection(first)
        anchorId = first
        noteList.positionViewAtIndex(notesModel.indexOf(first), ListView.Contain)
    }

    // Set while a note's text is put into the editor, so that doesn't count
    // as an edit.
    property bool loadingNote: false
    // Set once the window is complete. Notes are only loaded after that: the
    // editor doesn't take its text until it's complete, and reports it as a
    // change when it does.
    property bool ready: false
    // The editor's Markdown when it last changed. The editor also reports a
    // change when it lays the text out again, e.g. when its width changes, and
    // its Markdown can differ from the saved file (e.g. in list spacing), so
    // comparing with the saved text would count that as an edit.
    property string editorMarkdown

    function loadNote() {
        loadingNote = true
        editor.text = notesModel.text(currentId)
        if (formatter.prepareLoadedText()) {
            // Works around the editor not drawing the reformatted line (or
            // the cursor at its new height) after its text was replaced:
            // changing the padding makes it lay everything out again.
            editor.leftPadding += 1
            editor.leftPadding -= 1
        }
        // Otherwise the format at the cursor in the previous note (e.g. a
        // heading) carries over into this one.
        formatter.resetTypingFormat()
        loadingNote = false
        editorMarkdown = formatter.markdown()
    }

    // Opens a link from a note in the browser, or the mail app for an email
    // address.
    function openLink(href) {
        if (href)
            Qt.openUrlExternally(href)
    }

    // Shows the Markdown that the note `id` is saved as, in a window of its
    // own.
    function viewMarkdown(id) {
        if (id === currentId)
            saveEditorText()
        markdownWindow.showNote(id, window)
    }

    function saveEditorText() {
        if (!ready || !currentId || loadingNote)
            return
        const markdown = formatter.markdown()
        if (markdown === editorMarkdown)
            return
        editorMarkdown = markdown
        notesModel.setText(currentId, markdown)
    }

    onCurrentIdChanged: {
        if (!keepSelection) {
            selectedIds = currentId ? [currentId] : []
            anchorId = currentId
        }
        if (ready)
            loadNote()
    }
    Component.onCompleted: {
        // A share of the screen, which comes to about 1100x700 on a 1920x1080
        // screen, so the window looks the same size on screens of any
        // resolution. It's set here rather than bound to the screen's size, so
        // moving the window to another screen doesn't resize it.
        width = Math.round(Screen.width * 0.57)
        height = Math.round(Screen.height * 0.65)
        ready = true
        loadNote()
        visible = true
    }

    NotesModel {
        id: notesModel
        onNoteReplaced: id => {
            if (id === window.currentId)
                window.loadNote()
        }
    }

    // Stored in a file of its own: the default location needs an
    // organization name, and setting one would also move the notes.
    Settings {
        id: settings
        location: StandardPaths.writableLocation(StandardPaths.AppConfigLocation) + "/settings.ini"
        property bool use24HourTime: false
        // Of the editor's text, where 1 is the system font's size.
        property real zoom: 1
    }

    TextFormatter {
        id: formatter
        document: editor.textDocument
        selectionStart: editor.selectionStart
        selectionEnd: editor.selectionEnd
        // The first line is the note's title.
        titleHeadingLevel: 2
    }

    // Highlights the search text in the editor. The highlights are only
    // drawn, so they aren't saved or exported: see SearchHighlighter.
    SearchHighlighter {
        id: searchHighlighter
        document: editor.textDocument
    }

    // Shared by the Format menu and the formatting toolbar.
    Action {
        id: boldAction
        text: qsTr("&Bold")
        shortcut: StandardKey.Bold
        enabled: editor.enabled
        checkable: true
        checked: formatter.bold
        onTriggered: formatter.bold = checked
    }
    Action {
        id: italicAction
        text: qsTr("&Italic")
        shortcut: StandardKey.Italic
        enabled: editor.enabled
        checkable: true
        checked: formatter.italic
        onTriggered: formatter.italic = checked
    }
    Action {
        id: strikeOutAction
        text: qsTr("&Strikethrough")
        shortcut: "Ctrl+Shift+X"
        enabled: editor.enabled
        checkable: true
        checked: formatter.strikeOut
        onTriggered: formatter.strikeOut = checked
    }
    Action {
        id: bulletListAction
        text: qsTr("B&ulleted List")
        shortcut: "Ctrl+Shift+8"
        enabled: editor.enabled && !formatter.onTitleLine
        checkable: true
        checked: formatter.listStyle === TextFormatter.BulletList
        onTriggered: formatter.listStyle = checked ? TextFormatter.BulletList : TextFormatter.NoList
    }
    Action {
        id: numberedListAction
        text: qsTr("&Numbered List")
        shortcut: "Ctrl+Shift+7"
        enabled: editor.enabled && !formatter.onTitleLine
        checkable: true
        checked: formatter.listStyle === TextFormatter.NumberedList
        onTriggered: formatter.listStyle = checked ? TextFormatter.NumberedList : TextFormatter.NoList
    }

    menuBar: MenuBar {
        id: appMenuBar
        Menu {
            title: qsTr("&File")
            Action {
                text: qsTr("&New Note")
                shortcut: StandardKey.New
                onTriggered: window.newNote()
            }
            MenuSeparator {}
            Action {
                text: qsTr("&Import Notes…")
                onTriggered: importDialog.open()
            }
            Action {
                text: qsTr("&Export Notes…")
                enabled: notesModel.count > 0
                onTriggered: window.exportNotes()
            }
            MenuSeparator {}
            Action {
                text: qsTr("&Quit")
                shortcut: StandardKey.Quit
                onTriggered: Qt.quit()
            }
        }
        Menu {
            title: qsTr("&Note")
            Action {
                text: window.isPinned(window.currentId) ? qsTr("Un&pin Note") : qsTr("&Pin Note")
                enabled: window.currentId !== "" && window.selectedIds.length <= 1
                onTriggered: notesModel.setPinned(window.currentId, !window.isPinned(window.currentId))
            }
            Action {
                text: window.isolatedId ? qsTr("&Show All Notes") : qsTr("&Isolate Note")
                enabled: window.isolatedId !== "" || (window.currentId !== "" && window.selectedIds.length <= 1)
                onTriggered: window.isolatedId ? window.showAllNotes() : window.isolateNote(window.currentId)
            }
            Action {
                text: qsTr("View Raw &Markdown")
                enabled: window.currentId !== "" && window.selectedIds.length <= 1
                onTriggered: window.viewMarkdown(window.currentId)
            }
            Action {
                text: qsTr("&Copy Markdown Path")
                enabled: window.currentId !== "" && window.selectedIds.length <= 1
                onTriggered: notesModel.copyFilePath(window.currentId)
            }
            MenuSeparator {}
            Action {
                text: window.selectedIds.length > 1 ? qsTr("&Delete %1 Notes").arg(window.selectedIds.length)
                                                    : qsTr("&Delete Note")
                enabled: window.selectedIds.length > 0
                onTriggered: window.requestDelete(window.selectedIds)
            }
            // Its shortcut, Ctrl+Z, is handled by the note list, so the
            // editor keeps Ctrl+Z for undoing typing.
            Action {
                text: notesModel.removedCount > 1 ? qsTr("&Undo Delete (%1 Notes)").arg(notesModel.removedCount)
                                                  : qsTr("&Undo Delete")
                enabled: notesModel.removedCount > 0
                onTriggered: window.undoDelete()
            }
            MenuSeparator {}
            // Left to the note list while it has focus.
            Action {
                text: qsTr("Pre&vious Note")
                shortcut: "Ctrl+PgUp"
                enabled: !noteList.activeFocus && !window.isolatedId
                onTriggered: window.selectAdjacentNote(-1)
            }
            Action {
                text: qsTr("Ne&xt Note")
                shortcut: "Ctrl+PgDown"
                enabled: !noteList.activeFocus && !window.isolatedId
                onTriggered: window.selectAdjacentNote(1)
            }
            MenuSeparator {}
            Action {
                text: qsTr("&Search Notes")
                shortcut: StandardKey.Find
                onTriggered: {
                    searchField.forceActiveFocus()
                    searchField.selectAll()
                }
            }
            Action {
                id: findNextAction
                text: qsTr("Next &Match")
                shortcut: StandardKey.FindNext
                enabled: window.searchMatches.length > 0
                onTriggered: window.findNote(1)
            }
            Action {
                id: findPreviousAction
                text: qsTr("Previous Matc&h")
                shortcut: StandardKey.FindPrevious
                enabled: window.searchMatches.length > 0
                onTriggered: window.findNote(-1)
            }
        }
        Menu {
            title: qsTr("&View")
            Action {
                text: qsTr("Zoom &In")
                shortcut: StandardKey.ZoomIn
                onTriggered: window.zoomBy(0.1)
            }
            Action {
                text: qsTr("Zoom &Out")
                shortcut: StandardKey.ZoomOut
                onTriggered: window.zoomBy(-0.1)
            }
            Action {
                text: qsTr("&Actual Size")
                enabled: settings.zoom !== 1
                onTriggered: settings.zoom = 1
            }
        }
        Menu {
            title: qsTr("F&ormat")
            MenuItem { action: boldAction }
            MenuItem { action: italicAction }
            MenuItem { action: strikeOutAction }
            MenuSeparator {}
            Menu {
                id: headingMenu
                title: qsTr("&Heading")
                Instantiator {
                    model: 7
                    delegate: Action {
                        required property int index
                        text: index === 0 ? qsTr("&Normal Text") : qsTr("Heading &%1").arg(index)
                        shortcut: "Ctrl+" + index
                        enabled: editor.enabled && !formatter.onTitleLine
                        checkable: true
                        checked: formatter.headingLevel === index
                        onTriggered: formatter.headingLevel = index
                    }
                    onObjectAdded: (index, object) => headingMenu.insertAction(index, object)
                    onObjectRemoved: (index, object) => headingMenu.removeAction(object)
                }
            }
            MenuSeparator {}
            MenuItem { action: bulletListAction }
            MenuItem { action: numberedListAction }
        }
        Menu {
            title: qsTr("&Insert")
            Action {
                text: qsTr("&Date")
                shortcut: "F2"
                enabled: editor.enabled
                // e.g. [11/22/26 - 11:38:02pm], or [11/22/26 - 23:38:02]
                onTriggered: {
                    const format = settings.use24HourTime ? "M/d/yy - HH:mm:ss" : "M/d/yy - h:mm:ss AP"
                    formatter.insertText("[" + Qt.formatDateTime(new Date(), format) + "]")
                    editor.forceActiveFocus()
                }
            }
            MenuSeparator {}
            Action {
                text: qsTr("Use &24-Hour Time")
                checkable: true
                checked: settings.use24HourTime
                onTriggered: settings.use24HourTime = checked
            }
        }
        Menu {
            title: qsTr("&Help")
            Action {
                text: qsTr("&Keyboard Shortcuts")
                shortcut: "Ctrl+/"
                onTriggered: shortcutsDialog.open()
            }
        }
    }

    // The status bar, below the note list and the editor. Like the formatting
    // toolbar, its controls don't take focus.
    footer: ToolBar {
        position: ToolBar.Footer

        RowLayout {
            anchors.fill: parent
            anchors.rightMargin: 8
            spacing: 2

            Item {
                Layout.fillWidth: true
            }
            ToolButton {
                text: "−"
                focusPolicy: Qt.NoFocus
                autoRepeat: true
                enabled: settings.zoom > zoomSlider.from
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Zoom out")
                onClicked: window.zoomBy(-0.1)
            }
            Slider {
                id: zoomSlider
                Layout.preferredWidth: 140
                from: 0.5
                to: 3
                stepSize: 0.1
                snapMode: Slider.SnapAlways
                focusPolicy: Qt.NoFocus
                value: settings.zoom
                onMoved: settings.zoom = Math.round(value * 10) / 10
            }
            ToolButton {
                text: "+"
                focusPolicy: Qt.NoFocus
                autoRepeat: true
                enabled: settings.zoom < zoomSlider.to
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Zoom in")
                onClicked: window.zoomBy(0.1)
            }
            ToolButton {
                // Wide enough for any zoom, so the slider doesn't
                // move as the text changes.
                Layout.preferredWidth: zoomWidth.width + leftPadding + rightPadding
                text: qsTr("%1%").arg(Math.round(settings.zoom * 100))
                focusPolicy: Qt.NoFocus
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Reset to 100%")
                onClicked: settings.zoom = 1

                TextMetrics {
                    id: zoomWidth
                    text: qsTr("%1%").arg(300)
                }
            }
        }
    }

    SplitView {
        anchors.fill: parent
        orientation: Qt.Horizontal

        ColumnLayout {
            SplitView.preferredWidth: window.width * 0.2
            SplitView.minimumWidth: 180
            spacing: 0

            ToolBar {
                Layout.fillWidth: true

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8

                    // While a note is isolated, the count of notes isn't shown
                    // either.
                    Label {
                        Layout.fillWidth: true
                        text: window.isolatedId ? qsTr("Isolated note") : window.noteCount(notesModel.count)
                        elide: Text.ElideRight
                        opacity: 0.7
                    }
                    ToolButton {
                        visible: window.isolatedId !== ""
                        text: "✕"
                        Accessible.name: qsTr("Show all notes")
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Show all notes")
                        onClicked: window.showAllNotes()
                    }
                    ToolButton {
                        text: "+"
                        // Relative to the system font, so it scales with the
                        // rest of the interface.
                        font.pointSize: window.font.pointSize * 1.35
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("New note")
                        onClicked: window.newNote()
                    }
                }
            }

            ListView {
                id: noteList
                // So its keys work from the start.
                focus: true
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: NoteFilterModel {
                    sourceModel: notesModel
                    isolatedId: window.isolatedId
                }
                ScrollBar.vertical: ScrollBar {}
                // Clicking a note gives the list focus, so these only apply
                // while the list is being used, not while typing in the editor.
                Keys.onDeletePressed: window.requestDelete(window.selectedIds)
                // Arrows, Page Up/Down, Home and End move the selection;
                // with Shift they extend it. An isolated note is the only one
                // in the list, so there's nowhere to move.
                Keys.onPressed: event => {
                    if (event.matches(StandardKey.Undo)) {
                        event.accepted = true
                        window.undoDelete()
                        return
                    }
                    const row = notesModel.indexOf(window.currentId)
                    let target
                    switch (event.key) {
                    case Qt.Key_Up: target = row - 1; break
                    case Qt.Key_Down: target = row + 1; break
                    // Ctrl+Page Up/Down are Previous and Next Note, which
                    // are left to the list.
                    case Qt.Key_PageUp: target = row - (event.modifiers & Qt.ControlModifier ? 1 : pageRows()); break
                    case Qt.Key_PageDown: target = row + (event.modifiers & Qt.ControlModifier ? 1 : pageRows()); break
                    case Qt.Key_Home: target = 0; break
                    case Qt.Key_End: target = notesModel.count - 1; break
                    default: return
                    }
                    event.accepted = true
                    if (!window.isolatedId)
                        window.moveInList(target, event.modifiers & Qt.ShiftModifier)
                }

                // How many rows Page Up/Down move: one less than fit in the
                // list, so the row moved from stays in view. The rows are the
                // same height.
                function pageRows() {
                    const item = itemAtIndex(indexAt(0, contentY))
                    return item ? Math.max(1, Math.floor(height / item.height) - 1) : 1
                }

                delegate: NoteListDelegate {
                    selected: window.selectedIds.includes(noteId)
                    onSelectRequested: (clickedId, modifiers) => {
                        window.clickNote(clickedId, modifiers)
                        noteList.forceActiveFocus()
                    }
                    // Right-clicking a selected note keeps the selection, so
                    // the menu applies to it; another note is selected alone.
                    onContextMenuRequested: clickedId => {
                        if (!window.selectedIds.includes(clickedId))
                            window.selectOnly(clickedId)
                        noteMenu.noteId = clickedId
                        noteMenu.popup()
                    }
                }
            }
        }

        ColumnLayout {
            SplitView.fillWidth: true
            SplitView.minimumWidth: 240
            spacing: 0

            // The formatting controls don't take focus, so the editor keeps its
            // cursor and selection while they are used. The search field is
            // on the right.
            ToolBar {
                Layout.fillWidth: true

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 2

                    RowLayout {
                        enabled: editor.enabled
                        spacing: 2

                        ComboBox {
                            enabled: !formatter.onTitleLine
                            focusPolicy: Qt.NoFocus
                            implicitContentWidthPolicy: ComboBox.WidestText
                            model: [qsTr("Normal Text"), qsTr("Heading 1"), qsTr("Heading 2"), qsTr("Heading 3"),
                                qsTr("Heading 4"), qsTr("Heading 5"), qsTr("Heading 6")]
                            currentIndex: formatter.headingLevel
                            onActivated: index => formatter.headingLevel = index
                        }
                        ToolSeparator {}
                        ToolButton {
                            action: boldAction
                            text: "B"
                            font.bold: true
                            focusPolicy: Qt.NoFocus
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Bold (%1)").arg(boldAction.shortcut)
                        }
                        ToolButton {
                            action: italicAction
                            text: "I"
                            font.italic: true
                            focusPolicy: Qt.NoFocus
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Italic (%1)").arg(italicAction.shortcut)
                        }
                        ToolButton {
                            action: strikeOutAction
                            text: "S"
                            font.strikeout: true
                            focusPolicy: Qt.NoFocus
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Strikethrough (%1)").arg(strikeOutAction.shortcut)
                        }
                        ToolSeparator {}
                        ToolButton {
                            action: bulletListAction
                            text: "•"
                            focusPolicy: Qt.NoFocus
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Bulleted list (%1)").arg(bulletListAction.shortcut)
                        }
                        ToolButton {
                            action: numberedListAction
                            text: "1."
                            focusPolicy: Qt.NoFocus
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Numbered list (%1)").arg(numberedListAction.shortcut)
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    TextField {
                        id: searchField
                        Layout.fillWidth: true
                        Layout.minimumWidth: 100
                        Layout.maximumWidth: 240
                        Layout.preferredWidth: 240
                        placeholderText: qsTr("Search notes")
                        rightPadding: (text !== "" ? clearButton.width + matchCount.width + 6 : 0) + 8
                        onTextChanged: window.setSearchText(text)
                        Keys.onReturnPressed: event => window.findNote(event.modifiers & Qt.ShiftModifier ? -1 : 1)
                        Keys.onEnterPressed: event => window.findNote(event.modifiers & Qt.ShiftModifier ? -1 : 1)
                        Keys.onEscapePressed: {
                            text = ""
                            editor.forceActiveFocus()
                        }

                        // e.g. 2/5 while on the second of five matching
                        // notes, or –/5 while on a note that doesn't match.
                        Label {
                            id: matchCount
                            anchors.right: clearButton.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchField.text !== ""
                            opacity: 0.7
                            text: {
                                const matches = window.searchMatches
                                const index = matches.indexOf(window.currentId)
                                return qsTr("%1/%2").arg(index >= 0 ? index + 1 : "–").arg(matches.length)
                            }
                        }
                        // Doesn't take focus, so clearing the search leaves
                        // it wherever it was, e.g. in the editor.
                        ToolButton {
                            id: clearButton
                            anchors.right: parent.right
                            anchors.rightMargin: 2
                            anchors.verticalCenter: parent.verticalCenter
                            height: parent.height - 6
                            width: height
                            padding: 0
                            visible: searchField.text !== ""
                            text: "✕"
                            focusPolicy: Qt.NoFocus
                            Accessible.name: qsTr("Clear search")
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Clear search (Esc)")
                            onClicked: searchField.clear()
                        }
                    }
                    ToolButton {
                        action: findPreviousAction
                        text: "↑"
                        focusPolicy: Qt.NoFocus
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Previous matching note (Shift+Enter)")
                    }
                    ToolButton {
                        action: findNextAction
                        text: "↓"
                        focusPolicy: Qt.NoFocus
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Next matching note (Enter)")
                    }
                }
            }

            ScrollView {
                id: editorScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                // The style's scroll bar only shows while scrolling, and is
                // too faint to see on white, so this one is always shown when
                // the note overflows and has a visible track.
                ScrollBar.vertical: ScrollBar {
                    id: editorScrollBar
                    parent: editorScroll
                    x: editorScroll.mirrored ? 0 : editorScroll.width - width
                    y: editorScroll.topPadding
                    height: editorScroll.availableHeight
                    policy: editor.height > editorScroll.availableHeight ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                    padding: 2

                    contentItem: Rectangle {
                        implicitWidth: 8
                        radius: width / 2
                        color: editorScrollBar.pressed ? editorScrollBar.palette.shadow
                             : editorScrollBar.hovered ? Qt.darker(editorScrollBar.palette.dark, 1.2)
                             : editorScrollBar.palette.dark
                    }
                    background: Rectangle {
                        color: editorScrollBar.palette.window
                        border.color: editorScrollBar.palette.mid
                        border.width: 1
                    }
                }

                // TextEdit doesn't handle Page Up/Down, since it doesn't know
                // the size of the view. Scrolls a page and moves the cursor
                // with it, keeping its place on screen.
                function page(direction, select) {
                    const flickable = contentItem
                    const distance = direction * availableHeight
                    const maxY = Math.max(0, flickable.contentHeight - flickable.height)
                    const rect = editor.cursorRectangle
                    const position = editor.positionAt(rect.x, rect.y + rect.height / 2 + distance)
                    flickable.contentY = Math.max(0, Math.min(maxY, flickable.contentY + distance))
                    if (select)
                        editor.moveCursorSelection(position, TextEdit.SelectCharacters)
                    else
                        editor.cursorPosition = position
                }

                TextArea {
                    id: editor
                    enabled: window.currentId !== ""
                    textFormat: TextEdit.MarkdownText
                    wrapMode: TextArea.Wrap
                    // Headings are sized relative to this, so they zoom too.
                    font.pointSize: window.font.pointSize * settings.zoom
                    padding: 16
                    // An empty note can still have formatting, such as a list
                    // bullet, which the placeholder would overlap. The title
                    // line is always a heading, so it still shows there.
                    placeholderText: !enabled ? qsTr("No note selected. Press + to create one.")
                                   : formatter.listStyle === TextFormatter.NoList
                                     && (formatter.headingLevel === 0 || formatter.onTitleLine) ? qsTr("Start typing…")
                                   : ""
                    onTextChanged: window.saveEditorText()
                    Keys.onReturnPressed: event => event.accepted = formatter.handleReturn()
                    Keys.onEnterPressed: event => event.accepted = formatter.handleReturn()
                    Keys.onSpacePressed: event => event.accepted = formatter.handleSpace()
                    Keys.onTabPressed: event => event.accepted = formatter.shiftListLevel(1)
                    Keys.onBacktabPressed: event => event.accepted = formatter.shiftListLevel(-1)
                    Keys.onPressed: event => {
                        menuKeyPressed = event.key === Qt.Key_Menu
                                || (event.key === Qt.Key_F10 && event.modifiers === Qt.ShiftModifier)
                        if (event.key === Qt.Key_V && event.modifiers === (Qt.ControlModifier | Qt.ShiftModifier)) {
                            formatter.pastePlainText()
                            event.accepted = true
                            return
                        }
                        if (event.key !== Qt.Key_PageUp && event.key !== Qt.Key_PageDown)
                            return
                        editorScroll.page(event.key === Qt.Key_PageUp ? -1 : 1,
                                          event.modifiers & Qt.ShiftModifier)
                        event.accepted = true
                    }

                    // Clicking a link opens it. Qt also selects the whole
                    // link, which isn't wanted, so the cursor goes where it
                    // was clicked instead, as for other text. (Qt 6.12 doesn't
                    // draw that selection either, until something else
                    // redraws the text.) Dragging across a link still selects
                    // text without opening it, and Shift+click extends the
                    // selection to it, as for other text.
                    onLinkActivated: link => {
                        const position = positionAt(pressPosition.x, pressPosition.y)
                        if (shiftAtPress) {
                            cursorPosition = selectionAnchorAtPress
                            moveCursorSelection(position, TextEdit.SelectCharacters)
                            return
                        }
                        deselect()
                        cursorPosition = position
                        window.openLink(link)
                    }

                    // Where the last click was, and the end of the selection
                    // that Shift+click keeps, as it was before Qt replaced the
                    // selection with a link.
                    property point pressPosition
                    property bool shiftAtPress
                    property int selectionAnchorAtPress
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onPressedChanged: {
                            if (!pressed)
                                return
                            editor.pressPosition = point.position
                            editor.shiftAtPress = point.modifiers & Qt.ShiftModifier
                            editor.selectionAnchorAtPress = editor.cursorPosition === editor.selectionEnd
                                    ? editor.selectionStart : editor.selectionEnd
                        }
                    }

                    // The link under the mouse pointer, if any.
                    property string hoveredHref

                    function hrefAt(position: point): string {
                        return formatter.linkAt(Qt.point(position.x - leftPadding, position.y - topPadding))
                    }

                    HoverHandler {
                        id: linkHover
                        cursorShape: editor.hoveredHref !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
                        onPointChanged: {
                            const href = hovered ? editor.hrefAt(point.position) : ""
                            if (href !== editor.hoveredHref) {
                                editor.hoveredHref = href
                                linkToolTip.x = point.position.x
                                linkToolTip.y = point.position.y + 20
                            }
                        }
                        onHoveredChanged: if (!hovered) editor.hoveredHref = ""
                    }
                    ToolTip {
                        id: linkToolTip
                        visible: editor.hoveredHref !== ""
                        delay: 600
                        text: editor.hoveredHref
                    }

                    // Right-clicking a link adds Open Link to the top of the
                    // editor's usual menu.
                    property bool menuHasLinkItems: false
                    property bool menuHasPastePlain: false
                    // Qt (6.12) opens the editor's menu at the text cursor,
                    // even when it's opened with the mouse, so the menu is
                    // taken over and opened where the pointer is instead.
                    // From the keyboard, it still opens at the text cursor.
                    property Menu editorMenu
                    property bool menuKeyPressed: false
                    ContextMenu.onRequested: position => {
                        if (!editorMenu) {
                            editorMenu = ContextMenu.menu
                            ContextMenu.menu = null
                        }
                        const menu = editorMenu
                        const at = linkHover.hovered && !menuKeyPressed ? linkHover.point.position : position
                        menuKeyPressed = false
                        // Paste Without Formatting goes after the menu's
                        // Paste, the first time the menu is shown.
                        if (!menuHasPastePlain) {
                            let index = menu.count
                            for (let i = 0; i < menu.count; ++i) {
                                const item = menu.itemAt(i) as MenuItem
                                if (item?.action?.icon.name === "edit-paste")
                                    index = i + 1
                            }
                            menu.insertAction(index, pastePlainAction)
                            menuHasPastePlain = true
                        }
                        if (menuHasLinkItems) {
                            menu.takeItem(1).destroy() // The separator
                            menu.takeAction(0)
                            menuHasLinkItems = false
                        }
                        openLinkAction.href = editor.hrefAt(at)
                        if (openLinkAction.href !== "") {
                            menu.insertAction(0, openLinkAction)
                            menu.insertItem(1, menuSeparatorComponent.createObject(null))
                            menuHasLinkItems = true
                        }
                        menu.popup(editor, at)
                    }

                    // Ctrl+wheel zooms a step per notch of a mouse wheel. A
                    // touchpad scrolls in smaller amounts, which add up.
                    WheelHandler {
                        property real notches: 0
                        target: null
                        acceptedModifiers: Qt.ControlModifier
                        onWheel: event => {
                            notches += event.angleDelta.y / 120
                            const steps = Math.trunc(notches)
                            if (steps !== 0) {
                                notches -= steps
                                window.zoomBy(steps * 0.1)
                            }
                        }
                    }
                }
            }

        }
    }

    // Ctrl+Shift+V, handled by the editor, so it isn't a shortcut while
    // another field has focus.
    Action {
        id: pastePlainAction
        text: qsTr("Paste Without Formatting")
        enabled: editor.canPaste
        onTriggered: formatter.pastePlainText()
    }
    Action {
        id: openLinkAction
        property string href
        text: qsTr("Open Link")
        onTriggered: window.openLink(href)
    }
    Component {
        id: menuSeparatorComponent
        MenuSeparator {}
    }

    MarkdownWindow {
        id: markdownWindow
        notes: notesModel
    }

    Menu {
        id: noteMenu
        property string noteId

        MenuItem {
            text: window.isPinned(noteMenu.noteId) ? qsTr("Unpin Note") : qsTr("Pin Note")
            enabled: window.selectedIds.length <= 1
            onTriggered: notesModel.setPinned(noteMenu.noteId, !window.isPinned(noteMenu.noteId))
        }
        MenuItem {
            text: window.isolatedId ? qsTr("Show All Notes") : qsTr("Isolate Note")
            enabled: window.isolatedId !== "" || window.selectedIds.length <= 1
            onTriggered: window.isolatedId ? window.showAllNotes() : window.isolateNote(noteMenu.noteId)
        }
        MenuItem {
            text: qsTr("View Raw Markdown")
            enabled: window.selectedIds.length <= 1
            onTriggered: window.viewMarkdown(noteMenu.noteId)
        }
        MenuItem {
            text: qsTr("Copy Markdown Path")
            enabled: window.selectedIds.length <= 1
            onTriggered: notesModel.copyFilePath(noteMenu.noteId)
        }
        MenuSeparator {}
        MenuItem {
            text: window.selectedIds.length > 1 ? qsTr("Delete %1 Notes").arg(window.selectedIds.length)
                                                : qsTr("Delete Note")
            onTriggered: window.requestDelete(window.selectedIds)
        }
    }

    FileDialog {
        id: exportDialog
        title: qsTr("Export Notes")
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("Zip files (*.zip)")]
        defaultSuffix: "zip"
        currentFolder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        onAccepted: {
            const error = notesModel.exportNotes(selectedFile)
            if (error)
                window.showMessage(qsTr("Export Failed"), error)
        }
    }

    FileDialog {
        id: importDialog
        title: qsTr("Import Notes")
        fileMode: FileDialog.OpenFile
        nameFilters: [qsTr("Zip files (*.zip)")]
        currentFolder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        onAccepted: window.importNotes(selectedFile)
    }

    MessageDialog {
        id: messageDialog
        buttons: MessageDialog.Ok
    }

    // Ctrl++ needs Shift on many keyboards, so Ctrl+= zooms in too, as in
    // most apps.
    Shortcut {
        sequence: "Ctrl+="
        onActivated: window.zoomBy(0.1)
    }

    ShortcutsDialog {
        id: shortcutsDialog
        menuBar: appMenuBar
        anchors.centerIn: Overlay.overlay
    }

    Dialog {
        id: deleteDialog
        property var noteIds: []
        // Of the first note, which is named if it's the only one.
        property string noteTitle

        anchors.centerIn: Overlay.overlay
        modal: true
        title: noteIds.length > 1 ? qsTr("Delete Notes?") : qsTr("Delete Note?")
        standardButtons: Dialog.Ok | Dialog.Cancel

        ColumnLayout {
            spacing: 6

            Label {
                text: deleteDialog.noteIds.length > 1
                      ? qsTr("%1 will be deleted.").arg(window.noteCount(deleteDialog.noteIds.length))
                      : qsTr("“%1” will be deleted.").arg(deleteDialog.noteTitle)
            }
            Label {
                text: qsTr("You can undo this for 5 minutes, until you delete again or quit.")
                opacity: 0.7
            }
        }

        onAccepted: window.deleteNotes(noteIds)
    }
}
