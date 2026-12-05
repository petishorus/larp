#!/usr/bin/env python3
"""eww: weather from wttr.in (located from your connection), as JSON. Cached; works offline."""
import datetime, json, os, tempfile, urllib.request
CACHE = os.path.join(tempfile.gettempdir(), f"eww-weather-{os.getuid()}.json")
ICONS = {113: "☀", 116: "⛅", 119: "☁", 122: "☁", 143: "🌫", 248: "🌫", 260: "🌫",
         176: "🌦", 263: "🌦", 266: "🌦", 293: "🌦", 296: "🌧", 299: "🌧", 302: "🌧", 305: "🌧",
         308: "🌧", 353: "🌦", 356: "🌧", 359: "🌧", 179: "🌨", 182: "🌨", 185: "🌨", 227: "🌨",
         230: "❄", 323: "🌨", 326: "🌨", 329: "❄", 332: "❄", 335: "❄", 338: "❄", 368: "🌨",
         371: "❄", 200: "⛈", 386: "⛈", 389: "⛈", 392: "⛈", 395: "⛈"}
def hm(t):
    try: return datetime.datetime.strptime(t.strip(), "%I:%M %p").strftime("%H:%M")
    except ValueError: return t
def icon(code):
    return ICONS.get(int(code), "☁")
try:
    req = urllib.request.Request("https://wttr.in/?format=j1", headers={"User-Agent": "curl/8"})
    d = json.load(urllib.request.urlopen(req, timeout=8))
    c = d["current_condition"][0]; a = d["nearest_area"][0]
    days = []
    for i, w in enumerate(d["weather"][:3]):
        name = "TODAY" if i == 0 else datetime.date.fromisoformat(w["date"]).strftime("%a").upper()
        mid = w["hourly"][len(w["hourly"]) // 2]
        days.append({"name": name, "min": w["mintempC"], "max": w["maxtempC"], "icon": icon(mid["weatherCode"]),
                     "rain": max(int(h.get("chanceofrain", 0)) for h in w["hourly"])})
    out = {"ok": True, "place": a["areaName"][0]["value"][:18], "temp": c["temp_C"], "feels": c["FeelsLikeC"],
           "desc": c["weatherDesc"][0]["value"], "icon": icon(c["weatherCode"]), "hum": c["humidity"],
           "wind": c["windspeedKmph"], "sunrise": hm(d["weather"][0]["astronomy"][0]["sunrise"]),
           "sunset": hm(d["weather"][0]["astronomy"][0]["sunset"]), "days": days,
           "time": datetime.datetime.now().strftime("%H:%M")}
    json.dump(out, open(CACHE, "w"))
except Exception:
    try:
        out = json.load(open(CACHE)); out["desc"] = out.get("desc", "") + " (offline)"
    except Exception:
        out = {"ok": False, "place": "—", "temp": "–", "feels": "–", "desc": "No connection", "icon": "☁",
               "hum": "–", "wind": "–", "sunrise": "–", "sunset": "–", "time": "",
               "days": [{"name": "—", "min": "–", "max": "–", "icon": "☁", "rain": 0}] * 3}
print(json.dumps(out))
