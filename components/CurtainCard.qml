import QtQuick
import QtQuick.Controls

Rectangle {
    id: curtainRoot
    width: 200; height: 280
    radius: 24

    // 基础属性 (保持不变)
    property int deviceIndex: -1
    property string deviceName: ""
    property int power: 0      // 0: 关机, 1: 开机
    property int position: 0    // 窗帘位置 0-100
    property int msPerUnit: 40 // 数值越小，窗帘跑得越快

    readonly property color currentMainColor: power === 1 ? "#4CAF50" : "#BDBDBD"
    readonly property color currentBgColor: power === 1 ? "#F1F8E9" : "#FFFFFF"

    color: currentBgColor
    Behavior on color { ColorAnimation { duration: 400 } }

    border.width: 1.5
    border.color: power === 1 ? currentMainColor : "#E0E0E0"

    // 2. 信号监听
    Component.onCompleted: {
        posAnim.currentValue = position;
    }

    onPositionChanged: {
        if (!posAnim.running) {
            // 如果当前没在动，直接计算时长并开始
            let delta = Math.abs(curtainRoot.position - posAnim.currentValue)
            posAnim.duration = delta * msPerUnit
            posAnim.from = posAnim.currentValue
            posAnim.to = curtainRoot.position
            posAnim.start()
        } else {
            // 如果正在运行中收到新指令（比如连点），先停再动
            posAnim.stop()
            let delta = Math.abs(curtainRoot.position - posAnim.currentValue)
            posAnim.duration = delta * msPerUnit
            posAnim.from = posAnim.currentValue
            posAnim.to = curtainRoot.position
            posAnim.start()
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 15 // 对齐 AirCard 的 spacing: 15

        // --- 1. 头部：标题 + ⏻ 开关 ---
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

        // --- 2. 中间：大数字显示区 (对齐空调 70px 高度) ---
        Item {
            width: parent.width; height: 70
            Text {
                id: posDisplay
                text: Math.round(posAnim.currentValue) + "%"
                font.pixelSize: 42; font.bold: true // 对齐空调温度字体大小
                color: currentMainColor
                anchors.centerIn: parent
            }
            // 将动画独立出来，不使用 Behavior
            NumberAnimation {
                id: posAnim
                target: posAnim
                property: "currentValue"
                easing.type: Easing.Linear
                // 定义一个属性来承载动画中间值
                property real currentValue: 0
            }
        }

        // --- 3. 标签与位置快捷档位 ---
        Text { text: "位置调节"; font.pixelSize: 12; color: "#999"; leftPadding: 4 }

        Rectangle {
            id: levelContainer
            width: parent.width; height: 34; radius: 10
            color: "#F8F8F8"; border.color: "#EEE"
            clip: true

            Row {
                anchors.fill: parent
                anchors.margins: 2
                property var levels: [0, 25, 50, 75, 100]

                Repeater {
                    model: 5
                    Rectangle {
                        width: parent.width / 5; height: parent.height
                        radius: 8

                        // --- 1. 颜色判断：必须确保 position 和 levels[index] 类型一致 ---
                        readonly property bool isSelected: (curtainRoot.position === parent.levels[index] && power === 1)

                        // 选中变绿，不选中透明（透明才能看到底下的底色）
                        color: isSelected ? currentMainColor : "transparent"

                        // --- 2. 分割线逻辑：写在 Rectangle 内部 ---
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1; height: 14
                            color: "#EEE"
                            visible: index < 4 && !parent.isSelected && (curtainRoot.position !== parent.parent.levels[index + 1])
                        }

                        Text {
                            anchors.centerIn: parent
                            text: parent.parent.levels[index]
                            font.pixelSize: 11; font.bold: true
                            color: parent.isSelected ? "white" : "#999"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if(power === 1) {
                                    let targetPos = parent.parent.levels[index]
                                    myMqtt.sendDeviceControl(deviceIndex, "position", targetPos)
                                    curtainRoot.position = targetPos
                                    console.log(deviceName + " 已切换至 " + targetPos + "% 位置")
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- 4. 底部控制条 ---
        Rectangle {
            height: 36
            width: parent.width * 0.9 // 稍微收缩，更显精致
            anchors.horizontalCenter: parent.horizontalCenter
            radius: height / 2
            color: "#F8F8F8"
            border.color: "#EEE"
            border.width: 1

            Row {
                anchors.fill: parent
                anchors.margins: 2

                // --- 1. 关 (◀) ---
                Rectangle {
                    width: (parent.width - 32) / 2; height: parent.height; radius: 16
                    color: closeMA.pressed ? "#E8E8E8" : "transparent"
                    Text {
                        text: "◀"; anchors.centerIn: parent
                        font.pixelSize: 21; color: power === 1 ? "#666" : "#CCC"
                    }
                    MouseArea {
                        id: closeMA; anchors.fill: parent
                        onClicked: {
                            if(power === 1) {
                                myMqtt.sendDeviceControl(deviceIndex, "position", targetPos)

                                curtainRoot.position = 0;
                                console.log(deviceName + " 已切换至 全关状态");
                            }
                        }
                    }
                }

                // --- 2. 停 (■) 悬浮圆样式 + 核心逻辑 ---
                Rectangle {
                    id: stopBtn
                    width: 32; height: 32; radius: 16
                    anchors.verticalCenter: parent.verticalCenter
                    color: stopMA.pressed ? "#FFF4E5" : "white"

                    border.color: "#EEE"; border.width: 0.5

                    Item {
                        width: 16; height: 16
                        anchors.centerIn: parent

                        Text {
                            text: "▪"
                            font.pixelSize: 32
                            color: power === 1 ? "#FFA000" : "#CCC" // 橙色/灰色

                            anchors.centerIn: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    MouseArea {
                        id: stopMA; anchors.fill: parent
                        onClicked: {
                            if(power === 1) {
                                myMqtt.stopCurtain(deviceIndex);

                                if (posAnim.running) {
                                    posAnim.stop();
                                    let stoppedPos = Math.round(posAnim.currentValue);
                                    curtainRoot.position = stoppedPos;
                                    myMqtt.sendDeviceControl(deviceIndex, "position", stoppedPos)
                                    console.log(deviceName + " 已停止，当前位置: " + stoppedPos + "%");
                                } else {
                                    console.log(deviceName + " 当前处于静止状态");
                                }
                            }
                        }
                    }
                }

                // --- 3. 开 (▶) ---
                Rectangle {
                    width: (parent.width - 32) / 2; height: parent.height; radius: 16
                    color: openMA.pressed ? "#E8E8E8" : "transparent"
                    Text {
                        text: "▶"; anchors.centerIn: parent
                        font.pixelSize: 21; color: power === 1 ? "#666" : "#CCC"
                    }
                    MouseArea {
                        id: openMA; anchors.fill: parent
                        onClicked: {
                            if(power === 1) {
                                myMqtt.sendDeviceControl(deviceIndex, "position", 100)

                                // 同步本地状态
                                curtainRoot.position = 100;
                                console.log(deviceName + " 已切换至 全开状态");
                            }
                        }
                    }
                }
            }
        }
    }
}
