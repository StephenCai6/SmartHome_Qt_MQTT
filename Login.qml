import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects

Rectangle {
    id: loginWindow
    anchors.fill: parent
    color: "#F5F7FA"

    property bool isRegistering: false
    property string errorMsg: ""

    Rectangle {
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            width: 280
            spacing: 20

            Item { width: 1; height: 40 }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "智能家居"
                font.pixelSize: 28
                font.bold: true
                color: "#1976D2"
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: isRegistering ? "创建新账号" : "欢迎回来"
                font.pixelSize: 14
                color: "#666"
            }

            Item { width: 1; height: 30 }

            TextField {
                id: usernameInput
                width: parent.width
                height: 45
                placeholderText: "请输入用户名"
                font.pixelSize: 14
                background: Rectangle {
                    color: "white"
                    radius: 8
                    border.color: usernameInput.focus ? "#1976D2" : "#E0E0E0"
                    border.width: usernameInput.focus ? 2 : 1
                }
                padding: 15
            }

            TextField {
                id: passwordInput
                width: parent.width
                height: 45
                placeholderText: "请输入密码"
                font.pixelSize: 14
                echoMode: TextInput.Password
                background: Rectangle {
                    color: "white"
                    radius: 8
                    border.color: passwordInput.focus ? "#1976D2" : "#E0E0E0"
                    border.width: passwordInput.focus ? 2 : 1
                }
                padding: 15
            }

            TextField {
                id: confirmPasswordInput
                width: parent.width
                height: 45
                visible: isRegistering
                placeholderText: "请确认密码"
                font.pixelSize: 14
                echoMode: TextInput.Password
                background: Rectangle {
                    color: "white"
                    radius: 8
                    border.color: confirmPasswordInput.focus ? "#1976D2" : "#E0E0E0"
                    border.width: confirmPasswordInput.focus ? 2 : 1
                }
                padding: 15
            }

            Row {
                width: parent.width
                visible: !isRegistering
                spacing: 15

                CheckBox {
                    id: rememberMe
                    text: "记住密码"
                    font.pixelSize: 12
                    checked: true
                }

                CheckBox {
                    id: autoLogin
                    text: "自动登录"
                    font.pixelSize: 12
                }
            }

            Text {
                id: errorText
                width: parent.width
                text: errorMsg
                color: "#F44336"
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                visible: errorMsg !== ""
                horizontalAlignment: Text.AlignHCenter
            }

            Button {
                id: loginBtn
                width: parent.width
                height: 45
                text: isRegistering ? "注册" : "登录"
                font.pixelSize: 16
                font.bold: true
                background: Rectangle {
                    color: "#1976D2"
                    radius: 8
                }
                contentItem: Text {
                    text: loginBtn.text
                    color: "white"
                    font: loginBtn.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: handleLogin()
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: isRegistering ? "已有账号？立即登录" : "没有账号？立即注册"
                font.pixelSize: 12
                color: "#1976D2"
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        isRegistering = !isRegistering
                        errorMsg = ""
                    }
                }
            }

            Item { width: 1; height: 40 }
        }
    }

    function handleLogin() {
        errorMsg = ""
        var userId = usernameInput.text.trim()
        var password = passwordInput.text

        if (userId === "" || password === "") {
            errorMsg = "用户名和密码不能为空"
            return
        }

        if (isRegistering) {
            var confirmPwd = confirmPasswordInput.text
            if (confirmPwd !== password) {
                errorMsg = "两次密码输入不一致"
                return
            }
            myMqtt.registerUser(userId, userId, password)
        } else {
            if (rememberMe.checked || autoLogin.checked) {
                myMqtt.saveLoginConfig(userId, password, rememberMe.checked, autoLogin.checked)
            }
            myMqtt.login(userId, password)
        }
    }

    Connections {
        target: myMqtt
        function onLoginSucceeded() {
            // loginWindow.close() removed - handled by StackView
        }
        function onLoginFailed() {
            errorMsg = "用户名或密码错误"
        }
        function onRegisterSucceeded() {
            errorMsg = "注册成功，请登录"
            isRegistering = false
        }
        function onRegisterFailed(reason) {
            errorMsg = reason
        }
    }
}
