import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    property string deviceName: "电视"
    property int deviceIndex: -1
    property int power: 0
    property int channel: 1
    property int volume: 20
    property color activeColor: "#3F51B5"

    width: 200; height: 160; radius: 15; color: "white"
    border.color: (power === 1) ? activeColor : "#EEEEEE"
    border.width: 2

    scale: tvMouse.pressed ? 0.98 : 1.0
    Behavior on scale { NumberAnimation { duration: 100 } }

    MouseArea {
        id: tvMouse
        anchors.fill: parent
        onClicked: {
            if (deviceIndex >= 0) {
                let targetState = (power === 1) ? 0 : 1
                myMqtt.sendDeviceControl(deviceIndex, "power", targetState)
            }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 15
        spacing: 8

        Text {
            text: deviceName
            font.bold: true; font.pixelSize: 16; color: "#333333"
        }

        Text {
            text: "电视"
            font.pixelSize: 12; color: "#888888"
        }

        Item { width: 1; height: 10 }

        Row {
            width: parent.width
            height: 40
            spacing: 10

            Column {
                width: (parent.width - 10) / 2
                height: parent.height

                Text {
                    text: "频道"
                    font.pixelSize: 10; color: "#888"
                }

                Text {
                    text: "CH " + channel
                    font.pixelSize: 16; font.bold: true; color: "#333"
                }
            }

            Column {
                width: (parent.width - 10) / 2
                height: parent.height

                Text {
                    text: "音量"
                    font.pixelSize: 10; color: "#888"
                }

                Text {
                    text: volume + "%"
                    font.pixelSize: 16; font.bold: true; color: "#333"
                }
            }
        }

        Text {
            text: (power === 1) ? "● 开启中" : "○ 已关闭"
            font.pixelSize: 11
            color: (power === 1) ? activeColor : "#999999"
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(targetIndex, property, value) {
            if (targetIndex === deviceIndex) {
                if (property === "power") power = Number(value)
                else if (property === "channel") channel = Number(value)
                else if (property === "volume") volume = Number(value)
            }
        }
    }
}