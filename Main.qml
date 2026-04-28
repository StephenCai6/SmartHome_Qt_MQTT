import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "components"
import Qt5Compat.GraphicalEffects

Window {
    id: root
    width: 500; height: 750
    visible: true
    title: myMqtt.loggedIn ? "智能家居" : "智能家居 - 登录"

    property int currentPage: 0
    property int deviceSortMode: 0 // 0: 按电器  1: 按名字  2: 按位置
    property var deviceOrder: []
    property string globalNotice: ""
    readonly property color primaryBlue: "#3182CE"
    readonly property bool hasHomes: myMqtt.homeNames.length > 0
    readonly property bool hasScenes: myMqtt.sceneNames.length > 0
    readonly property bool hasDevices: myMqtt.deviceCount > 0
    readonly property bool showStructuredHomeHeader: hasHomes && hasScenes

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

    function openSortPopup() {
        let p = sortBtn.mapToItem(root.contentItem, 0, sortBtn.height)
        sortPopup.x = p.x + sortBtn.width - sortPopup.width
        sortPopup.y = p.y + 8
        sortPopup.open()
    }

    // --- 背景 ---
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#E6F3FF" } // 顶部淡蓝
            GradientStop { position: 0.4; color: "#F5F8FC" } // 中间过渡
            GradientStop { position: 1.0; color: "#F7F9FC" } // 底部浅灰蓝
        }
    }

    Timer {
        id: noticeTimer
        interval: 3200
        repeat: false
        onTriggered: root.globalNotice = ""
    }

    // 主容器
    Item {
        id: mainLayout
        anchors.fill: parent
        anchors.leftMargin: 28; anchors.rightMargin: 28
        anchors.topMargin: 20
        visible: myMqtt.loggedIn

        // 1. 顶部标题区域
        Item {
            id: headerArea
            width: parent.width
            height: 92
            visible: currentPage === 0

            // 使用普通 Item/anchors 布局来保证绝对对齐，放弃 RowLayout 复杂的自适应
            Item {
                anchors.fill: parent
                anchors.leftMargin: 5
                anchors.rightMargin: 5

                // 左侧文本区
                Column {
                    id: titleColumn
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -4
                    spacing: 6
                    
                    RowLayout {
                        spacing: 8
                        Text { 
                            id: mainTitle
                            text: {
                                let userName = myMqtt.currentUserName ? String(myMqtt.currentUserName) : ""
                                let homeName = myMqtt.currentHomeName ? String(myMqtt.currentHomeName) : ""
                                if (!root.showStructuredHomeHeader) {
                                    if (userName.length > 0) return "欢迎使用智能家居，" + userName
                                    return "欢迎使用智能家居"
                                }
                                if (userName.length > 0 && homeName.length > 0) return userName + "的" + homeName
                                if (userName.length > 0) return userName
                                if (homeName.length > 0) return homeName
                                return "智能家居"
                            }
                            font.pixelSize: 26; font.bold: true; color: "#1A1A1A" 
                        }
                    }

                    Text {
                        id: runningCountText
                        property int runningCount: myMqtt.getRunningDeviceCount()
                        text: {
                            if (!root.hasHomes) return "当前尚未配置大场景，创建大场景后才可以继续添加小场景与设备。"
                            if (!root.hasScenes) return "当前大场景下尚未配置小场景，请先创建一个小场景以便承载设备。"
                            return runningCount + " 个设备在运行中"
                        }
                        font.pixelSize: 14; color: "#5A6A7A" 
                    }

                    Connections {
                        target: myMqtt
                        function onDeviceDataChanged(idx, prop, val) {
                            if (prop === "power") runningCountText.runningCount = myMqtt.getRunningDeviceCount()
                        }
                        function onDeviceListChanged() {
                            runningCountText.runningCount = myMqtt.getRunningDeviceCount()
                            rebuildDeviceOrder()
                        }
                    }
                }

                // 右侧麦克风按钮 (绝对绑定到大标题的垂直中心)
                Rectangle {
                    width: 48; height: 48
                    anchors.right: parent.right
                    // 【关键】直接对齐大标题的垂直中心
                    anchors.verticalCenter: titleColumn.verticalCenter 
                    visible: root.showStructuredHomeHeader
                    radius: 24
                    
                    // 默认淡蓝色，录音时带有绿色渐变或纯绿
                    color: micMouseArea.containsMouse ? (micIcon.recording ? "#43A047" : "#D0E0F0") : (micIcon.recording ? "#4CAF50" : "#E8EEF3")
                    
                    Behavior on color { ColorAnimation { duration: 200 } }

                    // 阴影提升质感
                    layer.enabled: true
                    layer.effect: DropShadow {
                        radius: 8; samples: 16; color: "#15000000"; verticalOffset: 2
                    }

                    Connections {
                        target: voiceManager
                        function onStatusChanged(status) {
                            if (status === "已停止" || status === "连接错误" || status === "实时监听中..." || status === "实时监听已关闭") {
                                micIcon.recording = false
                            }
                        }
                    }

                    // 录音波纹动画效果
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width; height: parent.height; radius: width/2
                        color: "#4CAF50"
                        opacity: 0.3
                        visible: micIcon.recording
                        SequentialAnimation on scale {
                            running: micIcon.recording
                            loops: Animation.Infinite
                            NumberAnimation { from: 1.0; to: 1.35; duration: 800; easing.type: Easing.OutQuad }
                            NumberAnimation { from: 1.35; to: 1.0; duration: 800; easing.type: Easing.InQuad }
                        }
                    }

                    // 麦克风图标
                    Image {
                        id: micIcon
                        anchors.centerIn: parent
                        width: 24; height: 24
                        fillMode: Image.PreserveAspectFit
                        // 使用一个统一的图标，通过 ColorOverlay 改变颜色
                        source: recording ? "icons/mic_on.svg" : "icons/mic_off.svg"
                        property bool recording: false

                        ColorOverlay {
                            anchors.fill: parent
                            source: micIcon
                            // 录音时图标变白，平时为深灰色
                            color: micIcon.recording ? "#FFFFFF" : "#5A6A7A"
                            antialiasing: true
                            Behavior on color { ColorAnimation { duration: 200 } }
                        }
                        
                        // 点击时的微小缩放反馈
                        scale: micMouseArea.pressed ? 0.9 : 1.0
                        Behavior on scale { NumberAnimation { duration: 100 } }
                    }

                    MouseArea {
                        id: micMouseArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: {
                            if(!micIcon.recording) {
                                voiceManager.startRecognition()
                                micIcon.recording = true
                            } else {
                                voiceManager.stopRecognition()
                                micIcon.recording = false
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: noticeBanner
            visible: currentPage === 0 && root.globalNotice !== ""
            opacity: visible ? 1 : 0
            anchors.top: headerArea.bottom
            anchors.topMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 360)
            height: noticeText.implicitHeight + 18
            radius: 16
            color: "#EEF6FF"
            border.width: 1
            border.color: "#BFDBFE"
            z: 10

            Behavior on opacity { NumberAnimation { duration: 180 } }

            Text {
                id: noticeText
                anchors.centerIn: parent
                width: parent.width - 28
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: "#1D4ED8"
                font.pixelSize: 12
                font.bold: true
                text: root.globalNotice
            }
        }

        // 2. 天气信息卡片
        Item {
            id: weatherCardArea
            width: parent.width
            height: root.showStructuredHomeHeader ? 100 : 0
            anchors.top: noticeBanner.visible ? noticeBanner.bottom : headerArea.bottom
            anchors.topMargin: noticeBanner.visible ? 10 : 2
            visible: currentPage === 0 && root.showStructuredHomeHeader

            WeatherCard {
                anchors.fill: parent
            }
        }

        // 3. 场景栏
        Item {
            id: sceneArea
            width: parent.width; height: root.hasScenes ? 50 : 0
            anchors.top: weatherCardArea.bottom; anchors.topMargin: root.showStructuredHomeHeader ? 20 : 8
            visible: currentPage === 0 && root.hasScenes

            RowLayout {
                anchors.fill: parent
                
                // 左侧可滑动场景列表
                ListView {
                    id: sceneTab
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    orientation: ListView.Horizontal
                    spacing: 25
                    leftMargin: 10
                    rightMargin: 14
                    clip: true
                    currentIndex: 0

                    model: root.hasScenes ? ["全部"].concat(myMqtt.sceneNames) : []

                    delegate: Item {
                        id: sceneItem
                        readonly property bool selected: ListView.isCurrentItem
                        width: sceneText.implicitWidth + 6
                        height: ListView.view ? ListView.view.height : 50

                        Text {
                            id: sceneText
                            anchors.centerIn: parent
                            text: modelData
                            font.pixelSize: sceneItem.selected ? 18 : 16
                            font.bold: sceneItem.selected
                            color: sceneItem.selected ? "#1A202C" : "#A0AEC0"
                            
                            Behavior on font.pixelSize { NumberAnimation { duration: 150 } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (ListView.view) ListView.view.currentIndex = index
                                if (index === 0) {
                                    myMqtt.currentSceneIndex = -1
                                } else {
                                    myMqtt.currentSceneIndex = index - 1
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    Layout.alignment: Qt.AlignVCenter
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    radius: 1
                    color: "#E2E8F0"
                }

                // 右侧排序按钮
                Rectangle {
                    id: sortBtn
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: 20
                    visible: root.hasScenes
                    radius: 12
                    color: "white"
                    border.width: 1
                    border.color: "#E2E8F0"
                    
                    Text {
                        anchors.centerIn: parent
                        text: "≡"
                        font.pixelSize: 20
                        color: "#1A202C"
                        font.bold: true
                    }
                    
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            openSortPopup()
                        }
                    }
                }
            }
        }

        // 4. 设备展示区
        Flickable {
            id: deviceFlickable
            width: parent.width
            // 使用 anchors 锁定上下边界，比手动计算 height 更稳
            anchors.top: sceneArea.bottom
            anchors.topMargin: 20
            anchors.bottom: navBar.top
            anchors.bottomMargin: 10
            contentHeight: deviceGrid.height + 40
            clip: true
            interactive: true
            visible: currentPage === 0

            Item {
                id: emptyState
                width: parent.width
                height: 280
                visible: !root.hasHomes || !root.hasScenes || !root.hasDevices

                Column {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 40, 320)
                    spacing: 12

                    Rectangle {
                        width: 72
                        height: 72
                        radius: 24
                        color: "#EAF3FF"
                        anchors.horizontalCenter: parent.horizontalCenter

                        Text {
                            anchors.centerIn: parent
                            text: !root.hasHomes ? "🏠" : (!root.hasScenes ? "🖼️" : "🔌")
                            font.pixelSize: 30
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 20
                        font.bold: true
                        color: "#1A202C"
                        text: {
                            if (!root.hasHomes) return "还没有配置大场景"
                            if (!root.hasScenes) return "还没有房间场景"
                            return "还没有添加设备"
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        font.pixelSize: 13
                        color: "#718096"
                        text: {
                            if (!root.hasHomes) return "请先创建一个大场景。大场景用于定义家庭或办公地点，创建完成后才可以继续添加小场景与设备。"
                            if (!root.hasScenes) return "当前已存在大场景，但还没有配置小场景。建议先补充客厅、卧室、厨房等空间，再进行设备接入。"
                            return "设备列表暂时还是空的，去设备管理里添加第一台设备吧。"
                        }
                    }

                    Rectangle {
                        width: 148
                        height: 42
                        radius: 14
                        color: "#3182CE"
                        anchors.horizontalCenter: parent.horizontalCenter

                        Text {
                            anchors.centerIn: parent
                            text: {
                                if (!root.hasHomes) return "去创建大场景"
                                if (!root.hasScenes) return "去添加小场景"
                                return "去设备管理"
                            }
                            color: "white"
                            font.pixelSize: 14
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (!root.hasHomes || !root.hasScenes)
                                    root.currentPage = 2
                                else
                                    root.currentPage = 1
                            }
                        }
                    }
                }
            }

            Grid {
                id: deviceGrid
                width: parent.width
                visible: root.hasHomes && root.hasScenes && root.hasDevices

                readonly property real cardWidth: 200  // 卡片固定宽度
                readonly property real minSpacing: 15  // 默认最小间隔

                // 1. 弹性列数演算 (完美对应论文公式)
                columns: Math.max(2, Math.floor(parent.width / (cardWidth + minSpacing)))

                // 2. 纵向间隔
                rowSpacing: 20

                // 3. 空间冗余补偿算法 (对应论文公式)
                columnSpacing: {
                    if (columns <= 1) return minSpacing;
                    return (parent.width - (columns * cardWidth)) / (columns - 1);
                }

                // 平滑移动动画
                move: Transition {
                    NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutQuint }
                }

                Repeater {
                    id: mainDeviceRepeater
                    model: root.deviceOrder
                    delegate: Rectangle {
                        width: deviceGrid.cardWidth
                        height: 280
                        radius: 28
                        color: "white"

                        layer.enabled: true
                        layer.effect: DropShadow { radius: 15; samples: 20; color: "#08000000"; verticalOffset: 4 }

                        Loader {
                            id: deviceLoader
                            property int deviceIdx: modelData
                            anchors.fill: parent

                            source: {
                                let trigger = myMqtt.currentSceneIndex
                                let type = myMqtt.getDeviceType(deviceIdx)
                                if (type === "AC") return "components/AirCard.qml"
                                if (type === "Light") return "components/LightCard.qml"
                                if (type === "Curtain") return "components/CurtainCard.qml"
                                if (type === "Plug") return "components/PlugCard.qml"
                                if (type === "TV") return "components/TVCard.qml"
                                if (type === "Lock") return "components/LockCard.qml"
                                if (type === "Fan") return "components/FanCard.qml"
                                if (type === "Heater") return "components/HeaterCard.qml"
                                if (type === "Speaker") return "components/SpeakerCard.qml"
                                if (type === "Camera") return "components/CameraCard.qml"
                                return "components/DeviceCard.qml"
                            }

                            onLoaded: {
                                if (!item) return;
                                function canSet(obj, key) { return obj && (typeof obj[key] !== "undefined"); }
                                item.deviceName = myMqtt.getDeviceAlias(deviceIdx)
                                item.deviceIndex = deviceIdx
                                // ... 以下初始化逻辑保持原样 ...
                                if (canSet(item, "power")) item.power = myMqtt.getDevicePower(deviceIdx)
                                if (canSet(item, "temp")) item.temp = myMqtt.getDeviceTemp(deviceIdx)
                                if (canSet(item, "mode")) item.mode = myMqtt.getDeviceMode(deviceIdx)
                                if (canSet(item, "position")) item.position = myMqtt.getDevicePos(deviceIdx)
                                if (canSet(item, "brightness")) item.brightness = myMqtt.getDeviceBrightness(deviceIdx)
                                if (canSet(item, "fan")) item.fan = myMqtt.getDeviceFan(deviceIdx)
                                if (canSet(item, "currentPower")) item.currentPower = myMqtt.getDevicePowerVal(deviceIdx)
                                if (canSet(item, "runTime")) item.runTime = myMqtt.getDeviceRunTime(deviceIdx)
                                if (canSet(item, "timerRemaining")) item.timerRemaining = myMqtt.getDeviceTimerRemaining(deviceIdx)
                                if (canSet(item, "channel")) item.channel = myMqtt.getDeviceChannel(deviceIdx)
                                if (canSet(item, "volume")) item.volume = myMqtt.getDeviceVolume(deviceIdx)
                                if (canSet(item, "locked")) item.locked = myMqtt.getDeviceLocked(deviceIdx)
                                if (canSet(item, "temperature")) item.temperature = myMqtt.getDeviceTemperature(deviceIdx)
                                if (canSet(item, "humidity")) item.humidity = myMqtt.getDeviceHumidity(deviceIdx)
                            }

                            Connections {
                                target: myMqtt
                                function onDeviceDataChanged(targetIndex, property, value) {
                                    if (targetIndex === deviceLoader.deviceIdx && deviceLoader.item) {
                                        let targetItem = deviceLoader.item;
                                        function canSet(obj, key) { return obj && (typeof obj[key] !== "undefined"); }
                                        if (property === "power" && canSet(targetItem, "power")) targetItem.power = Number(value)
                                        else if (property === "alias" && canSet(targetItem, "deviceName")) targetItem.deviceName = value
                                        else if (property === "temp" && canSet(targetItem, "temp")) targetItem.temp = Number(value)
                                        else if (property === "mode" && canSet(targetItem, "mode")) targetItem.mode = Number(value)
                                        else if (property === "fan" && canSet(targetItem, "fan")) targetItem.fan = Number(value)
                                        else if (property === "position" && canSet(targetItem, "position")) targetItem.position = Number(value)
                                        else if (property === "brightness" && canSet(targetItem, "brightness")) targetItem.brightness = Number(value)
                                        else if (property === "currentPower" && canSet(targetItem, "currentPower")) targetItem.currentPower = value
                                        else if (property === "runTime" && canSet(targetItem, "runTime")) targetItem.runTime = Number(value)
                                        else if (property === "timerRemaining" && canSet(targetItem, "timerRemaining")) targetItem.timerRemaining = Number(value)
                                        else if (property === "channel" && canSet(targetItem, "channel")) targetItem.channel = Number(value)
                                        else if (property === "volume" && canSet(targetItem, "volume")) targetItem.volume = Number(value)
                                        else if (property === "locked" && canSet(targetItem, "locked")) targetItem.locked = Number(value)
                                        else if (property === "temperature" && canSet(targetItem, "temperature")) targetItem.temperature = Number(value)
                                        else if (property === "humidity" && canSet(targetItem, "humidity")) targetItem.humidity = Number(value)
                                        else if (property === "swing" && canSet(targetItem, "swing")) targetItem.swing = Number(value)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // 4. 底部导航栏 - 用 anchors 固定在底部
        Rectangle {
            id: navBar
            width: parent.width
            height: 65
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 15
            radius: 20
            color: "white"
            layer.enabled: true
            layer.effect: DropShadow { color: "#15000000"; radius: 15; verticalOffset: -3 }

            Row {
                anchors.fill: parent
                Repeater {
                    model: [{name:"我的设备", i:"🏠"}, {name:"设备管理", i:"⚙️"}, {name:"场景管理", i:"🖼️"}, {name:"个人中心", i:"👤"}]
                    Rectangle {
                        width: navBar.width / 4; height: 65; color: "transparent"
                        Column {
                            anchors.centerIn: parent; spacing: 3
                            width: parent.width
                            Text { text: modelData.i; font.pixelSize: 18; opacity: root.currentPage === index ? 1 : 0.3; anchors.horizontalCenter: parent.horizontalCenter }
                            Text { text: modelData.name; font.pixelSize: 11; color: root.currentPage === index ? root.primaryBlue : "#A0AEC0"; anchors.horizontalCenter: parent.horizontalCenter }
                        }
                        MouseArea { anchors.fill: parent; onClicked: root.currentPage = index }
                    }
                }
            }
        }
    }
    // 页面加载器
    Loader {
        anchors.fill: parent
        anchors.margins: 20
        anchors.bottomMargin: 85
        visible: myMqtt.loggedIn && currentPage !== 0
        source: {
            if (currentPage === 1) return "DeviceEditPage.qml"
            if (currentPage === 2) return "SceneManagerPage.qml"
            if (currentPage === 3) return "ProfilePage.qml"
            return ""
        }
    }

    Loader {
        id: authLoader
        anchors.fill: parent
        active: !myMqtt.loggedIn
        source: "Login.qml"
        z: 100
    }

    Popup {
        id: sortPopup
        parent: root.contentItem
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 10

        background: Rectangle {
            radius: 14
            color: "white"
            border.width: 1
            border.color: "#E2E8F0"
        }

        contentItem: Column {
            spacing: 6

            Repeater {
                model: [
                    { text: "按电器", v: 0 },
                    { text: "按名字", v: 1 },
                    { text: "按位置", v: 2 }
                ]

                delegate: Rectangle {
                    width: 140
                    height: 34
                    radius: 10
                    color: (deviceSortMode === modelData.v) ? "#F0F5FF" : "transparent"

                    Text {
                        text: modelData.text
                        font.pixelSize: 12
                        color: "#1A202C"
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: deviceSortMode === modelData.v ? "√" : ""
                        font.pixelSize: 14
                        color: "#3182CE"
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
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

    Connections {
        target: myMqtt
        function onDeviceListChanged() { rebuildDeviceOrder() }
        function onLoginSucceeded() {
            currentPage = 0
            rebuildDeviceOrder()
        }
        function onHomeCreated(firstHome) {
            if (firstHome) {
                root.globalNotice = "大场景已创建，下一步请继续补充小场景，设备将归属于对应的小场景。"
                noticeTimer.restart()
            } else {
                root.globalNotice = "大场景已创建，可继续在该大场景下配置小场景。"
                noticeTimer.restart()
            }
        }
        function onAuthNotice(message) {
            if (message && message.length > 0) {
                root.globalNotice = message
                noticeTimer.restart()
            }
        }
        function onLoggedInChanged() {
            if (!myMqtt.loggedIn) {
                currentPage = 0
                deviceOrder = []
            }
        }
        function onCurrentSceneChanged() {
            let ci = myMqtt.currentSceneIndex
            sceneTab.currentIndex = (ci < 0) ? 0 : (ci + 1)
            rebuildDeviceOrder()
        }
        function onDeviceDataChanged(targetIndex, property, value) {
            if (property === "alias" || property === "location" || property === "type") rebuildDeviceOrder()
        }
    }

    Component.onCompleted: {
        if (myMqtt.loggedIn) {
            let ci = myMqtt.currentSceneIndex
            sceneTab.currentIndex = (ci < 0) ? 0 : (ci + 1)
            rebuildDeviceOrder()
        }
    }
}
