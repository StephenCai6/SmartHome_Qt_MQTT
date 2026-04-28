import QtQuick

Rectangle {
    id: speakerRoot
    width: 200
    height: 280
    radius: 24

    property int deviceIndex: -1
    property string deviceName: "音箱"
    property int power: 0
    property int volume: 30

    readonly property color activeColor: "#6B46C1"
    readonly property color bgColor: power === 1 ? "#FAF5FF" : "white"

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
                    text: power === 1 ? (volume + "%") : "--"
                    font.pixelSize: 42
                    font.bold: true
                    color: power === 1 ? activeColor : "#CCCCCC"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "音量"
                    font.pixelSize: 11
                    color: "#999999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        Text { text: "音量调节"; font.pixelSize: 12; color: "#999"; leftPadding: 4 }

        Rectangle {
            id: levelContainer
            width: parent.width
            height: 34
            radius: 10
            color: "#F8F8F8"
            border.color: "#EEE"
            clip: true

            Row {
                id: levelRow
                anchors.fill: parent
                anchors.margins: 2
                property var levels: [20, 40, 60]

                Repeater {
                    model: 3
                    Rectangle {
                        width: parent.width / 3
                        height: parent.height
                        radius: 8
                        readonly property bool isSelected: (power === 1 && volume === levelRow.levels[index])
                        color: isSelected ? activeColor : "transparent"

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 14
                            color: "#EEE"
                            visible: index < 2 && !parent.isSelected && (volume !== levelRow.levels[index + 1])
                        }

                        Text {
                            anchors.centerIn: parent
                            text: levelRow.levels[index] + "%"
                            font.pixelSize: 11
                            font.bold: true
                            color: parent.isSelected ? "white" : (power === 1 ? "#999" : "#CCC")
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (power !== 1) return
                                volume = levelRow.levels[index]
                                myMqtt.sendDeviceControl(deviceIndex, "volume", volume)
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
            radius: height / 2
            color: "#F8F8F8"
            border.color: "#EEE"
            border.width: 1

            Row {
                anchors.fill: parent
                anchors.margins: 2

                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    radius: 16
                    color: minusMA.pressed ? "#E8E8E8" : "transparent"
                    Text { anchors.centerIn: parent; text: "−"; font.pixelSize: 18; font.bold: true; color: power === 1 ? "#666" : "#CCC" }
                    MouseArea {
                        id: minusMA
                        anchors.fill: parent
                        onClicked: {
                            if (power !== 1) return
                            volume = Math.max(0, volume - 5)
                            myMqtt.sendDeviceControl(deviceIndex, "volume", volume)
                        }
                    }
                }

                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    radius: 16
                    color: plusMA.pressed ? "#E8E8E8" : "transparent"
                    Text { anchors.centerIn: parent; text: "+"; font.pixelSize: 18; font.bold: true; color: power === 1 ? "#666" : "#CCC" }
                    MouseArea {
                        id: plusMA
                        anchors.fill: parent
                        onClicked: {
                            if (power !== 1) return
                            volume = Math.min(100, volume + 5)
                            myMqtt.sendDeviceControl(deviceIndex, "volume", volume)
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            power = myMqtt.getDevicePower(deviceIndex)
            volume = myMqtt.getDeviceVolume(deviceIndex)
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(index, property, value) {
            if (index !== deviceIndex) return
            if (property === "power") power = Number(value)
            else if (property === "volume") volume = Number(value)
        }
    }
}
