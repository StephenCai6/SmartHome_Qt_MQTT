import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

Item {
    id: root
    anchors.fill: parent
    property var rootWindow: Window.window

    readonly property color primaryBlue: "#3182CE"
    readonly property color textPrimary: "#1A202C"
    readonly property color textSecondary: "#718096"
    readonly property color lineColor: "#EDF2F7"

    property int sectionIndex: 0 // 0=大场景, 1=小场景
    property string homeSearchQuery: ""
    property string sceneSearchQuery: ""

    property int editHomeIndex: -1
    property int editSceneIndex: -1
    property var locationCatalog: []
    property bool locationCatalogLoaded: false
    property var provinceOptions: []
    property var addHomeCityOptions: []
    property var addHomeDistrictOptions: []
    property var editHomeCityOptions: []
    property var editHomeDistrictOptions: []

    ListModel { id: homeModel }
    ListModel { id: sceneModel }

    function normalizeAlias(raw) {
        let a = (raw || "").toLowerCase().trim()
        a = a.replace(/\s+/g, "_")
        a = a.replace(/[^a-z0-9_]/g, "_")
        a = a.replace(/_+/g, "_")
        a = a.replace(/^_+|_+$/g, "")
        return a
    }

    function homeAliasExists(aliasLower, ignoreIndex) {
        for (let i = 0; i < homeModel.count; i++) {
            if (i === ignoreIndex) continue
            if (String(homeModel.get(i).alias).toLowerCase() === aliasLower) return true
        }
        return false
    }

    function sceneAliasExists(aliasLower, ignoreIndex) {
        for (let i = 0; i < sceneModel.count; i++) {
            if (i === ignoreIndex) continue
            if (String(sceneModel.get(i).alias).toLowerCase() === aliasLower) return true
        }
        return false
    }

    function fallbackLocationCatalog() {
        return [{ province: "广东", cities: [{ city: "东莞", districts: [""] }] }]
    }

    function cleanProvinceName(name) {
        let value = String(name || "")
        const special = {
            "内蒙古自治区": "内蒙古",
            "广西壮族自治区": "广西",
            "西藏自治区": "西藏",
            "宁夏回族自治区": "宁夏",
            "新疆维吾尔自治区": "新疆",
            "香港特别行政区": "香港",
            "澳门特别行政区": "澳门"
        }
        if (special[value]) return special[value]
        return value.replace(/特别行政区$/, "").replace(/省$/, "").replace(/市$/, "")
    }

    function cleanCityName(name, provinceRawName) {
        let value = String(name || "")
        if (value === "市辖区" || value === "县" || value === "省直辖县级行政区划" || value === "自治区直辖县级行政区划") {
            return cleanProvinceName(provinceRawName)
        }
        return value
            .replace(/自治州$/, "")
            .replace(/地区$/, "")
            .replace(/盟$/, "")
            .replace(/市$/, "")
    }

    function cleanDistrictName(name) {
        let value = String(name || "").trim()
        if (value === "" || value === "市辖区" || value === "县") return ""
        return value
    }

    function buildLocationCatalog(rawData) {
        let provinces = []
        for (let i = 0; i < rawData.length; i++) {
            let provinceNode = rawData[i]
            let provinceRawName = provinceNode.n
            let provinceEntry = {
                province: cleanProvinceName(provinceRawName),
                cities: []
            }
            let provinceChildren = provinceNode.d || []
            let hasCityLevel = provinceChildren.length > 0 && provinceChildren[0].d !== undefined

            if (hasCityLevel) {
                for (let j = 0; j < provinceChildren.length; j++) {
                    let cityNode = provinceChildren[j]
                    let districts = [""]
                    let districtNodes = cityNode.d || []
                    for (let k = 0; k < districtNodes.length; k++) {
                        let districtName = cleanDistrictName(districtNodes[k].n)
                        if (districtName !== "" && districts.indexOf(districtName) === -1)
                            districts.push(districtName)
                    }
                    provinceEntry.cities.push({
                        city: cleanCityName(cityNode.n, provinceRawName),
                        districts: districts
                    })
                }
            } else {
                let districts = [""]
                for (let j = 0; j < provinceChildren.length; j++) {
                    let districtName = cleanDistrictName(provinceChildren[j].n)
                    if (districtName !== "" && districts.indexOf(districtName) === -1)
                        districts.push(districtName)
                }
                provinceEntry.cities.push({
                    city: cleanProvinceName(provinceRawName),
                    districts: districts
                })
            }

            if (provinceEntry.cities.length === 0) {
                provinceEntry.cities.push({ city: provinceEntry.province, districts: [""] })
            }
            provinces.push(provinceEntry)
        }
        return provinces
    }

    function loadLocationCatalog() {
        if (locationCatalogLoaded && locationCatalog.length > 0) return
        try {
            let xhr = new XMLHttpRequest()
            xhr.open("GET", Qt.resolvedUrl("data/china_regions_level.min.json"), false)
            xhr.send()
            if (xhr.status === 200 || xhr.status === 0) {
                locationCatalog = buildLocationCatalog(JSON.parse(xhr.responseText))
            } else {
                console.log("加载全国地区数据失败:", xhr.status)
                locationCatalog = fallbackLocationCatalog()
            }
        } catch (e) {
            console.log("解析全国地区数据失败:", e)
            locationCatalog = fallbackLocationCatalog()
        }
        locationCatalogLoaded = true
    }

    function provinceNames() {
        if (!locationCatalogLoaded || locationCatalog.length === 0) loadLocationCatalog()
        let arr = []
        for (let i = 0; i < locationCatalog.length; i++) arr.push(locationCatalog[i].province)
        return arr
    }

    function cityNames(provinceIndex) {
        if (!locationCatalogLoaded || locationCatalog.length === 0) loadLocationCatalog()
        if (provinceIndex < 0 || provinceIndex >= locationCatalog.length) return []
        let arr = []
        let cities = locationCatalog[provinceIndex].cities
        for (let i = 0; i < cities.length; i++) arr.push(cities[i].city)
        return arr
    }

    function districtNames(provinceIndex, cityIndex) {
        if (!locationCatalogLoaded || locationCatalog.length === 0) loadLocationCatalog()
        if (provinceIndex < 0 || provinceIndex >= locationCatalog.length) return []
        let cities = locationCatalog[provinceIndex].cities
        if (cityIndex < 0 || cityIndex >= cities.length) return []
        return cities[cityIndex].districts
    }

    function findProvinceIndex(name) {
        if (!locationCatalogLoaded || locationCatalog.length === 0) loadLocationCatalog()
        for (let i = 0; i < locationCatalog.length; i++) {
            if (locationCatalog[i].province === name) return i
        }
        return 0
    }

    function findCityIndex(provinceIndex, name) {
        if (!locationCatalogLoaded || locationCatalog.length === 0) loadLocationCatalog()
        let cities = cityNames(provinceIndex)
        for (let i = 0; i < cities.length; i++) {
            if (cities[i] === name) return i
        }
        return 0
    }

    function findDistrictIndex(provinceIndex, cityIndex, name) {
        if (!locationCatalogLoaded || locationCatalog.length === 0) loadLocationCatalog()
        if (String(name || "").trim() === "") return 0
        let districts = districtNames(provinceIndex, cityIndex)
        for (let i = 0; i < districts.length; i++) {
            if (districts[i] === name) return i
        }
        return 0
    }

    function splitLocation(locationText) {
        if (!locationCatalogLoaded || locationCatalog.length === 0) loadLocationCatalog()
        let parts = String(locationText || "").trim().split(/\s+/)
        return {
            province: parts.length > 0 && parts[0] !== "" ? parts[0] : locationCatalog[0].province,
            city: parts.length > 1 && parts[1] !== "" ? parts[1] : locationCatalog[0].cities[0].city,
            district: parts.length > 2 && parts[2] !== "" ? parts[2] : ""
        }
    }

    function clampComboIndex(combo, options) {
        let size = options ? options.length : 0
        if (size <= 0) {
            combo.currentIndex = -1
            return
        }
        if (combo.currentIndex < 0 || combo.currentIndex >= size) combo.currentIndex = 0
    }

    function updateAddHomeCityOptions() {
        addHomeCityOptions = cityNames(addHomeProvinceCombo.currentIndex)
        clampComboIndex(addHomeCityCombo, addHomeCityOptions)
        updateAddHomeDistrictOptions()
    }

    function updateAddHomeDistrictOptions() {
        addHomeDistrictOptions = districtNames(addHomeProvinceCombo.currentIndex, addHomeCityCombo.currentIndex)
        clampComboIndex(addHomeDistrictCombo, addHomeDistrictOptions)
    }

    function updateEditHomeCityOptions() {
        editHomeCityOptions = cityNames(editHomeProvinceCombo.currentIndex)
        clampComboIndex(editHomeCityCombo, editHomeCityOptions)
        updateEditHomeDistrictOptions()
    }

    function updateEditHomeDistrictOptions() {
        editHomeDistrictOptions = districtNames(editHomeProvinceCombo.currentIndex, editHomeCityCombo.currentIndex)
        clampComboIndex(editHomeDistrictCombo, editHomeDistrictOptions)
    }

    function applyLocationSelection(locationText, provinceCombo, cityCombo, districtCombo) {
        let parsed = splitLocation(locationText)
        let p = findProvinceIndex(parsed.province)
        provinceCombo.currentIndex = p
        let c = findCityIndex(p, parsed.city)
        cityCombo.currentIndex = c
        let d = findDistrictIndex(p, c, parsed.district)
        districtCombo.currentIndex = d
    }

    function refreshHomes() {
        homeModel.clear()
        let count = myMqtt.homeNames.length
        for (let i = 0; i < count; i++) {
            homeModel.append({
                homeIndex: i,
                name: myMqtt.homeNames[i],
                alias: myMqtt.getHomeAliasByIndex(i),
                location: myMqtt.getHomeLocationByIndex(i),
                sceneCount: myMqtt.getHomeSceneCountByIndex(i),
                deviceCount: myMqtt.getHomeDeviceCountByIndex(i),
                todayEnergy: myMqtt.getHomeTodayEnergyByIndex(i),
                recordDate: myMqtt.getHomeRecordDateByIndex(i)
            })
        }
    }

    function refreshScenes() {
        sceneModel.clear()
        let count = myMqtt.sceneNames.length
        for (let i = 0; i < count; i++) {
            sceneModel.append({
                sceneIndex: i,
                name: myMqtt.sceneNames[i],
                alias: myMqtt.getSceneAliasByIndex(i),
                deviceCount: myMqtt.getSceneDeviceCountByIndex(i),
                todayEnergy: myMqtt.getSceneTodayEnergyByIndex(i),
                recordDate: myMqtt.getSceneRecordDateByIndex(i)
            })
        }
    }

    function refreshAll() {
        refreshHomes()
        refreshScenes()
    }

    Component.onCompleted: {
        loadLocationCatalog()
        provinceOptions = provinceNames()
        addHomeCityOptions = cityNames(0)
        addHomeDistrictOptions = districtNames(0, 0)
        editHomeCityOptions = cityNames(0)
        editHomeDistrictOptions = districtNames(0, 0)
        refreshAll()
    }

    Connections {
        target: myMqtt
        function onCurrentUserNameChanged() { root.refreshHomes() }
        function onCurrentHomeChanged() { root.refreshAll() }
        function onCurrentSceneChanged() { root.refreshScenes() }
        function onDeviceListChanged() { root.refreshAll() }
        function onHomeCreated(firstHome) {
            root.refreshAll()
            if (firstHome)
                rootWindow.currentPage = 0
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.bottomMargin: 10
        spacing: 0

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 120

            Item {
                anchors.fill: parent
                anchors.leftMargin: 25
                anchors.rightMargin: 25

                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Text { text: "场景管理"; font.pixelSize: 28; font.bold: true; color: root.textPrimary }
                    Text {
                        text: sectionIndex === 0 ? "大场景用于定义家庭或办公地点，小场景和设备都归属于对应的大场景。" : "请在已创建的大场景下继续配置小场景，用于承载房间、区域与设备。"
                        font.pixelSize: 12
                        color: "#A0AEC0"
                    }
                }

                Rectangle {
                    id: addBtn
                    width: 50
                    height: 50
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 18
                    color: root.primaryBlue
                    layer.enabled: true
                    layer.effect: DropShadow { radius: 12; color: "#403182CE" }
                    Text { text: "+"; font.pixelSize: 26; color: "white"; anchors.centerIn: parent }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (sectionIndex === 0) {
                                addHomePopup.open()
                            } else {
                                if (homeModel.count === 0) {
                                    root.sectionIndex = 0
                                    addHomePopup.open()
                                } else {
                                    addScenePopup.open()
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 25
            Layout.rightMargin: 25
            Layout.preferredHeight: 44
            radius: 14
            color: "white"
            layer.enabled: true
            layer.effect: DropShadow { radius: 10; color: "#0D000000"; samples: 20 }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 12
                    color: sectionIndex === 0 ? "#E6F3FF" : "transparent"
                    border.width: sectionIndex === 0 ? 1 : 0
                    border.color: sectionIndex === 0 ? "#BBD9FF" : "transparent"
                    Text { anchors.centerIn: parent; text: "大场景"; color: sectionIndex === 0 ? root.textPrimary : "#A0AEC0"; font.pixelSize: 13; font.bold: sectionIndex === 0 }
                    MouseArea { anchors.fill: parent; onClicked: root.sectionIndex = 0 }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 12
                    color: sectionIndex === 1 ? "#E6F3FF" : "transparent"
                    border.width: sectionIndex === 1 ? 1 : 0
                    border.color: sectionIndex === 1 ? "#BBD9FF" : "transparent"
                    Text { anchors.centerIn: parent; text: "小场景"; color: sectionIndex === 1 ? root.textPrimary : "#A0AEC0"; font.pixelSize: 13; font.bold: sectionIndex === 1 }
                    MouseArea { anchors.fill: parent; onClicked: root.sectionIndex = 1 }
                }
            }
        }

        Item { Layout.fillWidth: true; Layout.preferredHeight: 12 }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 25
            Layout.rightMargin: 25
            Layout.preferredHeight: 44
            radius: 12
            color: "#F8F9FB"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Text { text: "🔍"; font.pixelSize: 14; color: "#A0AEC0" }

                TextField {
                    id: searchField
                    Layout.fillWidth: true
                    placeholderText: sectionIndex === 0 ? "搜索大场景（名称/别名/地点）..." : "搜索小场景（名称/别名）..."
                    background: Rectangle { color: "transparent" }
                    onTextChanged: {
                        if (sectionIndex === 0) homeSearchQuery = text.toLowerCase()
                        else sceneSearchQuery = text.toLowerCase()
                    }
                }

                Text {
                    text: "✕"
                    visible: searchField.text !== ""
                    color: "#A0AEC0"
                    font.pixelSize: 12
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            searchField.text = ""
                            homeSearchQuery = ""
                            sceneSearchQuery = ""
                        }
                    }
                }
            }
        }

        Item { Layout.fillWidth: true; Layout.preferredHeight: 12 }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                anchors.fill: parent
                contentWidth: root.width
                contentHeight: Math.max(homeGrid.height, sceneGrid.height)
                clip: true
                interactive: true

                Grid {
                    id: homeGrid
                    visible: sectionIndex === 0
                    columns: 2
                    spacing: 16
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.width - 40

                    Repeater {
                        model: homeModel
                        delegate: Rectangle {
                            id: homeCard
                            property int homeIndex: model.homeIndex
                            property string name: model.name
                            property string alias: model.alias
                            property string location: model.location
                            property int sceneCount: model.sceneCount
                            property int deviceCount: model.deviceCount
                            property real todayEnergy: model.todayEnergy
                            property string recordDate: model.recordDate

                            width: (root.width - 60) / 2
                            height: 190
                            radius: 26
                            color: "white"

                            visible: {
                                if (root.homeSearchQuery === "") return true
                                let n = (name || "").toLowerCase()
                                let a = (alias || "").toLowerCase()
                                let l = (location || "").toLowerCase()
                                return n.indexOf(root.homeSearchQuery) >= 0 || a.indexOf(root.homeSearchQuery) >= 0 || l.indexOf(root.homeSearchQuery) >= 0
                            }

                            layer.enabled: true
                            layer.effect: DropShadow { radius: 15; color: "#0D000000"; samples: 20; verticalOffset: 3 }

                            Rectangle {
                                anchors.fill: parent
                                radius: 26
                                color: "transparent"
                                border.width: myMqtt.currentHomeIndex === homeIndex ? 2 : 0
                                border.color: root.primaryBlue
                            }

                            Item {
                                anchors.fill: parent
                                anchors.margins: 16

                                Rectangle {
                                    id: homeIcon
                                    z: 2
                                    width: 44
                                    height: 44
                                    radius: 16
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    color: "#E6F3FF"
                                    Text { anchors.centerIn: parent; text: "🏠"; font.pixelSize: 20 }
                                }

                                Row {
                                    id: homeActions
                                    z: 3
                                    spacing: 8
                                    anchors.right: parent.right
                                    anchors.top: parent.top

                                    Rectangle {
                                        width: 30
                                        height: 30
                                        radius: 12
                                        color: "#F7FAFC"
                                        Text { anchors.centerIn: parent; text: "✎"; font.pixelSize: 12; color: "#4A5568" }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                root.editHomeIndex = homeIndex
                                                editHomeNameField.text = name
                                                editHomeAliasField.text = alias
                                                editHomePopup.open()
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: 30
                                        height: 30
                                        radius: 12
                                        color: "#FFF5F5"
                                        Text { anchors.centerIn: parent; text: "🗑"; font.pixelSize: 12; color: "#C53030" }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                root.editHomeIndex = homeIndex
                                                deleteHomeConfirm.open()
                                            }
                                        }
                                    }
                                }

                                Column {
                                    id: homeTitleCol
                                    z: 2
                                    anchors.left: homeIcon.right
                                    anchors.leftMargin: 10
                                    anchors.right: homeActions.left
                                    anchors.rightMargin: 10
                                    anchors.top: parent.top
                                    spacing: 4

                                    Text {
                                        text: name
                                        font.pixelSize: 16
                                        font.bold: true
                                        color: "#2D3748"
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                    Text {
                                        text: location
                                        font.pixelSize: 11
                                        color: "#A0AEC0"
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                    Text {
                                        text: "别名: " + alias
                                        font.pixelSize: 11
                                        color: "#A0AEC0"
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: homeIcon.bottom
                                    anchors.topMargin: 14
                                    height: 1
                                    color: root.lineColor
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: homeIcon.bottom
                                    anchors.topMargin: 26
                                    spacing: 12

                                    Text { text: "🖼️ 小场景: " + sceneCount; font.pixelSize: 12; color: "#4A5568" }
                                    Text { text: "📌 设备: " + deviceCount; font.pixelSize: 12; color: "#4A5568" }
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: homeIcon.bottom
                                    anchors.topMargin: 52
                                    spacing: 12

                                    Text { text: "⚡ " + Number(todayEnergy).toFixed(3) + " kWh"; font.pixelSize: 12; color: "#4A5568" }
                                    Item { width: 1; height: 1 }
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 2
                                    text: "记录: " + (recordDate || "--")
                                    font.pixelSize: 11
                                    color: "#A0AEC0"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    z: 0
                                    onClicked: {
                                        myMqtt.setCurrentHomeIndex(homeIndex)
                                        var p = parent
                                        while (p && p.sectionIndex === undefined) p = p.parent
                                        if (p) {
                                            p.sectionIndex = 1
                                            if (typeof p.refreshScenes === "function") p.refreshScenes()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Grid {
                    id: sceneGrid
                    visible: sectionIndex === 1
                    columns: 2
                    spacing: 16
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.width - 40

                    Repeater {
                        model: sceneModel
                        delegate: Rectangle {
                            id: sceneCard
                            property int sceneIndex: model.sceneIndex
                            property string name: model.name
                            property string alias: model.alias
                            property int deviceCount: model.deviceCount
                            property real todayEnergy: model.todayEnergy
                            property string recordDate: model.recordDate

                            width: (root.width - 60) / 2
                            height: 178
                            radius: 26
                            color: "white"

                            visible: {
                                if (root.sceneSearchQuery === "") return true
                                let n = (name || "").toLowerCase()
                                let a = (alias || "").toLowerCase()
                                return n.indexOf(root.sceneSearchQuery) >= 0 || a.indexOf(root.sceneSearchQuery) >= 0
                            }

                            layer.enabled: true
                            layer.effect: DropShadow { radius: 15; color: "#0D000000"; samples: 20; verticalOffset: 3 }

                            Rectangle {
                                anchors.fill: parent
                                radius: 26
                                color: "transparent"
                                border.width: myMqtt.currentSceneIndex === sceneIndex ? 2 : 0
                                border.color: root.primaryBlue
                            }

                            Item {
                                anchors.fill: parent
                                anchors.margins: 16

                                Rectangle {
                                    id: sceneIcon
                                    z: 2
                                    width: 44
                                    height: 44
                                    radius: 16
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    color: "#EDF2F7"
                                    Text { anchors.centerIn: parent; text: "🖼️"; font.pixelSize: 18 }
                                }

                                Row {
                                    id: sceneActions
                                    z: 3
                                    spacing: 8
                                    anchors.right: parent.right
                                    anchors.top: parent.top

                                    Rectangle {
                                        width: 30
                                        height: 30
                                        radius: 12
                                        color: "#F7FAFC"
                                        Text { anchors.centerIn: parent; text: "✎"; font.pixelSize: 12; color: "#4A5568" }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                root.editSceneIndex = sceneIndex
                                                editSceneNameField.text = name
                                                editSceneAliasField.text = alias
                                                editScenePopup.open()
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: 30
                                        height: 30
                                        radius: 12
                                        color: "#FFF5F5"
                                        Text { anchors.centerIn: parent; text: "🗑"; font.pixelSize: 12; color: "#C53030" }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                root.editSceneIndex = sceneIndex
                                                deleteSceneConfirm.open()
                                            }
                                        }
                                    }
                                }

                                Column {
                                    z: 2
                                    anchors.left: sceneIcon.right
                                    anchors.leftMargin: 10
                                    anchors.right: sceneActions.left
                                    anchors.rightMargin: 10
                                    anchors.top: parent.top
                                    spacing: 4

                                    Text {
                                        text: name
                                        font.pixelSize: 16
                                        font.bold: true
                                        color: "#2D3748"
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }

                                    Text {
                                        text: "别名: " + alias
                                        font.pixelSize: 11
                                        color: "#A0AEC0"
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: sceneIcon.bottom
                                    anchors.topMargin: 14
                                    height: 1
                                    color: root.lineColor
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: sceneIcon.bottom
                                    anchors.topMargin: 26
                                    spacing: 12

                                    Text { text: "📌 设备: " + deviceCount; font.pixelSize: 12; color: "#4A5568" }
                                    Item { width: 1; height: 1 }
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.top: sceneIcon.bottom
                                    anchors.topMargin: 52
                                    text: "⚡ " + Number(todayEnergy).toFixed(3) + " kWh"
                                    font.pixelSize: 12
                                    color: "#4A5568"
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 2
                                    text: "记录: " + (recordDate || "--")
                                    font.pixelSize: 11
                                    color: "#A0AEC0"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    z: 0
                                    onClicked: myMqtt.setCurrentSceneIndex(sceneIndex)
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: sectionIndex === 0 && homeModel.count === 0
                text: "当前尚未配置大场景，请先创建一个家庭或办公地点。"
                font.pixelSize: 14
                color: "#A0AEC0"
            }

            Text {
                anchors.centerIn: parent
                visible: sectionIndex === 1 && sceneModel.count === 0
                text: homeModel.count === 0
                      ? "请先完成大场景配置。只有创建大场景后，才可以继续添加小场景。"
                      : "当前大场景下尚未配置小场景，请继续添加房间或功能区域。"
                font.pixelSize: 14
                color: "#A0AEC0"
            }
        }
    }

    Popup {
        id: addHomePopup
        modal: true
        focus: true
        width: Math.min(520, root.width - 40)
        height: 460
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        anchors.centerIn: parent

        property string errMsg: ""

        onOpened: {
            errMsg = ""
            addHomeNameField.text = ""
            addHomeAliasField.text = ""
            addHomeProvinceCombo.currentIndex = 0
            root.updateAddHomeCityOptions()
        }

        background: Rectangle {
            radius: 28
            color: "white"
            layer.enabled: true
            layer.effect: DropShadow { radius: 28; color: "#18000000"; samples: 24; verticalOffset: 6 }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Text { text: "新建大场景"; font.pixelSize: 24; font.bold: true; color: root.textPrimary }
                Item { Layout.fillWidth: true }
                Button {
                    text: "✕"
                    flat: true
                    onClicked: addHomePopup.close()
                    contentItem: Text { text: "✕"; font.pixelSize: 14; color: "#94A3B8"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { color: "transparent" }
                }
            }

            Text {
                text: "使用固定地区选项，避免填写错误影响天气定位。"
                font.pixelSize: 12
                color: "#94A3B8"
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            Text { text: "大场景名称"; font.pixelSize: 13; font.bold: true; color: "#64748B" }
            TextField {
                id: addHomeNameField
                placeholderText: "例如：家 / 办公室"
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                leftPadding: 16
                font.pixelSize: 15
                background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
            }

            Text { text: "大场景别名"; font.pixelSize: 13; font.bold: true; color: "#64748B" }
            TextField {
                id: addHomeAliasField
                placeholderText: "例如：home / office"
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                leftPadding: 16
                font.pixelSize: 15
                background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
                onTextChanged: {
                    let fixed = root.normalizeAlias(text)
                    if (fixed !== text) text = fixed
                }
            }

            Text { text: "所在地区"; font.pixelSize: 13; font.bold: true; color: "#64748B" }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ComboBox {
                    id: addHomeProvinceCombo
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    model: root.provinceOptions
                    onCurrentIndexChanged: root.updateAddHomeCityOptions()
                    contentItem: Text { leftPadding: 16; text: addHomeProvinceCombo.displayText; font.pixelSize: 14; color: "#334155"; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
                }

                ComboBox {
                    id: addHomeCityCombo
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    model: root.addHomeCityOptions
                    onCurrentIndexChanged: root.updateAddHomeDistrictOptions()
                    contentItem: Text { leftPadding: 16; text: addHomeCityCombo.displayText; font.pixelSize: 14; color: "#334155"; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
                }

                ComboBox {
                    id: addHomeDistrictCombo
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    model: root.addHomeDistrictOptions
                    contentItem: Text { leftPadding: 16; text: addHomeDistrictCombo.displayText; font.pixelSize: 14; color: "#334155"; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
                }
            }

            Text {
                visible: addHomePopup.errMsg !== ""
                text: addHomePopup.errMsg
                color: "#C53030"
                font.pixelSize: 11
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Layout.topMargin: 6

                Button {
                    text: "取消"
                    Layout.fillWidth: true
                    onClicked: addHomePopup.close()
                    contentItem: Text { text: "取消"; font.pixelSize: 14; font.bold: true; color: "#475569"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F1F5F9" }
                }
                Button {
                    text: "创建"
                    Layout.fillWidth: true
                    contentItem: Text { text: "创建"; font.pixelSize: 14; font.bold: true; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: root.primaryBlue }
                    onClicked: {
                        let name = (addHomeNameField.text || "").trim()
                        let alias = root.normalizeAlias(addHomeAliasField.text)
                        let province = root.provinceNames()[addHomeProvinceCombo.currentIndex] || "广东"
                        let city = root.cityNames(addHomeProvinceCombo.currentIndex)[addHomeCityCombo.currentIndex] || "东莞"
                        let district = (root.districtNames(addHomeProvinceCombo.currentIndex, addHomeCityCombo.currentIndex)[addHomeDistrictCombo.currentIndex] || "").trim()

                        if (name === "") {
                            addHomePopup.errMsg = "请输入大场景名称"
                            return
                        }
                        if (alias === "") {
                            addHomePopup.errMsg = "请输入有效的大场景别名（仅 a-z0-9_）"
                            return
                        }
                        if (homeAliasExists(alias, -1)) {
                            addHomePopup.errMsg = "大场景别名已存在，请更换"
                            return
                        }

                        addHomePopup.errMsg = ""
                        myMqtt.addHomeWithLocation(name, alias, province, city, district)
                        addHomePopup.close()
                    }
                }
            }
        }
    }

    Popup {
        id: editHomePopup
        modal: true
        focus: true
        width: Math.min(520, root.width - 40)
        height: 470
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        anchors.centerIn: parent

        property string errMsg: ""

        onOpened: {
            errMsg = ""
            if (root.editHomeIndex < 0) return
            editHomeNameField.text = myMqtt.getHomeNameByIndex(root.editHomeIndex)
            editHomeAliasField.text = myMqtt.getHomeAliasByIndex(root.editHomeIndex)
            root.applyLocationSelection(myMqtt.getHomeLocationByIndex(root.editHomeIndex),
                                        editHomeProvinceCombo, editHomeCityCombo, editHomeDistrictCombo)
        }

        background: Rectangle {
            radius: 28
            color: "white"
            layer.enabled: true
            layer.effect: DropShadow { radius: 28; color: "#18000000"; samples: 24; verticalOffset: 6 }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Text { text: "编辑大场景"; font.pixelSize: 24; font.bold: true; color: root.textPrimary }
                Item { Layout.fillWidth: true }
                Button {
                    text: "✕"
                    flat: true
                    onClicked: editHomePopup.close()
                    contentItem: Text { text: "✕"; font.pixelSize: 14; color: "#94A3B8"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { color: "transparent" }
                }
            }

            Text {
                text: "名称、天气地址与展示地点会一起更新。别名保持不变，避免影响 MQTT 路由。"
                font.pixelSize: 12
                color: "#94A3B8"
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            Text { text: "大场景名称"; font.pixelSize: 13; font.bold: true; color: "#64748B" }
            TextField {
                id: editHomeNameField
                placeholderText: "大场景名称（展示用）"
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                leftPadding: 16
                font.pixelSize: 15
                background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
            }

            Text { text: "大场景别名"; font.pixelSize: 13; font.bold: true; color: "#64748B" }
            TextField {
                id: editHomeAliasField
                readOnly: true
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                leftPadding: 16
                font.pixelSize: 15
                color: "#64748B"
                background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
            }

            Text { text: "所在地区"; font.pixelSize: 13; font.bold: true; color: "#64748B" }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ComboBox {
                    id: editHomeProvinceCombo
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    model: root.provinceOptions
                    onCurrentIndexChanged: root.updateEditHomeCityOptions()
                    contentItem: Text { leftPadding: 16; text: editHomeProvinceCombo.displayText; font.pixelSize: 14; color: "#334155"; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
                }

                ComboBox {
                    id: editHomeCityCombo
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    model: root.editHomeCityOptions
                    onCurrentIndexChanged: root.updateEditHomeDistrictOptions()
                    contentItem: Text { leftPadding: 16; text: editHomeCityCombo.displayText; font.pixelSize: 14; color: "#334155"; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
                }

                ComboBox {
                    id: editHomeDistrictCombo
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    model: root.editHomeDistrictOptions
                    contentItem: Text { leftPadding: 16; text: editHomeDistrictCombo.displayText; font.pixelSize: 14; color: "#334155"; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F8FAFC"; border.width: 1; border.color: "#E2E8F0" }
                }
            }

            Text {
                visible: editHomePopup.errMsg !== ""
                text: editHomePopup.errMsg
                color: "#C53030"
                font.pixelSize: 11
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Layout.topMargin: 6

                Button {
                    text: "取消"
                    Layout.fillWidth: true
                    onClicked: editHomePopup.close()
                    contentItem: Text { text: "取消"; font.pixelSize: 14; font.bold: true; color: "#475569"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: "#F1F5F9" }
                }
                Button {
                    text: "保存"
                    Layout.fillWidth: true
                    contentItem: Text { text: "保存"; font.pixelSize: 14; font.bold: true; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 16; color: root.primaryBlue }
                    onClicked: {
                        let name = (editHomeNameField.text || "").trim()
                        let province = root.provinceNames()[editHomeProvinceCombo.currentIndex] || "广东"
                        let city = root.cityNames(editHomeProvinceCombo.currentIndex)[editHomeCityCombo.currentIndex] || "东莞"
                        let district = (root.districtNames(editHomeProvinceCombo.currentIndex, editHomeCityCombo.currentIndex)[editHomeDistrictCombo.currentIndex] || "").trim()
                        if (root.editHomeIndex < 0) return
                        if (name === "") {
                            editHomePopup.errMsg = "请输入大场景名称"
                            return
                        }
                        editHomePopup.errMsg = ""
                        myMqtt.updateHomeProfile(root.editHomeIndex, name, province, city, district)
                        editHomePopup.close()
                    }
                }
            }
        }
    }

    Popup {
        id: addScenePopup
        modal: true
        focus: true
        width: Math.min(440, root.width - 40)
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        anchors.centerIn: parent

        property string errMsg: ""

        background: Rectangle { radius: 18; color: "white" }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            Text { text: "新建小场景"; font.pixelSize: 18; font.bold: true; color: root.textPrimary }

            TextField {
                id: addSceneNameField
                placeholderText: "小场景名称（展示用）"
                Layout.fillWidth: true
            }

            TextField {
                id: addSceneAliasField
                placeholderText: "小场景别名（MQTT 路由 key，如 bedroom）"
                Layout.fillWidth: true
                onTextChanged: {
                    let fixed = root.normalizeAlias(text)
                    if (fixed !== text) text = fixed
                }
            }

            Text {
                visible: addScenePopup.errMsg !== ""
                text: addScenePopup.errMsg
                color: "#C53030"
                font.pixelSize: 11
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Button {
                    text: "取消"
                    Layout.fillWidth: true
                    onClicked: addScenePopup.close()
                }
                Button {
                    text: "创建"
                    Layout.fillWidth: true
                    onClicked: {
                        let name = (addSceneNameField.text || "").trim()
                        let alias = root.normalizeAlias(addSceneAliasField.text)

                        if (name === "") {
                            addScenePopup.errMsg = "请输入小场景名称"
                            return
                        }
                        if (alias === "") {
                            addScenePopup.errMsg = "请输入有效的小场景别名（仅 a-z0-9_）"
                            return
                        }
                        if (sceneAliasExists(alias, -1)) {
                            addScenePopup.errMsg = "小场景别名已存在，请更换"
                            return
                        }

                        addScenePopup.errMsg = ""
                        myMqtt.addScene(name, alias)
                        addSceneNameField.text = ""
                        addSceneAliasField.text = ""
                        addScenePopup.close()
                    }
                }
            }
        }
    }

    Popup {
        id: editScenePopup
        modal: true
        focus: true
        width: Math.min(440, root.width - 40)
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        anchors.centerIn: parent

        property string errMsg: ""

        background: Rectangle { radius: 18; color: "white" }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            Text { text: "编辑小场景"; font.pixelSize: 18; font.bold: true; color: root.textPrimary }

            TextField {
                id: editSceneNameField
                placeholderText: "小场景名称（展示用）"
                Layout.fillWidth: true
            }

            TextField {
                id: editSceneAliasField
                readOnly: true
                Layout.fillWidth: true
            }

            Text {
                visible: editScenePopup.errMsg !== ""
                text: editScenePopup.errMsg
                color: "#C53030"
                font.pixelSize: 11
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Button {
                    text: "取消"
                    Layout.fillWidth: true
                    onClicked: editScenePopup.close()
                }
                Button {
                    text: "保存"
                    Layout.fillWidth: true
                    onClicked: {
                        let name = (editSceneNameField.text || "").trim()
                        if (root.editSceneIndex < 0) return
                        if (name === "") {
                            editScenePopup.errMsg = "请输入小场景名称"
                            return
                        }
                        editScenePopup.errMsg = ""
                        myMqtt.updateSceneName(root.editSceneIndex, name)
                        editScenePopup.close()
                    }
                }
            }
        }
    }

    Dialog {
        id: deleteSceneConfirm
        modal: true
        title: "删除小场景"
        anchors.centerIn: parent
        implicitWidth: 360
        width: implicitWidth
        padding: 24

        contentItem: Text {
            text: "确定删除该小场景？该小场景下的设备也会一并删除。"
            width: deleteSceneConfirm.availableWidth
            wrapMode: Text.WordWrap
            color: "#4A5568"
            font.pixelSize: 13
        }

        footer: RowLayout {
            spacing: 0
            Button {
                text: "取消"
                Layout.fillWidth: true
                onClicked: deleteSceneConfirm.reject()
            }
            Button {
                text: "确定"
                Layout.fillWidth: true
                onClicked: deleteSceneConfirm.accept()
            }
        }

        onAccepted: {
            if (root.editSceneIndex >= 0) myMqtt.deleteScene(root.editSceneIndex)
            root.editSceneIndex = -1
        }
        onRejected: root.editSceneIndex = -1
    }

    Dialog {
        id: deleteHomeConfirm
        modal: true
        title: "删除大场景"
        anchors.centerIn: parent
        implicitWidth: 360
        width: implicitWidth
        padding: 24

        contentItem: Text {
            text: "确定删除该大场景？其下所有小场景与设备也会一并删除。"
            width: deleteHomeConfirm.availableWidth
            wrapMode: Text.WordWrap
            color: "#4A5568"
            font.pixelSize: 13
        }

        footer: RowLayout {
            spacing: 0
            Button {
                text: "取消"
                Layout.fillWidth: true
                onClicked: deleteHomeConfirm.reject()
            }
            Button {
                text: "确定"
                Layout.fillWidth: true
                onClicked: deleteHomeConfirm.accept()
            }
        }

        onAccepted: {
            if (root.editHomeIndex >= 0) myMqtt.deleteHome(root.editHomeIndex)
            root.editHomeIndex = -1
        }
        onRejected: root.editHomeIndex = -1
    }
}
