import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.spritradar.Util 1.0
import "FuelFinderApi.js" as Api
import "FuelFinderCache.js" as Cache

Plugin {
    id: page
    name: "UK - Fuel Finder"
    description: qsTr("UK Government Fuel Finder")
    countryCode: "gb"
    units: ({"currency":"£", "distance":"km"})
    type: "E10"
    types: Api.grades
    names: [qsTr("Petrol E10"), qsTr("Petrol E5"), qsTr("Diesel"),
            qsTr("Premium diesel"), qsTr("Diesel B10"), qsTr("HVO")]
    property string clientId: ""
    property string clientSecret: ""
    property string token: ""
    property double expires: 0
    property double fetched: 0
    property var stations: []
    property var priceIndex: ({})
    property string statusText: ""
    property var nextAction: null
    property var activeRequest: null
    property int generation: 0
    property bool loaded: false
    property real searchLat: NaN
    property real searchLon: NaN
    property bool offline: false
    property bool credentialLoading: false
    property string credentialStatus: ""
    UKFuelSecrets {
        id: vault
        onLoaded: {
            if (client !== page.clientId.trim()) { page.credentialLoading = false; return }
            if (page.credentialLoading && !page.clientSecret) page.clientSecret = value
            page.credentialLoading = false
            if (selectedPlugin === page && !page.itemsBusy) page.requestItems()
        }
        onUnavailable: {
            page.credentialLoading = false
            if (selectedPlugin === page && !page.itemsBusy) page.requestItems()
        }
        onSaved: page.credentialStatus = ok ? qsTr("Secret saved securely") : qsTr("Secure storage failed; secret remains in memory only")
        onForgotten: {
            if (ok && client === page.clientId.trim()) { page.clientSecret = ""; page.invalidateCredentials() }
            page.credentialStatus = ok ? qsTr("Saved secret removed") : qsTr("Could not remove saved secret")
        }
    }
    radiusSlider.maximumValue: 80

    Timer {
        id: pacing
        interval: 2200
        repeat: false
        onTriggered: {
            var action = page.nextAction
            page.nextAction = null
            if (action) action()
        }
    }
    Timer {
        id: watchdog
        interval: 60000
        repeat: false
        onTriggered: {
            var request = page.activeRequest
            page.generation++
            page.activeRequest = null
            if (request) request.abort()
            page.fail(qsTr("Fuel Finder request timed out"))
        }
    }
    settings: Settings {
        name: "ukfuelfinder"
        function save() {
            setValue("radius", page.searchRadius)
            setValue("type", page.type)
            setValue("gps", page.useGps ? "1" : "0")
            setValue("address", page.address)
            setValue("clientId", page.clientId)
        }
        function load() {
            var radius = Number(getValue("radius"))
            page.searchRadius = radius > 0 ? radius : 16
            var grade = getValue("type")
            page.type = page.types.indexOf(grade) >= 0 ? grade : "E10"
            page.useGps = String(getValue("gps")) === "1"
            page.address = getValue("address") || ""
            page.clientId = getValue("clientId") || ""
        }
    }
    content: Component {
        Column {
            width: parent.width
            TextField {
                width: parent.width
                label: qsTr("Fuel Finder Client ID")
                placeholderText: label
                text: page.clientId
                onTextChanged: if (page.clientId !== text) {
                    page.clientId = text
                    page.clientSecret = ""
                    page.invalidateCredentials()
                }
            }
            TextField {
                width: parent.width
                label: qsTr("Fuel Finder Client Secret")
                placeholderText: label
                echoMode: TextInput.Password
                text: page.clientSecret
                onTextChanged: if (page.clientSecret !== text) {
                    page.clientSecret = text
                    page.invalidateCredentials()
                }
            }
            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.fontSizeExtraSmall
                text: qsTr("Register for your own credentials. You can save your secret using the device secure storage.")
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Save credentials securely")
                enabled: page.clientId.trim().length > 0 && page.clientSecret.length > 0
                onClicked: { page.settings.save(); vault.save(page.clientId.trim(),page.clientSecret) }
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Forget saved secret")
                enabled: page.clientId.trim().length > 0
                onClicked: vault.forget(page.clientId.trim())
            }
            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                text: page.credentialStatus
                visible: text.length > 0
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Register for Fuel Finder")
                onClicked: Qt.openUrlExternally("https://www.gov.uk/guidance/access-the-latest-fuel-prices-and-forecourt-data-via-api-or-email")
            }
            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                text: page.statusText
                visible: text.length > 0
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
    function invalidateCredentials() {
        generation++
        pacing.stop()
        watchdog.stop()
        var r = activeRequest
        activeRequest = null
        if (r) r.abort()
        token = ""
        expires = 0
        itemsBusy = false
    }
    function prepare() {
        if (!loaded) {
            settings.load()
            var cached = Cache.loadSnapshot()
            if (cached) {
                stations = cached.stations
                priceIndex = cached.prices
                fetched = cached.fetched
            }
            loaded = true
            if (clientId.trim() && !clientSecret) {
                credentialLoading = true
                vault.load(clientId.trim())
            }
        }
        favs.load()
        pluginReady = true
    }
    function fail(message) {
        statusText = message
        itemsBusy = false
        errorCode = 3
        if (fetched && isFinite(searchLat) && isFinite(searchLon)) {
            offline = true
            showItems(searchLat, searchLon)
            statusText = message + " — " + statusText
        }
    }
    function callApi(method, path, body, callback) {
        var epoch = generation
        watchdog.start()
        activeRequest = Api.request(method, path, token, body, function(status, data) {
            if (epoch !== generation) return
            watchdog.stop()
            activeRequest = null
            callback(status, data)
        })
    }
    function later(action, delay) {
        nextAction = action
        pacing.interval = delay || 2200
        pacing.restart()
    }
    function authenticate(done) {
        if (token && Date.now() < expires) { done(); return }
        if (!clientId.trim() || !clientSecret.trim()) {
            fail(qsTr("Enter your Fuel Finder credentials in the search settings"))
            return
        }
        token = ""
        callApi("POST", "/oauth/generate_access_token",
                {client_id:clientId.trim(), client_secret:clientSecret}, function(code, data) {
            if (code !== 200 || !data || !data.data || !data.data.access_token) {
                fail(qsTr("Fuel Finder authentication failed (HTTP %1)").arg(code))
                return
            }
            token = data.data.access_token
            expires = Date.now() + (Number(data.data.expires_in) || 3600)*1000 - 60000
            later(done)
        })
    }
    function download(path, batch, rows, retries, done) {
        if (batch > 100) { fail(qsTr("Unexpected Fuel Finder pagination")); return }
        statusText = qsTr("Downloading %1, batch %2").arg(path === "/pfs" ? qsTr("forecourts") : qsTr("prices")).arg(batch)
        callApi("GET", path + "?batch-number=" + batch, null, function(code, data) {
            if (code === 404 && batch > 1 && rows.length > 0) { done(rows); return }
            if (code === 200 && Array.isArray(data) && data.length > 0) {
                var combined = rows.concat(data)
                later(function() { download(path, batch+1, combined, 0, done) })
                return
            }
            if (retries < 3 && (code === 0 || code === 429 || code >= 500 || (code === 200 && Array.isArray(data) && !data.length))) {
                later(function() { download(path, batch, rows, retries+1, done) }, 5000*Math.pow(2,retries))
                return
            }
            if (code === 401) { token = ""; expires = 0 }
            fail(qsTr("Fuel Finder download failed (HTTP %1)").arg(code))
        })
    }
    function requestItems() {
        if (itemsBusy || credentialLoading) return
        prepareItems()
        searchLat = NaN; searchLon = NaN; offline = false
        if (useGps) {
            var lat = Number(latitude), lon = Number(longitude)
            if (!isFinite(lat) || !isFinite(lon) || lat < 49 || lat > 61 || lon < -9 || lon > 3) {
                fail(qsTr("Waiting for a GPS fix"))
                return
            }
            getItems(lat, lon)
        } else {
            if (!address.trim()) { fail(qsTr("Enter a UK address or postcode")); return }
            var key = address.toUpperCase().replace(/\\s+/g, "")
            if (/^(GIR0AA|[A-Z]{1,2}[0-9][A-Z0-9]?[0-9][A-Z]{2})$/.test(key)) lookupPostcode(key)
            else getItemsByAddress(getItems)
        }
    }
    function lookupPostcode(key) {
        var epoch = generation
        var saved = Cache.postcode(key)
        if (saved && Date.now()-saved.at < 30*86400000) { getItems(saved.lat,saved.lon); return }
        var xhr = new XMLHttpRequest()
        xhr.open("GET", "https://api.postcodes.io/postcodes/" + encodeURIComponent(key))
        watchdog.start()
        activeRequest = xhr
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== 4 || epoch !== generation) return
            watchdog.stop()
            activeRequest = null
            var result = null
            try { result = JSON.parse(xhr.responseText).result } catch(e) {}
            if (xhr.status === 200 && result && Api.coordinates({location:result})) {
                Cache.rememberPostcode(key,result.latitude,result.longitude)
                getItems(result.latitude,result.longitude)
            } else if (saved && xhr.status !== 404) {
                getItems(saved.lat,saved.lon)
            } else {
                fail(qsTr("UK postcode not found or lookup unavailable"))
            }
        }
        xhr.send()
    }
    function getItems(lat, lon) {
        if (!isFinite(Number(lat)) || !isFinite(Number(lon))) { fail(qsTr("Invalid location")); return }
        searchLat = Number(lat); searchLon = Number(lon)
        if (fetched && Date.now()-fetched < 15*60000) { showItems(lat,lon); return }
        authenticate(function() {
            download("/pfs", 1, [], 0, function(newStations) {
                later(function() {
                    download("/pfs/fuel-prices", 1, [], 0, function(prices) {
                        stations = newStations
                        priceIndex = Api.indexRows(prices)
                        fetched = Date.now()
                        var saved = Cache.snapshot(stations,priceIndex,fetched)
                        if (selectedPlugin === page) favs.load()
                        showItems(lat,lon)
                        if (!saved) statusText += " — " + qsTr("Offline cache could not be saved")
                    })
                })
            })
        })
    }
    function showItems(lat, lon) {
        items.clear()
        for (var i=0; i<stations.length; i++) {
            var s = stations[i], c = Api.coordinates(s)
            if (!c || Api.closed(s)) continue
            var distance = getGeoDistance(lat,lon,c.lat,c.lon)
            if (distance > searchRadius*1000) continue
            var p = Api.fuelPrice(priceIndex["s:"+s.node_id], type)
            if (p === null) continue
            items.append({stationID:s.node_id, stationName:s.trading_name || s.brand_name || qsTr("Forecourt"),
                          stationPrice:p, stationAdress:Api.address(s),
                          stationDistance:distance, customMessage:offline ? qsTr("Cached") : ""})
        }
        sort()
        itemsBusy = false
        errorCode = items.count ? 0 : 1
        statusText = (offline ? qsTr("Offline data from %1") : qsTr("Data retrieved %1")).arg(new Date(fetched).toLocaleString())
    }
    function requestStation(id) {
        for (var i=0; i<stations.length; i++) {
            var s = stations[i]
            if (s.node_id !== id) continue
            var c = Api.coordinates(s), l = s.location || {}
            if (!c) return
            var record = priceIndex["s:"+id], prices = [], info = []
            for (var j=0; j<types.length; j++) {
                var p = Api.fuelPrice(record, types[j])
                if (p !== null) prices.push({title:names[j], text:(p*100).toFixed(1)+" p/l"})
            }
            var entries = record && record.fuel_prices || []
            for (var k=0; k<entries.length; k++) {
                if (entries[k].fuel_type === type && entries[k].price_last_updated)
                    info.push({title:qsTr("Price last changed"),text:String(entries[k].price_last_updated)})
            }
            if (s.brand_name) info.push({title:qsTr("Brand"),text:s.brand_name})
            info.push({title:qsTr("Dataset retrieved"),text:new Date(fetched).toLocaleString()})
            info.push({title:qsTr("Source"),text:"UK Government Fuel Finder"})
            station = {stationID:id, stationName:s.trading_name || s.brand_name,
                       stationAdress:{street:Api.address(s),county:l.county || "",country:l.country || "UK",latitude:c.lat,longitude:c.lon},
                       content:[{title:qsTr("Prices"),items:prices},{title:qsTr("Info"),items:info}]}
            stationPage = pageStack.push("../GasStation.qml",{stationId:id,station:station})
            return
        }
        statusText = qsTr("Search to download station details first")
    }
    function getPriceForFav(id) {
        var p = Api.fuelPrice(priceIndex["s:"+id],type)
        if (p !== null && selectedPlugin === page) setPriceForFav(id,p)
    }
}
