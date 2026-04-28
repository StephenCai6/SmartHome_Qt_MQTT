import QtQuick

Rectangle {
    id: cameraRoot
    width: 200
    height: 280
    radius: 24

    property int deviceIndex: -1
    property string deviceName: "摄像头"
    property int power: 0
    property int mode: 0

    readonly property color activeColor: "#2D3748"
    readonly property color bgColor: power === 1 ? "#F7FAFC" : "white"

    color: bgColor
    border.width: 1.5
    border.color: power === 1 ? activeColor : "#E0E0E0"
    Behavior on color { ColorAnimation { duration: 300 } }
    Behavior on border.color { ColorAnimation { duration: 300 } }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        Row {
            width: parent.width
            Text {
                text: deviceName
                font.pixelSize: 18
                font.bold: true
                color: power === 1 ? "#333" : "#999"
                width: parent.width - 50
                elide: Text.ElideRight
            }

            Rectangle {
                width: 46
                height: 24
                color: "transparent"
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.centerIn: parent
                    width: 34
                    height: 34
                    radius: 17
                    color: powerMouse.containsMouse ? (power === 1 ? activeColor : "#D0D0D0") : "transparent"
                    opacity: 0.12
                    Behavior on color { ColorAnimation { duration: 200 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: "⏻"
                    font.pixelSize: 22
                    font.bold: true
                    color: power === 1 ? activeColor : "#CCCCCC"
                    scale: powerMouse.pressed ? 0.9 : 1.0
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    Behavior on color { ColorAnimation { duration: 200 } }
                }

                MouseArea {
                    id: powerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        let nextPower = (power === 1 ? 0 : 1)
                        power = nextPower
                        myMqtt.sendDeviceControl(deviceIndex, "power", nextPower)
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: 90

            Rectangle {
                anchors.fill: parent
                radius: 16
                color: power === 1 ? "#111827" : "#F1F5F9"
                border.width: 1
                border.color: power === 1 ? "#1F2937" : "#E2E8F0"
            }

            Text {
                anchors.centerIn: parent
                text: power === 1 ? "LIVE" : "OFF"
                font.pixelSize: 26
                font.bold: true
                color: power === 1 ? "#10B981" : "#94A3B8"
            }
        }

        Text { text: "模式"; font.pixelSize: 12; color: "#999"; leftPadding: 4 }

        Rectangle {
            height: 36
            width: parent.width * 0.9
            anchors.horizontalCenter: parent.horizontalCenter
            radius: 18
            color: "white"
            border.color: "#EEE"

            Row {
                anchors.fill: parent
                readonly property var names: ["日间", "夜视"]

                Repeater {
                    model: 2
                    Rectangle {
                        width: parent.width / 2
                        height: parent.height
                        radius: 18
                        color: (power === 1 && mode === index) ? activeColor : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: parent.parent.names[index]
                            font.pixelSize: 11
                            font.bold: true
                            color: (power === 1 && mode === index) ? "white" : (power === 1 ? "#666" : "#CCC")
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (power !== 1) return
                                mode = index
                                myMqtt.sendDeviceControl(deviceIndex, "mode", mode)
                            }
                        }
                    }
                }
            }
        }

        Text {
            width: parent.width
            text: power === 1 ? "● 监控中" : "○ 已关闭"
            font.pixelSize: 10
            color: power === 1 ? "#4CAF50" : "#BBBBBB"
            horizontalAlignment: Text.AlignHCenter
            y: parent.height - 30
        }
    }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            power = myMqtt.getDevicePower(deviceIndex)
            mode = myMqtt.getDeviceMode(deviceIndex)
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(index, property, value) {
            if (index !== deviceIndex) return
            if (property === "power") power = Number(value)
            else if (property === "mode") mode = Number(value)
        }
    }
}
