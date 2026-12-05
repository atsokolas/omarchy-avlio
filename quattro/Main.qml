import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtWebEngine

ApplicationWindow {
    id: window
    visible: true
    width: 1080
    height: 750
    minimumWidth: 430
    minimumHeight: 430
    title: qsTr("Avlio Quattro")
    color: backend.background
    Material.theme: Material.Dark
    Material.accent: backend.accent

    property string filter: "all"
    property var commands: [
        {title: qsTr("Open wall"), url: backend.origin + "/dashboard"},
        {title: qsTr("Open Agents desk"), url: backend.origin + "/dashboard#agents-desk"},
        {title: qsTr("Open build activity"), url: backend.origin + "/builds"}
    ]
    readonly property var matching: commands.concat(backend.worlds.map(world => ({title: world.name, url: world.url})))
        .filter(command => command.title.toLowerCase().includes(search.text.trim().toLowerCase()))
    readonly property var reports: backend.activity.filter(item => !item.cleared && (
        filter === "all" || (filter === "done" && ["done", "failed"].includes(item.status)) || item.status === filter))

    readonly property var currentWorld: backend.worlds.find(world =>
        wall.url.toString().split(/[?#]/)[0] === world.url)
    readonly property var currentReport: currentWorld ? backend.activity.find(item =>
        !item.cleared && item.worldId === currentWorld.worldId) : null

    function openTarget(target) {
        if (!backend.isLocal(target)) {
            backend.open(target)
            return
        }
        pages.currentIndex = 0
        if (wall.url.toString() !== target.toString()) wall.url = target
    }
    function send() { backend.handoff(task.text, context.text, allowWrites.checked, worldPicker.currentValue || "") }

    WebEngineProfile { id: wallProfile; storageName: "local-wall"; offTheRecord: false }

    Shortcut { sequence: "Ctrl+1"; onActivated: window.openTarget(backend.origin + "/dashboard") }
    Shortcut { sequence: "Ctrl+K"; onActivated: { pages.currentIndex = 1; search.forceActiveFocus() } }
    Shortcut { sequence: "Ctrl+L"; onActivated: pages.currentIndex = 2 }
    Shortcut { sequence: "Ctrl+N"; onActivated: { pages.currentIndex = 1; task.forceActiveFocus() } }
    Shortcut { sequence: "Ctrl+Return"; onActivated: if (pages.currentIndex === 1) window.send() }
    Shortcut { sequence: "Ctrl+R"; onActivated: backend.refresh() }
    Shortcut { sequence: "Escape"; onActivated: if (pages.currentIndex !== 0 && !task.text.length) pages.currentIndex = 0 }

    function statusLabel(status) {
        switch (status) {
        case "proposed": return qsTr("Queued")
        case "working": return qsTr("In progress")
        case "needs_you": return qsTr("Needs attention")
        case "done": return qsTr("Done")
        case "failed": return qsTr("Failed")
        default: return status
        }
    }
    Connections {
        target: backend
        function onActivateView(view, path) {
            if (path.length && !task.text.length) context.text = path
            if (view === "palette") { pages.currentIndex = 1; search.forceActiveFocus() }
            else if (view === "activity") pages.currentIndex = 2
            else window.openTarget(backend.origin + "/dashboard")
            window.raise()
            window.requestActivate()
        }
        function onHandedOff() { task.clear(); context.clear(); allowWrites.checked = false; worldPicker.currentIndex = 0; pages.currentIndex = 2 }
    }
    Component.onCompleted: {
        backend.refresh()
        if (backend.initialView === "palette") { pages.currentIndex = 1; search.forceActiveFocus() }
        else if (backend.initialView === "activity") pages.currentIndex = 2
    }
    Timer { interval: 15000; repeat: true; running: window.active; onTriggered: backend.refresh() }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            Label { text: qsTr("Avlio Quattro"); font.pixelSize: 25; font.bold: true; Layout.fillWidth: true }
            Button { text: qsTr("Refresh"); onClicked: backend.refresh() }
        }
        TabBar {
            id: pages
            Layout.fillWidth: true
            TabButton { text: qsTr("Wall") }
            TabButton { text: qsTr("Commands") }
            TabButton { text: qsTr("Activity") }
            onCurrentIndexChanged: if (currentIndex === 2) backend.refresh()
        }
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: pages.currentIndex

            ColumnLayout {
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    Button { text: qsTr("Back"); enabled: wall.canGoBack; onClicked: wall.goBack() }
                    Button { text: qsTr("Wall"); onClicked: window.openTarget(backend.origin + "/dashboard") }
                    Button { text: qsTr("Reload wall"); onClicked: wall.reload() }
                    Item { Layout.fillWidth: true }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!window.currentReport
                    Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: window.currentReport ? window.statusLabel(window.currentReport.status) + " · " + window.currentReport.title : ""
                    }
                    Button {
                        text: qsTr("Agent activity")
                        onClicked: { pages.currentIndex = 2; backend.refresh() }
                    }
                }
                WebEngineView {
                    id: wall
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    profile: wallProfile
                    url: backend.origin + "/dashboard"
                    backgroundColor: backend.background
                    onNavigationRequested: request => {
                        if (request.isMainFrame && !backend.isLocal(request.url)) {
                            request.action = WebEngineNavigationRequest.IgnoreRequest
                            backend.open(request.url.toString())
                        }
                    }
                    onNewWindowRequested: request => {
                        if (backend.isLocal(request.requestedUrl)) request.openIn(wall)
                        else backend.open(request.requestedUrl.toString())
                    }
                }
            }

            ScrollView {
                id: palette
                contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: palette.availableWidth
                    spacing: 6
                    TextField {
                        id: search
                        Layout.fillWidth: true
                        placeholderText: qsTr("Find a World or command")
                        onTextChanged: commandList.currentIndex = 0
                        Keys.onDownPressed: commandList.incrementCurrentIndex()
                        Keys.onUpPressed: commandList.decrementCurrentIndex()
                        onAccepted: if (commandList.currentIndex >= 0 && window.matching[commandList.currentIndex])
                            window.openTarget(window.matching[commandList.currentIndex].url)
                    }
                    ListView {
                        id: commandList
                        Layout.fillWidth: true
                        Layout.preferredHeight: 105
                        clip: true
                        model: window.matching
                        delegate: ItemDelegate {
                            required property var modelData
                            required property int index
                            width: commandList.width
                            height: 34
                            text: modelData.title
                            highlighted: commandList.currentIndex === index
                            onClicked: window.openTarget(modelData.url)
                        }
                    }
                    Label { text: qsTr("Hand off to Codex"); font.bold: true }
                    TextArea {
                        id: task
                        Layout.fillWidth: true
                        Layout.preferredHeight: 70
                        placeholderText: qsTr("What should the agent do?")
                        wrapMode: TextEdit.Wrap
                    }
                    TextField {
                        id: context
                        Layout.fillWidth: true
                        text: backend.initialContext
                        placeholderText: qsTr("Optional absolute project or file path")
                    }
                    ComboBox {
                        id: worldPicker
                        Layout.fillWidth: true
                        textRole: "name"
                        valueRole: "worldId"
                        model: [{name: qsTr("No linked World"), worldId: ""}].concat(backend.worlds)
                    }
                    CheckBox {
                        id: allowWrites
                        text: qsTr("Allow writes in the selected project directory")
                        enabled: context.text.trim().length > 0
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: qsTr("Only the path is shared in the brief."); Layout.fillWidth: true; wrapMode: Text.Wrap }
                        Button { text: qsTr("Open in Codex"); enabled: task.text.trim().length > 0 && !backend.sending; onClicked: window.send() }
                    }
                }
            }
            ColumnLayout {
                ComboBox {
                    id: statusFilter
                    Layout.preferredWidth: 175
                    textRole: "label"
                    valueRole: "value"
                    model: [
                        {label: qsTr("All reports"), value: "all"},
                        {label: qsTr("Needs attention"), value: "needs_you"},
                        {label: qsTr("In progress"), value: "working"},
                        {label: qsTr("Queued"), value: "proposed"},
                        {label: qsTr("Finished"), value: "done"}
                    ]
                    onActivated: window.filter = currentValue
                }
                Label { visible: !window.reports.length; text: qsTr("No activity in this view.") }
                ListView {
                    id: reportList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8
                    clip: true
                    model: window.reports
                    delegate: Frame {
                        required property var modelData
                        width: reportList.width
                        ColumnLayout {
                            width: parent.width
                            Label { text: window.statusLabel(modelData.status); color: backend.accent }
                            Label { text: modelData.title || ""; font.bold: true; textFormat: Text.PlainText; Layout.fillWidth: true; wrapMode: Text.Wrap }
                            Label {
                                visible: !!modelData.detail
                                text: modelData.detail || ""
                                textFormat: Text.PlainText
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                            }
                            Button {
                                id: worldLink
                                readonly property var linked: backend.worlds.find(world => world.worldId === modelData.worldId)
                                visible: !!linked
                                text: linked ? linked.name : ""
                                onClicked: window.openTarget(linked.url)
                            }
                            Button { visible: !!modelData.link && (!worldLink.linked || modelData.link !== worldLink.linked.url); text: qsTr("Open result"); onClicked: window.openTarget(modelData.link) }
                        }
                    }
                }
            }
        }
        Label { visible: !!backend.message; text: backend.message; textFormat: Text.PlainText; Layout.fillWidth: true; wrapMode: Text.Wrap }
        Label { text: qsTr("Ctrl+1 Wall  ·  Ctrl+K Commands  ·  Ctrl+L Activity  ·  Ctrl+N New task"); opacity: .7 }
    }
}
