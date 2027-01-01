extends RefCounted
## Presentation only. Stable city/action IDs keep local names out of rule matching.
const Life = preload("res://scripts/city_life.gd")
const PORTS = {
	"ember": {
		"writer":"铸匠烬", "place":"赤砧工坊", "tower":"炉心灯塔", "color":"f2aa78",
		"arrival":"岸边的铁砧响了三声。铸匠们把最靠近暖墙的座位留给你。",
		"return":"老铸匠翻过铁砧，背面还刻着你上次离港的日子。",
		"vow":"愿炉边各家永不缺粮", "pledge":"我把誓词錾进了铁砧，换班的人都会读到它。",
		"beacon":"炉心的光穿过铜镜，海上的雾裂开了一道口子。",
		"envoy":"铸匠把一枚铜印分成两半，两城各执一半。", "haven":"暖墙下",
		"actions":{
			"farm":["开垦灰土梯田","我们把筛细的炉灰拌进田里。山坡上收来的第一车薯块，已经过了秤。"],
			"build":["开设铜器集市","铁匠铺把门板卸下来当货摊，第一批铜壶换回了整袋银钱。"],
			"restore":["补种炭窑林","我们在旧窑边种下赤松，拿碎瓦护住了每一株幼苗。"],
			"investigate":["调解工坊轮班","师傅们把工牌排成两行，终于给夜班的学徒也留出了歇脚的时辰。"],
			"forest":["采伐赤松换铜","木排沿着山沟送到了铜行。山坡空了一截，伐木人的账也结清了。"],
			"forge":["铆合铜盾护屏","缺口处的铜板已一块块铆紧。风从海上来，盾面只响了一声。"],
			"reveal":["揭开炉底秘藏","我们撬开祖炉的底座。失踪的光核一直垫在下面，老师傅们低下了头。"],
			"observe":["登上烟囱望海","我爬上最高的烟囱。远处海鸟拐了弯，我把那个方向画在了你的海图上。"]},
		"events":{
			"hunger":"夜班工人拿着空饭盒等在仓门口，两位师傅为最后一勺粥争了起来。",
			"unrest":"各坊把工牌堆在秤盘上，等管事来解释铜钱的去向。",
			"seed":"松林下冒出一圈可食的菌子，学徒带着篮子去了两趟。",
			"market":"邻城的船刚靠岸，码头上就响起了试敲铜锅的声音。",
			"refugees":"逃难的人借住在工棚。师傅们匀出晚饭，给他们拼了几张床。",
			"feast":"长桌从工坊一直摆到码头，学徒头一回坐上了主位。",
			"craft":"新学徒接下了一批铜扣的订单，扩建工棚又占了一小片松林。",
			"isolation":"到了换班的时候，海边那面报信的铜锣还是没响。",
			"torch":"守夜人每换一班，便在铁砧边把誓词复诵一遍。",
			"watch":"学徒用粉笔在墙上描下海平线，又给明天留了一指宽的空白。"}},
	"grove": {
		"writer":"护林人苔", "place":"鹿径树庭", "tower":"松冠灯塔", "color":"a6d898",
		"arrival":"栈道尽头垂着一束白桦皮。护林人说，进林前先学会听脚下的水声。",
		"return":"你上次踩出的浅坑里已经长满了苔藓。护林人绕开它，领你回到树庭。",
		"vow":"愿北坡的森林常青", "pledge":"白桦皮已经系在枝头，巡林人会替你传下这句话。",
		"beacon":"树冠上方升起了灯盏，枝叶的影子定在栈桥上。", "envoy":"两队护林人把界绳解下，一起在树庭结了新扣。", "haven":"桦林的树屋里",
		"actions":{
			"farm":["培育林下菌床","倒木上压了湿苔，菌盖挤挤挨挨地冒出来。晚饭可以多添一碗汤了。"],
			"build":["搭起桦皮市集","树干之间牵起桦皮棚，松脂和鹿角都找到了买家。"],
			"restore":["引泉回苔谷","堵住的泉眼通了。水顺着鹿蹄印，一路渗进干透的苔床。"],
			"investigate":["议定冬牧界线","牧人和采药人一同走过北坡，给鹿群留下了一条穿林小径。"],
			"forest":["采割灵杉树脂","树脂封进了陶罐。割过的树皮还在渗水，得给它们些日子。"],
			"forge":["编织根网护屏","我们把活根引过屏障的裂缝，细须已经在另一端扎牢了。"],
			"reveal":["揭开神木之谜","长老剥开神木的旧疤。那团被称作树心的光，原来是护城的光核。"],
			"observe":["循鹿径听风","我在树梢停了一阵。风掀开叶背，整座岛像翻过一页银白的书。"]},
		"events":{
			"hunger":"过冬的干菇只剩一串，两个营地都说那是留给孩子的。",
			"unrest":"林中各户带着被挪动的界桩，围住了树庭。",
			"seed":"松鼠埋下的坚果发了芽，循着嫩叶还找到了几捧去年的存粮。",
			"market":"树下多了几张外乡人的毯子，松脂换成了细布和钱币。",
			"refugees":"林缘来了背着孩子的旅人。我们分出菌汤，腾空了猎棚。",
			"feast":"大家围着老树传递浆果饼，连最怕生的小鹿都靠了过来。",
			"craft":"学徒开始编桦皮筐，新订单用掉了溪边一排嫩枝。",
			"isolation":"信鸦独自飞回，脚上那封信原封未动。",
			"torch":"守林人绕神木走了一圈，把仍然生效的誓词念给下一班听。",
			"watch":"有人在树庭门口挂了一串松果，用来听风向何时改变。"}},
	"tide": {
		"writer":"领航员澜", "place":"双潮港", "tower":"引潮灯塔", "color":"83d6ed",
		"arrival":"退潮钟刚响，领航员把缆绳抛上栈桥。潮汐城的议事船正等你登舷。",
		"return":"旧泊位还空着。领航员认出了你的船结，没等你喊就放下了跳板。",
		"vow":"愿双潮港的贸易长盛", "pledge":"誓词已经写进港册。往后每艘出海船，都带一份抄本。",
		"beacon":"港灯扫过暗礁，水线还在起落，码头却不再偏航。", "envoy":"双方船长交换了领航旗，约好各自收帆。", "haven":"避风坞里",
		"actions":{
			"farm":["布设浅滩蚝架","退潮时我们抬起新架，蚝壳密得看不见竹条。第一筐已送到鱼市。"],
			"build":["扩建浮桥鱼市","两艘旧驳船搭成了新市口，鱼贩站在甲板上就能成交。"],
			"restore":["修复红树林","我们拆掉废网，把红树苗插回滩涂。小鱼又钻进了根丛。"],
			"investigate":["仲裁泊位之争","船主们在潮表上轮流签名，早归的渔船终于有了靠岸的地方。"],
			"forest":["采集船肋木","造船行收下了弯木。岸上留下的树桩，正好标出今天的高潮线。"],
			"forge":["镶嵌潮镜护屏","镜片一面面转向浪尖，碎光在护屏的缺口处接成一线。"],
			"reveal":["打捞沉船光核","旧船长交出了沉船的坐标。捞起的箱子里，光核还裹着港务署的封条。"],
			"observe":["登桅测潮","我在桅顶打了个绳结，记下洋流推着群岛走过的方向。"]},
		"events":{
			"hunger":"鱼摊上只剩碎冰，岸上的人拦住了最后一辆送粮车。",
			"unrest":"水手们把桨横在码头上，请港务署公开每条船的份额。",
			"seed":"红树林里游来一群银鱼，孩子们光用竹篓就装满了半船。",
			"market":"两座城的船在半途并舷，货还没靠岸就卖完了。",
			"refugees":"一只小艇挤满了避乱的人。我们分了鱼干，把他们带进避风坞。",
			"feast":"各船端来一锅拿手的鱼汤，空碗沿着浮桥传了好几圈。",
			"craft":"船坞的学徒开始独自铺龙骨，岸边的木料又少了一排。",
			"isolation":"潮水已经转向，送信的小艇却还没回来。",
			"torch":"夜班舵手把誓词写在潮表背面，交班时一同递了过去。",
			"watch":"老水手翻过沙漏，替下一班人把望远镜擦得透亮。"}},
	"archive": {
		"writer":"守卷人祈", "place":"誓碑长廊", "tower":"藏卷灯塔", "color":"d2b4ed",
		"arrival":"长廊里的石碑一块挨着一块。守卷人递来一支笔，请你先在空白处署名。",
		"return":"守卷人没问你的名字，直接把册子翻到了你上次停笔的地方。",
		"vow":"愿此城永守和平", "pledge":"两份誓书已经誊好，一份留在长廊，一份交给城民。",
		"beacon":"塔顶的镜页依次翻开，散落在海上的地名重新连成了一张图。", "envoy":"两城的书记各抄一份休战书，当众核对了日期。", "haven":"碑廊的石拱下",
		"actions":{
			"farm":["复种古谱谷种","照着残页里记的节气下种，失传的黑谷又装满了量斗。"],
			"build":["重开抄本书市","藏家把旧抄本摊在长廊下，连夹在书里的干花也有人出价。"],
			"restore":["复育碑林古柏","我们按旧图补齐了缺株。等树长高，碑文就能少晒些日头。"],
			"investigate":["核对失地契书","两家人的地契原是同一张纸裁成的。拼好骑缝印，争了三年的事就了结了。"],
			"forest":["采制拓碑纸料","造纸坊收走了构树皮，拓工们有纸用了。溪边还剩几株老树。"],
			"forge":["重刻护屏铭文","我用旧拓片对齐裂口，刻工补上了遗失的那几笔。"],
			"reveal":["解封失誓者名册","被抹去的名字重见天日。藏在书脊里的光核，也终于回到了屏障上。"],
			"observe":["校订群岛海图","我把新海图蒙在旧图上。透过纸背，能看见这座城走过的路。"]},
		"events":{
			"hunger":"仓册上的余粮够吃三日，掀开盖子，却只够分一顿。",
			"unrest":"请愿书沿石阶一直铺到门口，每页下面都按满了手印。",
			"seed":"古柏下长出了野麦，守卷人照着草木图谱认出了它。",
			"market":"外城书商带来一船空白纸，抄本铺终于又能接单。",
			"refugees":"流亡者随身只带着一份族谱。我们分出干粮，把他们的名字补进了户册。",
			"feast":"大家照旧食谱重做了一桌家宴，席间还找出了两个抄错的字。",
			"craft":"学徒刻出了第一块整版，印坊为新订单又添了几架木柜。",
			"isolation":"寄出去的公函都没有回音，信架上只剩写着日期的木牌。",
			"torch":"小抄手念完了誓书，老人一字不差地接出了落款。",
			"watch":"今晚值守的人在页边添了一幅小画，画的是岛影和一尾鲸。"}},
	"grain": {
		"writer":"掌仓人穗", "place":"长风磨坊", "tower":"金穗灯塔", "color":"f4cf79",
		"arrival":"一阵麦香先于欢迎的人群抵达。掌仓人把一把新麦放进你的掌心。",
		"return":"磨坊门框上多了一道刻痕。掌仓人说，那是你走后最高的一次收成。",
		"vow":"愿每户都留有过冬的粮食", "pledge":"我会把这句话印在每一张出仓的粮票上。",
		"beacon":"金光从风车叶片间穿过，岛岸在海图上落了钉。", "envoy":"双方把量斗搁在田埂上，约定先让争地歇三轮。", "haven":"谷仓的厚墙内",
		"actions":{
			"farm":["抢收金穗麦田","赶在海风转向前，最后一捆麦子也上了车。孩子们在车后拾穗。"],
			"build":["开办谷物集市","各村把量斗校成了一样大，外地商人也肯来交割了。"],
			"restore":["栽种防风林带","我们挨着田埂栽了一排榆树。风再来时，表土就留得住了。"],
			"investigate":["重分水渠时辰","上游村交出了夜间的闸钥匙。下游人守到半夜，终于等到了水。"],
			"forest":["伐木修造风车","木匠收下榆木，新叶片一转起来，磨坊的订单就排到了村口。"],
			"forge":["架设风轮护屏","四座风轮接上同一根长轴，转一圈，屏障就亮上一截。"],
			"reveal":["揭开空仓的秘密","我们挪开假仓底，露出了被当作抵押的光核。领过空粮票的人一眼就认出了封签。"],
			"observe":["登风车看麦浪","我从风车顶往下看，麦浪向东，岛却沿着另一道水纹走。"]},
		"events":{
			"hunger":"掌仓人刮遍了量斗的四角，排在末尾的人还是空着手。",
			"unrest":"佃户把磨盘推到议事厅前，要求重算每袋麦子的抽成。",
			"seed":"林带挡住了咸风，地头原本瘪下去的麦穗又鼓了起来。",
			"market":"邻城的面包师包下半个磨坊，连麦麸也一并买走。",
			"refugees":"邻城来的农人带着一身泥。大家分出面饼，给他们留了几张铺位。",
			"feast":"第一炉新麦面包切成薄片，从田头一路分到田尾。",
			"craft":"木匠带徒弟做出了新筛床，磨坊后面的榆树又少了几棵。",
			"isolation":"驮着面粉的信船没能如期回来，磨坊门口的订单无人来取。",
			"torch":"掌仓人对着誓词点过粮袋，夜巡的人便在仓门上画了一个圈。",
			"watch":"看田人把一根麦秆插在窗缝里，好听清夜风转向的时刻。"}},
	"mist": {
		"writer":"守铃人纱", "place":"回声哨所", "tower":"穿雾灯塔", "color":"9edbd0",
		"arrival":"看不清岸时，先听见了三声铃。守铃人循着你的回声把船引进港湾。",
		"return":"你照记忆敲了两下船舷。雾里立刻回了一声，还是上次那个人。",
		"vow":"愿雾中的家园不再漂移", "pledge":"我把誓词编进了铃谱。即使看不清路，大家也能听到它。",
		"beacon":"最后一重雾幕散开。守铃人第一次看清了自己每天引船经过的海峡。", "envoy":"两边的哨所对过铃声，撤下了争地上的岗旗。", "haven":"背风的哨洞里",
		"actions":{
			"farm":["铺设集露菜畦","网眼里的露珠落进畦沟，盐雾下也能摘到一篮嫩菜了。"],
			"build":["开辟铃渡夜市","摊主们各挂一只不同音色的铃。闭着眼睛，也能找到卖盐的铺子。"],
			"restore":["封育雾谷水苔","我们把靴印深的几条路封了起来。水苔慢慢盖住了露出的石头。"],
			"investigate":["查清错铃疑案","两座哨所的铃谱差了一拍。值夜人对过时辰，放走了被误认的船夫。"],
			"forest":["采制雾杉香材","雾杉片捆成小包卖给远航客，林间留下的空隙已经能透进天光。"],
			"forge":["校准回声护屏","我让各哨依次鸣铃。最后一道回声落定，屏障的裂缝合拢了一段。"],
			"reveal":["公开禁航区密图","禁航线围着的并非暗礁。守铃人交出密图，引船取回了藏在雾中的光核。"],
			"observe":["循铃辨认航向","我蒙住眼听了三次回声，把岛岸的方向添在铃谱旁。"]},
		"events":{
			"hunger":"放饭的铃声只响了一半，后面的人便知道锅已见底。",
			"unrest":"各哨不约而同停了铃，等着议事厅解释失踪的补给。",
			"seed":"雾谷的水苔蓄足了淡水，菜畦里又多摘了几篮豆荚。",
			"market":"远船循着铃声找到了夜市，带走了最后一箱香材。",
			"refugees":"求救铃从雾里传来。我们把避难的人领进哨所，分给他们热汤。",
			"feast":"每端上一盘菜，孩子便敲一下铃。今晚谁也没数清响了几回。",
			"craft":"制铃的学徒开了新铺，做铃槌用去了谷口几棵雾杉。",
			"isolation":"回声哨所敲完了整段问候，雾外连一声短铃也没传来。",
			"torch":"各哨依次回铃，确认誓约仍有人守着。",
			"watch":"守铃人把耳朵贴在木柱上，记下了潮声最轻的时辰。"}}
}

static func port(c: Dictionary) -> Dictionary:
	return PORTS.get(c.id, {"writer":"城中信使","place":c.name,"tower":"海岸灯塔","color":"e2bd79",
		"arrival":c.lore,"return":c.lore,"vow":"愿此城永不缺粮","pledge":"誓词已经传遍全城。",
		"beacon":"灯光照亮了海面。","envoy":"两城使者交换了休战书。","haven":"城门内","actions":{},"events":{}})

static func action(c: Dictionary, spec: Dictionary) -> Dictionary:
	var local = port(c)
	var entry = local.actions.get(spec.id,[spec.name,"城民已办妥此事。"])
	var result = spec.duplicate()
	result.name = entry[0]
	result.place = "%s · %s · %s" % [c.name,local.place,spec.name]
	result.reply = entry[1]
	return result

static func dispatch(config: WorldConfig, before: Dictionary, after: Dictionary) -> Dictionary:
	# Freeze the letter before migration, further oaths or beacon payments can
	# change the reader's context. The actual action city is recorded by rules.
	var order = after.lastAction
	var c = WorldRules.city(after,order.city)
	var old = WorldRules.city(before,order.city)
	var local = port(c)
	var note = {"turn":after.turn, "writer":local.writer, "city":c.name, "title":"", "reply":"", "event":"", "net":"", "destination":""}
	if order.action == "mediate":
		var other = WorldRules.city(after,order.targetId)
		note.title = "与%s议和" % other.name
		note.reply = "%s%s与%s从第%d轮到第%d轮停战，期间也暂停彼此的贸易。" % [local.envoy,c.name,other.name,after.turn,after.turn+WorldRules.TRUCE_TURNS-1]
	else:
		var spec = action(old,CityEconomy.spec(config,order.action))
		note.title = spec.name
		note.reply = spec.reply
	for event in after.events:
		note.event = event.text
		for definition in config.events:
			if definition.title == event.name:
				note.event = local.events.get(definition.id,event.text)
				if definition.id == "watch":
					var watches = {
						"ember":"晚班散了，学徒把最后一把锤子挂回墙上。海风吹得铜片轻轻作响。",
						"grove":"树庭下铺着一层新落的松针。巡林人沿着昨夜的鹿蹄印走了一圈。",
						"tide":"回港的水手把缆绳盘成八字，好让明早出海的人一拉就开。",
						"archive":"守卷人把今天的潮痕拓在纸上，夹进你的航记里。",
						"grain":"风车慢下来了。看仓人拍净衣角的麦粉，把钥匙交给下一班。",
						"mist":"雾重起来了。岸边的小铃一只接一只响过，巡夜人都已就位。"}
					if after.turn % 2 == 0:
						note.event = watches.get(c.id,note.event)
				break
	var changes: Array[String] = []
	for key in CityEconomy.RESOURCE_NAMES:
		var delta = c[key] - old[key]
		if delta != 0:
			changes.append("%s%+d" % [CityEconomy.RESOURCE_NAMES[key],delta])
	note.net = "    ".join(changes) if not changes.is_empty() else "各项收支相抵"
	note.signs = []
	if old.barrier < 6 and c.barrier >= 6:
		note.signs.append("六座基座连成了光幕。从今往后，混沌再也伤不了这片土地。")
	elif c.barrier > old.barrier:
		note.signs.append("圣光基座亮起了%d座，还差%d座。" % [c.barrier,6-c.barrier])
	if after.get("erosion",{}).has(c.id):
		var loss = after.erosion[c.id]
		note.signs.append("混沌越过了岸边，生态−%d（守护前）。" % loss if loss else "混沌已经侵入，岸边的草木尽数枯萎。")
	if old.oath != null:
		var active = WorldRules.oath_active(old)
		var key = old.oath.type
		if active:
			var parts: Array[String] = []
			if after.protectedAmount > 0:
				parts.append("守住了%d点%s" % [after.protectedAmount,WorldRules.METRICS[key]])
			if after.maintenance > 0:
				parts.append("消耗1点" + WorldRules.METRICS[WorldRules.oath_fee(key)])
			if not parts.is_empty():
				note.signs.append("誓火" + "，".join(parts) + "。")
		if active != WorldRules.oath_active(c):
			var condition = old.oath.condition
			note.signs.append("誓火暂熄，%s恢复至%d即可重燃。" % [WorldRules.METRICS[condition.metric],condition.min] if active else "誓火重新燃起，下轮起恢复守护。")
	if not after.ended or c.barrier >= 6:
		var sight = street_news(old,c)
		if not sight.is_empty():
			note.signs.append(sight)
	if after.current != order.city:
		var next = WorldRules.city(after,after.current)
		note.destination = next.name
		note.first_visit = next.visits == 1
		note.arrival = port(next).arrival if next.visits == 1 else port(next).get("return")
	return note

# One visible change per letter, with hardship taking precedence over a festival.
static func street_news(old: Dictionary, c: Dictionary) -> String:
	var hardship = {"food":"粮袋见底了，田边只剩几根支架。","peace":"议事厅升起了红旗，街上的行人少了。","ecology":"水塘见了底，岸边只剩些干枝。","trade":"摊主收起了市集的遮篷。"}
	var recovery = {"food":"仓里又有粮袋可搬了。","peace":"议事厅撤下红旗，街上又有人走动了。","ecology":"塘里重新蓄起了水，树苗也冒出了新叶。","trade":"摊主重新撑起了遮篷。"}
	var plenty = {"trade":"码头上堆起了货箱，商贩们挂起了彩旗。","food":"粮袋码成了垛，田边都快放不下了。","ecology":"林间开满了细小的花。","peace":"街坊在议事厅前拉起了彩带。"}
	for key in hardship:
		if Life.band(key,old[key]) > 0 and Life.band(key,c[key]) == 0:
			return hardship[key]
	if WorldRules.event_matches("feast",c,{}) and not WorldRules.event_matches("feast",old,{}):
		return "仓里有余粮，街坊们在议事厅前挂起了节灯。"
	for key in recovery:
		if Life.band(key,old[key]) == 0 and Life.band(key,c[key]) > 0:
			return recovery[key]
	for key in plenty:
		if Life.band(key,old[key]) < 2 and Life.band(key,c[key]) == 2:
			return plenty[key]
	return ""

static func fate(c: Dictionary, outcome: String) -> String:
	var local = port(c)
	if outcome == "已衰败":
		return "%s最后的灯火熄灭了，混沌已经漫过%s。" % [local.place,local.haven]
	if outcome == "待修复":
		return "我们在%s守着基座。还差%d座，等你再次靠岸。" % [local.place,6-c.barrier]
	var line = "%s的灯还亮着，混沌停在了光幕外。" % local.place
	line += "我们正分着剩下的口粮。" if Life.band("food",c.food)==0 else "仓里还有余粮。"
	line += "街坊仍有争执。" if Life.band("peace",c.peace)==0 else "守夜的人轮流换班。"
	line += "商铺大都关了门。" if Life.band("trade",c.trade)==0 else "小贩们又支起了摊。"
	return line + ("岸边林地还要补种。" if Life.band("ecology",c.ecology)==0 else "林子里又有了鸟声。")

static func history_line(entry: Dictionary, notes: Dictionary) -> String:
	var note = notes.get(entry.turn,{})
	if not note.is_empty():
		if entry.kind == "行动":
			return "%s · %s　%s" % [note.city,note.title,note.reply]
		if entry.kind == "市民事件" and not note.event.is_empty():
			return "%s · %s" % [note.city,note.event]
		if entry.kind == "屏障结果":
			return "%s · %s　屏障 %d/6，安定 %d，粮食 %d。" % [note.city,entry.result.title,entry.result.barrier,entry.result.peace,entry.result.food]
		if entry.kind == "迁城":
			return "从%s启航，%s%s。%s" % [note.city,"初访" if note.first_visit else "重返",note.destination,note.arrival]
	return entry.text
