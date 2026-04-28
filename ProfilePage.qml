import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

Item {
    id: root

    readonly property color textPrimary: "#1A202C"
    readonly property color textSecondary: "#64748B"
    readonly property color cardBg: "white"
    readonly property color stroke: "#E2E8F0"
    readonly property color primaryBlue: "#3182CE"
    readonly property color surface: "#FFFFFFCC"
    readonly property color surfaceStrong: "#FFFFFF"
    readonly property color surfaceTint: "#F3F7FF"
    readonly property color danger: "#DC2626"
    readonly property color warning: "#F59E0B"

    component SectionTitle: Item {
        required property string text
        width: parent ? parent.width : 0
        height: 28
        Text {
            text: parent.text
            font.pixelSize: 13
            font.bold: true
            color: "#334155"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    component Divider: Rectangle {
        width: parent ? parent.width : 0
        height: 1
        radius: 1
        color: root.stroke
        opacity: 0.9
    }

    component Card: Rectangle {
        id: card
        property int padding: 18
        property int contentSpacing: 0
        default property alias contentData: body.data
        width: parent ? parent.width : 0
        radius: 22
        color: root.surfaceStrong
        border.width: 1
        border.color: root.stroke
        layer.enabled: true
        layer.effect: DropShadow { radius: 18; samples: 24; color: "#12000000"; verticalOffset: 4 }
        implicitHeight: body.implicitHeight + padding * 2
        Column {
            id: body
            anchors.fill: parent
            anchors.margins: card.padding
            spacing: card.contentSpacing
        }
    }

    component PrimaryButton: Button {
        property color fillColor: "#3B82F6"
        property color fillColorPressed: "#2563EB"
        property color fillColorDisabled: "#93C5FD"
        property color textColor: "white"
        height: 42
        contentItem: Text {
            text: parent.text
            color: parent.enabled ? parent.textColor : "#E2E8F0"
            font.pixelSize: 14
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 12
            color: parent.enabled ? (parent.pressed ? parent.fillColorPressed : parent.fillColor) : parent.fillColorDisabled
        }
    }

    component SecondaryButton: Button {
        height: 42
        contentItem: Text {
            text: parent.text
            color: "#475569"
            font.pixelSize: 14
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 12
            color: parent.pressed ? "#E2E8F0" : "#F8FAFC"
            border.width: 1
            border.color: "#E2E8F0"
        }
    }

    component NiceDialog: Dialog {
        property int maxDialogWidth: 420
        property int maxDialogHeight: 560
        property int edgeMargin: 18

        modal: true
        padding: 0
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        width: Math.min(maxDialogWidth, root.width - edgeMargin * 2)
        implicitWidth: width
        x: Math.max(edgeMargin, Math.round((root.width - width) / 2))
        y: Math.max(edgeMargin, Math.round((root.height - height) / 2))
        onOpened: {
            let headerH = header ? header.height : 0
            let footerH = footer ? footer.height : 0
            let contentH = contentItem ? contentItem.implicitHeight : 0
            if (!contentH || contentH < 1) contentH = 280
            height = Math.min(headerH + footerH + contentH, root.height - edgeMargin * 2, maxDialogHeight)
        }

        background: Rectangle {
            radius: 22
            color: "#FFFFFF"
            border.width: 1
            border.color: root.stroke
            layer.enabled: true
            layer.effect: DropShadow { radius: 24; samples: 28; color: "#1A000000"; verticalOffset: 6 }
        }
    }

    component SettingsRow: Item {
        required property string title
        property string subtitle: ""
        property string icon: ""
        property string valueText: ""
        property string rightIcon: "›"
        property int rightWidth: 92
        property color titleColor: "#1E3A8A"
        property color valueColor: root.textSecondary
        property color rowBase: "transparent"
        property color rowHover: "#F8FAFF"
        property color rowPressed: "#EEF2FF"
        signal clicked()
        width: parent ? parent.width : 0
        height: subtitle && subtitle.length > 0 ? 58 : 52

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: mouseArea.pressed ? rowPressed : (mouseArea.containsMouse ? rowHover : rowBase)
        }

        Item {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12

            Text {
                id: leftIcon
                visible: icon && icon.length > 0
                text: icon
                font.pixelSize: 16
                color: "#475569"
                width: 18
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
            }

            Item {
                id: rightArea
                width: rightWidth
                height: parent.height
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: chevron
                    text: rightIcon
                    font.pixelSize: 22
                    color: "#94A3B8"
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible: valueText && valueText.length > 0
                    text: valueText
                    font.pixelSize: 13
                    color: valueColor
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    anchors.right: chevron.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: leftIcon.visible ? leftIcon.right : parent.left
                anchors.leftMargin: leftIcon.visible ? 10 : 0
                anchors.right: rightArea.left
                anchors.rightMargin: 10
                spacing: 2
                Text {
                    text: title
                    font.pixelSize: 15
                    font.bold: true
                    color: titleColor
                    elide: Text.ElideRight
                    width: parent.width
                }
                Text {
                    visible: subtitle && subtitle.length > 0
                    text: subtitle
                    font.pixelSize: 12
                    color: root.textSecondary
                    elide: Text.ElideRight
                    width: parent.width
                }
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: mouseArea.parent.clicked()
        }
    }

    function safeInitial(name) {
        if (!name) return "U"
        let s = String(name).trim()
        if (s.length === 0) return "U"
        return s.charAt(0).toUpperCase()
    }

    function openInfo(msg) {
        infoText.text = msg
        infoDialog.open()
    }

    property int energyScope: 0 // 0: 全部  1: 大场景  2: 房间
    property int energyHomeIndex: 0
    property int energySceneIndex: 0
    property var energyMap: ({})
    property real energySum7: 0
    property real energySum30: 0
    property var energyStartDate: null
    property var energyGridStart: null

    function fmtDate(d) {
        let y = d.getFullYear()
        let m = (d.getMonth() + 1).toString().padStart(2, "0")
        let day = d.getDate().toString().padStart(2, "0")
        return y + "-" + m + "-" + day
    }

    function refreshEnergy() {
        let list = myMqtt.getEnergyHistory(30, energyScope, energyHomeIndex, energySceneIndex)
        let m = {}
        for (let i = 0; i < list.length; i++) {
            let row = list[i]
            m[row.date] = row.energy
        }
        let todayStr = fmtDate(new Date())
        if (energyScope === 0) m[todayStr] = Number(myMqtt.todayTotalEnergy)
        else if (energyScope === 1) m[todayStr] = Number(myMqtt.getHomeTodayEnergyByIndex(energyHomeIndex))
        else m[todayStr] = Number(myMqtt.getSceneTodayEnergy(energyHomeIndex, energySceneIndex))
        energyMap = m

        let today = new Date()
        let start = new Date(today.getFullYear(), today.getMonth(), today.getDate())
        start.setDate(start.getDate() - 29)
        energyStartDate = start

        let weekday = start.getDay()
        let offset = (weekday + 6) % 7
        let gridStart = new Date(start.getFullYear(), start.getMonth(), start.getDate())
        gridStart.setDate(gridStart.getDate() - offset)
        energyGridStart = gridStart

        let sum7 = 0
        let sum30 = 0
        let t = new Date()
        for (let i = 0; i < 30; i++) {
            let d = new Date(t.getFullYear(), t.getMonth(), t.getDate())
            d.setDate(d.getDate() - i)
            let ds = fmtDate(d)
            let e = energyMap && energyMap[ds] !== undefined ? Number(energyMap[ds]) : 0
            sum30 += e
            if (i < 7) sum7 += e
        }
        energySum7 = sum7
        energySum30 = sum30
    }

    function initEnergySelection() {
        energyHomeIndex = myMqtt.currentHomeIndex >= 0 ? myMqtt.currentHomeIndex : 0
        let sIdx = myMqtt.currentSceneIndex
        if (sIdx < 0) sIdx = 0
        energySceneIndex = sIdx
    }

    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        contentItem: Flickable {
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: contentCol.implicitHeight + 24

            Column {
                id: contentCol
                x: 24
                width: parent.width - 48
                spacing: 18

                Item { width: 1; height: 6 }

                Row {
                    width: parent.width
                    height: 56
                    spacing: 12

                    Column {
                        width: parent.width - 140
                        spacing: 6
                        Text { text: "我的"; font.pixelSize: 30; font.bold: true; color: root.textPrimary }
                        Text { text: "账户与系统设置"; font.pixelSize: 12; color: root.textSecondary }
                    }

                    Item { width: 1; height: 1 }
                }

                Rectangle {
                    width: parent.width
                    height: 220
                    radius: 26
                    border.width: 1
                    border.color: root.stroke
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#FFFFFF" }
                        GradientStop { position: 1.0; color: "#F8FAFF" }
                    }
                    layer.enabled: true
                    layer.effect: DropShadow { radius: 20; samples: 24; color: "#12000000"; verticalOffset: 4 }

                    Column {
                        anchors.centerIn: parent
                        spacing: 10

                        Item {
                            width: 96
                            height: 96

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "#E9D5FF"
                                Text { anchors.centerIn: parent; text: root.safeInitial(myMqtt.currentUserName); font.pixelSize: 28; font.bold: true; color: "#1E3A8A" }
                            }

                            Rectangle {
                                width: 28
                                height: 28
                                radius: 14
                                color: "#9CA3AF"
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.rightMargin: -2
                                anchors.bottomMargin: -2
                                Text { anchors.centerIn: parent; text: "+"; font.pixelSize: 18; font.bold: true; color: "white" }
                                MouseArea { anchors.fill: parent; onClicked: root.openInfo("更换头像：占位") }
                            }
                        }

                        Text {
                            text: myMqtt.currentUserName || "未登录"
                            font.pixelSize: 20
                            font.bold: true
                            color: "#1E3A8A"
                            horizontalAlignment: Text.AlignHCenter
                            width: parent.width
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "用户ID：" + (myMqtt.currentUserId || "-")
                            font.pixelSize: 12
                            color: "#94A3B8"
                            horizontalAlignment: Text.AlignHCenter
                            width: parent.width
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        width: 96
                        height: 38
                        radius: 16
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        color: "#FFFFFFCC"
                        layer.enabled: true
                        layer.effect: DropShadow { radius: 12; samples: 20; color: "#12000000"; verticalOffset: 3 }
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 8
                            Rectangle {
                                width: 10
                                height: 10
                                radius: 5
                                anchors.verticalCenter: parent.verticalCenter
                                color: myMqtt.isConnected ? "#22C55E" : "#EF4444"
                            }
                            Text {
                                text: myMqtt.isConnected ? "在线" : "离线"
                                font.pixelSize: 13
                                font.bold: true
                                color: myMqtt.isConnected ? "#16A34A" : "#DC2626"
                                height: parent.height
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }

                    MouseArea { anchors.fill: parent; onClicked: renameDialog.open() }
                }

                SectionTitle { text: "快捷设置" }

                Rectangle {
                    width: parent.width
                    height: 78
                    radius: 22
                    color: root.surfaceStrong
                    border.width: 1
                    border.color: root.stroke
                    layer.enabled: true
                    layer.effect: DropShadow { radius: 14; samples: 20; color: "#0E000000"; verticalOffset: 3 }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        spacing: 12

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - realtimeSwitch.width - 24
                            spacing: 4

                            Text {
                                text: "实时监听"
                                font.pixelSize: 16
                                font.bold: true
                                color: "#1E3A8A"
                            }
                            Text {
                                text: myMqtt.realtimeModeOn
                                      ? "已开启后持续监听唤醒词“小菜”，手动语音也统一走 RTASR"
                                      : "关闭后只在手动点击麦克风时收音"
                                font.pixelSize: 12
                                color: root.textSecondary
                                wrapMode: Text.WordWrap
                                width: parent.width
                            }
                        }

                        Switch {
                            id: realtimeSwitch
                            anchors.verticalCenter: parent.verticalCenter
                            checked: myMqtt.realtimeModeOn
                            onToggled: {
                                myMqtt.setRealtimeMode(checked)
                                if (checked) {
                                    voiceManager.startRealtimeMode()
                                } else {
                                    voiceManager.stopRealtimeMode()
                                }
                            }
                        }
                    }
                }

                SectionTitle { text: "数据" }
                Card {
                    contentSpacing: 0
                    SettingsRow {
                        title: "用电统计"
                        subtitle: "近 30 天用电趋势与汇总"
                        icon: "⚡"
                        onClicked: energyDialog.open()
                    }
                }

                SectionTitle { text: "家庭与场景" }
                Card {
                    contentSpacing: 0
                    SettingsRow {
                        title: "当前大场景"
                        subtitle: "切换后同步刷新天气与数据"
                        icon: "🏠"
                        valueText: myMqtt.homeNames[myMqtt.currentHomeIndex >= 0 ? myMqtt.currentHomeIndex : 0] || ""
                        onClicked: homeSelectDialog.open()
                    }
                    Divider { opacity: 0.7 }
                    SettingsRow {
                        title: "家庭管理"
                        subtitle: "大场景、房间与设备"
                        icon: "🧩"
                        onClicked: root.openInfo("请前往底部【场景管理】进行管理")
                    }
                }

                SectionTitle { text: "系统与帮助" }
                Card {
                    contentSpacing: 0
                    SettingsRow { title: "消息中心"; subtitle: "系统通知与告警"; icon: "🔔"; valueText: "0"; rightWidth: 110; onClicked: root.openInfo("消息中心：占位") }
                    Divider { opacity: 0.7 }
                    SettingsRow { title: "安全"; subtitle: "登录与设备安全"; icon: "🛡"; valueText: "良好"; rightWidth: 110; onClicked: root.openInfo("安全：占位") }
                    Divider { opacity: 0.7 }
                    SettingsRow { title: "用户协议"; subtitle: "服务条款与隐私说明"; icon: "📄"; valueText: "查看"; rightWidth: 110; onClicked: root.openInfo("用户协议：占位") }
                    Divider { opacity: 0.7 }
                    SettingsRow {
                        title: "关于应用"
                        subtitle: "版本信息与更新"
                        icon: "ℹ"
                        valueText: (Qt.application.version && Qt.application.version.length > 0) ? Qt.application.version : "0.1"
                        rightWidth: 110
                        onClicked: root.openInfo("SmartHome  " + ((Qt.application.version && Qt.application.version.length > 0) ? Qt.application.version : "0.1"))
                    }
                }

                SectionTitle { text: "账号" }
                Card {
                    contentSpacing: 0
                    SettingsRow {
                        title: "退出登录"
                        subtitle: "返回登录页"
                        icon: "↩"
                        titleColor: "#1D4ED8"
                        rightWidth: 110
                        rowHover: "#EFF6FF"
                        rowPressed: "#DBEAFE"
                        onClicked: logoutConfirm.open()
                    }
                    Divider { opacity: 0.7 }
                    SettingsRow {
                        title: "注销账户"
                        subtitle: "7 天内可撤销，逾期永久清理"
                        icon: "⚠"
                        titleColor: root.danger
                        valueColor: root.danger
                        rightWidth: 110
                        rowHover: "#FEF2F2"
                        rowPressed: "#FEE2E2"
                        onClicked: deleteAccountConfirm.open()
                    }
                    Divider { opacity: 0.7 }
                    SettingsRow {
                        title: "退出应用"
                        subtitle: "关闭程序"
                        icon: "⏻"
                        titleColor: root.danger
                        valueColor: root.danger
                        rightWidth: 110
                        rowHover: "#FFF7ED"
                        rowPressed: "#FFEDD5"
                        onClicked: quitConfirm.open()
                    }
                }

                Item { width: 1; height: 24 }
            }
        }
    }

    NiceDialog {
        id: logoutConfirm
        title: "确认退出登录"
        standardButtons: Dialog.Cancel | Dialog.Ok
        padding: 24
        onAccepted: myMqtt.logout()
        contentItem: Text {
            text: "退出后将返回登录页，是否继续？"
            width: logoutConfirm.availableWidth
            wrapMode: Text.WordWrap
            color: "#334155"
            font.pixelSize: 14
        }
    }

    Dialog {
        id: deleteAccountConfirm
        modal: true
        anchors.centerIn: parent
        width: 400
        padding: 0
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        onOpened: deleteConfirmField.text = ""

        background: Rectangle {
            radius: 24
            color: "#FFFFFF"
            border.width: 1
            border.color: "#FECACA"
            layer.enabled: true
            layer.effect: DropShadow { radius: 24; samples: 28; color: "#1A000000"; verticalOffset: 6 }
        }

        contentItem: Column {
            spacing: 18
            padding: 24

            Text {
                text: "确认注销账户"
                font.pixelSize: 22
                font.bold: true
                color: "#991B1B"
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                color: "#475569"
                font.pixelSize: 14
                lineHeight: 1.5
                text: "提交注销后，你将先退出当前账号。7 天内重新登录，可自动撤销本次注销申请；超过 7 天后，名下的家庭场景、房间场景、设备与用电统计会从本地数据库中永久清理。"
            }

            Rectangle {
                width: parent.width
                radius: 16
                color: "#FEF2F2"
                border.width: 1
                border.color: "#FECACA"

                Text {
                        id: deleteHint
                    width: parent.width - 24
                    anchors.centerIn: parent
                    wrapMode: Text.WordWrap
                    color: "#B91C1C"
                    font.pixelSize: 13
                    text: "为防止误操作，请在下方输入“注销”后再继续。"
                }
                implicitHeight: deleteHint.implicitHeight + 20
            }

            TextField {
                id: deleteConfirmField
                width: parent.width
                height: 46
                placeholderText: "请输入：注销"
                selectByMouse: true
                background: Rectangle {
                    radius: 14
                    color: "#FFFDFC"
                    border.width: 1
                    border.color: deleteConfirmField.activeFocus ? "#F87171" : "#FED7D7"
                }
            }

            Row {
                width: parent.width
                spacing: 12

                Button {
                    width: (parent.width - 12) / 2
                    height: 46
                    text: "再想想"
                    onClicked: deleteAccountConfirm.close()
                    contentItem: Text { text: parent.text; color: "#475569"; font.pixelSize: 14; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle {
                        radius: 14
                        color: "#F8FAFC"
                        border.width: 1
                        border.color: "#E2E8F0"
                    }
                }

                Button {
                    width: (parent.width - 12) / 2
                    height: 46
                    text: "确认注销"
                    enabled: deleteConfirmField.text.trim() === "注销"
                    onClicked: {
                        const ok = myMqtt.deleteCurrentAccount()
                        if (!ok)
                            root.openInfo("注销失败，请稍后重试")
                        deleteAccountConfirm.close()
                    }
                    contentItem: Text { text: parent.text; color: "white"; font.pixelSize: 14; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle {
                        radius: 14
                        color: parent.enabled ? "#DC2626" : "#FCA5A5"
                    }
                }
            }
        }
    }

    NiceDialog {
        id: quitConfirm
        title: "确认退出"
        standardButtons: Dialog.Cancel | Dialog.Ok
        padding: 24
        contentItem: Text {
            text: "确定要退出应用吗？"
            width: quitConfirm.availableWidth
            wrapMode: Text.WordWrap
            color: root.textSecondary
            font.pixelSize: 13
        }
        onAccepted: Qt.quit()
    }

    NiceDialog {
        id: renameDialog
        maxDialogWidth: 460
        title: "修改昵称"

        header: Item {
            width: renameDialog.width
            height: 64
            Text {
                text: renameDialog.title
                font.pixelSize: 18
                font.bold: true
                color: "#0F172A"
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        footer: Item {
            width: renameDialog.width
            height: 74
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                SecondaryButton {
                    text: "取消"
                    width: 120
                    onClicked: renameDialog.close()
                }
                PrimaryButton {
                    text: "确定"
                    width: 120
                    enabled: (renameField.text || "").trim().length > 0
                    onClicked: {
                        let n = (renameField.text || "").trim()
                        if (n.length > 0) myMqtt.updateCurrentUserName(n)
                        renameDialog.close()
                    }
                }
            }
        }

        onOpened: {
            renameField.text = myMqtt.currentUserName
            renameField.forceActiveFocus()
            renameField.selectAll()
        }

        contentItem: Item {
            implicitHeight: renameBody.implicitHeight
            Column {
                id: renameBody
                width: renameDialog.availableWidth
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.right: parent.right
                anchors.rightMargin: 22
                spacing: 12

                Text {
                    text: "请输入新的昵称"
                    font.pixelSize: 13
                    color: root.textSecondary
                }

                TextField {
                    id: renameField
                    width: parent.width
                    height: 46
                    placeholderText: "昵称"
                    selectByMouse: true
                    background: Rectangle {
                        radius: 14
                        color: "#FFFFFF"
                        border.width: 1
                        border.color: renameField.activeFocus ? "#60A5FA" : root.stroke
                    }
                }

                Text {
                    text: "用于在家庭与设备中展示称呼"
                    font.pixelSize: 12
                    color: "#94A3B8"
                }
            }
        }
    }

    NiceDialog {
        id: infoDialog
        maxDialogWidth: 440
        title: "提示"

        header: Item {
            width: infoDialog.width
            height: 64
            Text {
                text: infoDialog.title
                font.pixelSize: 18
                font.bold: true
                color: "#0F172A"
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        footer: Item {
            width: infoDialog.width
            height: 74
            PrimaryButton {
                text: "确定"
                width: 120
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                onClicked: infoDialog.close()
            }
        }

        contentItem: Item {
            implicitHeight: infoContent.implicitHeight
            Column {
                id: infoContent
                width: infoDialog.availableWidth
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.right: parent.right
                anchors.rightMargin: 22
                spacing: 10
                Text {
                    id: infoText
                    text: ""
                    width: parent.width
                    wrapMode: Text.WordWrap
                    color: "#475569"
                    font.pixelSize: 14
                    lineHeight: 1.35
                }
            }
        }
    }

    NiceDialog {
        id: homeSelectDialog
        maxDialogWidth: 440
        maxDialogHeight: 520
        title: "选择大场景"

        header: Item {
            width: homeSelectDialog.width
            height: 64
            Text {
                text: homeSelectDialog.title
                font.pixelSize: 18
                font.bold: true
                color: "#0F172A"
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        footer: Item {
            width: homeSelectDialog.width
            height: 74
            SecondaryButton {
                text: "取消"
                width: 120
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                onClicked: homeSelectDialog.close()
            }
        }

        contentItem: Item {
            implicitHeight: Math.min(homeList.implicitHeight, 320)

            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                radius: 16
                color: "#F8FAFC"
                border.width: 1
                border.color: root.stroke

                ListView {
                    id: homeList
                    anchors.fill: parent
                    anchors.margins: 10
                    clip: true
                    spacing: 8
                    model: myMqtt.homeNames
                    implicitHeight: contentHeight

                    delegate: Rectangle {
                        width: parent.width
                        height: 48
                        radius: 14
                        color: myMqtt.currentHomeIndex === index ? "#E0F2FE" : "#FFFFFF"
                        border.width: 1
                        border.color: myMqtt.currentHomeIndex === index ? "#38BDF8" : "#E2E8F0"

                        Text {
                            text: modelData
                            font.pixelSize: 14
                            font.bold: myMqtt.currentHomeIndex === index
                            color: myMqtt.currentHomeIndex === index ? "#1E3A8A" : "#334155"
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            elide: Text.ElideRight
                            width: parent.width - 40
                        }

                        Text {
                            text: "✓"
                            visible: myMqtt.currentHomeIndex === index
                            font.pixelSize: 16
                            color: "#0284C7"
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                myMqtt.currentHomeIndex = index
                                homeSelectDialog.close()
                            }
                        }
                    }

                    footer: Item {
                        width: 1
                        height: 6
                    }
                }

                Text {
                    visible: myMqtt.homeNames.length === 0
                    text: "暂无大场景"
                    color: "#94A3B8"
                    font.pixelSize: 14
                    anchors.centerIn: parent
                }
            }
        }
    }

    NiceDialog {
        id: energyDialog
        maxDialogWidth: 460
        maxDialogHeight: 620
        padding: 0

        header: Item {
            width: energyDialog.width
            height: 64
            Text {
                text: "用电统计"
                font.pixelSize: 18
                font.bold: true
                color: "#1E3A8A"
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 22
            }
        }

        footer: Item {
            width: energyDialog.width
            height: 72
            PrimaryButton {
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                width: 120
                text: "确定"
                onClicked: energyDialog.accept()
            }
        }

        onOpened: {
            initEnergySelection()
            refreshEnergy()
        }

        contentItem: ScrollView {
            clip: true
            padding: 0
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            implicitHeight: Math.min(energyContent.implicitHeight, 500)

            contentItem: Flickable {
                contentWidth: width
                contentHeight: energyContent.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: energyContent
                    x: 22
                    width: parent.width - 44
                    spacing: 16

            Row {
                width: parent.width
                spacing: 10
                Text { text: "范围"; font.pixelSize: 12; color: root.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: scopeCombo
                    width: 160
                    model: ["全部", "大场景", "房间"]
                    currentIndex: root.energyScope
                    onActivated: {
                        root.energyScope = currentIndex
                        root.refreshEnergy()
                    }
                    contentItem: Text {
                        text: scopeCombo.displayText
                        font.pixelSize: 13
                        color: "#1E3A8A"
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 12
                        rightPadding: 30
                    }
                    indicator: Text {
                        text: "▾"
                        font.pixelSize: 14
                        color: "#64748B"
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    background: Rectangle {
                        radius: 14
                        color: "white"
                        border.width: 1
                        border.color: "#D1E3F8"
                    }
                    delegate: ItemDelegate {
                        width: scopeCombo.width
                        contentItem: Text { text: modelData; font.pixelSize: 13; color: "#1E3A8A" }
                        background: Rectangle { color: hovered ? "#EEF6FF" : "white"; radius: 10 }
                    }
                    popup: Popup {
                        y: scopeCombo.height + 6
                        width: scopeCombo.width
                        padding: 6
                        background: Rectangle { radius: 14; color: "white"; border.width: 1; border.color: "#D1E3F8" }
                        contentItem: ListView {
                            clip: true
                            implicitHeight: contentHeight
                            model: scopeCombo.popup.visible ? scopeCombo.delegateModel : null
                        }
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 10
                visible: root.energyScope !== 0
                Text { text: "大场景"; font.pixelSize: 12; color: root.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: energyHomeCombo
                    width: 240
                    model: myMqtt.homeNames
                    currentIndex: root.energyHomeIndex
                    onActivated: {
                        root.energyHomeIndex = currentIndex
                        if (root.energySceneIndex >= myMqtt.sceneNamesForHome(root.energyHomeIndex).length) root.energySceneIndex = 0
                        root.refreshEnergy()
                    }
                    contentItem: Text {
                        text: energyHomeCombo.displayText
                        font.pixelSize: 13
                        color: "#1E3A8A"
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 12
                        rightPadding: 30
                    }
                    indicator: Text {
                        text: "▾"
                        font.pixelSize: 14
                        color: "#64748B"
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    background: Rectangle {
                        radius: 14
                        color: "white"
                        border.width: 1
                        border.color: "#D1E3F8"
                    }
                    delegate: ItemDelegate {
                        width: energyHomeCombo.width
                        contentItem: Text { text: modelData; font.pixelSize: 13; color: "#1E3A8A" }
                        background: Rectangle { color: hovered ? "#EEF6FF" : "white"; radius: 10 }
                    }
                    popup: Popup {
                        y: energyHomeCombo.height + 6
                        width: energyHomeCombo.width
                        padding: 6
                        background: Rectangle { radius: 14; color: "white"; border.width: 1; border.color: "#D1E3F8" }
                        contentItem: ListView {
                            clip: true
                            implicitHeight: Math.min(contentHeight, 240)
                            model: energyHomeCombo.popup.visible ? energyHomeCombo.delegateModel : null
                        }
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 10
                visible: root.energyScope === 2
                Text { text: "房间"; font.pixelSize: 12; color: root.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: energySceneCombo
                    width: 240
                    model: myMqtt.sceneNamesForHome(root.energyHomeIndex)
                    currentIndex: root.energySceneIndex
                    onActivated: {
                        root.energySceneIndex = currentIndex
                        root.refreshEnergy()
                    }
                    contentItem: Text {
                        text: energySceneCombo.displayText
                        font.pixelSize: 13
                        color: "#1E3A8A"
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 12
                        rightPadding: 30
                    }
                    indicator: Text {
                        text: "▾"
                        font.pixelSize: 14
                        color: "#64748B"
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    background: Rectangle {
                        radius: 14
                        color: "white"
                        border.width: 1
                        border.color: "#D1E3F8"
                    }
                    delegate: ItemDelegate {
                        width: energySceneCombo.width
                        contentItem: Text { text: modelData; font.pixelSize: 13; color: "#1E3A8A" }
                        background: Rectangle { color: hovered ? "#EEF6FF" : "white"; radius: 10 }
                    }
                    popup: Popup {
                        y: energySceneCombo.height + 6
                        width: energySceneCombo.width
                        padding: 6
                        background: Rectangle { radius: 14; color: "white"; border.width: 1; border.color: "#D1E3F8" }
                        contentItem: ListView {
                            clip: true
                            implicitHeight: Math.min(contentHeight, 240)
                            model: energySceneCombo.popup.visible ? energySceneCombo.delegateModel : null
                        }
                    }
                }
            }

            Text {
                text: "近7天合计 " + Number(root.energySum7).toFixed(2) + " 度    ·    近30天合计 " + Number(root.energySum30).toFixed(2) + " 度"
                font.pixelSize: 12
                color: root.textSecondary
                width: parent.width
                wrapMode: Text.WordWrap
            }

            Rectangle {
                width: parent.width
                height: 364
                radius: 18
                color: "#F8FAFC"
                border.width: 1
                border.color: root.stroke

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    Row {
                        width: parent.width
                        spacing: 0
                        Repeater {
                            model: ["一", "二", "三", "四", "五", "六", "日"]
                            delegate: Text {
                                width: parent.width / 7
                                text: modelData
                                font.pixelSize: 11
                                color: "#94A3B8"
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }

                    Grid {
                        id: energyGrid
                        width: parent.width
                        columns: 7
                        rowSpacing: 6
                        columnSpacing: 6

                        Repeater {
                            model: 42
                            delegate: Rectangle {
                                width: (energyGrid.width - energyGrid.columnSpacing * 6) / 7
                                height: 44
                                radius: 12

                                property var d: {
                                    let base = root.energyGridStart ? root.energyGridStart : new Date()
                                    let dd = new Date(base.getFullYear(), base.getMonth(), base.getDate())
                                    dd.setDate(dd.getDate() + index)
                                    return dd
                                }
                                property string ds: root.fmtDate(d)
                                property bool inRange: {
                                    if (!root.energyStartDate) return false
                                    let start = root.energyStartDate
                                    let end = new Date()
                                    let cur = new Date(d.getFullYear(), d.getMonth(), d.getDate())
                                    return cur >= start && cur <= end
                                }
                                property bool isToday: ds === root.fmtDate(new Date())
                                property real e: root.energyMap && root.energyMap[ds] !== undefined ? root.energyMap[ds] : 0

                                color: isToday ? "#E0F2FE" : (inRange ? "#F8FAFC" : "transparent")
                                border.width: isToday ? 1 : 0
                                border.color: "#38BDF8"

                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 6

                                    Text {
                                        text: inRange ? String(d.getDate()) : ""
                                        font.pixelSize: 12
                                        font.bold: isToday
                                        color: inRange ? "#1E3A8A" : "transparent"
                                        anchors.top: parent.top
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }
                                    Text {
                                        text: (inRange && Number(e) > 0) ? Number(e).toFixed(2) : ""
                                        font.pixelSize: 10
                                        color: "#64748B"
                                        anchors.bottom: parent.bottom
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }
                                }
                            }
                        }
                    }
                }
            }
                    Item { width: 1; height: 6 }
                }
            }
        }
    }
}
