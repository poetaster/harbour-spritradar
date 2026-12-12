// UK Fuel Finder adapter. No credentials are embedded.
var base = "https://www.fuel-finder.service.gov.uk/api/v1"
var grades = ["E10", "E5", "B7_STANDARD", "B7_PREMIUM", "B10", "HVO"]

function pricePounds(value) {
    if (value === null || value === undefined || String(value).trim() === "") return null
    var n = Number(value)
    if (!isFinite(n) || n <= 0) return null
    // Reject implausible submissions rather than silently guessing their units.
    return n >= 50 && n <= 999 ? n / 100 : null
}
function fuelPrice(record, grade) {
    var list = record && record.fuel_prices || []
    for (var i = 0; i < list.length; i++)
        if (list[i].fuel_type === grade) return pricePounds(list[i].price)
    return null
}
function indexRows(rows) {
    var result = {}
    for (var i = 0; i < rows.length; i++)
        if (rows[i].node_id) result["s:" + rows[i].node_id] = rows[i]
    return result
}
function coordinates(s) {
    var l = s.location || {}
    if (l.latitude === null || l.longitude === null || l.latitude === undefined ||
        l.longitude === undefined || String(l.latitude).trim() === "" || String(l.longitude).trim() === "") return null
    var lat = Number(l.latitude), lon = Number(l.longitude)
    if (!isFinite(lat) || !isFinite(lon) || lat < 49 || lat > 61 || lon < -9 || lon > 3) return null
    return {lat:lat, lon:lon}
}
function closed(s) {
    return s.permanent_closure === true || s.temporary_closure === true ||
           s.permanent_closure === "true" || s.temporary_closure === "true" ||
           s.permanent_closure === "TRUE" || s.temporary_closure === "TRUE"
}
function address(s) {
    var l = s.location || {}
    return [l.address_line_1, l.address_line_2, l.city, l.postcode].filter(function(v) {return !!v}).join(", ")
}
function request(method, path, token, body, done) {
    var xhr = new XMLHttpRequest()
    xhr.open(method, base + path)
    xhr.setRequestHeader("Accept", "application/json")
    if (token) xhr.setRequestHeader("Authorization", "Bearer " + token)
    if (body) xhr.setRequestHeader("Content-Type", "application/x-www-form-urlencoded")
    xhr.onreadystatechange = function() {
        if (xhr.readyState !== 4) return
        var data = null
        try { data = JSON.parse(xhr.responseText) } catch(e) {}
        done(xhr.status, data)
    }
    xhr.send(body ? "grant_type=client_credentials&scope=fuelfinder.read&client_id=" + encodeURIComponent(body.client_id) + "&client_secret=" + encodeURIComponent(body.client_secret) : null)
    return xhr
}
