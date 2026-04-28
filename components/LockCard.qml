import QtQuick

Rectangle {
    id: lockRoot
    width: 200
    height: 280
    radius: 24

    property string deviceName: "门锁"
    property int deviceIndex: -1
    property int locked: 1

    readonly property color lockedColor: "#D64545"
    readonly property color unlockedColor: "#2F9E44"
    readonly property color currentMainColor: locked === 1 ? lockedColor : unlockedColor
    readonly property color currentTextColor: locked === 1 ? "#7A1F1F" : "#1F6A32"
    readonly property color currentBgColor: locked === 1 ? "#FFF2F2" : "#F1FBF3"

    color: currentBgColor
    border.width: 1.5
    border.color: currentMainColor
    Behavior on color { ColorAnimation { duration: 300 } }
    Behavior on border.color { ColorAnimation { duration: 300 } }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        Row {
            width: parent.width
            Text {
                text: deviceName
                font.pixelSize: 18
                font.bold: true
                color: "#333"
                width: parent.width - 50
                elide: Text.ElideRight
            }

            Rectangle {
                id: lockBtnRoot
                width: 46; height: 24
                color: "transparent"
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.centerIn: parent
                    width: 32; height: 32; radius: 16
                    color: lockMouse.containsMouse ? currentMainColor : "transparent"
                    opacity: 0.12
                    Behavior on color { ColorAnimation { duration: 200 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: locked === 1 ? "🔒" : "🔓"
                    font.pixelSize: 18
                    color: lockMouse.containsMouse ? currentMainColor : Qt.lighter(currentMainColor, 1.05)
                    scale: lockMouse.pressed ? 0.9 : 1.0
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 100 } }
                }

                MouseArea {
                    id: lockMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (deviceIndex < 0) return
                        let targetState = (locked === 1) ? 0 : 1
                        locked = targetState
                        myMqtt.sendDeviceControl(deviceIndex, "locked", targetState)
                    }
                }
            }
        }

        Item { width: 1; height: 8 }

        Item {
            width: parent.width
            height: 106

            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 8
                spacing: 8
                Rectangle {
                    width: 56
                    height: 56
                    radius: 28
                    color: Qt.alpha(currentMainColor, 0.12)
                    anchors.horizontalCenter: parent.horizontalCenter
                    Text {
                        anchors.centerIn: parent
                        text: locked === 1 ? "锁" : "开"
                        font.pixelSize: 24
                        font.bold: true
                        color: currentMainColor
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: locked === 1 ? "已锁定" : "已解锁"
                    font.pixelSize: 28
                    font.bold: true
                    color: currentTextColor
                    Behavior on color { ColorAnimation { duration: 250 } }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: locked === 1 ? "门锁处于安全闭合状态" : "门锁当前可直接开门"
                    font.pixelSize: 11
                    color: "#8A94A6"
                }
            }
        }

        Item { width: 1; height: 8 }

        Rectangle {
            height: 36
            width: parent.width * 0.9
            anchors.horizontalCenter: parent.horizontalCenter
            radius: height / 2
            color: Qt.alpha(currentMainColor, 0.10)
            border.color: Qt.alpha(currentMainColor, 0.18)
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: locked === 1 ? "解锁" : "上锁"
                font.pixelSize: 13
                font.bold: true
                color: currentTextColor
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (deviceIndex < 0) return
                    let targetState = (locked === 1) ? 0 : 1
                    locked = targetState
                    myMqtt.sendDeviceControl(deviceIndex, "locked", targetState)
                }
            }
        }

        Item { width: 1; height: 2 }
    }

    Component.onCompleted: {
        if (deviceIndex !== -1) {
            locked = myMqtt.getDeviceLocked(deviceIndex)
        }
    }

    Connections {
        target: myMqtt
        function onDeviceDataChanged(targetIndex, property, value) {
            if (targetIndex !== deviceIndex) return
            if (property === "locked") locked = Number(value)
        }
    }
}
