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
    property double todayEnergy: 0.0
    property double energyBuffer: 0.0   // 定义每度电的累加基础

    // --- 配色方案 (改为白底风格) ---
    readonly property color activeColor: "#4A4A4A"    // 开启时的
    readonly property color inactiveColor: "#BDBDBD"  // 关闭时的灰色
    readonly property color bgColor: "#F5F5F5"

    // color: bgColor
    border.width: 2
    border.color: power === 1 ? activeColor : "#E0E0E0" // 仅边框变色
    color: power === 1 ? bgColor : "white"

    Behavior on border.color { ColorAnimation { duration: 300 } }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            power = myMqtt.getDevicePower(deviceIndex)
            currentPower = myMqtt.getDevicePowerVal(deviceIndex)
            todayEnergy = myMqtt.getDeviceEnergy(deviceIndex)

            console.log(deviceName + " 初始状态读取完毕: 功率=" + currentPower + " 电量=" + todayEnergy)
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(index, property, value) {
            if (index === deviceIndex) {
                if (property === "power") {
                    power = value
                } else if (property === "currentPower") {
                    currentPower = parseFloat(value).toFixed(1)
                } else if (property === "todayEnergy") {
                    // C++ 算好发过来，这里直接更新，UI 就会跟着跳动
                    todayEnergy = value
                }
            }
        }
    }
    // onPowerChanged: {
    //     if (power === 1) {
    //         if (currentPower <= 0) {
    //             currentPower = (Math.random() * 15 + 5).toFixed(1)
    //         }
    //     } else {
    //         currentPower = 0.0
    //     }
    // }

    // // 用电量计算公式：度(kWh) = (功率W * 时间h) / 1000, 增加量 = (currentPower * 1s) / 3600000
    // function updateEnergy() {
    //     if (power === 1 && currentPower > 0) {
    //         let addition = currentPower / 3600000;
    //         todayEnergy += addition;
    //     }
    // }

    // // 刷新定时器：每秒更新一次功率并计算电量
    // Timer {
    //     id: dataRefreshTimer
    //     interval: 1000 // 1秒更新一次
    //     running: true
    //     repeat: true
    //     onTriggered: {
    //         if (deviceIndex !== -1) {
    //             // 1. 从后端/数据库接口获取最新功率
    //             let realPower = myMqtt.getDevicePowerVal(deviceIndex)

    //             // 2. 如果开启状态且获取到的是0(模拟数据缺失)，给个随机波动
    //             if (power === 1 && realPower <= 0) {
    //                 currentPower = (Math.random() * 5 + 15).toFixed(1)
    //             } else {
    //                 currentPower = realPower
    //             }

    //             // 3. 执行电量累加公式
    //             updateEnergy()
    //         }
    //     }
    // }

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

                        if (nextPower === 0) {
                            myMqtt.sendDeviceControl(deviceIndex, "todayEnergy", todayEnergy)
                            console.log("检测到关机，已强制存盘当前电量：" + todayEnergy.toFixed(3))
                        }
                        // myMqtt.sendDeviceControl(deviceIndex, "power", power === 1 ? 0 : 1)
                    }
                }
            }
        }

        // --- 2. 中间：大数字功率显示区 (水平居中) ---
        Item {
            width: parent.width; height: 90
            // 加一个淡灰色的背景块，跟空调统一
            Rectangle {
                anchors.fill: parent
                color: power === 1 ? "#F9F9F9" : "transparent"
                radius: 12
                visible: power === 1
            }

            Column {
                anchors.centerIn: parent
                Text {
                    text: power === 1 ? currentPower : "0.0"
                    font.pixelSize: 48; font.bold: true
                    color: power === 1 ? "#4A4A4A" : "#CCCCCC" // 换成深灰
                }
                Text {
                    text: "当前功率 (W)"; font.pixelSize: 11
                    color: "#999999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // 分割线
        Rectangle {
            width: parent.width * 0.9; height: 1
            color: "#F0F0F0"
            anchors.horizontalCenter: parent.horizontalCenter
        }

        // --- 3. 底部：用电量统计 (改为垂直堆叠居中) ---
        Column {
            width: parent.width
            spacing: 6

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3
                Text {
                    text: "⚡"
                    font.pixelSize: 14
                    color: power === 1 ? "#FF9800" : "#CCC"
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "今日累计用电"
                    font.pixelSize: 11
                    color: "#999"
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Text {
                id: energyValueText
                property double displayWh: todayEnergy * 1000
                // todayEnergy(度) * 1000 = Wh ,  .toFixed(2) 保留俩位小数即可
                text: displayWh.toFixed(2) + " <font color='#999' size='2'>Wh</font>"
                textFormat: Text.RichText
                font.pixelSize: 22
                font.bold: true
                color: power === 1 ? "#4A4A4A" : "#AAAAAA"
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }

        // 占位弹簧
        Item { QtObject { } }

        // 安全提示状态
        Text {
            width: parent.width
            text: power === 1 ? "● 设备运行中" : "○ 已断电保护"
            font.pixelSize: 11
            color: power === 1 ? "#4CAF50" : "#BBBBBB"
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
