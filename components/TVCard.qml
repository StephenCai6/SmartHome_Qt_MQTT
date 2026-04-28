import QtQuick

Rectangle {
    id: tvRoot
    width: 200
    height: 280
    radius: 24

    property string deviceName: "电视"
    property int deviceIndex: -1
    property int power: 0
    property int channel: 1
    property int volume: 20

    readonly property color activeColor: "#3F51B5"
    readonly property color bgColor: power === 1 ? "#F3F5FF" : "white"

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

            Row {
                anchors.centerIn: parent
                spacing: 18

                Column {
                    spacing: 2
                    Text { text: "CH " + channel; font.pixelSize: 26; font.bold: true; color: power === 1 ? "#1A202C" : "#CCCCCC"; anchors.horizontalCenter: parent.horizontalCenter }
                    Text { text: "频道"; font.pixelSize: 11; color: "#999999"; anchors.horizontalCenter: parent.horizontalCenter }
                }

                Column {
                    spacing: 2
                    Text { text: volume + "%"; font.pixelSize: 26; font.bold: true; color: power === 1 ? "#1A202C" : "#CCCCCC"; anchors.horizontalCenter: parent.horizontalCenter }
                    Text { text: "音量"; font.pixelSize: 11; color: "#999999"; anchors.horizontalCenter: parent.horizontalCenter }
                }
            }
        }

        Text { text: "快捷控制"; font.pixelSize: 12; color: "#999"; leftPadding: 4 }

        Item {
            width: parent.width
            height: 82

            Column {
                anchors.fill: parent
                spacing: 10

                Rectangle {
                    width: parent.width * 0.9
                    height: 36
                    radius: 18
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: "white"
                    border.color: "#EEE"

                    Row {
                        anchors.fill: parent
                        anchors.margins: 2

                        Rectangle {
                            width: parent.width / 2
                            height: parent.height
                            radius: 18
                            color: power === 1 ? "#F7FAFC" : "transparent"
                            Text { anchors.centerIn: parent; text: "CH-"; font.pixelSize: 12; font.bold: true; color: power === 1 ? "#4A5568" : "#CCC" }
                            MouseArea {
                                anchors.fill: parent
                                enabled: power === 1
                                onClicked: {
                                    channel = Math.max(1, channel - 1)
                                    myMqtt.sendDeviceControl(deviceIndex, "channel", channel)
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width / 2
                            height: parent.height
                            radius: 18
                            color: power === 1 ? "#F7FAFC" : "transparent"
                            Text { anchors.centerIn: parent; text: "CH+"; font.pixelSize: 12; font.bold: true; color: power === 1 ? "#4A5568" : "#CCC" }
                            MouseArea {
                                anchors.fill: parent
                                enabled: power === 1
                                onClicked: {
                                    channel = Math.min(999, channel + 1)
                                    myMqtt.sendDeviceControl(deviceIndex, "channel", channel)
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width * 0.9
                    height: 36
                    radius: 18
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: "white"
                    border.color: "#EEE"

                    Row {
                        anchors.fill: parent
                        anchors.margins: 2

                        Rectangle {
                            width: parent.width / 2
                            height: parent.height
                            radius: 18
                            color: power === 1 ? "#F7FAFC" : "transparent"
                            Text { anchors.centerIn: parent; text: "VOL-"; font.pixelSize: 12; font.bold: true; color: power === 1 ? "#4A5568" : "#CCC" }
                            MouseArea {
                                anchors.fill: parent
                                enabled: power === 1
                                onClicked: {
                                    volume = Math.max(0, volume - 5)
                                    myMqtt.sendDeviceControl(deviceIndex, "volume", volume)
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width / 2
                            height: parent.height
                            radius: 18
                            color: power === 1 ? "#F7FAFC" : "transparent"
                            Text { anchors.centerIn: parent; text: "VOL+"; font.pixelSize: 12; font.bold: true; color: power === 1 ? "#4A5568" : "#CCC" }
                            MouseArea {
                                anchors.fill: parent
                                enabled: power === 1
                                onClicked: {
                                    volume = Math.min(100, volume + 5)
                                    myMqtt.sendDeviceControl(deviceIndex, "volume", volume)
                                }
                            }
                        }
                    }
                }
            }
        }

    }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            power = myMqtt.getDevicePower(deviceIndex)
            channel = myMqtt.getDeviceChannel(deviceIndex)
            volume = myMqtt.getDeviceVolume(deviceIndex)
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(targetIndex, property, value) {
            if (targetIndex !== deviceIndex) return
            if (property === "power") power = Number(value)
            else if (property === "channel") channel = Number(value)
            else if (property === "volume") volume = Number(value)
        }
    }
}
