import QtQuick

Rectangle {
    id: fanRoot
    width: 200
    height: 280
    radius: 24

    property int deviceIndex: -1
    property string deviceName: "风扇"
    property int power: 0
    property int fan: 1
    property int swing: 0

    readonly property color activeColor: "#3182CE"
    readonly property color bgColor: power === 1 ? "#F5FAFF" : "white"

    color: bgColor
    border.width: 1.5
    border.color: power === 1 ? activeColor : "#E0E0E0"
    Behavior on color { ColorAnimation { duration: 300 } }
    Behavior on border.color { ColorAnimation { duration: 300 } }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 15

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
            height: 70

            Column {
                anchors.centerIn: parent
                spacing: 2

                Text {
                    text: power === 1 ? ("档位 " + fan) : "--"
                    font.pixelSize: 40
                    font.bold: true
                    color: power === 1 ? activeColor : "#CCCCCC"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "风速"
                    font.pixelSize: 11
                    color: "#999999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        Text { text: "风速调节"; font.pixelSize: 12; color: "#999"; leftPadding: 4 }

        Rectangle {
            width: parent.width
            height: 34
            radius: 10
            color: "#F8F8F8"
            border.color: "#EEE"
            clip: true

            Row {
                anchors.fill: parent
                anchors.margins: 2

                Repeater {
                    model: 3
                    Rectangle {
                        width: parent.width / 3
                        height: parent.height
                        radius: 8
                        readonly property bool isSelected: (power === 1 && fan === (index + 1))
                        color: isSelected ? activeColor : "transparent"

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 14
                            color: "#EEE"
                            visible: index < 2 && !parent.isSelected && (fan !== (index + 2))
                        }

                        Text {
                            anchors.centerIn: parent
                            text: (index + 1)
                            font.pixelSize: 11
                            font.bold: true
                            color: parent.isSelected ? "white" : (power === 1 ? "#999" : "#CCC")
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (power !== 1) return
                                fan = index + 1
                                myMqtt.sendDeviceControl(deviceIndex, "fan", fan)
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            height: 36
            width: parent.width * 0.9
            anchors.horizontalCenter: parent.horizontalCenter
            radius: 18
            color: "#F8F8F8"
            border.color: "#EEE"
            border.width: 1

            Row {
                anchors.fill: parent
                anchors.margins: 2

                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    radius: 18
                    color: (power === 1 && swing === 1) ? activeColor : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "摇头"
                        font.pixelSize: 11
                        font.bold: true
                        color: (power === 1 && swing === 1) ? "white" : (power === 1 ? "#666" : "#CCC")
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (power !== 1) return
                            swing = 1
                            myMqtt.sendDeviceControl(deviceIndex, "swing", 1)
                        }
                    }
                }

                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    radius: 18
                    color: (power === 1 && swing === 0) ? activeColor : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "定向"
                        font.pixelSize: 11
                        font.bold: true
                        color: (power === 1 && swing === 0) ? "white" : (power === 1 ? "#666" : "#CCC")
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (power !== 1) return
                            swing = 0
                            myMqtt.sendDeviceControl(deviceIndex, "swing", 0)
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            power = myMqtt.getDevicePower(deviceIndex)
            fan = myMqtt.getDeviceFan(deviceIndex)
            swing = 0
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(index, property, value) {
            if (index !== deviceIndex) return
            if (property === "power") power = Number(value)
            else if (property === "fan") fan = Number(value)
            else if (property === "swing") swing = Number(value)
        }
    }
}
