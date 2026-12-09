extends RefCounted
const Species=preload("res://fishing/expansion.json")
# Body depth, girth, tail notch, snout, dorsal height, dorsal arrangement.
const PROFILES={
	"grouper":[.22,.112,.12,.86,.11,"spines"],"snapper":[.198,.083,.45,1.06,.105,"spines"],
	"drum":[.158,.104,.16,1.0,.085,"divided"],"gadoid":[.134,.081,.38,1.04,.105,"three"],
	"flatfish":[.255,.035,.16,.89,.048,"fringe"],"hake":[.104,.071,.24,1.17,.085,"long"],
	"chinook":[.161,.099,.35,1.04,.10,"adipose"],"sockeye":[.149,.082,.52,.92,.095,"adipose"],
	"coho":[.147,.086,.38,1.00,.085,"adipose"],"trout":[.139,.083,.22,.93,.09,"adipose"],
	"clupeid":[.136,.066,.73,.92,.085,"single"],"anchovy":[.093,.049,.68,1.11,.064,"single"],
	"snoek":[.087,.053,.68,1.30,.08,"finlets"],"scombrid":[.111,.069,.89,1.17,.092,"finlets"],
	"amberjack":[.168,.082,.86,1.0,.093,"sickle"],"scad":[.137,.069,.91,.96,.072,"sickle"],
	"milkfish":[.155,.076,.91,.90,.112,"single"]}
static func form(name:String)->Array:
	var data:Dictionary=Species.data.species[name]
	var row:Array=PROFILES[data.shape].duplicate()
	match name:
		"Pacific halibut":row[0]=.24;row[2]=.29
		"Red grouper":row[0]=.238;row[3]=.94
		"Saithe":row[0]=.121;row[2]=.59
		"Chilean hake":row[0]=.119;row[3]=1.09
		"Peruvian anchoveta":row[0]=.103;row[2]=.78
	return row
static func polygon(points:String,color:String)->String:
	return '<polygon points="%s" fill="%s"/>'%[points,color]
static func artwork(name:String,cooked:bool)->Image:
	var f:Dictionary=Species.data.species[name];var form_data:=form(name)
	var deep:float=form_data[0]*335.;var mid:=100.;var top:=mid-deep;var bottom:=mid+deep*.82
	var snout:float=331.+(form_data[3]-1.)*36.;var root_y:=mid-deep*.64
	var fork:float=24.+float(form_data[2])*46.
	var back:String="#754b32" if cooked else "#"+str(f.colors[0])
	var flank:String="#b47745" if cooked else "#"+str(f.colors[1])
	var fin_color:="#835439" if cooked else "#"+Color(back).lerp(Color(flank),.34).to_html(false)
	var body:='M 66 100 C 104 90 148 %f 215 %f C 260 %f 291 %f %f 93 Q %f 99 %f 103 Q 310 124 282 %f C 233 %f 163 %f 117 116 Q 87 110 66 106 Z'%[top+4,top,top,top+10,snout,snout+4,snout,bottom-5,bottom+3,bottom]
	var defs:='<defs><linearGradient id="silk" x1="0" x2=".2" y1="0" y2="1"><stop stop-color="%s"/><stop offset=".52" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient><clipPath id="body"><path d="%s"/></clipPath></defs>'%[back,flank,"#b08b57" if cooked else "#"+Color(flank).lightened(.16).to_html(false),body]
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="376" height="195" viewBox="0 0 350 195">'+defs
	svg+=polygon("81,99 59,88 13,62 %f,101 17,139 67,111 82,107"%fork,fin_color)
	var fins:String=form_data[5]
	if fins=="three":
		for x:float in [135.,182.,228.]:svg+=polygon("%f,%f %f,%f %f,%f"%[x-23,top+20,x+6,top-10,x+18,top+14],fin_color)
	elif fins=="fringe":
		svg+='<path fill="%s" d="M78 96 Q155 %f 237 %f L291 %f Q155 %f 78 108 Q167 %f 275 %f Q143 %f 78 107Z"/>'%[fin_color,top-17,top-6,top+13,top+16,bottom+22,bottom-5,bottom-8]
	elif fins=="spines" or fins=="divided":
		var pts:="111,92"
		for i in 10:
			var x:=133+i*11;var y:=top+8+absf(i-7)*1.5
			pts+=" %d,%f %d,%f"%[x,y,x+6,y-12.]
		svg+=polygon(pts+" 250,85",fin_color)
	else:
		svg+=polygon("141,84 181,%f 211,%f 224,84"%[top-2,top-float(form_data[4])*165.],fin_color)
		if fins=="adipose":svg+=polygon("115,89 131,%f 138,84"%(top+7),fin_color)
		if fins=="finlets" or fins=="sickle":
			for i in range(6 if fins=="finlets" else 2):
				var x:=89.+i*9
				svg+=polygon("%f,94 %f,%f %f,91"%[x,x+10,88.-i*2,x+12],fin_color)
		if fins=="long":svg+=polygon("95,96 122,78 167,%f 181,86"%(top-3),fin_color)
	svg+=polygon("106,111 145,%f 151,%f 187,124"%[bottom+10,bottom-2],fin_color)
	svg+='<path d="%s" fill="url(#silk)"/><g clip-path="url(#body)">'%body
	var rng:=RandomNumberGenerator.new();rng.seed=name.hash()
	for i in 320:
		var x:=rng.randf_range(85,326);var y:=rng.randf_range(top,bottom)
		svg+='<path d="M%.1f %.1f q1.3 1.3 2.8 -.2" fill="none" stroke="#e7cf9c" stroke-opacity=".18" stroke-width=".75"/>'%[x,y]
	match str(f.mark):
		"spots","fleck","mottle","tailspots","upperdots","rose":
			for i in range(75 if f.mark in ["spots","mottle"] else 45):
				svg+='<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" opacity=".67"/>'%[rng.randf_range(76,320),rng.randf_range(top,mid+10 if f.mark in ["spots","fleck","mottle"] else mid-4),rng.randf_range(1.3,3.7),rng.randf_range(1.1,2.9),"#a65748" if f.mark=="spots" else "#554e39" if f.mark=="mottle" else "#ddd0ae" if f.mark=="fleck" else "#334447"]
		"thumb":svg+='<ellipse cx="238" cy="84" rx="11" ry="13" fill="#323735"/>'
		"tailspot":svg+='<circle cx="96" cy="99" r="7" fill="#403c31"/><circle cx="97" cy="99" r="3" fill="#302c28"/>'
		"bars":
			for i in 17:svg+='<path d="M%d %f q-5 14 3 29" stroke="#315354" fill="none" stroke-width="2.8"/>'%[100+i*10,top+3.]
		"dotline","scutes":
			for i in 16:svg+='<ellipse cx="%d" cy="%f" rx="2.1" ry="1.6" fill="#5c6c67"/>'%[106+i*10,96.-sin(i*.21)*8.]
	if f.mark in ["lateral","yellowstripe","rose","band","scutes"]:
		var color:String={"lateral":"#dfd5b6","yellowstripe":"#d3b245","rose":"#c78383","band":"#596a71","scutes":"#c2b678"}[f.mark]
		svg+='<path d="M75 102 Q153 102 197 93 T303 91" fill="none" stroke="%s" opacity=".84" stroke-width="%d"/>'%[color,6 if f.mark=="rose" else 3]
	if cooked:
		for i in 5:svg+='<path d="M%d %f l15 %f" stroke="#42291c" opacity=".88" stroke-width="6.4"/>'%[103+i*40,top-4,deep*2.1]
	svg+='</g><path d="M266 82 Q247 100 263 117" fill="none" stroke="%s" opacity=".65" stroke-width="1.6"/>'%back
	svg+=polygon("246,103 228,115 202,122 217,112",fin_color)
	svg+='<circle cx="293" cy="%f" r="5" fill="#cab67d"/><circle cx="294" cy="%f" r="2.7" fill="#20292b"/>'%[mid-deep*.32,mid-deep*.32]
	if fins=="fringe":svg+='<circle cx="283" cy="%f" r="3.3" fill="#353829"/>'%(mid-deep*.46)
	svg+='<path d="M%f 103 q-8 3 -16 1" fill="none" stroke="%s" stroke-width="1.6"/></svg>'%[snout,back]
	var picture:=Image.new()
	if picture.load_svg_from_string(svg)!=OK:return null
	return picture
