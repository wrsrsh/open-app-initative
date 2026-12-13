"""Prepare the MIT-licensed mwgg/Airports dataset for the offline Swift index."""
from pathlib import Path
import json
import re
import sys
import shutil

src = Path(sys.argv[1])
out = Path(__file__).resolve().parents[1] / "apps/openflighty/Sources/Resources"
out.mkdir(exist_ok=True, parents=True)
cities = {
    "JFK": "New York", "EWR": "Newark", "LGA": "New York", "LHR": "London", "LGW": "London",
    "HND": "Tokyo", "NRT": "Tokyo", "ICN": "Seoul", "SFO": "San Francisco", "OAK": "Oakland",
    "CDG": "Paris", "LAX": "Los Angeles", "YYZ": "Toronto", "DEL": "New Delhi", "BOM": "Mumbai",
    "BLR": "Bengaluru", "DXB": "Dubai", "IST": "Istanbul", "SEA":"Seattle", "DFW":"Dallas",
    "FRA":"Frankfurt", "SIN":"Singapore", "MUC":"Munich", "AMS":"Amsterdam", "ORD":"Chicago",
    "DCA":"Washington", "IAD":"Washington", "SJC":"San Jose", "SZX":"Shenzhen",
}
points={}
for data in json.loads((src/"airports.json").read_text()).values():
    i = data.get('iata','')
    if not i or not re.fullmatch('[A-Z]{3}',i) or not data.get('tz') or not data.get('name'):
        continue
    if i in points: continue
    points[i] = dict(code=i,station=data['icao'],name=data['name'],city=cities.get(i,data.get('city') or data['name']),
                     country=data['country'],lat=round(float(data["lat"]),5),lon=round(float(data["lon"]),5),zone=data['tz'])
assert len(points) > 6000 and set(cities) <= points.keys()
(out/"Airports.json").write_text(json.dumps(sorted(points.values(),key=lambda p:p['code']),ensure_ascii=False,separators=(',',':'))+"\n")
shutil.copyfile(src/"LICENSE",out/"Airports-license.txt")
print("Prepared",len(points),"IATA airports")
