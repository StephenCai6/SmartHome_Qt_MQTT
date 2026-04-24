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

    // --- Header Area ---
    Item {
        id: editHeaderArea
        width: parent.width
        height: 110
        visible: currentPage === 1

        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 25; anchors.rightMargin: 25

            ColumnLayout {
                spacing: 4
                Text { text: "设备管理"; font.pixelSize: 28; font.bold: true; color: "#1A1A1A" }
                Text { text: "管理您的智能终端设备"; font.pixelSize: 12; color: "#A0AEC0" }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredWidth: 50; Layout.preferredHeight: 50
                radius: 18; color: "#3182CE"
                layer.enabled: true
                layer.effect: DropShadow { radius: 12; color: "#403182CE" }
                Text { text: "+"; font.pixelSize: 26; color: "white"; anchors.centerIn: parent }
                MouseArea { anchors.fill: parent; onClicked: addDevicePopup.open() }
            }
        }
    }

    // --- Scene Selector ---
    Item {
        id: sceneEditArea
        width: parent.width; height: 45
        anchors.top: editHeaderArea.bottom; anchors.topMargin: 15
        visible: currentPage === 1

        ListView {
            id: sceneTabEdit
            anchors.fill: parent; orientation: ListView.Horizontal; spacing: 30
            currentIndex: 0
            leftMargin: 25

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

    // --- Device List ---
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
        visible: currentPage === 1

        Grid {
            id: deviceGrid
            columns: 2; spacing: 15
            width: parent.width

            Repeater {
                model: myMqtt.deviceCount
                delegate: Rectangle {
                    width: (deviceGrid.width - deviceGrid.spacing) / 2
                    height: 280
                    radius: 28
                    color: "white"

                    layer.enabled: true
                    layer.effect: DropShadow { radius: 15; samples: 20; color: "#08000000"; verticalOffset: 4 }

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 18; spacing: 12

                        Rectangle {
                            width: 40; height: 40; radius: 12
                            color: getTypeColor(myMqtt.getDeviceType(index))
                            Text { text: getTypeIcon(myMqtt.getDeviceType(index)); font.pixelSize: 20; anchors.centerIn: parent }
                        }

                        Column {
                            spacing: 4
                            Text {
                                text: myMqtt.getDeviceAlias(index)
                                font.pixelSize: 16; font.bold: true; color: "#2D3748"
                                elide: Text.ElideRight
                            }
                            Text { text: "📍 " + myMqtt.getDeviceLocation(index); font.pixelSize: 11; color: "#A0AEC0" }
                        }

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

    // --- Popups (at root level) ---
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
            anchors.fill: parent; anchors.margins: 30; spacing: 24

            Text {
                text: "部署新终端"
                font.pixelSize: 22; font.bold: true; color: "#1A202C"
                Layout.alignment: Qt.AlignHCenter
            }

            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                Text { text: "存放区域"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0" }
                ComboBox {
                    id: sceneCombo
                    Layout.fillWidth: true; height: 52
                    model: myMqtt.sceneNames.length > 0 ? myMqtt.sceneNames : ["客厅", "卧室", "厨房"]
                    contentItem: Text { leftPadding: 18; text: sceneCombo.displayText; font.pixelSize: 15; color: "#2D3748"; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F8F9FB" }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                Text { text: "设备类型"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0" }
                ComboBox {
                    id: typeCombo
                    Layout.fillWidth: true; height: 52
                    model: deviceTypeNames
                    contentItem: Text { leftPadding: 18; text: typeCombo.displayText; font.pixelSize: 15; color: "#2D3748"; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F8F9FB" }
                    onCurrentIndexChanged: { typePreview.color = getTypeColor(deviceTypes[currentIndex]) }
                }
                Rectangle {
                    id: typePreview
                    width: 40; height: 40; radius: 12
                    color: getTypeColor("AC")
                    anchors.horizontalCenter: parent.horizontalCenter
                    Text { text: getTypeIcon("AC"); font.pixelSize: 20; anchors.centerIn: parent }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                Text { text: "设备名称"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0" }
                TextField {
                    id: aliasIn
                    Layout.fillWidth: true; height: 52
                    placeholderText: "如：客厅空调"
                    font.pixelSize: 15
                    background: Rectangle { radius: 16; color: "#F8F9FB" }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                Text { text: "位置"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0" }
                TextField {
                    id: locationIn
                    Layout.fillWidth: true; height: 52
                    placeholderText: "如：卧室"
                    font.pixelSize: 15
                    background: Rectangle { radius: 16; color: "#F8F9FB" }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                Button {
                    text: "取消"
                    Layout.fillWidth: true; height: 50
                    onClicked: addDevicePopup.close()
                }
                Button {
                    text: "确认"
                    Layout.fillWidth: true; height: 50
                    onClicked: {
                        let type = deviceTypes[typeCombo.currentIndex]
                        let alias = aliasIn.text.trim() || typeCombo.displayText
                        let location = locationIn.text.trim() || "未设置"
                        let sid = sceneCombo.currentIndex >= 0 ? sceneCombo.currentIndex : 0
                        myMqtt.addDevice(alias, type, location, "")
                        addDevicePopup.close()
                    }
                }
            }
        }
    }

    Popup {
        id: editDevicePopup
        x: (parent.width - width) / 2; y: (parent.height - height) / 2
        width: 340; height: 380; modal: true
        focus: true

        background: Rectangle {
            radius: 32; color: "white"
            layer.enabled: true
            layer.effect: DropShadow { radius: 25; color: "#15000000"; samples: 20 }
        }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 30; spacing: 24

            Text {
                text: "编辑设备"
                font.pixelSize: 22; font.bold: true; color: "#1A202C"
                Layout.alignment: Qt.AlignHCenter
            }

            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                Text { text: "新名称"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0" }
                TextField {
                    id: editNameIn
                    Layout.fillWidth: true; height: 52
                    font.pixelSize: 15
                    background: Rectangle { radius: 16; color: "#F8F9FB" }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                Text { text: "位置"; font.pixelSize: 13; font.bold: true; color: "#A0AEC0" }
                TextField {
                    id: editLocationIn
                    Layout.fillWidth: true; height: 52
                    font.pixelSize: 15
                    background: Rectangle { radius: 16; color: "#F8F9FB" }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                Button {
                    text: "取消"
                    Layout.fillWidth: true; height: 50
                    onClicked: editDevicePopup.close()
                }
                Button {
                    text: "保存"
                    Layout.fillWidth: true; height: 50
                    onClicked: {
                        myMqtt.updateDevice(editDeviceIndex, editNameIn.text.trim(), editLocationIn.text.trim())
                        editDevicePopup.close()
                    }
                }
            }
        }
    }

    Popup {
        id: deleteConfirmDialog
        x: (parent.width - width) / 2; y: (parent.height - height) / 2
        width: 280; height: 160; modal: true
        focus: true

        background: Rectangle {
            radius: 24; color: "white"
            layer.enabled: true
            layer.effect: DropShadow { radius: 20; color: "#20000000"; samples: 16 }
        }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 24; spacing: 20
            Text {
                text: "确定删除该设备？"
                font.pixelSize: 16; color: "#1A202C"
                Layout.alignment: Qt.AlignHCenter
            }
            Text {
                text: "删除后无法恢复"
                font.pixelSize: 12; color: "#A0AEC0"
                Layout.alignment: Qt.AlignHCenter
            }
            RowLayout {
                Layout.fillWidth: true
                Button {
                    text: "取消"
                    Layout.fillWidth: true; height: 40
                    onClicked: deleteConfirmDialog.close()
                }
                Button {
                    text: "删除"
                    Layout.fillWidth: true; height: 40
                    onClicked: {
                        myMqtt.deleteDevice(deleteConfirmDialog.indexToDelete)
                        deleteConfirmDialog.close()
                    }
                }
            }
        }

        property int indexToDelete: -1
    }

    // --- Helper Functions ---
    function getTypeColor(type) {
        if (type === "AC") return "#3195F9"
        if (type === "Light") return "#F6AD4B"
        if (type === "Curtain") return "#9F7AED"
        if (type === "Plug") return "#48BB78"
        if (type === "SensorTempHumi") return "#38B2AC"
        if (type === "TV") return "#667EEA"
        if (type === "Lock") return "#F56565"
        return "#A0AEC0"
    }

    function getTypeIcon(type) {
        if (type === "AC") return "❄️"
        if (type === "Light") return "💡"
        if (type === "Curtain") return "🪟"
        if (type === "Plug") return "🔌"
        if (type === "SensorTempHumi") return "🌡️"
        if (type === "TV") return "📺"
        if (type === "Lock") return "🔒"
        return "📦"
    }
}