// 灯
import QtQuick
import QtQuick.Controls

Rectangle {
    id: lightRoot
    width: 200; height: 280
    radius: 24

    // --- 基础属性 ---
    property int deviceIndex: -1
    property string deviceName: ""
    property int power: 0
    property int brightness: 100
    property int mode: 1

    // --- 1. 学习空调的颜色表 ---
    readonly property var themeMap: {
        0: { "main": "#FDD835", "bg": "#FFFFF0" }, // 冷光
        1: { "main": "#FFC107", "bg": "#FFFDE7" }, // 自然
        2: { "main": "#FFB300", "bg": "#FFF8E1" }  // 暖光
    }

    // 将原本的 activeColor 替换为动态获取
    readonly property color activeColor: themeMap[mode] ? themeMap[mode].main : "#FFC107"
    readonly property color currentMainColor: power === 1 ? activeColor : "#BDBDBD"
    readonly property color currentBgColor: {
        if (power === 0) return "#FFFFFF";
        if (!themeMap[mode]) return "#FFFDE7"; // 找不到模式时的默认底色
        return Qt.alpha(themeMap[mode].bg, (0.2 + (brightness / 100 * 0.8)))
    }

    color: currentBgColor
    border.width: 1.5
    border.color: power === 1 ? activeColor : "#E0E0E0"

    // 亮度数值动画保持不变
    onBrightnessChanged: {
        brightAnim.stop()
        brightAnim.from = displayAnim.value
        brightAnim.to = brightness
        brightAnim.start()
    }

    Behavior on color { ColorAnimation { duration: 400 } }
    // 增加边框颜色过渡，切色温更自然
    Behavior on border.color { ColorAnimation { duration: 400 } }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 15

        // --- 1. 头部：标题 + 开关 ---
        Row {
            width: parent.width
            Text {
                text: deviceName; font.pixelSize: 18; font.bold: true
                color: power === 1 ? "#333" : "#999"
                width: parent.width - 50
                elide: Text.ElideRight
            }

            Rectangle {
                id: powerBtnRoot
                width: 46; height: 24
                color: "transparent"
                anchors.verticalCenter: parent.verticalCenter

                // --- 背景感应圆圈 ---
                Rectangle {
                    id: feedbackCircle
                    anchors.centerIn: parent
                    width: 32; height: 32; radius: 16

                    color: powerMouse.containsMouse ? (power === 1 ? currentMainColor : "#D0D0D0") : "transparent"
                    opacity: power === 1 ? 0.15 : 0.1
                    Behavior on color {  ColorAnimation { duration: 200 }}
                }

                // --- 电源图标 ---
                Text {
                    id: powerIcon
                    anchors.centerIn: parent
                    text: "⏻"; font.pixelSize: 22; font.bold: true

                    color: {
                        if (power === 1) {
                            return powerMouse.containsMouse ? currentMainColor : Qt.lighter(currentMainColor, 1.2)
                        } else {
                            return powerMouse.containsMouse ? "#666666" : "#CCCCCC"
                        }
                    }

                    // 点击缩放反馈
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


        // --- 2. 中间：亮度显示 ---
        Item {
            width: parent.width; height: 70
            Text {
                id: brightDisplay
                text: Math.round(displayAnim.value) + "%"
                font.pixelSize: 42; font.bold: true
                color: currentMainColor // 自动联动 themeMap
                anchors.centerIn: parent
            }

            QtObject { id: displayAnim; property real value: 0 }
            NumberAnimation {
                id: brightAnim; target: displayAnim; property: "value"
                duration: 500; easing.type: Easing.OutCubic
            }

            Component.onCompleted: {
                displayAnim.value = brightness
            }
        }

        // --- 3. 灯光调节：保持原样 ---
        Text { text: "灯光调节"; font.pixelSize: 12; color: "#999"; leftPadding: 4 }

        Rectangle {
            width: parent.width; height: 34; radius: 10
            color: "white"; border.color: "#EEE"

            Row {
                id: levelsSource
                anchors.fill: parent; anchors.margins: 2
                readonly property var levels: [20, 40, 60, 80, 100]

                Repeater {
                    model: 5
                    Rectangle {
                        width: parent.width / 5; height: parent.height; radius: 8
                        // 选中块颜色自动联动 themeMap
                        color: (lightRoot.brightness === levelsSource.levels[index] && power === 1) ? activeColor : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: levelsSource.levels[index]
                            font.pixelSize: 11; font.bold: true
                            color: (lightRoot.brightness === levelsSource.levels[index] && power === 1) ? "white" : "#999"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked:
                                if(power === 1) {
                                    let nextBright = levelsSource.levels[index]
                                    brightness = nextBright
                                    myMqtt.sendDeviceControl(deviceIndex, "brightness", nextBright)
                                     console.log(deviceName + " 已切换成 " + levelsSource.levels[index] + " 亮度 ")
                                }
                        }
                    }
                }
            }
        }

        // --- 4. 底部：模式切换 ---
        Rectangle {
            height: 36
            width: parent.width * 0.9
            anchors.horizontalCenter: parent.horizontalCenter
            radius: 18; color: "white"; border.color: "#EEE"

            Row {
                id: modeSource
                anchors.fill: parent
                readonly property var modeNames: ["冷光", "自然", "暖光"]

                Repeater {
                    model: 3
                    Rectangle {
                        width: parent.width / 3; height: parent.height; radius: 18
                        // 选中块颜色自动联动 themeMap
                        color: (mode === index && power === 1) ? activeColor : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modeSource.modeNames[index]
                            font.pixelSize: 11; font.bold: true
                            color: (mode === index && power === 1) ? "white" : (power === 1 ? "#666" : "#CCC")
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked:
                                if(power === 1) {
                                    myMqtt.sendDeviceControl(deviceIndex, "mode", index)
                                    mode = index
                                    console.log(deviceName + " 已切换成 " + modeSource.modeNames[index] + " 模式 ")
                                }
                        }
                    }
                }
            }
        }
    }
}
