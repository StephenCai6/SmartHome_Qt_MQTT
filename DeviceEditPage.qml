import QtQuick
import QtQuick.Controls

Item {
    Column {
        anchors.fill: parent
        topPadding: 20
        spacing: 20

        Text {
            text: "设备管理"
            font.pixelSize: 24
            font.bold: true
            color: "#333"
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Text {
            text: "（预留UI，暂不实现功能）"
            font.pixelSize: 14
            color: "#999"
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Text {
            text: "点击对应按钮进行设备管理操作"
            font.pixelSize: 12
            color: "#BBB"
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}