import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

Item {
    id: root
    anchors.fill: parent

    Component.onCompleted: {
        myMqtt.currentSceneIndex = -1
    }

    // --- 逻辑配置 ---
    property var editDeviceIndex: -1
    property var deviceTypes: ["AC", "Light", "Curtain", "Plug", "SensorTempHumi", "TV", "Lock"]
    property var deviceTypeNames: ["空调", "灯", "窗帘", "插座", "传感器", "电视", "门锁"]

    // 假设当前用户ID，实际可从 C++ 获取
    property string currentUserId: "XiaoCai"

    // 背景：更具高级感的浅色渐变
    // Rectangle {
    //     anchors.fill: parent
    //     gradient: Gradient {
    //         GradientStop { position: 0.0; color: "#F8FBFF" }
    //         GradientStop { position: 1.0; color: "#EDF2F7" }
    //     }
    // }

    // --- 核心算法：设备 ID 生成与查重 ---
    function generateSmartDeviceId(sceneName, typeName) {
        let finalId = ""
        let isDuplicate = true
        let attempts = 0

        while(isDuplicate && attempts < 50) {
            let randomNum = Math.floor(1000 + Math.random() * 9000) // 4位随机数
            // 命名法：用户ID + 场景名 + 类型名 + 随机数
            finalId = currentUserId + "_" + sceneName + "_" + typeName + "_" + randomNum

            // 查重逻辑
            isDuplicate = false
            for(let i = 0; i < myMqtt.deviceCount; i++) {
                if(myMqtt.getDeviceId(i) === finalId) { // 需 C++ 支持获取 ID
                    isDuplicate = true
                    break
                }
            }
            attempts++
        }
        return finalId
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.bottomMargin: 10
        spacing: 0

        // 1. 顶部标题栏 (UI 升级版)
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 110

            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 25; anchors.rightMargin: 25

                ColumnLayout {
                    spacing: 4
                    Text { text: "设备管理"; font.pixelSize: 28; font.bold: true; color: "#1A1A1A" }
                    Text { text: "管理您的智能终端设备"; font.pixelSize: 12; color: "#A0AEC0" }
                }

                Item { Layout.fillWidth: true }

                // 悬浮感添加按钮
                Rectangle {
                    width: 50; height: 50; radius: 18; color: "#3182CE"
                    layer.enabled: true
                    layer.effect: DropShadow { radius: 12; color: "#403182CE" }
                    Text { text: "+"; font.pixelSize: 26; color: "white"; anchors.centerIn: parent }
                    MouseArea { anchors.fill: parent; onClicked: addDevicePopup.open() }
                }
            }
        }

        // 2. 场景选择栏
        Item {
            id: sceneEditArea
            anchors.top: headerArea.bottom
            anchors.topMargin: 15
            width: parent.width; height: 45

            ListView {
                id: sceneTabEdit
                anchors.fill: parent; orientation: ListView.Horizontal; spacing: 30
                currentIndex: 0
                leftMargin: 20
                model: ["全部"].concat(myMqtt.sceneNames)
                delegate: Text {
                    text: modelData
                    font.pixelSize: sceneTabEdit.currentIndex === index ? 18 : 16
                    font.bold: sceneTabEdit.currentIndex === index
                    color: sceneTabEdit.currentIndex === index ? "#1A202C" : "#A0AEC0"
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            sceneTabEdit.currentIndex = index
                            if (index === 0) {
                                myMqtt.currentSceneIndex = -1
                            } else {
                                myMqtt.currentSceneIndex = index - 1
                            }
                        }
                    }
                }
            }
        }

        // 3. 设备列表
        Flickable {
            anchors.top: sceneEditArea.bottom
            anchors.topMargin: 20
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            width: parent.width
            contentWidth: root.width
            contentHeight: deviceGrid.height
            clip: true
            interactive: true

            Grid {
                id: deviceGrid
                columns: 2; spacing: 16
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.width - 40

                Repeater {
                    model: myMqtt.deviceCount
                    delegate: Rectangle {
                        width: (root.width - 60) / 2
                        height: 170; radius: 24; color: "white"

                        layer.enabled: true
                        layer.effect: DropShadow { radius: 15; color: "#0D000000"; samples: 20 }

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 18; spacing: 12

                            // 莫兰迪色系图标区
                            Rectangle {
                                width: 40; height: 40; radius: 12
                                color: getTypeColor(myMqtt.getDeviceType(index))
                                Text { text: getTypeIcon(myMqtt.getDeviceType(index)); font.pixelSize: 20; anchors.centerIn: parent }
                            }

                            Column {
                                Layout.fillWidth: true; spacing: 4
                                Text {
                                    text: myMqtt.getDeviceAlias(index)
                                    font.pixelSize: 16; font.bold: true; color: "#2D3748"
                                    elide: Text.ElideRight; width: parent.width
                                }
                                Text { text: "📍 " + myMqtt.getDeviceLocation(index); font.pixelSize: 11; color: "#A0AEC0" }
                            }

                            // 底部操作 (文字按钮更高级)
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "编辑"; color: "#3182CE"; font.pixelSize: 12; font.bold: true
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            editDeviceIndex = index
                                            editNameIn.text = myMqtt.getDeviceAlias(index)
                                            editDevicePopup.open()
                                        }
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "移除"; color: "#E53E3E"; font.pixelSize: 12; font.bold: true
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: { deleteConfirmDialog.indexToDelete = index; deleteConfirmDialog.open() }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- 弹窗美化 (图二 UI 升级版) ---
    // Popup {
    //         id: addDevicePopup
    //         x: (parent.width - width) / 2; y: (parent.height - height) / 2
    //         width: 340; height: 560; modal: true
    //         focus: true

    //         // 1. 弹窗背景：全圆角白卡片
    //         background: Rectangle {
    //             radius: 32
    //             color: "white"
    //             layer.enabled: true
    //             layer.effect: DropShadow { radius: 25; color: "#15000000"; samples: 20 }
    //         }

    //         ColumnLayout {
    //             anchors.fill: parent
    //             anchors.margins: 30
    //             spacing: 24

    //             Text {
    //                 text: "部署新终端"
    //                 font.pixelSize: 22; font.bold: true; color: "#1A202C"
    //                 Layout.alignment: Qt.AlignHCenter
    //                 Layout.bottomMargin: 5
    //             }

    //             // --- 2. 部署位置 (标题 + 格子) ---
    //             ColumnLayout {
    //                 Layout.fillWidth: true; spacing: 8
    //                 Text { text: "存放区域"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 4 }
    //                 ComboBox {
    //                     id: sceneCombo
    //                     Layout.fillWidth: true; height: 52
    //                     // 显示中文名列表供用户选择
    //                     model: myMqtt.sceneNames.length > 0 ? myMqtt.sceneNames : ["客厅", "卧室", "厨房"]
    //                     contentItem: Text {
    //                         leftPadding: 18; text: sceneCombo.displayText
    //                         font.pixelSize: 15; color: "#2D3748"; verticalAlignment: Text.AlignVCenter
    //                     }
    //                     background: Rectangle { radius: 16; color: "#F8F9FB" }
    //                 }
    //             }

    //             // --- 3. 设备类型 (标题 + 格子) ---
    //             ColumnLayout {
    //                 Layout.fillWidth: true; spacing: 8
    //                 Text { text: "设备种类"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 4 }
    //                 ComboBox {
    //                     id: typeCombo
    //                     Layout.fillWidth: true; height: 52
    //                     model: deviceTypeNames // 空调, 灯...
    //                     contentItem: Text {
    //                         leftPadding: 18; text: typeCombo.displayText
    //                         font.pixelSize: 15; color: "#2D3748"; verticalAlignment: Text.AlignVCenter
    //                     }
    //                     background: Rectangle { radius: 16; color: "#F8F9FB" }
    //                 }
    //             }

    //             // --- 4. 设备别名 (标题 + 格子) ---
    //             ColumnLayout {
    //                 Layout.fillWidth: true; spacing: 8
    //                 Text { text: "显示名称"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 4 }
    //                 TextField {
    //                     id: nameIn
    //                     Layout.fillWidth: true; height: 52
    //                     placeholderText: "例如：卧室主灯"
    //                     leftPadding: 18; font.pixelSize: 15; color: "#2D3748"
    //                     background: Rectangle { radius: 16; color: "#F8F9FB" }
    //                 }
    //             }

    //             Item { Layout.fillHeight: true }

    //             // --- 5. 核心保存按钮 ---
    //             Button {
    //                 id: saveBtn
    //                 Layout.fillWidth: true; Layout.preferredHeight: 56
    //                 text: "确认"

    //                 contentItem: Text {
    //                     text: parent.text; color: "white"; font.pixelSize: 16; font.bold: true
    //                     horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
    //                 }

    //                 background: Rectangle {
    //                     radius: 28
    //                     gradient: Gradient {
    //                         GradientStop { position: 0.0; color: "#4299E1" }
    //                         GradientStop { position: 1.0; color: "#3182CE" }
    //                     }
    //                 }

    //                 onClicked: {
    //                     if (nameIn.text.trim() === "") return

    //                     let sid = myMqtt.getSceneIdByIndex(sceneCombo.currentIndex)
    //                     let typeLower = root.deviceTypes[typeCombo.currentIndex].toLowerCase()
    //                     let rand = Math.floor(1000 + Math.random() * 9000)
    //                     let finalMqttId = sid + "_" + typeLower + rand

    //                     let locationAlias = myMqtt.getSceneAliasByIndex(sceneCombo.currentIndex)
    //                     myMqtt.addDevice(nameIn.text.trim(), root.deviceTypes[typeCombo.currentIndex], locationAlias, finalMqttId)

    //                     addDevicePopup.close()
    //                     nameIn.text = ""
    //                 }
    //             }
    //         }
    //     }
    // --- 弹窗：添加新终端 ---
    // --- 弹窗：添加新终端 (修复右侧缺失 + 逻辑联动版) ---
        Popup {
            id: addDevicePopup
            x: (parent.width - width) / 2; y: (parent.height - height) / 2
            width: 340; height: 560; modal: true
            focus: true

            background: Rectangle {
                radius: 32; color: "white"
                layer.enabled: true
                layer.effect: DropShadow { radius: 25; color: "#15000000"; samples: 20 }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 30
                spacing: 24

                Text {
                    text: "部署新终端"
                    font.pixelSize: 22; font.bold: true; color: "#1A202C"
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: 5
                }

                // 1. 区域选择 (带逻辑校验)
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 10
                    Text { text: "存放区域"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }
                    ComboBox {
                        id: sceneCombo
                        Layout.fillWidth: true; height: 52
                        model: myMqtt.sceneNames.length > 0 ? myMqtt.sceneNames : ["请先创建场景"]
                        enabled: myMqtt.sceneNames.length > 0

                        contentItem: Text {
                            leftPadding: 18; text: sceneCombo.displayText
                            font.pixelSize: 15; color: sceneCombo.enabled ? "#2D3748" : "#A0AEC0"
                            verticalAlignment: Text.AlignVCenter
                        }
                        // 关键修复：anchors.fill 确保背景铺满右侧
                        background: Rectangle {
                            radius: 16; color: "#F8F9FB"
                            anchors.fill: parent
                        }
                    }
                }

                // 2. 设备种类
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 10
                    Text { text: "设备种类"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }
                    ComboBox {
                        id: typeCombo
                        Layout.fillWidth: true; height: 52
                        model: deviceTypeNames
                        enabled: myMqtt.sceneNames.length > 0
                        contentItem: Text {
                            leftPadding: 18; text: typeCombo.displayText
                            font.pixelSize: 15; color: typeCombo.enabled ? "#2D3748" : "#A0AEC0"
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle { radius: 16; color: "#F8F9FB"; anchors.fill: parent }
                    }
                }

                // 3. 设备名称 (TextField)
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 10
                    Text { text: "显示名称"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0"; Layout.leftMargin: 5 }
                    TextField {
                        id: nameIn
                        Layout.fillWidth: true; height: 52
                        placeholderText: myMqtt.sceneNames.length > 0 ? "例如：卧室主灯" : "请先准备好场景"
                        enabled: myMqtt.sceneNames.length > 0
                        leftPadding: 18; font.pixelSize: 15; color: "#2D3748"
                        background: Rectangle { radius: 16; color: "#F8F9FB"; anchors.fill: parent }
                    }
                }

                Item { Layout.fillHeight: true }

                // 4. 提交按钮 (状态联动)
                Button {
                    id: saveBtn
                    Layout.fillWidth: true; Layout.preferredHeight: 56
                    text: myMqtt.sceneNames.length > 0 ? "完成同步" : "无法创建 (无场景)"

                    // 只有[有场景]且[输入了名字]才可用
                    enabled: myMqtt.sceneNames.length > 0 && nameIn.text.trim().length > 0

                    contentItem: Text {
                        text: saveBtn.text
                        color: "white"; font.pixelSize: 16; font.bold: true
                        opacity: saveBtn.enabled ? 1.0 : 0.6
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }

                    background: Rectangle {
                        radius: 28
                        // 这里直接引用你定义的渐变 ID
                        // gradient: saveBtn.enabled ? blueGradient : grayGradient
                        gradient: Gradient {
                                                GradientStop {
                                                    position: 0.0
                                                    color: saveBtn.canSave ? "#4299E1" : "#CBD5E0"
                                                }
                                                GradientStop {
                                                    position: 1.0
                                                    color: saveBtn.canSave ? "#3182CE" : "#A0AEC0"
                                                }
                                            }

                                            // 只有激活时才显示阴影，更具动感
                                            layer.enabled: true
                                            layer.effect: DropShadow { radius: 10; color: "#403182CE"; verticalOffset: 4 }
                    }

                    onClicked: {
                        let sid = myMqtt.getCurrentSceneId()
                        let typeRaw = root.deviceTypes[typeCombo.currentIndex]
                        let typeLower = typeRaw.toLowerCase()
                        let rand = Math.floor(1000 + Math.random() * 9000)
                        let finalId = sid + "_" + typeLower + rand

                        myMqtt.addDevice(nameIn.text.trim(), typeRaw, sceneCombo.currentText, finalId)

                        addDevicePopup.close()
                        nameIn.text = ""
                    }
                }
            }
        }

        // 渐变定义放在 Popup 外部或内部均可，确保 ID 唯一
        // Gradient { id: blueGradient; GradientStop { position: 0.0; color: "#4299E1" }; GradientStop { position: 1.0; color: "#3182CE" } }
        // Gradient { id: grayGradient; GradientStop { position: 0.0; color: "#CBD5E0" }; GradientStop { position: 1.0; color: "#A0AEC0" } }

    // --- 删除确认 ---
    Popup {
        id: deleteConfirmDialog
        property int indexToDelete: -1
        x: (parent.width - width) / 2; y: (parent.height - height) / 2
        width: 280; height: 180; modal: true
        background: Rectangle { radius: 25; color: "white" }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 25; spacing: 20
            Text { text: "确定要移除此设备？"; font.bold: true; Layout.alignment: Qt.AlignHCenter }
            RowLayout {
                spacing: 15
                Button { Layout.fillWidth: true; text: "取消"; onClicked: deleteConfirmDialog.close() }
                Button {
                    Layout.fillWidth: true; text: "删除"; palette.buttonText: "white"
                    background: Rectangle { radius: 10; color: "#E53E3E" }
                    onClicked: { myMqtt.deleteDevice(deleteConfirmDialog.indexToDelete); deleteConfirmDialog.close() }
                }
            }
        }
    }

    // --- 样式辅助函数 ---
    function getTypeColor(t) {
        let colors = {"AC":"#ED8936","Light":"#ECC94B","Curtain":"#9F7AEA","Plug":"#48BB78","SensorTempHumi":"#4299E1","TV":"#2D3748","Lock":"#718096"}
        return colors[t] || "#A0AEC0"
    }
    function getTypeIcon(t) {
        let icons = {"AC":"❄","Light":"💡","Curtain":"🪟","Plug":"🔌","SensorTempHumi":"🌡","TV":"📺","Lock":"🔒"}
        return icons[t] || "📱"
    }
}
