import QtQuick

Rectangle {
    id: sensorRoot
    width: 200
    height: 280
    radius: 24

    property string deviceName: "温湿度传感器"
    property int deviceIndex: -1
    property double temperature: 25.0
    property double humidity: 50.0
    property int online: 0

    readonly property color activeColor: "#00BCD4"
    readonly property color bgColor: online === 1 ? "#F0FCFF" : "white"

    color: bgColor
    border.width: 1.5
    border.color: online === 1 ? activeColor : "#E0E0E0"
    Behavior on color { ColorAnimation { duration: 300 } }
    Behavior on border.color { ColorAnimation { duration: 300 } }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 9

        Row {
            width: parent.width
            spacing: 8

            Rectangle {
                width: 40
                height: 40
                radius: 14
                color: "#E6F7FA"
                Text { anchors.centerIn: parent; text: "🌡"; font.pixelSize: 20 }
            }

            Column {
                width: parent.width - 54
                spacing: 4

                Text {
                    text: deviceName
                    font.pixelSize: 17
                    font.bold: true
                    color: "#333"
                    elide: Text.ElideRight
                    width: parent.width
                }
                Text {
                    text: online === 1 ? "● 在线" : "○ 离线"
                    font.pixelSize: 11
                    color: online === 1 ? "#4CAF50" : "#A0AEC0"
                }
            }
        }

        Item { width: 1; height: 6 }

        Item {
            width: parent.width
            height: 64

            Column {
                anchors.centerIn: parent
                spacing: 2

                Text {
                    text: temperature.toFixed(1) + "°C"
                    font.pixelSize: 36
                    font.bold: true
                    color: "#FF5722"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "当前温度"
                    font.pixelSize: 12
                    color: "#999999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: "#EDF2F7"
            radius: 1
        }

        Row {
            width: parent.width
            spacing: 10

            Rectangle {
                width: (parent.width - 10) / 2
                height: 78
                radius: 18
                color: "white"
                border.color: "#EEF2F7"

                Column {
                    anchors.centerIn: parent
                    spacing: 3
                    Text { text: "💧"; font.pixelSize: 18; anchors.horizontalCenter: parent.horizontalCenter; color: "#2196F3" }
                    Text { text: humidity.toFixed(0) + "%"; font.pixelSize: 16; font.bold: true; color: "#1A202C"; anchors.horizontalCenter: parent.horizontalCenter }
                    Text { text: "湿度"; font.pixelSize: 11; color: "#A0AEC0"; anchors.horizontalCenter: parent.horizontalCenter }
                }
            }

            Rectangle {
                width: (parent.width - 10) / 2
                height: 78
                radius: 18
                color: "white"
                border.color: "#EEF2F7"

                Column {
                    anchors.centerIn: parent
                    spacing: 3
                    Text { text: "📍"; font.pixelSize: 18; anchors.horizontalCenter: parent.horizontalCenter; color: "#718096" }
                    Text { text: online === 1 ? "稳定" : "未知"; font.pixelSize: 16; font.bold: true; color: "#1A202C"; anchors.horizontalCenter: parent.horizontalCenter }
                    Text { text: "信号"; font.pixelSize: 11; color: "#A0AEC0"; anchors.horizontalCenter: parent.horizontalCenter }
                }
            }
        }

        Item { width: 1; height: 0 }
    }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            temperature = myMqtt.getDeviceTemperature(deviceIndex)
            humidity = myMqtt.getDeviceHumidity(deviceIndex)
            online = myMqtt.getDeviceOnline(deviceIndex)
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(targetIndex, property, value) {
            if (targetIndex !== deviceIndex) return
            if (property === "temperature") temperature = Number(value)
            else if (property === "humidity") humidity = Number(value)
            online = myMqtt.getDeviceOnline(deviceIndex)
        }
    }
}
