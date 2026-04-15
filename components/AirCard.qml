// 空调
import QtQuick
import QtQuick.Controls

Rectangle {
    id: cardRoot
    width: 200; height: 280
    radius: 24

    property string deviceName: ""
    property int deviceIndex: -1
    property int power: 0
    property int temp: 26

    // mode: 0=cool, 1=heat, 2=dry, 3=auto
    property int mode: 0
    // fan: 0=low, 1=mid, 2=high, 3=auto
    property int fan: 0

    readonly property var themeMap: {
        0: { "main": "#2196F3", "bg": "#F0F7FF" }, // cool
        1: { "main": "#FF5722", "bg": "#FFF4F0" }, // heat
        2: { "main": "#009688", "bg": "#F0F9F8" }, // dry
        3: { "main": "#607D8B", "bg": "#F5F7F8" }  // auto
    }

    readonly property color currentMainColor: power === 1 ? (themeMap[mode] ? themeMap[mode].main : "#2196F3") : "#BDBDBD"
    readonly property color currentBgColor: power === 1 ? (themeMap[mode] ? themeMap[mode].bg : "#FFFFFF") : "#FFFFFF"

    color: currentBgColor
    Behavior on color { ColorAnimation { duration: 400 } }
    border.width: 1.5
    border.color: power === 1 ? currentMainColor : "#E0E0E0"

    Column {
        anchors.fill: parent; anchors.margins: 20; spacing: 15

        // --- 开关 + 标题 ---
        Row {
            width: parent.width
            Text {
                text: deviceName; font.pixelSize: 18; font.bold: true
                color: power === 1 ? "#333" : "#999"
                width: parent.width - 50
                elide: Text.ElideRight
            }
            // 开关
            Rectangle {
                id: powerBtnRoot
                width: 46; height: 24
                color: "transparent"
                anchors.verticalCenter: parent.verticalCenter

                // 背景感应圆圈
                Rectangle {
                    id: feedbackCircle
                    anchors.centerIn: parent
                    width: 32; height: 32; radius: 16

                    color: powerMouse.containsMouse ? (power === 1 ? currentMainColor : "#D0D0D0") : "transparent"
                    opacity: power === 1 ? 0.15 : 0.1
                    Behavior on color { ColorAnimation { duration: 200 }}
                }

                Text {
                    id: powerIcon
                    anchors.centerIn: parent
                    text: "⏻"
                    font.pixelSize: 22
                    font.bold: true

                    color: {
                        if (power === 1) {
                            return powerMouse.containsMouse ? currentMainColor : Qt.lighter(currentMainColor, 1.2)
                        } else {
                            return powerMouse.containsMouse ? "#666666" : "#CCCCCC"
                        }
                    }

                    scale: powerMouse.pressed ? 0.9 : 1.0

                    Behavior on color { ColorAnimation { duration: 200 } }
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
                        // myMqtt.sendDeviceControl(deviceIndex, "power", power === 1 ? 0 : 1)
                    }
                }
            }
        }

        // --- 温度调节区 ---
        Item {
            width: parent.width
            height: 70

            Text {
                id: tempDisplay
                text: {
                    if (mode === 0 || mode === 1) return temp + "°";
                    if (mode === 2) return "除湿中";
                    if (mode === 3) return "智控中";
                    return "--";
                }
                font.pixelSize: (mode === 0 || mode === 1) ? 42 : 32
                font.bold: true
                color: currentMainColor
                anchors.centerIn: parent
                Behavior on color { ColorAnimation { duration: 300 } }
            }

            // 减号
            Rectangle {
                id: minusBtn
                width: 32; height: 32; radius: 16
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                visible: (mode === 0 || mode === 1)
                readonly property bool isEnabled: {
                    if (power !== 1) return false;
                    if (mode !== 0 && mode !== 1) return false;
                    return temp > 16;
                }
                opacity: isEnabled ? 1.0 : 0.3

                border.width: 1
                border.color: isEnabled ? currentMainColor : "#EEE"

                Text {
                    text: "−"
                    anchors.centerIn: parent
                    color: minusBtn.isEnabled ? currentMainColor : "#CCC"
                    font.pixelSize: 20
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: parent.isEnabled
                    onPressed: parent.scale = 0.85 // 点击时明显缩小
                    onReleased: parent.scale = 1.0
                    onCanceled: parent.scale = 1.0
                    onClicked: myMqtt.sendDeviceControl(deviceIndex, "temp", temp - 1)
                }

                Behavior on scale { NumberAnimation { duration: 80 } }
                Behavior on border.color { ColorAnimation { duration: 300 } }
            }

            // 加号
            Rectangle {
                id: plusBtn
                width: 32; height: 32; radius: 16
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                color: "white"

                visible: (mode === 0 || mode === 1)
                readonly property bool isEnabled: {
                    if (power !== 1) return false;
                    if (mode !== 0 && mode !== 1) return false;
                    return temp < 30;
                }
                opacity: isEnabled ? 1.0 : 0.3

                border.width: 1
                border.color: isEnabled ? currentMainColor : "#EEE"

                Text {
                    text: "+"
                    anchors.centerIn: parent
                    color: plusBtn.isEnabled ? currentMainColor : "#CCC"
                    font.pixelSize: 20
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: parent.isEnabled
                    onPressed: parent.scale = 0.85
                    onReleased: parent.scale = 1.0
                    onCanceled: parent.scale = 1.0
                    onClicked: myMqtt.sendDeviceControl(deviceIndex, "temp", temp + 1)
                }

                Behavior on scale { NumberAnimation { duration: 80 } }
                Behavior on border.color { ColorAnimation { duration: 300 } }
            }
        }

        // --- 模式选择区 ---
        Text { text: "工作模式"; font.pixelSize: 12; color: "#999" }

        Row {
            id: modeSpeedRow
            spacing: 12
            anchors.horizontalCenter: parent.horizontalCenter
            property var icons: ["❄", "☀️", "💧", "A"]
            property var modeNames: ["cool", "heat", "dry", "auto"]

            Repeater {
                model: 4
                Rectangle {
                    width: 34; height: 34; radius: 8
                    color: (mode === index && power === 1) ? currentMainColor : "white"
                    border.color: (mode === index && power === 1) ? "transparent" : "#EEE"

                    Text {
                        anchors.centerIn: parent
                        text: parent.parent.icons[index]
                        color: (mode === index && power === 1) ? "white" : "#999"
                        font.pixelSize: 16
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked:
                            if (power === 1) {
                                myMqtt.sendDeviceControl(deviceIndex, "mode", index)
                                mode = index
                                console.log(deviceName + " 已切换成 " + modeSpeedRow.modeNames[index] + " 模式 ")
                            }
                    }
                }
            }
        }

        // --- 底部风速 ---
        Rectangle {
            width: parent.width; height: 36; radius: 10
            color: "white"
            border.color: "#F0F0F0"
            border.width: 1

            Row {
                id: fanSpeedRow
                anchors.fill: parent
                anchors.margins: 2
                spacing: 0
                property var speedNames: ["低", "中", "高", "自动"]

                Repeater {
                    model: 4
                    Rectangle {
                        width: parent.width / 4; height: parent.height
                        radius: 8

                        readonly property bool isActuallySelected: (mode === 3) ? (index === 3) : (fan === index)
                        readonly property bool canControl: power === 1 && mode !== 3

                        color: (isActuallySelected && power === 1) ? currentMainColor : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: parent.parent.speedNames[index]
                            font.pixelSize: 12; font.bold: parent.isActuallySelected
                            color: (parent.isActuallySelected && power === 1) ? "white" : (mode === 3 ? "#EEE" : "#AAA")
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: parent.canControl
                            onClicked: {
                                myMqtt.sendDeviceControl(deviceIndex, "fan", index)
                                fan = index
                                console.log(cardRoot.deviceName + " 已切换成 " + fanSpeedRow.speedNames[index] + " 风速")
                            }
                        }

                        Behavior on color { ColorAnimation { duration: 200 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }
                    }
                }
            }
        }
    }
}
