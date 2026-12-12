.pragma library
.import QtQuick.LocalStorage 2.0 as Sql

function db() {
    return Sql.LocalStorage.openDatabaseSync("SpritradarUK", "1.0", "UK Fuel Finder offline data", 20000000)
}
function init(tx) {
    tx.executeSql("CREATE TABLE IF NOT EXISTS cache (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
}
function read(key) {
    try {
        var result = null
        db().transaction(function(tx) {
            init(tx)
            var rows = tx.executeSql("SELECT value FROM cache WHERE key = ?", [key]).rows
            if (rows.length) result = JSON.parse(rows.item(0).value)
        })
        return result
    } catch(e) { return null }
}
function write(key,value) {
    try {
        db().transaction(function(tx) {
            init(tx)
            tx.executeSql("INSERT OR REPLACE INTO cache (key,value) VALUES (?,?)",[key,JSON.stringify(value)])
        })
        return true
    } catch(e) { return false }
}
function snapshot(stations,prices,fetched) {
    return write("snapshot",{stations:stations,prices:prices,fetched:fetched})
}
function loadSnapshot() {
    var s = read("snapshot")
    return s && Array.isArray(s.stations) && s.stations.length && s.prices &&
           typeof s.fetched === "number" && s.fetched > 0 && s.fetched <= Date.now() ? s : null
}
function postcode(key) {
    var m = read("postcodes") || {}
    return m[key] || null
}
function rememberPostcode(key,lat,lon) {
    var m = read("postcodes") || {}
    m[key] = {lat:lat,lon:lon,at:Date.now()}
    var keys = Object.keys(m).sort(function(a,b){return m[b].at-m[a].at})
    for(var i=50;i<keys.length;i++) delete m[keys[i]]
    return write("postcodes",m)
}
