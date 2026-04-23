import QtQuick
import QtQuick.Controls

Item {
    Column {
        anchors.fill: parent
        topPadding: 20
        spacing: 15

        Text {
            text: "个人主页"
            font.pixelSize: 24
            font.bold: true
            color: "#333"
            anchors.horizontalCenter: parent.horizontalCenter
        }

        // 用户信息卡片
        Rectangle {
            width: parent.width
            height: 100
            radius: 12
            color: "white"

            Column {
                anchors.fill: parent
                anchors.margins: 20

                Row {
                    spacing: 15

                    Rectangle {
                        width: 60
                        height: 60
                        radius: 30
                        color: "#2196F3"

                        Text {
                            text: myMqtt.currentUserName.charAt(0).toUpperCase()
                            font.pixelSize: 28
                            font.bold: true
                            color: "white"
                            anchors.centerIn: parent
                        }
                    }

                    Column {
                        spacing: 4

                        Text {
                            text: myMqtt.currentUserName
                            font.pixelSize: 20
                            font.bold: true
                            color: "#333"
                        }

                        Text {
                            text: "用户"
                            font.pixelSize: 14
                            color: "#999"
                        }
                    }
                }
            }
        }

        // 修改密码
        Rectangle {
            width: parent.width
            height: 60
            radius: 12
            color: "white"

            Row {
                width: parent.width
                height: parent.height
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 15
                spacing: 10

                Text {
                    text: "🔐"
                    font.pixelSize: 20
                }

                Text {
                    text: "修改密码"
                    font.pixelSize: 16
                    color: "#333"
                }

                Text {
                    text: ">"
                    font.pixelSize: 16
                    color: "#999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // 重命名
        Rectangle {
            width: parent.width
            height: 60
            radius: 12
            color: "white"

            Row {
                width: parent.width
                height: parent.height
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 15
                spacing: 10

                Text {
                    text: "✏️"
                    font.pixelSize: 20
                }

                Text {
                    text: "重命名"
                    font.pixelSize: 16
                    color: "#333"
                }

                Text {
                    text: ">"
                    font.pixelSize: 16
                    color: "#999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // 账号管理
        Rectangle {
            width: parent.width
            height: 60
            radius: 12
            color: "white"

            Row {
                width: parent.width
                height: parent.height
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 15
                spacing: 10

                Text {
                    text: "👤"
                    font.pixelSize: 20
                }

                Text {
                    text: "账号管理"
                    font.pixelSize: 16
                    color: "#333"
                }

                Text {
                    text: ">"
                    font.pixelSize: 16
                    color: "#999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // 关于
        Rectangle {
            width: parent.width
            height: 60
            radius: 12
            color: "white"

            Row {
                width: parent.width
                height: parent.height
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 15
                spacing: 10

                Text {
                    text: "ℹ️"
                    font.pixelSize: 20
                }

                Text {
                    text: "关于"
                    font.pixelSize: 16
                    color: "#333"
                }

                Text {
                    text: ">"
                    font.pixelSize: 16
                    color: "#999"
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // 退出登录
        Rectangle {
            width: parent.width
            height: 60
            radius: 12
            color: "#FF5722"

            Text {
                text: "退出登录"
                font.pixelSize: 16
                font.bold: true
                color: "white"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}