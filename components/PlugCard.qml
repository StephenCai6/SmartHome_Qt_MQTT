// 插座卡片 - 简洁白底居中版
import QtQuick
import QtQuick.Controls

Rectangle {
    id: plugRoot
    width: 200; height: 280
    radius: 24

    property int deviceIndex: -1
    property string deviceName: "智能插座"
    property int power: 0
    property double currentPower: 0.0
    property double runTime: 0.0          // 今日累计运行时间（秒）
    property int timerRemaining: 0       // 定时剩余时间（秒）

    readonly property color activeColor: "#4A4A4A"
    readonly property color inactiveColor: "#BDBDBD"
    readonly property color bgColor: "#F5F5F5"

    border.width: 2
    border.color: power === 1 ? activeColor : "#E0E0E0"
    color: power === 1 ? bgColor : "white"

    Behavior on border.color { ColorAnimation { duration: 300 } }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            power = myMqtt.getDevicePower(deviceIndex)
            currentPower = myMqtt.getDevicePowerVal(deviceIndex)
            runTime = myMqtt.getDeviceRunTime(deviceIndex)
            timerRemaining = myMqtt.getDeviceTimerRemaining(deviceIndex)
            console.log(deviceName + " 初始状态读取完毕: 功率=" + currentPower + " 运行时间=" + runTime)
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(index, property, value) {
            if (index === deviceIndex) {
                if (property === "power") {
                    power = value
                    if (value === 0) {
                        runTime = 0
                        timerRemaining = 0
                    }
                } else if (property === "currentPower") {
                    currentPower = parseFloat(value).toFixed(1)
                } else if (property === "runTime") {
                    runTime = value
                } else if (property === "timerRemaining") {
                    timerRemaining = value
                }
            }
        }
    }

    function formatTime(seconds) {
        var h = Math.floor(seconds / 3600)
        var m = Math.floor((seconds % 3600) / 60)
        var s = seconds % 60
        
        if (h > 0) {
            var result = h + "h"
            if (m > 0) result += " " + m + "min"
            if (s > 0) result += " " + s + "s"
            return result
        } else if (m > 0) {
            var result = m + "min"
            if (s > 0) result += " " + s + "s"
            return result
        } else if (s > 0) {
            return s + "s"
        } else {
            return "--"
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        // --- 1. 头部：标题 + 电源开关 ---
        Row {
            width: parent.width
            Text {
                text: deviceName; font.pixelSize: 18; font.bold: true
                color: power === 1 ? "#333" : "#999"
                width: parent.width - 50
                elide: Text.ElideRight
            }

            Rectangle {
                width: 46; height: 24; color: "transparent"
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    id: feedbackCircle
                    anchors.centerIn: parent
                    width: 34; height: 34; radius: 17
                    color: powerMouse.containsMouse ? (power === 1 ? activeColor : "#D0D0D0") : "transparent"
                    opacity: 0.12
                    Behavior on color { ColorAnimation { duration: 200 } }
                }

                Text {
                    text: "⏻"; font.pixelSize: 22; font.bold: true
                    anchors.centerIn: parent
                    color: power === 1 ? activeColor : "#CCCCCC"
                    scale: powerMouse.pressed ? 0.9 : 1.0
                    Behavior on scale { NumberAnimation { duration: 100 } }
                }

                MouseArea {
                    id: powerMouse
                    anchors.fill: parent
                    hoverEnabled: true

                    onClicked: {
                        let nextPower = (power === 1 ? 0 : 1)
                        power = nextPower
                        myMqtt.sendDeviceControl(deviceIndex, "power", nextPower)
                        console.log(deviceName + " 电源切换为: " + nextPower)
                    }
                }
            }
        }

        // --- 2. 中间：大数字功率显示区 ---
        Item {
            width: parent.width; height: 70
            Rectangle {
                anchors.fill: parent
                color: power === 1 ? "#F9F9F9" : "transparent"
                radius: 12
                visible: power === 1
            }

            Item {
                anchors.fill: parent
                Text {
                    width: parent.width
                    anchors.top: parent.top
                    anchors.topMargin: 0
                    text: power === 1 ? currentPower : "0.0"
                    font.pixelSize: 48; font.bold: true
                    color: power === 1 ? "#4A4A4A" : "#CCCCCC"
                    horizontalAlignment: Text.AlignHCenter
                }
                Text {
                    width: parent.width
                    anchors.bottom: parent.bottom
                    text: "当前功率 (W)"; font.pixelSize: 11
                    color: "#999999"
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        // 分割线
        Rectangle {
            width: parent.width * 0.9; height: 1
            color: "#F0F0F0"
            anchors.horizontalCenter: parent.horizontalCenter
        }

        // --- 3. 底部：运行时间 + 定时 ---
        Column {
            width: parent.width
            spacing: 6

            // 运行时间
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                Text {
                    text: "⏱"
                    font.pixelSize: 13
                    color: power === 1 ? "#4A4A4A" : "#CCC"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "本次运行"
                    font.pixelSize: 11
                    color: "#999"
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Text {
                text: power === 1 ? formatTime(runTime) : "--"
                font.pixelSize: 18
                font.bold: true
                color: power === 1 ? "#4A4A4A" : "#AAAAAA"
                anchors.horizontalCenter: parent.horizontalCenter
            }

            // 定时区域
            Item { width: parent.width; height: 2 }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                Text {
                    text: "⏰"
                    font.pixelSize: 12
                    color: (timerRemaining > 0) ? "#FF9800" : (power === 1 ? "#4A4A4A" : "#CCC")
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: timerRemaining > 0 ? formatTime(timerRemaining) : "定时"
                    font.pixelSize: 11
                    color: "#999"
                    anchors.verticalCenter: parent.verticalCenter
                }

                // 定时按钮 / 取消按钮
                Rectangle {
                    width: 44; height: 20; radius: 10
                    color: timerRemaining > 0 ? "#FF5722" : (power === 1 ? "#E0E0E0" : "#F5F5F5")
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        text: timerRemaining > 0 ? "×" : "设置"
                        font.pixelSize: 9
                        font.bold: true
                        color: timerRemaining > 0 ? "white" : (power === 1 ? "#666" : "#CCC")
                        anchors.centerIn: parent
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: power === 1 || timerRemaining > 0
                        onClicked: {
                            if (timerRemaining > 0) {
                                myMqtt.cancelDeviceTimer(deviceIndex)
                            } else {
                                timerMenu.open()
                            }
                        }
                    }
                }
            }
        }

        // 运行状态
        Text {
            width: parent.width
            text: power === 1 ? (timerRemaining > 0 ? "● 定时运行中" : "● 设备运行中") : "○ 已断电保护"
            font.pixelSize: 10
            color: power === 1 ? "#4CAF50" : "#BBBBBB"
            horizontalAlignment: Text.AlignHCenter
            y: parent.height - 30
        }
    }

    // 定时选择弹窗
    Popup {
        id: timerMenu
        width: 160; height: 190
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        padding: 0

        background: Rectangle {
            color: "white"
            radius: 12
        }

        Column {
            anchors.fill: parent
            spacing: 8
            padding: 12

            // 标题
            Text {
                text: "⏰ 设置定时"
                font.pixelSize: 13
                font.bold: true
                color: "#333"
                anchors.horizontalCenter: parent.horizontalCenter
            }

            // 快捷按钮 - 两行
            Column {
                spacing: 6
                anchors.horizontalCenter: parent.horizontalCenter

                Row {
                    spacing: 6
                    Rectangle {
                        width: 65; height: 26; radius: 13
                        color: "#E3F2FD"
                        Text { text: "15min"; font.pixelSize: 11; color: "#1976D2"; anchors.centerIn: parent }
                        MouseArea { anchors.fill: parent; onClicked: { myMqtt.setDeviceTimer(deviceIndex, 15); timerMenu.close() } }
                    }
                    Rectangle {
                        width: 65; height: 26; radius: 13
                        color: "#E3F2FD"
                        Text { text: "30min"; font.pixelSize: 11; color: "#1976D2"; anchors.centerIn: parent }
                        MouseArea { anchors.fill: parent; onClicked: { myMqtt.setDeviceTimer(deviceIndex, 30); timerMenu.close() } }
                    }
                }

                Row {
                    spacing: 6
                    Rectangle {
                        width: 65; height: 26; radius: 13
                        color: "#E3F2FD"
                        Text { text: "1h"; font.pixelSize: 11; color: "#1976D2"; anchors.centerIn: parent }
                        MouseArea { anchors.fill: parent; onClicked: { myMqtt.setDeviceTimer(deviceIndex, 60); timerMenu.close() } }
                    }
                    Rectangle {
                        width: 65; height: 26; radius: 13
                        color: "#E3F2FD"
                        Text { text: "2h"; font.pixelSize: 11; color: "#1976D2"; anchors.centerIn: parent }
                        MouseArea { anchors.fill: parent; onClicked: { myMqtt.setDeviceTimer(deviceIndex, 120); timerMenu.close() } }
                    }
                }
            }

            // 自定义
            Text {
                text: "自定义"
                font.pixelSize: 10; color: "#999"
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Row {
                spacing: 4
                anchors.horizontalCenter: parent.horizontalCenter

                Rectangle {
                    width: 35; height: 24; radius: 6
                    color: "#F5F5F5"
                    TextInput {
                        id: customHourInput
                        width: parent.width; height: parent.height
                        font.pixelSize: 11; horizontalAlignment: TextInput.AlignHCenter; verticalAlignment: TextInput.AlignVCenter; color: "#333"
                    }
                }
                Text { text: "h"; font.pixelSize: 10; color: "#666"; anchors.verticalCenter: parent.verticalCenter }

                Rectangle {
                    width: 35; height: 24; radius: 6
                    color: "#F5F5F5"
                    TextInput {
                        id: customMinInput
                        width: parent.width; height: parent.height
                        font.pixelSize: 11; horizontalAlignment: TextInput.AlignHCenter; verticalAlignment: TextInput.AlignVCenter; color: "#333"
                    }
                }
                Text { text: "min"; font.pixelSize: 10; color: "#666"; anchors.verticalCenter: parent.verticalCenter }
            }

            Item { height: 8 }

            // 确定按钮
            Rectangle {
                width: 80; height: 24; radius: 12
                color: "#2196F3"
                anchors.horizontalCenter: parent.horizontalCenter
                Text { text: "确定"; font.pixelSize: 11; font.bold: true; color: "white"; anchors.centerIn: parent }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        var h = parseInt(customHourInput.text) || 0
                        var m = parseInt(customMinInput.text) || 0
                        var totalMin = h * 60 + m
                        if (totalMin > 0) {
                            myMqtt.setDeviceTimer(deviceIndex, totalMin)
                            timerMenu.close()
                        }
                    }
                }
            }
        }
    }
}
