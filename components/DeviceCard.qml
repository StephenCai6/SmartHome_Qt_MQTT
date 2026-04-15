// 通用设备
import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    // --- 对外接口 ---
    property string deviceName: "设备"
    property int power: 0
    property color activeColor: "#FFD700"
    property int deviceIndex: -1
    property string deviceType: ""

    // 内容插槽，允许子类（如空调）把按钮、文本等填充进来
    property alias deviceContent: container.data

    // --- 基础样式 ---
    width: 200; height: 160; radius: 15; color: "white"
    border.color: (power == 1) ? activeColor : "#EEEEEE"
    border.width: 2

    // 交互动效：点击卡片时会有轻微缩放
    scale: bgMouse.pressed ? 0.98 : 1.0
    Behavior on scale { NumberAnimation { duration: 100 } }

    // --- 第一层：底层背景点击层 ---
    // 它负责处理点击卡片空白处切换开关的逻辑
    MouseArea {
        id: bgMouse
        anchors.fill: parent
        onClicked: root.toggleClicked()
    }

    // --- 第二层：内容显示层 ---
    Column {
        anchors.fill: parent
        anchors.margins: 15
        spacing: 10
        // 设置 z 轴，确保内容层（含按钮）永远在背景点击层之上
        z: 1

        Text {
            text: deviceName
            font.bold: true; font.pixelSize: 18; color: "#333333"
        }

        // 核心：空调的温度和按钮就显示在这个 Item 内部
        Item {
            id: container
            width: parent.width
            height: 70
            // 这里的东西现在可以被正常点击了，不会触发父级的开关
        }

        Text {
            // 状态文字显示
            text: (power === 1) ? "● 运行中" : "○ 已断开"
            font.pixelSize: 12
            color: (power === 1) ? activeColor : "#999999"
        }
    }

    // 内部处理点击逻辑
    onToggleClicked: {
        if (deviceIndex === -1) return;
        let targetState = (power === 1) ? 0 : 1;

        // 直接调用全局单例或通过对象引用发送
        myMqtt.sendDeviceControl(deviceIndex, "power", targetState);
        console.log("设备 [" + deviceName + "] 请求切换至: " + targetState);
    }

    // 定义信号，供 Main.qml 调用
    signal toggleClicked()
}
