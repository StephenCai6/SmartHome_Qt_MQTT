import QtQuick
import QtQuick.Controls
import "components"
import Qt5Compat.GraphicalEffects

Window {
    id: root
    width: 500; height: 750
    visible: true
    title: "智能家居"

    property int currentPage: 0
    readonly property color primaryBlue: "#3182CE"

    // --- 背景 ---
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#F0F5F9" }
            GradientStop { position: 1.0; color: "#FFFFFF" }
        }
    }

    // 主容器：手动控制各个板块的位置，不使用 Layout 自动布局，防止变形
    Item {
        anchors.fill: parent
        anchors.leftMargin: 28; anchors.rightMargin: 28
        anchors.topMargin: 20

        // 1. 顶部标题区域 - 固定高度 60
        Item {
            id: headerArea
            width: parent.width
            height: 60
            visible: currentPage === 0

            Text {
                text: "我的家居"
                font.pixelSize: 32; font.bold: true; color: "#1A202C"
                anchors.verticalCenter: parent.verticalCenter
            }

            // 麦克风
            // Rectangle {
            //     width: 48; height: 48; radius: 24
            //     color: voiceManager.isListening ? "#FEE2E2" : "#FFFFFF"
            //     anchors.right: parent.right
            //     anchors.verticalCenter: parent.verticalCenter
            //     Text { text: "🎤"; font.pixelSize: 22; anchors.centerIn: parent }
            //     MouseArea {
            //         anchors.fill: parent
            //         onPressed: voiceManager.startListening()
            //         onReleased: voiceManager.stopListening()
            //     }
            // }
            // 圆形麦克风按钮 UI + 完整语音逻辑
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 60; height: 60
                color: "transparent"
                anchors.right: parent.right

                // 用于观察 voiceManager 状态的连接
                Connections {
                    target: voiceManager
                    function onStatusChanged(status) {
                        if (status === "已停止") {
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

        // 2. 场景切换栏 - 紧跟标题，固定高度 45
        // Item {
        //     id: sceneArea
        //     width: parent.width
        //     height: 45
        //     anchors.top: headerArea.bottom
        //     anchors.topMargin: 20
        //     visible: currentPage === 0

        //     ListView {
        //         id: sceneTab
        //         anchors.fill: parent
        //         orientation: ListView.Horizontal
        //         spacing: 35
        //         model: myMqtt.sceneNames
        //         delegate: Item {
        //             width: sceneText.width; height: 45
        //             Text {
        //                 id: sceneText
        //                 text: modelData
        //                 font.pixelSize: sceneTab.currentIndex === index ? 18 : 16
        //                 font.bold: sceneTab.currentIndex === index
        //                 color: sceneTab.currentIndex === index ? "#1A202C" : "#A0AEC0"
        //             }
        //             MouseArea {
        //                 anchors.fill: parent
        //                 onClicked: {
        //                     sceneTab.currentIndex = index
        //                     myMqtt.currentSceneIndex = index
        //                 }
        //             }
        //         }
        //     }
        // }

        // 2. 场景栏
        Item {
            id: sceneArea
            width: parent.width; height: 45
            anchors.top: headerArea.bottom; anchors.topMargin: 15
            visible: currentPage === 0

ListView {
                id: sceneTab
                anchors.fill: parent; orientation: ListView.Horizontal; spacing: 30
                currentIndex: 0
                leftMargin: 30

                // --- 修改点 1: 在模型前插入"全部"选项 ---
                model: ["全部"].concat(myMqtt.sceneNames)

                delegate: Text {
                    text: modelData
                    // 修正索引逻辑：因为模型加了一个元素，索引需要偏移
                    font.pixelSize: sceneTab.currentIndex === index ? 18 : 16
                    font.bold: sceneTab.currentIndex === index
                    color: sceneTab.currentIndex === index ? "#1A202C" : "#A0AEC0"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            sceneTab.currentIndex = index
                            // --- 修改点 2: 逻辑映射 ---
                            // 如果 index 为 0 (点击了“全部”)，传 -1 给后端逻辑
                            // 如果 index > 0，传 index - 1 (还原回原始场景索引)
                            if (index === 0) {
                                myMqtt.currentSceneIndex = -1
                            } else {
                                myMqtt.currentSceneIndex = index - 1
                            }
                            console.log("切换场景，当前索引映射为: " + myMqtt.currentSceneIndex)
                        }
                    }
                }
            }
        }

        // 3. 设备展示区 - 严格限制位置和高度，绝不拉伸
        Flickable {
            id: deviceFlickable
            width: parent.width
            // 高度：屏幕高度 - 标题(60) - 场景(45) - 间距(40) - 底部栏(80)
            anchors.top: sceneArea.bottom
            anchors.topMargin: 20
            anchors.bottom: navBar.top
            anchors.bottomMargin: 10
            contentHeight: deviceGrid.height
            clip: true
            interactive: true
            visible: currentPage === 0

            Grid {
                id: deviceGrid
                columns: 2
                spacing: 15
                width: parent.width

                Repeater {
                    model: myMqtt.deviceCount
                    delegate: Rectangle {
                        width: (deviceGrid.width - deviceGrid.spacing) / 2
                        height: 280
                        radius: 28
                        color: "white"

                        layer.enabled: true
                        layer.effect: DropShadow { radius: 15; samples: 20; color: "#08000000"; verticalOffset: 4 }

                        Loader {
                            id: deviceLoader
                            property int myIndex: index
                            anchors.fill: parent

                            source: {
                                let trigger = myMqtt.currentSceneIndex
                                let type = myMqtt.getDeviceType(myIndex)
                                if (type === "AC") return "components/AirCard.qml"
                                if (type === "Light") return "components/LightCard.qml"
                                if (type === "Curtain") return "components/CurtainCard.qml"
                                if (type === "Plug") return "components/PlugCard.qml"
                                return "components/DeviceCard.qml"
                            }

                            onLoaded: {
                                if (!item) return;
                                item.deviceName = myMqtt.getDeviceAlias(myIndex)
                                item.deviceIndex = myIndex
                                if (item.hasOwnProperty("power")) item.power = myMqtt.getDevicePower(myIndex)
                                if (item.hasOwnProperty("temp")) item.temp = myMqtt.getDeviceTemp(myIndex)
                                if (item.hasOwnProperty("mode")) item.mode = myMqtt.getDeviceMode(myIndex)
                                if (item.hasOwnProperty("position")) item.position = myMqtt.getDevicePos(myIndex)
                                if (item.hasOwnProperty("brightness")) item.brightness = myMqtt.getDeviceBrightness(myIndex)
                                if (item.hasOwnProperty("fan")) item.fan = myMqtt.getDeviceFan(myIndex)
                                if (item.hasOwnProperty("currentPower")) item.currentPower = myMqtt.getDevicePowerVal(myIndex)
                                if (item.hasOwnProperty("runTime")) item.runTime = myMqtt.getDeviceRunTime(myIndex)
                                if (item.hasOwnProperty("timerRemaining")) item.timerRemaining = myMqtt.getDeviceTimerRemaining(myIndex)
                            }

                            Connections {
                                target: myMqtt
                                function onDeviceDataChanged(targetIndex, property, value) {
                                    if (targetIndex === myIndex && deviceLoader.item) {
                                        let targetItem = deviceLoader.item;
                                        if (property === "power") targetItem.power = Number(value)
                                        else if (property === "temp") targetItem.temp = Number(value)
                                        else if (property === "mode") targetItem.mode = Number(value)
                                        else if (property === "fan") targetItem.fan = value
                                        else if (property === "position") targetItem.position = Number(value)
                                        else if (property === "brightness") targetItem.brightness = Number(value)
                                        else if (property === "currentPower") targetItem.currentPower = value
                                        else if (property === "runTime") targetItem.runTime = Number(value)
                                        else if (property === "timerRemaining") targetItem.timerRemaining = Number(value)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // 4. 底部导航栏 - 强行固定在 parent.bottom
        Rectangle {
            id: navBar
            width: parent.width
            height: 65
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 15 // 离最底部留点缝隙
            radius: 20
            color: "white"
            layer.enabled: true
            layer.effect: DropShadow { color: "#15000000"; radius: 15; verticalOffset: -3 }

            Row {
                anchors.fill: parent
                Repeater {
                    model: [{name:"我的设备", i:"🏠"}, {name:"设备管理", i:"⚙️"}, {name:"场景管理", i:"🖼️"}, {name:"我的", i:"👤"}]
                    Rectangle {
                        width: navBar.width / 4; height: 65; color: "transparent"
                        Column {
                            anchors.centerIn: parent; spacing: 3
                            Text { text: modelData.i; font.pixelSize: 18; opacity: root.currentPage === index ? 1 : 0.3 }
                            Text { text: modelData.name; font.pixelSize: 11; color: root.currentPage === index ? root.primaryBlue : "#A0AEC0" }
                        }
                        MouseArea { anchors.fill: parent; onClicked: root.currentPage = index }
                    }
                }
            }
        }
    }
    Loader {
        anchors.fill: parent
        anchors.margins: 20
        anchors.bottomMargin: 85
        visible: currentPage !== 0
        source: {
            if (currentPage === 1) return "DeviceEditPage.qml"
            if (currentPage === 2) return "SceneManagerPage.qml"
            if (currentPage === 3) return "ProfilePage.qml"
            return ""
        }
    }
}
