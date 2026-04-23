import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    property string deviceName: "门锁"
    property int deviceIndex: -1
    property int locked: 1
    property color activeColor: "#795548"

    width: 200; height: 160; radius: 15; color: "white"
    border.color: (locked === 1) ? activeColor : "#EEEEEE"
    border.width: 2

    scale: lockMouse.pressed ? 0.98 : 1.0
    Behavior on scale { NumberAnimation { duration: 100 } }

    MouseArea {
        id: lockMouse
        anchors.fill: parent
        onClicked: {
            if (deviceIndex >= 0) {
                let targetState = (locked === 1) ? 0 : 1
                myMqtt.sendDeviceControl(deviceIndex, "locked", targetState)
            }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 15
        spacing: 10

        Text {
            text: deviceName
            font.bold: true; font.pixelSize: 16; color: "#333333"
        }

        Text {
            text: "门锁"
            font.pixelSize: 12; color: "#888888"
        }

        Item { width: 1; height: 15 }

        Rectangle {
            width: 60; height: 60; radius: 30
            color: (locked === 1) ? "#4CAF50" : "#F44336"
            anchors.horizontalCenter: parent.horizontalCenter

            Text {
                text: (locked === 1) ? "🔒" : "🔓"
                font.pixelSize: 28
                anchors.centerIn: parent
            }
        }

        Text {
            text: (locked === 1) ? "已锁定" : "已解锁"
            font.pixelSize: 14; font.bold: true
            color: (locked === 1) ? "#4CAF50" : "#F44336"
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Text {
            text: "点击切换状态"
            font.pixelSize: 10; color: "#999"
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(targetIndex, property, value) {
            if (targetIndex === deviceIndex) {
                if (property === "locked") locked = Number(value)
            }
        }
    }
}