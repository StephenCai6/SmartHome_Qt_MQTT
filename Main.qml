import QtQuick
import QtQuick.Controls
import "components"
import Qt5Compat.GraphicalEffects


Window {
    id: root
    width: 500
    height: 750
    visible: true
    minimumWidth: 500
    title: qsTr("智能家居控制中心")
    color: "#F0F2F5"

    property int currentPage: 0

    Item {
        anchors.fill: parent
        anchors.margins: 20

        // Connections {
        //     target: voiceManager
        //     function onTextRecognized(data) {
        //         var parts = data.split("|");
        //         var speech = parts[0]; // 用户原话
        //         var p = parts[1];      // 解析出的属性 (temp/position/power...)
        //         var v = parts[2];      // 解析出的值 (26/50/1...)

        //         var isFound = false;

        //         // 核心：利用 mqttManager 遍历设备列表，对比 Alias (别名)
        //         for (var i = 0; i < mqttManager.deviceCount(); i++) {
        //             var alias = mqttManager.getDeviceAlias(i); // 获取你在数据库存的设备名

        //             // 只有当用户说话内容里【包含】了设备别名时，才执行操作
        //             if (speech.indexOf(alias) !== -1) {
        //                 console.log("语音联动成功：正在操作设备 " + alias + "，属性：" + p + "，值：" + v);

        //                 // 直接调用 mqttManager 的控制接口
        //                 mqttManager.sendDeviceControl(i, p, v);

        //                 voiceManager.statusChanged("已为您执行：" + alias + " " + speech);
        //                 isFound = true;
        //                 break; // 匹配到一个就跳出，防止重名干扰
        //             }
        //         }

        //         if (!isFound) {
        //             voiceManager.statusChanged("未在指令中识别到有效的设备名称");
        //         }
        //     }
        // }

        Connections {
            target: voiceManager
            function onTextRecognized(data) {
                var parts = data.split("|");
                if (parts.length < 3) return;

                var idx = parseInt(parts[0]);
                var p = parts[1];
                var v = parts[2];

                // 统一调用，不管是周玉琪还是空调，都走这一行
                console.log("执行控制指令 -> Index:" + idx + " Prop:" + p + " Val:" + v);
                myMqtt.sendDeviceControl(idx, p, parseInt(v));
            }
        }

        // --- 主布局 ---
        Column {
            id: mainLayout
            width: parent.width - 30
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 25
            visible: currentPage === 0

            // --- 顶部状态栏 (Header) ---
            Rectangle {
                id: headerBar
                width: parent.width
                height: 130
                color: "white"
                radius: 15
                border.color: "#E0E0E0"

                Row {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 15

                    // 1. 头像
                    Rectangle {
                        width: 60; height: 60; radius: 30
                        color: "#E3F2FD"
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            anchors.centerIn: parent
                            text: myMqtt.currentUserName.substring(0, 1)
                            color: "#2196F3"; font.bold: true; font.pixelSize: 24
                        }
                    }

                    // --- 2. 文字与场景选择 ---
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5 // 稍微收紧间距

                        Text {
                            text: "欢迎回来";
                            font.pixelSize: 12;
                            color: "#999"
                            leftPadding: 10 // 与 ComboBox 文字对齐
                        }

                        // 当前场景用电
                        Text {
                            id: energyText
                            text: "⚡ 今日用电 " + myMqtt.getCurrentSceneEnergy().toFixed(2) + " 度"
                            font.pixelSize: 11;
                            color: "#FF9800"
                            leftPadding: 10
                            Connections {
                                target: myMqtt
                                function onTodayEnergyChanged() {
                                    energyText.text = "⚡ 今日用电 " + myMqtt.getCurrentSceneEnergy().toFixed(2) + " 度"
                                }
                            }
                            Connections {
                                target: myMqtt
                                function onCurrentSceneChanged() {
                                    energyText.text = "⚡ 今日用电 " + myMqtt.getCurrentSceneEnergy().toFixed(2) + " 度"
                                }
                            }
                        }

                        // --- 优雅的场景选择器 (精致缩小版) ---
                        ComboBox {
                            id: sceneSelector
                            // 1. 缩小整体尺寸
                            width: 130; height: 26

                            model: myMqtt.sceneNames
                            currentIndex: myMqtt.currentSceneIndex

                            indicator: Item {}

                            // 1. 未展开时的显示效果
                            contentItem: Item {
                                anchors.fill: parent

                                Text {
                                    text: sceneSelector.displayText
                                    // 2. 减小字号，保持加粗
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: "#2196F3"
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    width: parent.width - 30
                                }

                                // 更加小巧的箭头
                                Text {
                                    text: "▼"
                                    font.pixelSize: 8
                                    color: "#2196F3"
                                    opacity: 0.5
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            // 2. 背景样式 (更轻量的圆角矩形)
                            background: Rectangle {
                                // 默认透明度极低的蓝，按下时变深
                                color: sceneSelector.pressed ? "#E3F2FD" : "#F0F7FF"
                                radius: 13 // 高度的一半，保持胶囊状
                                border.color: sceneSelector.pressed ? "#90CAF9" : "transparent"
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            // 3. 下拉菜单弹窗
                            popup: Popup {
                                y: sceneSelector.height + 4
                                width: sceneSelector.width + 10
                                height: Math.min(contentItem.implicitHeight, 200)
                                padding: 4

                                contentItem: ListView {
                                    clip: true
                                    implicitHeight: contentHeight
                                    model: sceneSelector.popup.visible ? sceneSelector.delegateModel : null
                                    currentIndex: sceneSelector.highlightedIndex
                                    ScrollIndicator.vertical: ScrollIndicator { }
                                }

                                background: Rectangle {
                                    color: "white"
                                    radius: 10
                                    layer.enabled: true
                                    layer.effect: DropShadow {
                                        color: "#15000000" // 阴影颜色减淡
                                        horizontalOffset: 0; verticalOffset: 3
                                        radius: 10; samples: 16
                                    }
                                }
                            }

                            // 4. 下拉菜单每一项
                            delegate: ItemDelegate {
                                id: itemDelegate
                                width: sceneSelector.width
                                height: 30 // 每一行的高度也相应减小
                                anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined

                                contentItem: Text {
                                    text: modelData
                                    // 非选中状态使用稍浅的颜色 (#666)
                                    color: (itemDelegate.highlighted || sceneSelector.currentIndex === index) ? "#2196F3" : "#666666"
                                    font.pixelSize: 12
                                    font.bold: itemDelegate.highlighted || sceneSelector.currentIndex === index
                                    verticalAlignment: Text.AlignVCenter
                                    leftPadding: 10
                                }

                                background: Rectangle {
                                    color: itemDelegate.highlighted ? "#E3F2FD" : "transparent"
                                    radius: 6
                                }

                                onClicked: sceneSelector.currentIndex = index
                            }

                            onActivated: (index) => {
                                console.log("切换到场景:", sceneSelector.textAt(index))
                                myMqtt.currentSceneIndex = index
                            }

                            Connections {
                                target: myMqtt
                                function onCurrentUserNameChanged() {
                                    sceneSelector.model = myMqtt.sceneNames
                                }
                            }
                        }
                    }

                    Item { width: parent.width - 320; height: 1 } // 占位

                    // 3. 语音
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 60; height: 60
                        color: "transparent"

                        // 用于观察 voiceManager 状态的连接
                        Connections {
                            target: voiceManager
                            function onStatusChanged(status) {
                                if (status === "已停止" || status === "离线") {
                                    micIcon.recording = false
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 4

                            Image {
                                id: micIcon
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 32; height: 32
                                fillMode: Image.PreserveAspectFit

                                source: recording ? "icons/mic_on.svg" : "icons/mic_off.svg"

                                // 增加简单的颜色渐变，让它看起来更高级
                                ColorOverlay {
                                    anchors.fill: parent
                                    source: micIcon
                                    color: micIcon.recording ? "#4CAF50" : "#666666" // 绿:正在录音，灰:闲置
                                    antialiasing: true
                                }

                                // 自定义属性，用于跟踪录音状态
                                property bool recording: false

                                // 增加点击手势
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: {
                                        if(!micIcon.recording) {
                                            console.log("QML: 开启语音...")
                                            voiceManager.startRecognition()
                                            micIcon.recording = true // 点击后立刻切换图标状态，给用户即时反馈
                                        } else {
                                            console.log("QML: 主动停止语音录制...")
                                            voiceManager.stopRecognition()
                                            micIcon.recording = false
                                        }
                                    }
                                }
                            }

                            // 可选：在图标下方保留一个非常淡的文本提示
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: micIcon.recording ? "正在听..." : "离线"
                                font.pixelSize: 10
                                color: micIcon.recording ? "#4CAF50" : "#999999"
                            }
                        }
                    }

                }
            }

            // --- 设备网格展示区 ---
            Flickable {
                id: deviceFlickable
                width: parent.width
                height: root.height - headerBar.height - mainLayout.spacing - 100 // 动态计算高度
                contentHeight: deviceGrid.height + 40
                clip: true

                Connections {
                    target: myMqtt
                    function onDeviceListChanged() {
                        console.log("检测到设备列表变化，正在刷新网格...")
                        deviceRepeater.model = 0
                        deviceRepeater.model = myMqtt.deviceCount
                    }
                }

                Grid {
                    id: deviceGrid
                    readonly property real cardWidth: 200    // 卡片固定宽度
                    readonly property real minSpacing: 15   // 默认最小间隔

                    // 计算列数：根据总宽度能容纳多少个 (卡片+最小间隔) 来决定
                    // 限制最小 2 列，最大 4 列
                    columns: {
                        let count = Math.floor(parent.width / (cardWidth + minSpacing));
                        // return Math.max(2, Math.min(4, count));  // 上限4
                        return Math.max(2, count);  // 无上限
                    }

                    // 纵向间隔：固定不变
                    rowSpacing: 20

                    // 横向间隔：根据宽度动态计算
                    columnSpacing:{
                        if (columns <= 1) return minSpacing;
                        return (parent.width - (columns * cardWidth)) / (columns - 1);
                    }

                    width: parent.width

                    // 添加平滑移动动画，当列数切换时卡片会滑过去
                    move: Transition {
                        NumberAnimation { properties: "x,y"; duration: 400; easing.type: Easing.OutQuint }
                    }

                    Repeater {
                        id: deviceRepeater
                        // 数量由 C++ 控制
                        model: myMqtt.deviceCount

                        Loader {
                            id: deviceLoader
                            property int myIndex: index

                            // 强制联动：当场景索引变化时，Loader 会重新计算 source 从而刷新卡片
                            source: {
                                let trigger = myMqtt.currentSceneIndex
                                let type = myMqtt.getDeviceType(myIndex)
                                if (type === "AC") return "components/AirCard.qml"
                                if (type === "Light") return "components/LightCard.qml"
                                if (type === "Curtain") return "components/CurtainCard.qml"
                                if (type === "Plug") return "components/PlugCard.qml"
                                return "components/DeviceCard.qml"
                            }

                            // 【核心改动】当组件加载完成，立刻同步 C++ 中的初始状态
                            onLoaded: {
                                if (!item) return;

                                // 设置基础元数据
                                item.deviceName = myMqtt.getDeviceAlias(myIndex)
                                item.deviceIndex = myIndex

                                // 初始状态拉取 (如果卡片有对应属性则赋值)
                                if (item.hasOwnProperty("power"))     item.power = myMqtt.getDevicePower(myIndex)
                                if (item.hasOwnProperty("temp"))       item.temp = myMqtt.getDeviceTemp(myIndex)
                                if (item.hasOwnProperty("mode"))       item.mode = myMqtt.getDeviceMode(myIndex)
                                if (item.hasOwnProperty("position"))   item.position = myMqtt.getDevicePos(myIndex)
                                if (item.hasOwnProperty("brightness")) item.brightness = myMqtt.getDeviceBrightness(myIndex)
                                if (item.hasOwnProperty("fan"))        item.fan = myMqtt.getDeviceFan(myIndex)
                                if (item.hasOwnProperty("currentPower"))  item.currentPower = myMqtt.getDevicePowerVal(myIndex)
                                if (item.hasOwnProperty("runTime"))      item.runTime = myMqtt.getDeviceRunTime(myIndex)
                                if (item.hasOwnProperty("timerRemaining")) item.timerRemaining = myMqtt.getDeviceTimerRemaining(myIndex)

                                console.log("设备加载完成:", item.deviceName, "索引:", myIndex)
                            }

                            // 接收来自 MQTT 的异步实时更新
                            Connections {
                                target: myMqtt
                                // (targetIndex, property, value) 对应 C++ emit 的参数
                                function onDeviceDataChanged(targetIndex, property, value) {
                                    if (targetIndex === myIndex && deviceLoader.item) {
                                        let targetItem = deviceLoader.item;

                                        // 实时刷新：property 要跟 C++ 的 key 对上，赋值目标要跟卡片属性对上
                                        if (property === "power") {
                                            targetItem.power = Number(value)
                                        } else if (property === "temp") {
                                            targetItem.temp = Number(value)
                                        } else if (property === "mode") {
                                            targetItem.mode = Number(value)
                                        } else if (property === "fan") {
                                            targetItem.fan = value
                                        } else if (property === "position") {
                                            targetItem.position = Number(value)
                                        } else if (property === "brightness") {
                                            targetItem.brightness = Number(value)
                                        } else if (property === "currentPower") {
                                            targetItem.currentPower = value
                                        } else if (property === "runTime") {
                                            targetItem.runTime = Number(value)
                                        } else if (property === "timerRemaining") {
                                            targetItem.timerRemaining = Number(value)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- 底部装饰栏 ---
        Item {
            width: parent.width
            height: 40
            anchors.bottom: parent.bottom
        }

        // 页面显示控制 - 设备管理
        Item {
            id: deviceEditPage
            anchors.fill: parent
            anchors.bottomMargin: 60
            visible: currentPage === 1

            Column {
                anchors.fill: parent
                topPadding: 20
                spacing: 20

                Text {
                    text: "设备管理"
                    font.pixelSize: 24
                    font.bold: true
                    color: "#333"
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Text {
                    text: "（预留UI，暂不实现功能）"
                    font.pixelSize: 14
                    color: "#999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // 页面显示控制 - 场景管理
        Item {
            id: sceneManagerPage
            anchors.fill: parent
            anchors.bottomMargin: 60
            visible: currentPage === 2

            Column {
                anchors.fill: parent
                topPadding: 20
                spacing: 20

                Text {
                    text: "场景管理"
                    font.pixelSize: 24
                    font.bold: true
                    color: "#333"
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Text {
                    text: "（预留UI，暂不实现功能）"
                    font.pixelSize: 14
                    color: "#999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // 页面显示控制 - 个人主页
        Item {
            id: profilePage
            anchors.fill: parent
            anchors.bottomMargin: 60
            visible: currentPage === 3

            Column {
                anchors.fill: parent
                topPadding: 20
                spacing: 15

                Text {
                    text: "个人主页"
                    font.pixelSize: 24
                    font.bold: true
                    color: "#333"
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Rectangle {
                    width: parent.width - 40
                    height: 100
                    radius: 12
                    color: "white"
                    anchors.horizontalCenter: parent.horizontalCenter

                    Column {
                        anchors.fill: parent
                        anchors.margins: 20

                        Row {
                            spacing: 15

                            Rectangle {
                                width: 60
                                height: 60
                                radius: 30
                                color: "#2196F3"

                                Text {
                                    text: myMqtt.currentUserName.charAt(0).toUpperCase()
                                    font.pixelSize: 28
                                    font.bold: true
                                    color: "white"
                                    anchors.centerIn: parent
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    text: myMqtt.currentUserName
                                    font.pixelSize: 20
                                    font.bold: true
                                    color: "#333"
                                }

                                Text {
                                    text: "用户"
                                    font.pixelSize: 14
                                    color: "#999"
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width - 40
                    height: 60
                    radius: 12
                    color: "white"
                    anchors.horizontalCenter: parent.horizontalCenter

                    Row {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 20
                        rightPadding: 20
                        spacing: 15

                        Text {
                            text: "实时监听模式"
                            font.pixelSize: 16
                            color: "#333"
                        }

                        Rectangle {
                            width: 50
                            height: 30
                            radius: 15
                            color: myMqtt.realtimeModeOn ? "#4CAF50" : "#ccc"

                            Rectangle {
                                width: 26
                                height: 26
                                radius: 13
                                color: "white"
                                x: myMqtt.realtimeModeOn ? 22 : 2
                                y: 2
                                Behavior on x {
                                    NumberAnimation { duration: 200 }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: myMqtt.toggleRealtimeMode()
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width - 40
                    height: 60
                    radius: 12
                    color: "white"
                    anchors.horizontalCenter: parent.horizontalCenter

                    Text {
                        text: "修改密码 >"
                        font.pixelSize: 16
                        color: "#333"
                        anchors.centerIn: parent
                    }
                }

                Rectangle {
                    width: parent.width - 40
                    height: 60
                    radius: 12
                    color: "white"
                    anchors.horizontalCenter: parent.horizontalCenter

                    Text {
                        text: "重命名 >"
                        font.pixelSize: 16
                        color: "#333"
                        anchors.centerIn: parent
                    }
                }

                Rectangle {
                    width: parent.width - 40
                    height: 60
                    radius: 12
                    color: "#FF5722"
                    anchors.horizontalCenter: parent.horizontalCenter

                    Text {
                        text: "退出登录"
                        font.pixelSize: 16
                        font.bold: true
                        color: "white"
                        anchors.centerIn: parent
                    }
                }
            }
        }

        // 底部导航栏
        Row {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 50

            Rectangle {
                width: parent.width / 4
                height: parent.height
                color: currentPage === 0 ? "#E3F2FD" : "transparent"

                Text {
                    text: "我的设备"
                    font.pixelSize: 12
                    color: currentPage === 0 ? "#2196F3" : "#999"
                    anchors.centerIn: parent
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: currentPage = 0
                }
            }

            Rectangle {
                width: parent.width / 4
                height: parent.height
                color: currentPage === 1 ? "#E3F2FD" : "transparent"

                Text {
                    text: "设备管理"
                    font.pixelSize: 12
                    color: currentPage === 1 ? "#2196F3" : "#999"
                    anchors.centerIn: parent
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: currentPage = 1
                }
            }

            Rectangle {
                width: parent.width / 4
                height: parent.height
                color: currentPage === 2 ? "#E3F2FD" : "transparent"

                Text {
                    text: "场景管理"
                    font.pixelSize: 12
                    color: currentPage === 2 ? "#2196F3" : "#999"
                    anchors.centerIn: parent
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: currentPage = 2
                }
            }

            Rectangle {
                width: parent.width / 4
                height: parent.height
                color: currentPage === 3 ? "#E3F2FD" : "transparent"

                Text {
                    text: "我的"
                    font.pixelSize: 12
                    color: currentPage === 3 ? "#2196F3" : "#999"
                    anchors.centerIn: parent
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: currentPage = 3
                }
            }
        }
    }
}
