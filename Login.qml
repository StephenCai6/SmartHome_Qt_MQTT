import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import QtQuick.Shapes

Rectangle {
    id: loginWindow
    anchors.fill: parent

    property bool isRegistering: false
    property string errorMsg: ""
    property string infoMsg: ""
    property bool showPassword: false
    property bool showConfirmPassword: false
    property string lastRegisteredAccount: ""

    function resetForm() {
        passwordInput.text = ""
        confirmPasswordInput.text = ""
        showPassword = false
        showConfirmPassword = false
        if (!isRegistering)
            displayNameInput.text = ""
    }

    function showPlaceholder(featureName) {
        errorMsg = ""
        infoMsg = featureName + "功能暂未开放"
    }

    // Modern Gradient Background
    gradient: Gradient {
        GradientStop { position: 0.0; color: "#E0EAFC" }
        GradientStop { position: 1.0; color: "#CFDEF3" }
    }

    // Decorative shapes for a high-end feel
    Rectangle {
        width: 500
        height: 500
        radius: 250
        color: "#ffffff"
        opacity: 0.3
        anchors.top: parent.top
        anchors.topMargin: -150
        anchors.left: parent.left
        anchors.leftMargin: -150
    }

    Rectangle {
        width: 400
        height: 400
        radius: 200
        color: "#A2C2E8"
        opacity: 0.2
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -100
        anchors.right: parent.right
        anchors.rightMargin: -100
    }

    Column {
        anchors.centerIn: parent
        width: 380
        spacing: 24

        // Logo & Title Section
        Column {
            width: parent.width
            spacing: 12

            Rectangle {
                width: 72
                height: 72
                radius: 36
                color: "#FFFFFF"
                anchors.horizontalCenter: parent.horizontalCenter
                layer.enabled: true
                layer.effect: DropShadow {
                    transparentBorder: true
                    radius: 16
                    samples: 32
                    color: "#20000000"
                    verticalOffset: 6
                }

                Text {
                    anchors.centerIn: parent
                    text: "家"
                    font.pixelSize: 34
                    font.bold: true
                    color: "#2563EB"
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "智能家居"
                font.pixelSize: 32
                font.bold: true
                font.letterSpacing: 2
                color: "#1E293B"
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: isRegistering ? "创建账号后即可开始管理你的家庭与设备" : "登录后继续管理你的家庭与设备"
                font.pixelSize: 14
                color: "#475569"
            }
        }

        // Login/Register Card
        Rectangle {
            id: authCard
            width: parent.width
            height: formContent.implicitHeight + 60
            radius: 24
            color: "#FFFFFF"
            border.width: 1
            border.color: "#FFFFFF"
            
            layer.enabled: true
            layer.effect: DropShadow {
                transparentBorder: true
                radius: 30
                samples: 60
                color: "#1A000000"
                verticalOffset: 10
            }

            Column {
                id: formContent
                anchors.centerIn: parent
                width: parent.width - 64
                spacing: 22

                Column {
                    width: parent.width
                    spacing: 8
                    
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: isRegistering ? "注册账号" : "账号登录"
                        font.pixelSize: 22
                        font.bold: true
                        color: "#0F172A"
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: isRegistering ? "请填写基础信息完成注册" : "请输入账号和密码继续"
                        font.pixelSize: 13
                        color: "#64748B"
                    }
                }

                // Inputs
                Column {
                    width: parent.width
                    spacing: 16

                    TextField {
                        id: displayNameInput
                        width: parent.width
                        height: 52
                        visible: isRegistering
                        placeholderText: "请输入用户名"
                        font.pixelSize: 15
                        selectByMouse: true
                        background: Rectangle {
                            color: "#F8FAFC"
                            radius: 12
                            border.color: displayNameInput.focus ? "#3B82F6" : "#E2E8F0"
                            border.width: displayNameInput.focus ? 2 : 1
                        }
                        padding: 16
                    }

                    TextField {
                        id: accountInput
                        width: parent.width
                        height: 52
                        placeholderText: isRegistering ? "请输入账号（4-20位字符）" : "请输入账号"
                        font.pixelSize: 15
                        selectByMouse: true
                        background: Rectangle {
                            color: "#F8FAFC"
                            radius: 12
                            border.color: accountInput.focus ? "#3B82F6" : "#E2E8F0"
                            border.width: accountInput.focus ? 2 : 1
                        }
                        padding: 16
                    }

                    Rectangle {
                        width: parent.width
                        height: 52
                        radius: 12
                        color: "#F8FAFC"
                        border.color: passwordInput.focus ? "#3B82F6" : "#E2E8F0"
                        border.width: passwordInput.focus ? 2 : 1

                        TextField {
                            id: passwordInput
                            anchors.left: parent.left
                            anchors.right: togglePassword.left
                            anchors.verticalCenter: parent.verticalCenter
                            height: parent.height
                            placeholderText: "请输入密码"
                            font.pixelSize: 15
                            echoMode: showPassword ? TextInput.Normal : TextInput.Password
                            selectByMouse: true
                            background: Item {}
                            padding: 16
                        }

                        Item {
                            id: togglePassword
                            width: 52
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: parent.height

                            Shape {
                                anchors.centerIn: parent
                                width: 16
                                height: 12
                                ShapePath {
                                    strokeColor: showPassword ? "#3B82F6" : "#94A3B8"
                                    strokeWidth: 1.5
                                    fillColor: "transparent"
                                    startX: 0; startY: 6
                                    PathCubic { x: 16; y: 6; control1X: 4; control1Y: -2; control2X: 12; control2Y: -2 }
                                    PathCubic { x: 0; y: 6; control1X: 12; control1Y: 14; control2X: 4; control2Y: 14 }
                                }
                                ShapePath {
                                    strokeColor: showPassword ? "#3B82F6" : "#94A3B8"
                                    strokeWidth: 1.5
                                    fillColor: showPassword ? "#3B82F6" : "transparent"
                                    startX: 5; startY: 6
                                    PathSvg { path: "M 5 6 A 3 3 0 0 0 11 6 A 3 3 0 0 0 5 6" }
                                }
                                ShapePath {
                                    strokeColor: showPassword ? "transparent" : "#94A3B8"
                                    strokeWidth: 1.5
                                    fillColor: "transparent"
                                    startX: 2; startY: 2
                                    PathLine { x: 14; y: 10 }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: showPassword = !showPassword
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: visible ? 52 : 0
                        visible: isRegistering
                        radius: 12
                        color: "#F8FAFC"
                        border.color: confirmPasswordInput.focus ? "#3B82F6" : "#E2E8F0"
                        border.width: confirmPasswordInput.focus ? 2 : 1
                        clip: true

                        TextField {
                            id: confirmPasswordInput
                            anchors.left: parent.left
                            anchors.right: toggleConfirmPassword.left
                            anchors.verticalCenter: parent.verticalCenter
                            height: parent.height
                            placeholderText: "请确认密码"
                            font.pixelSize: 15
                            echoMode: showConfirmPassword ? TextInput.Normal : TextInput.Password
                            selectByMouse: true
                            background: Item {}
                            padding: 16
                        }

                        Item {
                            id: toggleConfirmPassword
                            width: 52
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: parent.height

                            Shape {
                                anchors.centerIn: parent
                                width: 16
                                height: 12
                                ShapePath {
                                    strokeColor: showConfirmPassword ? "#3B82F6" : "#94A3B8"
                                    strokeWidth: 1.5
                                    fillColor: "transparent"
                                    startX: 0; startY: 6
                                    PathCubic { x: 16; y: 6; control1X: 4; control1Y: -2; control2X: 12; control2Y: -2 }
                                    PathCubic { x: 0; y: 6; control1X: 12; control1Y: 14; control2X: 4; control2Y: 14 }
                                }
                                ShapePath {
                                    strokeColor: showConfirmPassword ? "#3B82F6" : "#94A3B8"
                                    strokeWidth: 1.5
                                    fillColor: showConfirmPassword ? "#3B82F6" : "transparent"
                                    startX: 5; startY: 6
                                    PathSvg { path: "M 5 6 A 3 3 0 0 0 11 6 A 3 3 0 0 0 5 6" }
                                }
                                ShapePath {
                                    strokeColor: showConfirmPassword ? "transparent" : "#94A3B8"
                                    strokeWidth: 1.5
                                    fillColor: "transparent"
                                    startX: 2; startY: 2
                                    PathLine { x: 14; y: 10 }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: showConfirmPassword = !showConfirmPassword
                            }
                        }
                    }
                }

                // Checkboxes
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !isRegistering
                    spacing: 28

                    CheckBox {
                        id: rememberMe
                        text: "记住密码"
                        font.pixelSize: 13
                        checked: true
                        spacing: 8
                        padding: 0
                        leftPadding: 16 + spacing
                        rightPadding: 0
                        topPadding: 0
                        bottomPadding: 0
                        implicitHeight: 22

                        indicator: Rectangle {
                            implicitWidth: 16
                            implicitHeight: 16
                            radius: 4
                            x: 0
                            y: (rememberMe.height - height) / 2
                            border.width: 1
                            border.color: rememberMe.checked ? "#3B82F6" : "#CBD5E1"
                            color: rememberMe.checked ? "#3B82F6" : "transparent"
                            Text {
                                text: "✔"
                                visible: rememberMe.checked
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: 11
                                font.bold: true
                                color: "white"
                            }
                        }

                        contentItem: Text {
                            text: rememberMe.text
                            font.pixelSize: rememberMe.font.pixelSize
                            color: "#334155"
                            height: rememberMe.height
                            verticalAlignment: Text.AlignVCenter
                        }

                        onCheckedChanged: {
                            if (!checked && autoLogin.checked)
                                autoLogin.checked = false
                        }
                    }

                    CheckBox {
                        id: autoLogin
                        text: "自动登录"
                        font.pixelSize: 13
                        spacing: 8
                        padding: 0
                        leftPadding: 16 + spacing
                        rightPadding: 0
                        topPadding: 0
                        bottomPadding: 0
                        implicitHeight: 22

                        indicator: Rectangle {
                            implicitWidth: 16
                            implicitHeight: 16
                            radius: 4
                            x: 0
                            y: (autoLogin.height - height) / 2
                            border.width: 1
                            border.color: autoLogin.checked ? "#3B82F6" : "#CBD5E1"
                            color: autoLogin.checked ? "#3B82F6" : "transparent"
                            Text {
                                text: "✔"
                                visible: autoLogin.checked
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: 11
                                font.bold: true
                                color: "white"
                            }
                        }

                        contentItem: Text {
                            text: autoLogin.text
                            font.pixelSize: autoLogin.font.pixelSize
                            color: "#334155"
                            height: autoLogin.height
                            verticalAlignment: Text.AlignVCenter
                        }

                        onCheckedChanged: {
                            if (checked)
                                rememberMe.checked = true
                        }
                    }
                }

                // Error / Info Messages
                Text {
                    width: parent.width
                    text: errorMsg
                    color: "#EF4444"
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                    visible: errorMsg !== ""
                    horizontalAlignment: Text.AlignHCenter
                }

                Text {
                    width: parent.width
                    text: infoMsg
                    color: "#3B82F6"
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                    visible: infoMsg !== ""
                    horizontalAlignment: Text.AlignHCenter
                }

                // Action Button
                Button {
                    id: loginBtn
                    width: parent.width
                    height: 52
                    
                    background: Rectangle {
                        radius: 26
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#60A5FA" }
                            GradientStop { position: 1.0; color: "#2563EB" }
                        }
                        layer.enabled: true
                        layer.effect: DropShadow {
                            transparentBorder: true
                            radius: 12
                            samples: 24
                            color: "#402563EB"
                            verticalOffset: 4
                        }
                    }
                    contentItem: Text {
                        text: isRegistering ? "注册" : "登录"
                        color: "white"
                        font.pixelSize: 18
                        font.bold: true
                        font.letterSpacing: 4
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: handleLogin()
                }

                // Secondary Links
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !isRegistering
                    spacing: 24

                    Repeater {
                        model: [
                            { label: "短信验证", action: function() { showPlaceholder("短信验证登录") } },
                            { label: "邮箱验证", action: function() { showPlaceholder("邮箱验证") } },
                            { label: "忘记密码", action: function() { showPlaceholder("找回密码") } }
                        ]

                        delegate: Text {
                            text: modelData.label
                            color: "#64748B"
                            font.pixelSize: 13

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true
                                onEntered: parent.color = "#2563EB"
                                onExited: parent.color = "#64748B"
                                onClicked: modelData.action()
                            }
                        }
                    }
                }

                // Switch Register/Login
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: isRegistering ? "已有账号？立即登录" : "没有账号？立即注册"
                    font.pixelSize: 14
                    color: "#2563EB"
                    font.bold: true
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            isRegistering = !isRegistering
                            errorMsg = ""
                            infoMsg = ""
                            resetForm()
                            if (isRegistering) {
                                accountInput.text = ""
                                displayNameInput.text = ""
                            } else {
                                var config = myMqtt.getLoginConfig()
                                accountInput.text = config.userId || ""
                                passwordInput.text = config.password || ""
                            }
                        }
                    }
                }
            }
        }

        // Footer Agreements & Hints
        Column {
            width: parent.width
            spacing: 12

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4

                Text {
                    text: isRegistering ? "注册即表示已同意" : "登录即表示已同意"
                    color: "#64748B"
                    font.pixelSize: 12
                }
                Text {
                    text: "《用户协议》"
                    color: "#2563EB"
                    font.pixelSize: 12
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: agreementDialog.open()
                    }
                }
                Text {
                    text: "与"
                    color: "#64748B"
                    font.pixelSize: 12
                }
                Text {
                    text: "《隐私政策》"
                    color: "#2563EB"
                    font.pixelSize: 12
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: privacyDialog.open()
                    }
                }
            }

            // Text {
            //     anchors.horizontalCenter: parent.horizontalCenter
            //     width: parent.width
            //     text: isRegistering
            //           ? "建议使用易记且唯一的账号，后续可扩展找回密码等功能"
            //           : "当前支持账号密码登录，其他登录方式为后续预留入口"
            //     color: "#94A3B8"
            //     font.pixelSize: 11
            //     wrapMode: Text.WordWrap
            //     horizontalAlignment: Text.AlignHCenter
            // }
        }
    }

    function handleLogin() {
        errorMsg = ""
        infoMsg = ""
        var userId = accountInput.text.trim()
        var password = passwordInput.text

        if (userId === "" || password === "") {
            errorMsg = "账号和密码不能为空"
            return
        }

        if (isRegistering) {
            var userName = displayNameInput.text.trim()
            var confirmPwd = confirmPasswordInput.text
            if (userName === "") {
                errorMsg = "用户名不能为空"
                return
            }
            if (confirmPwd !== password) {
                errorMsg = "两次密码输入不一致"
                return
            }
            myMqtt.registerUser(userName, userId, password)
        } else {
            if (rememberMe.checked || autoLogin.checked)
                myMqtt.saveLoginConfig(userId, password, rememberMe.checked, autoLogin.checked)
            else
                myMqtt.clearLoginConfig()
            myMqtt.login(userId, password)
        }
    }

    Component.onCompleted: {
        var config = myMqtt.getLoginConfig()
        accountInput.text = config.userId || ""
        passwordInput.text = config.password || ""
        rememberMe.checked = !!config.remember
        autoLogin.checked = !!config.autoLogin
    }

    Connections {
        target: myMqtt
        function onLoginSucceeded() {
            errorMsg = ""
            infoMsg = ""
            resetForm()
        }
        function onLoginFailed() {
            errorMsg = "账号或密码错误"
        }
        function onAuthNotice(message) {
            infoMsg = message
            if (message && message.length > 0)
                errorMsg = ""
        }
        function onRegisterSucceeded() {
            lastRegisteredAccount = accountInput.text.trim()
            accountInput.text = lastRegisteredAccount
            infoMsg = "注册成功，请使用新账号登录"
            errorMsg = ""
            isRegistering = false
            displayNameInput.text = ""
            passwordInput.text = ""
            confirmPasswordInput.text = ""
            showPassword = false
            showConfirmPassword = false
        }
        function onRegisterFailed(reason) {
            infoMsg = ""
            errorMsg = reason
        }
    }

    Dialog {
        id: agreementDialog
        modal: true
        anchors.centerIn: parent
        width: 420
        padding: 0
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            radius: 24
            color: "#FFFFFF"
            layer.enabled: true
            layer.effect: DropShadow {
                transparentBorder: true
                radius: 30
                samples: 60
                color: "#1A000000"
                verticalOffset: 10
            }
        }

        contentItem: Column {
            spacing: 24
            padding: 32

            Text {
                text: "用户协议"
                font.pixelSize: 22
                font.bold: true
                color: "#0F172A"
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: 14
                lineHeight: 1.6
                color: "#475569"
                text: "1. 本应用当前用于智能家居设备管理与功能演示。\n\n2. 你应妥善保管账号和密码，不得将账号借与他人使用。\n\n3. 禁止利用本应用进行非法控制、攻击或干扰设备的行为。\n\n4. 后续若接入云端能力、验证码或邮箱验证，相关规则将随版本更新补充。"
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 200
                height: 48
                background: Rectangle {
                    radius: 24
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#60A5FA" }
                        GradientStop { position: 1.0; color: "#2563EB" }
                    }
                    layer.enabled: true
                    layer.effect: DropShadow {
                        transparentBorder: true
                        radius: 12
                        samples: 24
                        color: "#402563EB"
                        verticalOffset: 4
                    }
                }
                contentItem: Text {
                    text: "同意并继续"
                    color: "white"
                    font.pixelSize: 16
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: agreementDialog.close()
            }
        }
    }

    Dialog {
        id: privacyDialog
        modal: true
        anchors.centerIn: parent
        width: 420
        padding: 0
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            radius: 24
            color: "#FFFFFF"
            layer.enabled: true
            layer.effect: DropShadow {
                transparentBorder: true
                radius: 30
                samples: 60
                color: "#1A000000"
                verticalOffset: 10
            }
        }

        contentItem: Column {
            spacing: 24
            padding: 32

            Text {
                text: "隐私政策"
                font.pixelSize: 22
                font.bold: true
                color: "#0F172A"
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: 14
                lineHeight: 1.6
                color: "#475569"
                text: "1. 当前版本主要在本地保存账号、登录配置和设备相关数据。\n\n2. 记住密码与自动登录信息会保存在本地配置文件中，仅用于本机快速登录。\n\n3. 短信验证码、邮箱验证、找回密码等能力当前尚未启用，也不会向第三方发送相关数据。\n\n4. 若未来接入云端服务，将根据实际能力进一步完善隐私说明。"
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 200
                height: 48
                background: Rectangle {
                    radius: 24
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#60A5FA" }
                        GradientStop { position: 1.0; color: "#2563EB" }
                    }
                    layer.enabled: true
                    layer.effect: DropShadow {
                        transparentBorder: true
                        radius: 12
                        samples: 24
                        color: "#402563EB"
                        verticalOffset: 4
                    }
                }
                contentItem: Text {
                    text: "同意并继续"
                    color: "white"
                    font.pixelSize: 16
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: privacyDialog.close()
            }
        }
    }
}
