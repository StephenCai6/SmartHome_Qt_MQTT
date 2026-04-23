import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    property string deviceName: "温湿度传感器"
    property int deviceIndex: -1
    property double temperature: 25.0
    property double humidity: 50.0
    property color activeColor: "#00BCD4"

    width: 200; height: 160; radius: 15; color: "white"
    border.color: "#EEEEEE"
    border.width: 2

    Column {
        anchors.fill: parent
        anchors.margins: 15
        spacing: 8

        Text {
            text: deviceName
            font.bold: true; font.pixelSize: 16; color: "#333333"
        }

        Text {
            text: "温湿度传感器"
            font.pixelSize: 12; color: "#888888"
        }

        Item { width: 1; height: 10 }

        Row {
            width: parent.width
            height: 50
            spacing: 15

            Column {
                width: (parent.width - 15) / 2
                height: parent.height

                Rectangle {
                    width: 50; height: 50; radius: 25
                    color: "#E3F2FD"

                    Text {
                        text: "🌡"
                        font.pixelSize: 24
                        anchors.centerIn: parent
                    }
                }

                Text {
                    text: temperature.toFixed(1) + "°C"
                    font.pixelSize: 14; font.bold: true; color: "#FF5722"
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 5
                }
            }

            Column {
                width: (parent.width - 15) / 2
                height: parent.height

                Rectangle {
                    width: 50; height: 50; radius: 25
                    color: "#E3F2FD"

                    Text {
                        text: "💧"
                        font.pixelSize: 24
                        anchors.centerIn: parent
                    }
                }

                Text {
                    text: humidity.toFixed(0) + "%"
                    font.pixelSize: 14; font.bold: true; color: "#2196F3"
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 5
                }
            }
        }

        Text {
            text: "● 在线"
            font.pixelSize: 11
            color: "#4CAF50"
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(targetIndex, property, value) {
            if (targetIndex === deviceIndex) {
                if (property === "temperature") temperature = Number(value)
                else if (property === "humidity") humidity = Number(value)
            }
        }
    }
}