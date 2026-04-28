import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

Item {
    id: root
    anchors.fill: parent

    Component.onCompleted: {
        root._prevSceneIndex = myMqtt.currentSceneIndex
        myMqtt.currentSceneIndex = -1
        rebuildDeviceOrder()
    }

    Component.onDestruction: {
        if (root._prevSceneIndex !== undefined) myMqtt.currentSceneIndex = root._prevSceneIndex
    }

    // --- 逻辑配置 ---
    property var editDeviceIndex: -1
    property string editDeviceId: ""
    property string searchQuery: ""
    property var deviceTypes: myMqtt.getAllDeviceTypes()
    property var deviceTypeNames: myMqtt.getAllDeviceTypeNames()
    property int _prevSceneIndex: -1
    property int deviceSortMode: 0
    property var deviceOrder: []
    property bool addingInProgress: false
    property string addingDeviceId: ""
    property string addingStatusText: ""
    property int addingStep: 0
    property int addWizardPage: 0 // 0:填写信息 1:配网中 2:成功 3:失败

    function beginAddingFlow(deviceId) {
        addingInProgress = true
        addingDeviceId = deviceId
        addWizardPage = 1
        addingStep = 0
        addingStatusText = "正在搜索附近设备…"
        addFlowTimer.restart()
    }

    function endAddingFlow(ok, message) {
        addFlowTimer.stop()
        addingStatusText = message
        if (ok) {
            addingInProgress = false
            addWizardPage = 2
        } else {
            addingInProgress = false
            addWizardPage = 3
        }
    }

    function resetAddWizard() {
        addFlowTimer.stop()
        addingInProgress = false
        addingDeviceId = ""
        addingStep = 0
        addingStatusText = ""
        addWizardPage = 0
        nameIn.text = ""
        deviceIdIn.text = ""
    }

    function rebuildDeviceOrder() {
        let count = myMqtt.deviceCount
        let arr = []
        for (let i = 0; i < count; i++) arr.push(i)

        function s(v) { return (v === undefined || v === null) ? "" : String(v) }
        function cmpStr(a, b) { return s(a).localeCompare(s(b)) }
        function typeRank(t) {
            t = s(t)
            if (t === "AC") return 0
            if (t === "Light") return 1
            if (t === "Curtain") return 2
            if (t === "Plug") return 3
            if (t === "TV") return 4
            if (t === "Speaker") return 5
            if (t === "Fan") return 6
            if (t === "Heater") return 7
            if (t === "Camera") return 8
            if (t === "Lock") return 9
            return 99
        }

        arr.sort(function(a, b) {
            if (deviceSortMode === 0) {
                let ra = typeRank(myMqtt.getDeviceType(a))
                let rb = typeRank(myMqtt.getDeviceType(b))
                if (ra !== rb) return ra - rb
                let t = cmpStr(myMqtt.getDeviceType(a), myMqtt.getDeviceType(b))
                if (t !== 0) return t
                let n = cmpStr(myMqtt.getDeviceAlias(a), myMqtt.getDeviceAlias(b))
                if (n !== 0) return n
                let l = cmpStr(myMqtt.getDeviceLocation(a), myMqtt.getDeviceLocation(b))
                if (l !== 0) return l
                return a - b
            }
            if (deviceSortMode === 1) {
                let n = cmpStr(myMqtt.getDeviceAlias(a), myMqtt.getDeviceAlias(b))
                if (n !== 0) return n
                let t = cmpStr(myMqtt.getDeviceType(a), myMqtt.getDeviceType(b))
                if (t !== 0) return t
                let l = cmpStr(myMqtt.getDeviceLocation(a), myMqtt.getDeviceLocation(b))
                if (l !== 0) return l
                return a - b
            }
            let l = cmpStr(myMqtt.getDeviceLocation(a), myMqtt.getDeviceLocation(b))
            if (l !== 0) return l
            let t = cmpStr(myMqtt.getDeviceType(a), myMqtt.getDeviceType(b))
            if (t !== 0) return t
            let n = cmpStr(myMqtt.getDeviceAlias(a), myMqtt.getDeviceAlias(b))
            if (n !== 0) return n
            return a - b
        })

        deviceOrder = arr
    }

    Timer {
        id: addFlowTimer
        interval: 650
        repeat: true
        onTriggered: {
            addingStep += 1
            if (addingStep === 1) addingStatusText = "正在建立连接…"
            else if (addingStep === 2) addingStatusText = "正在验证设备…"
            else if (addingStep >= 3) addingStatusText = "正在同步设备信息…"
        }
    }

    Connections {
        target: myMqtt
        function onDevicePairingStarted(deviceId, alias, type, sceneName) {
            beginAddingFlow(deviceId)
        }
        function onDevicePairingFinished(deviceId, ok, message) {
            if (addingDeviceId !== "" && deviceId !== addingDeviceId) return
            endAddingFlow(ok, message)
        }
    }

    function openSortPopup() {
        let p = sortBtn.mapToItem(root, 0, sortBtn.height)
        sortPopup.x = Math.max(0, Math.min(root.width - sortPopup.width, p.x + sortBtn.width - sortPopup.width))
        sortPopup.y = Math.max(0, p.y + 8)
        sortPopup.open()
    }

    onDeviceSortModeChanged: rebuildDeviceOrder()

    function findIndexByDeviceId(deviceId) {
        if (deviceId === undefined || deviceId === null || String(deviceId).trim() === "") return -1
        let count = myMqtt.deviceCount
        for (let i = 0; i < count; i++) {
            if (myMqtt.getDeviceIdByIndex(i) === deviceId) return i
        }
        return -1
    }

    Connections {
        target: myMqtt
        function onDeviceListChanged() { rebuildDeviceOrder() }
        function onCurrentSceneChanged() { rebuildDeviceOrder() }
        function onDeviceDataChanged(targetIdx, prop, val) {
            if (prop === "alias" || prop === "location" || prop === "type") rebuildDeviceOrder()
        }
    }

    // 假设当前用户ID，实际可从 C++ 获取
    property string currentUserId: "XiaoCai"

    // 背景：更具高级感的浅色渐变
    // Rectangle {
    //     anchors.fill: parent
    //     gradient: Gradient {
    //         GradientStop { position: 0.0; color: "#F8FBFF" }
    //         GradientStop { position: 1.0; color: "#EDF2F7" }
    //     }
    // }

    // --- 核心算法：设备 ID 生成与查重 ---
    function generateSmartDeviceId(sceneName, typeName) {
        let finalId = ""
        let isDuplicate = true
        let attempts = 0

        while(isDuplicate && attempts < 50) {
            let randomNum = Math.floor(1000 + Math.random() * 9000) // 4位随机数
            // 命名法：用户ID + 场景名 + 类型名 + 随机数
            finalId = currentUserId + "_" + sceneName + "_" + typeName + "_" + randomNum

            // 查重逻辑
            isDuplicate = false
            for(let i = 0; i < myMqtt.deviceCount; i++) {
                if(myMqtt.getDeviceIdByIndex(i) === finalId) {
                    isDuplicate = true
                    break
                }
            }
            attempts++
        }
        return finalId
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.bottomMargin: 10
        spacing: 0

        // 1. 顶部标题栏 (UI 升级版)
        Item {
            id: headerArea
            Layout.fillWidth: true
            Layout.preferredHeight: 110

            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 25; anchors.rightMargin: 25

                ColumnLayout {
                    spacing: 4
                    Text { text: "设备管理"; font.pixelSize: 28; font.bold: true; color: "#1A1A1A" }
                    Text { text: "管理您的智能终端设备"; font.pixelSize: 12; color: "#A0AEC0" }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    id: sortBtn
                    width: 50; height: 50; radius: 18
                    color: "white"
                    border.width: 1
                    border.color: "#E2E8F0"
                    Text { text: "≡"; font.pixelSize: 22; color: "#1A202C"; font.bold: true; anchors.centerIn: parent }
                    MouseArea { anchors.fill: parent; onClicked: openSortPopup() }
                }

                Item { width: 12; height: 1 }

                // 悬浮感添加按钮
                Rectangle {
                    width: 50; height: 50; radius: 18; color: "#3182CE"
                    layer.enabled: true
                    layer.effect: DropShadow { radius: 12; color: "#403182CE" }
                    Text { text: "+"; font.pixelSize: 26; color: "white"; anchors.centerIn: parent }
                    MouseArea { anchors.fill: parent; onClicked: addDevicePopup.open() }
                }
            }
        }

        Item { Layout.fillWidth: true; Layout.preferredHeight: 0 }

        Item {
            id: sceneEditArea
            Layout.fillWidth: true
            Layout.preferredHeight: 45

            ListView {
                id: sceneTabEdit
                anchors.fill: parent; orientation: ListView.Horizontal; spacing: 30
                currentIndex: 0
                leftMargin: 20
                model: ["全部"].concat(myMqtt.sceneNames)
                delegate: Text {
                    text: modelData
                    font.pixelSize: sceneTabEdit.currentIndex === index ? 18 : 16
                    font.bold: sceneTabEdit.currentIndex === index
                    color: sceneTabEdit.currentIndex === index ? "#1A202C" : "#A0AEC0"
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            sceneTabEdit.currentIndex = index
                            if (index === 0) {
                                myMqtt.currentSceneIndex = -1
                            } else {
                                myMqtt.currentSceneIndex = index - 1
                            }
                        }
                    }
                }
            }
        }

        Item { Layout.fillWidth: true; Layout.preferredHeight: 12 }

        // 搜索栏
        Rectangle {
            Layout.fillWidth: true
            height: 44
            radius: 12
            color: "#F8F9FB"
            Layout.leftMargin: 25
            Layout.rightMargin: 25
            Layout.bottomMargin: 10

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Text { text: "🔍"; font.pixelSize: 14; color: "#A0AEC0" }

                TextField {
                    id: searchField
                    placeholderText: "搜索设备..."
                    Layout.fillWidth: true
                    background: Rectangle { color: "transparent" }
                    onTextChanged: root.searchQuery = text.toLowerCase()
                }

                Text {
                    text: "✕"
                    visible: searchField.text !== ""
                    color: "#A0AEC0"
                    font.pixelSize: 12
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            searchField.text = ""
                            root.searchQuery = ""
                        }
                    }
                }
            }
        }

        // 3. 设备列表
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: root.width
            contentHeight: Math.max(deviceList.height, height)
            clip: true
            interactive: true

            Item {
                id: centerHint
                anchors.fill: parent
                visible: myMqtt.homeNames.length === 0 || myMqtt.sceneNames.length === 0

                Column {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 60, 360)
                    spacing: 12

                    Text {
                        text: "还不能添加设备"
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 18
                        font.bold: true
                        color: "#1A202C"
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        font.pixelSize: 13
                        color: "#64748B"
                        text: {
                            if (myMqtt.homeNames.length === 0)
                                return "请先在【场景管理】创建大场景（家庭/办公地点）。大场景创建完成后，才可以继续添加小场景（房间/区域）。"
                            return "当前大场景下尚未配置小场景。请先添加小场景（房间/区域），设备将归属到对应的小场景。"
                        }
                    }

                    Rectangle {
                        width: 140
                        height: 42
                        radius: 14
                        color: "#3182CE"
                        anchors.horizontalCenter: parent.horizontalCenter

                        Text {
                            anchors.centerIn: parent
                            text: "去场景管理"
                            color: "white"
                            font.pixelSize: 14
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: rootWindow.currentPage = 2
                        }
                    }
                }
            }

            Grid {
                id: deviceList
                columns: 2; spacing: 16
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.width - 40
                visible: myMqtt.homeNames.length > 0 && myMqtt.sceneNames.length > 0

                Repeater {
                    id: deviceRepeater
                    model: root.deviceOrder
                    delegate: Component {
                        id: deviceDelegate
                        Rectangle {
                            id: deviceCard
                            property int deviceIdx: modelData
                            width: (root.width - 60) / 2
                            height: 170; radius: 24; color: "white"

                            visible: {
                                let name = myMqtt.getDeviceAlias(deviceCard.deviceIdx).toLowerCase()
                                let loc = root.getDisplayLocation(deviceCard.deviceIdx).toLowerCase()
                                root.searchQuery === "" || name.indexOf(root.searchQuery) >= 0 || loc.indexOf(root.searchQuery) >= 0
                            }

                            layer.enabled: true
                            layer.effect: DropShadow { radius: 15; color: "#0D000000"; samples: 20 }

                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 18; spacing: 12

                                Rectangle {
                                    width: 40; height: 40; radius: 12
                                    color: getTypeColor(myMqtt.getDeviceType(deviceCard.deviceIdx))
                                    Text { text: getTypeIcon(myMqtt.getDeviceType(deviceCard.deviceIdx)); font.pixelSize: 20; anchors.centerIn: parent }
                                }

                                Column {
                                    Layout.fillWidth: true; spacing: 4
                                    Text {
                                        id: deviceAliasText
                                        text: myMqtt.getDeviceAlias(deviceCard.deviceIdx)
                                        font.pixelSize: 16; font.bold: true; color: "#2D3748"
                                        elide: Text.ElideRight; width: parent.width
                                    }
                                    Text {
                                        id: deviceLocationText
                                        text: "📍 " + root.getDisplayLocation(deviceCard.deviceIdx)
                                        font.pixelSize: 11; color: "#A0AEC0"
                                    }

                                    // 关键：监听属性变更信号
                                    Connections {
                                        target: myMqtt
                                        function onDeviceDataChanged(targetIdx, prop, val) {
                                            if (targetIdx === deviceCard.deviceIdx) {
                                                if (prop === "alias") deviceAliasText.text = val
                                                else if (prop === "location") deviceLocationText.text = "📍 " + root.getDisplayLocation(deviceCard.deviceIdx)
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "编辑"; color: "#3182CE"; font.pixelSize: 12; font.bold: true
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                editDeviceId = myMqtt.getDeviceIdByIndex(deviceCard.deviceIdx)
                                                editDeviceIndex = deviceCard.deviceIdx
                                                editDevicePopup.open()
                                            }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: "移除"; color: "#E53E3E"; font.pixelSize: 12; font.bold: true
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: { deleteConfirmDialog.indexToDelete = deviceCard.deviceIdx; deleteConfirmDialog.open() }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: sortPopup
        parent: root
        width: 170
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            radius: 16
            color: "white"
            border.width: 1
            border.color: "#E2E8F0"
            layer.enabled: true
            layer.effect: DropShadow { radius: 18; color: "#1A000000"; samples: 20 }
        }

        contentItem: Item {
            implicitWidth: 170
            implicitHeight: col.implicitHeight + 12
            Column {
                id: col
                anchors.fill: parent
                anchors.margins: 6
                spacing: 0
                Repeater {
                    model: [
                        { text: "按电器", v: 0 },
                        { text: "按名字", v: 1 },
                        { text: "按位置", v: 2 }
                    ]
                    delegate: Rectangle {
                        width: col.width
                        height: 42
                        radius: 12
                        color: (deviceSortMode === modelData.v) ? "#F0F5FF" : "transparent"
                        Text {
                            text: modelData.text
                            font.pixelSize: 14
                            color: "#1A202C"
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            verticalAlignment: Text.AlignVCenter
                        }

                        Text {
                            text: deviceSortMode === modelData.v ? "✓" : ""
                            font.pixelSize: 14
                            color: "#3182CE"
                            font.bold: true
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                deviceSortMode = modelData.v
                                rebuildDeviceOrder()
                                sortPopup.close()
                            }
                        }
                    }
                }
            }
        }
    }

    // --- 弹窗：添加新终端 ---
    Popup {
        id: addDevicePopup
        x: (parent.width - width) / 2; y: (parent.height - height) / 2
        width: 360; height: 560; modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            radius: 32; color: "white"
            layer.enabled: true
            layer.effect: DropShadow { radius: 25; color: "#15000000"; samples: 20 }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Text { text: "添加设备"; font.pixelSize: 20; font.bold: true; color: "#1A202C" }
                Item { Layout.fillWidth: true }
                Button {
                    text: "✕"
                    flat: true
                    enabled: !addingInProgress
                    onClicked: addDevicePopup.close()
                    contentItem: Text { text: "✕"; font.pixelSize: 14; color: "#A0AEC0"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { color: "transparent" }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: [
                        { t: "填写信息", done: addWizardPage > 0, now: addWizardPage === 0 },
                        { t: "连接设备", done: addWizardPage > 1, now: addWizardPage === 1 },
                        { t: "完成", done: addWizardPage === 2, now: addWizardPage >= 2 }
                    ]
                    delegate: RowLayout {
                        spacing: 6
                        Rectangle {
                            width: 16; height: 16; radius: 8
                            color: modelData.done ? "#3182CE" : (modelData.now ? "#63B3ED" : "#E2E8F0")
                        }
                        Text {
                            text: modelData.t
                            font.pixelSize: 11
                            color: modelData.now ? "#2D3748" : "#A0AEC0"
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12
                    visible: addWizardPage === 0

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 8
                        Text { text: "存放区域"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }
                        ComboBox {
                            id: sceneCombo
                            Layout.fillWidth: true; height: 50
                            model: myMqtt.sceneNames.length > 0 ? myMqtt.sceneNames : ["请先创建场景"]
                            enabled: myMqtt.sceneNames.length > 0
                            contentItem: Text {
                                leftPadding: 18; text: sceneCombo.displayText
                                font.pixelSize: 15; color: sceneCombo.enabled ? "#2D3748" : "#A0AEC0"
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle { radius: 14; color: "#F8F9FB"; anchors.fill: parent }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 8
                        Text { text: "设备种类"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }
                        ComboBox {
                            id: typeCombo
                            Layout.fillWidth: true; height: 50
                            model: deviceTypeNames
                            enabled: myMqtt.sceneNames.length > 0
                            contentItem: Text {
                                leftPadding: 18; text: typeCombo.displayText
                                font.pixelSize: 15; color: typeCombo.enabled ? "#2D3748" : "#A0AEC0"
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle { radius: 14; color: "#F8F9FB"; anchors.fill: parent }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 8
                        Text { text: "显示名称"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }
                        TextField {
                            id: nameIn
                            Layout.fillWidth: true; height: 50
                            placeholderText: "例如：卧室主灯"
                            enabled: myMqtt.sceneNames.length > 0
                            leftPadding: 18; font.pixelSize: 15; color: "#2D3748"
                            background: Rectangle { radius: 14; color: "#F8F9FB"; anchors.fill: parent }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 8
                        Text { text: "设备配对码"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }
                        RowLayout {
                            Layout.fillWidth: true
                            TextField {
                                id: deviceIdIn
                                Layout.fillWidth: true; height: 50
                                placeholderText: "例如：AC-LIVING-001（设备铭牌/包装盒可见）"
                                leftPadding: 18; font.pixelSize: 15; color: "#2D3748"
                                background: Rectangle { radius: 14; color: "#F8F9FB"; anchors.fill: parent }
                            }
                            Button {
                                text: "随机"
                                onClicked: {
                                    let typeRaw = root.deviceTypes[typeCombo.currentIndex] || "DEV"
                                    let sceneAlias = myMqtt.getSceneAliasByIndex(sceneCombo.currentIndex) || "scene"
                                    deviceIdIn.text = typeRaw.toUpperCase() + "-" + sceneAlias.toUpperCase() + "-" + Math.floor(100 + Math.random() * 900)
                                }
                                contentItem: Text { text: "随机"; font.pixelSize: 13; font.bold: true; color: "#3182CE"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                background: Rectangle { radius: 14; color: "#EDF2FF" }
                                Layout.preferredWidth: 70
                                Layout.preferredHeight: 50
                            }
                        }
                        Text {
                            text: "系统会根据场景和设备类型自动生成规范设备ID，例如 1001_home_living_ac01。"
                            font.pixelSize: 11
                            color: "#A0AEC0"
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                            Layout.leftMargin: 5
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Button {
                        id: saveBtn
                        Layout.fillWidth: true; Layout.preferredHeight: 54
                        text: myMqtt.sceneNames.length > 0 ? "开始配网" : "无法添加 (无场景)"
                        enabled: myMqtt.sceneNames.length > 0
                                 && nameIn.text.trim().length > 0
                                 && deviceIdIn.text.trim().length > 0
                        contentItem: Text {
                            text: saveBtn.text
                            color: "white"; font.pixelSize: 16; font.bold: true
                            opacity: saveBtn.enabled ? 1.0 : 0.6
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            radius: 27
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: saveBtn.enabled ? "#4299E1" : "#CBD5E0" }
                                GradientStop { position: 1.0; color: saveBtn.enabled ? "#3182CE" : "#A0AEC0" }
                            }
                        }
                        onClicked: {
                            addingStatusText = "正在发起配网…"
                            let typeRaw = root.deviceTypes[typeCombo.currentIndex]
                            let sceneIdx = sceneCombo.currentIndex
                            let sceneAlias = myMqtt.getSceneAliasByIndex(sceneIdx)
                            let did = myMqtt.addDeviceToScene(sceneIdx, nameIn.text.trim(), typeRaw, sceneAlias, deviceIdIn.text.trim())
                            if (did === undefined || did === null || String(did).length === 0) {
                                addingStatusText = "添加失败：设备编号已存在或不合法"
                                addWizardPage = 3
                            }
                        }
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 14
                    visible: addWizardPage === 1
                    Item { Layout.fillHeight: true }
                    BusyIndicator {
                        running: true
                        Layout.alignment: Qt.AlignHCenter
                        width: 48; height: 48
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "正在连接设备"
                        font.pixelSize: 18
                        font.bold: true
                        color: "#1A202C"
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: addingStatusText
                        font.pixelSize: 13
                        color: "#718096"
                        wrapMode: Text.WordWrap
                    }
                    Item { Layout.fillHeight: true }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12
                    visible: addWizardPage === 2
                    Item { Layout.fillHeight: true }
                    Text { text: "✓"; font.pixelSize: 46; color: "#38A169"; Layout.alignment: Qt.AlignHCenter }
                    Text {
                        text: "设备添加成功"
                        font.pixelSize: 20
                        font.bold: true
                        color: "#1A202C"
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Text {
                        text: "已完成配网并接入当前场景，可前往我的设备查看实时状态。"
                        font.pixelSize: 13
                        color: "#718096"
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Button {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        text: "完成"
                        onClicked: addDevicePopup.close()
                        contentItem: Text { text: "完成"; font.pixelSize: 16; font.bold: true; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        background: Rectangle { radius: 26; color: "#3182CE" }
                    }
                    Item { Layout.fillHeight: true }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12
                    visible: addWizardPage === 3
                    Item { Layout.fillHeight: true }
                    Text { text: "!"; font.pixelSize: 44; color: "#E53E3E"; Layout.alignment: Qt.AlignHCenter }
                    Text {
                        text: "连接失败"
                        font.pixelSize: 20
                        font.bold: true
                        color: "#1A202C"
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: addingStatusText.length > 0 ? addingStatusText : "设备未响应，请检查设备上电与网络后重试。"
                        font.pixelSize: 13
                        color: "#718096"
                        wrapMode: Text.WordWrap
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 50
                            text: "返回修改"
                            onClicked: addWizardPage = 0
                            contentItem: Text { text: "返回修改"; font.pixelSize: 15; font.bold: true; color: "#3182CE"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                            background: Rectangle { radius: 24; color: "#EDF2FF" }
                        }
                        Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 50
                            text: "重试配网"
                            onClicked: addWizardPage = 0
                            contentItem: Text { text: "重试配网"; font.pixelSize: 15; font.bold: true; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                            background: Rectangle { radius: 24; color: "#3182CE" }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }

        onClosed: {
            resetAddWizard()
        }
    }

    // --- 编辑设备弹窗 ---
    Popup {
        id: editDevicePopup
        x: (parent.width - width) / 2; y: (parent.height - height) / 2
        width: 380; height: 420; modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle { radius: 28; color: "white" }

        onOpened: {
            if (editDeviceId === "") editDeviceId = myMqtt.getDeviceIdByIndex(editDeviceIndex)
            let idx = root.findIndexByDeviceId(editDeviceId)
            if (idx >= 0) editDeviceIndex = idx

            editNameIn.text = myMqtt.getDeviceAlias(editDeviceIndex)
            editHomeCombo.currentIndex = myMqtt.currentHomeIndex

            let sceneIdx = myMqtt.getDeviceSceneIndexInCurrentHome(editDeviceId)
            if (sceneIdx < 0) sceneIdx = 0
            editSceneCombo.currentIndex = sceneIdx
        }

        onClosed: {
            editDeviceId = ""
            editDeviceIndex = -1
        }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 24; spacing: 16

            RowLayout {
                Layout.fillWidth: true
                Text { text: "编辑设备"; font.pixelSize: 18; font.bold: true; color: "#1A202C" }
                Item { Layout.fillWidth: true }
                Button {
                    text: "✕"
                    flat: true
                    onClicked: editDevicePopup.close()
                    contentItem: Text { text: "✕"; font.pixelSize: 14; color: "#A0AEC0"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { color: "transparent" }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10
                Text { text: "设备名称"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }
                TextField {
                    id: editNameIn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    placeholderText: "设备名称"
                    font.pixelSize: 15
                    leftPadding: 18
                    background: Rectangle { radius: 12; color: "#F8F9FB" }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text { text: "所属大场景"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }

                ComboBox {
                    id: editHomeCombo
                    Layout.fillWidth: true; height: 48
                    model: myMqtt.homeNames

                    contentItem: Text {
                        leftPadding: 18
                        text: editHomeCombo.displayText
                        font.pixelSize: 15
                        color: "#2D3748"
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 12
                        color: "#F8F9FB"
                        anchors.fill: parent
                        border.width: editHomeCombo.activeFocus ? 1 : 0
                        border.color: "#3182CE"
                    }
                    popup: Popup {
                        y: editHomeCombo.height + 6
                        width: editHomeCombo.width
                        implicitHeight: Math.min(contentItem.implicitHeight, 240)
                        padding: 6
                        background: Rectangle { radius: 16; color: "white"; border.width: 1; border.color: "#E2E8F0" }
                        contentItem: ListView {
                            clip: true
                            implicitHeight: contentHeight
                            model: editHomeCombo.delegateModel
                            currentIndex: editHomeCombo.highlightedIndex
                            delegate: ItemDelegate {
                                width: ListView.view.width
                                text: modelData
                                highlighted: ListView.isCurrentItem
                                contentItem: Text {
                                    text: modelData
                                    font.pixelSize: 14
                                    color: highlighted ? "#1A202C" : "#2D3748"
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                                background: Rectangle { radius: 12; color: highlighted ? "#EDF2F7" : "transparent" }
                            }
                        }
                    }
                }

                Text { text: "所属房间"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }

                ComboBox {
                    id: editSceneCombo
                    Layout.fillWidth: true; height: 48
                    model: myMqtt.sceneNamesForHome(editHomeCombo.currentIndex)

                    onModelChanged: {
                        if (editSceneCombo.currentIndex < 0 || editSceneCombo.currentIndex >= editSceneCombo.count) editSceneCombo.currentIndex = 0
                    }

                    contentItem: Text {
                        leftPadding: 18
                        text: editSceneCombo.displayText
                        font.pixelSize: 15
                        color: "#2D3748"
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 12
                        color: "#F8F9FB"
                        anchors.fill: parent
                        border.width: editSceneCombo.activeFocus ? 1 : 0
                        border.color: "#3182CE"
                    }
                    popup: Popup {
                        y: editSceneCombo.height + 6
                        width: editSceneCombo.width
                        implicitHeight: Math.min(contentItem.implicitHeight, 240)
                        padding: 6
                        background: Rectangle { radius: 16; color: "white"; border.width: 1; border.color: "#E2E8F0" }
                        contentItem: ListView {
                            clip: true
                            implicitHeight: contentHeight
                            model: editSceneCombo.delegateModel
                            currentIndex: editSceneCombo.highlightedIndex
                            delegate: ItemDelegate {
                                width: ListView.view.width
                                text: modelData
                                highlighted: ListView.isCurrentItem
                                contentItem: Text {
                                    text: modelData
                                    font.pixelSize: 14
                                    color: highlighted ? "#1A202C" : "#2D3748"
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                                background: Rectangle { radius: 12; color: highlighted ? "#EDF2F7" : "transparent" }
                            }
                        }
                    }
                }
            }

            RowLayout {
                spacing: 15
                Button {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    text: "取消"
                    onClicked: editDevicePopup.close()
                    contentItem: Text {
                        text: "取消"
                        font.pixelSize: 14
                        font.bold: true
                        color: "#475569"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 14
                        color: "#F1F5F9"
                    }
                }
                Button {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    text: "保存"
                    contentItem: Text {
                        text: "保存"
                        font.pixelSize: 14
                        font.bold: true
                        color: "white"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle { radius: 14; color: "#3182CE" }
                    onClicked: {
                        if (editNameIn.text.trim() !== "") {
                            myMqtt.moveDevice(editDeviceId, editHomeCombo.currentIndex, editSceneCombo.currentIndex, editNameIn.text.trim())
                            myMqtt.currentHomeIndex = editHomeCombo.currentIndex
                            myMqtt.currentSceneIndex = editSceneCombo.currentIndex
                            sceneTabEdit.currentIndex = editSceneCombo.currentIndex + 1
                            rebuildDeviceOrder()
                            editDevicePopup.close()
                        }
                    }
                }
            }
        }
    }

    // --- 删除确认 ---
    Popup {
        id: deleteConfirmDialog
        property int indexToDelete: -1
        x: (parent.width - width) / 2; y: (parent.height - height) / 2
        width: 280; height: 180; modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle { radius: 28; color: "white" }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 25; spacing: 20
            Text { text: "确定要移除此设备？"; font.bold: true; Layout.alignment: Qt.AlignHCenter }
            RowLayout {
                spacing: 15
                Button {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    text: "取消"
                    onClicked: deleteConfirmDialog.close()
                    contentItem: Text {
                        text: "取消"
                        font.pixelSize: 14
                        font.bold: true
                        color: "#475569"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle { radius: 14; color: "#F1F5F9" }
                }
                Button {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    text: "删除"
                    contentItem: Text {
                        text: "删除"
                        font.pixelSize: 14
                        font.bold: true
                        color: "white"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle { radius: 14; color: "#E53E3E" }
                    onClicked: { myMqtt.deleteDevice(deleteConfirmDialog.indexToDelete); deleteConfirmDialog.close() }
                }
            }
        }
    }

    // --- 样式辅助函数 ---
    function getDisplayLocation(deviceIdx) {
        let loc = myMqtt.getDeviceLocation(deviceIdx)
        if (loc === "") return "未设置"
        let byName = myMqtt.sceneNames.indexOf(loc)
        if (byName >= 0) return loc
        for (let i = 0; i < myMqtt.sceneNames.length; i++) {
            if (myMqtt.getSceneAliasByIndex(i) === loc) return myMqtt.sceneNames[i]
        }
        return loc
    }

    function getSceneIndexByLocation(locationValue) {
        if (locationValue === "") return -1
        let byName = myMqtt.sceneNames.indexOf(locationValue)
        if (byName >= 0) return byName
        for (let i = 0; i < myMqtt.sceneNames.length; i++) {
            if (myMqtt.getSceneAliasByIndex(i) === locationValue) return i
        }
        return -1
    }
    function getTypeColor(t) {
        let colors = {"AC":"#ED8936","Light":"#ECC94B","Curtain":"#9F7AEA","Plug":"#48BB78","TV":"#2D3748","Lock":"#718096","Fan":"#3182CE","Heater":"#ED8936","Speaker":"#6B46C1","Camera":"#2D3748"}
        return colors[t] || "#A0AEC0"
    }
    function getTypeIcon(t) {
        let icons = {"AC":"❄","Light":"💡","Curtain":"🪟","Plug":"🔌","TV":"📺","Lock":"🔒","Fan":"🌀","Heater":"♨","Speaker":"🔊","Camera":"📷"}
        return icons[t] || "❓"
    }
}
