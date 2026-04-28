import QtQuick

Rectangle {
    id: heaterRoot
    width: 200
    height: 280
    radius: 24

    property int deviceIndex: -1
    property string deviceName: "热水器"
    property int power: 0
    property int temp: 45

    readonly property color activeColor: "#ED8936"
    readonly property color currentMainColor: power === 1 ? activeColor : "#BDBDBD"
    readonly property color bgColor: power === 1 ? "#FFF7ED" : "white"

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
                    color: power === 1 ? Qt.lighter(activeColor, 1.15) : "#CCCCCC"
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
                    text: temp + "°C"
                    font.pixelSize: 42
                    font.bold: true
                    color: currentMainColor
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "水温设定"
                    font.pixelSize: 12
                    color: "#999999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        Text { text: "温度预设"; font.pixelSize: 12; color: "#999"; leftPadding: 4 }

        Rectangle {
            width: parent.width
            height: 34
            radius: 10
            color: "white"
            border.color: "#EEE"

            Row {
                id: presetRow
                anchors.fill: parent
                anchors.margins: 2
                readonly property var presets: [40, 45, 50, 55, 60]

                Repeater {
                    model: 5
                    Rectangle {
                        width: parent.width / 5
                        height: parent.height
                        radius: 8
                        color: (temp === presetRow.presets[index] && power === 1) ? activeColor : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: presetRow.presets[index]
                            font.pixelSize: 11
                            font.bold: true
                            color: (temp === presetRow.presets[index] && power === 1) ? "white" : "#999"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (power !== 1) return
                                temp = presetRow.presets[index]
                                myMqtt.sendDeviceControl(deviceIndex, "temp", temp)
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
            color: "white"
            border.color: "#EEE"

            Row {
                anchors.fill: parent
                anchors.margins: 4

                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    radius: 16
                    color: power === 1 ? "#F7FAFC" : "#F5F5F5"
                    Text {
                        anchors.centerIn: parent
                        text: "−"
                        font.pixelSize: 18
                        color: power === 1 ? "#4A5568" : "#CCC"
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: power === 1
                        onClicked: {
                            if (temp <= 35) return
                            temp = temp - 1
                            myMqtt.sendDeviceControl(deviceIndex, "temp", temp)
                        }
                    }
                }

                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    radius: 16
                    color: power === 1 ? "#F7FAFC" : "#F5F5F5"
                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        font.pixelSize: 18
                        color: power === 1 ? "#4A5568" : "#CCC"
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: power === 1
                        onClicked: {
                            if (temp >= 70) return
                            temp = temp + 1
                            myMqtt.sendDeviceControl(deviceIndex, "temp", temp)
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            power = myMqtt.getDevicePower(deviceIndex)
            temp = myMqtt.getDeviceTemp(deviceIndex)
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(index, property, value) {
            if (index !== deviceIndex) return
            if (property === "power") power = Number(value)
            else if (property === "temp") temp = Number(value)
        }
    }
}
