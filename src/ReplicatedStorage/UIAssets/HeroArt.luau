--!strict
--[[
	Human sprite parts on a 24x24 canvas, facing right. Each part is { x, y, rows }.
	Letters are palette slots (see Palette in SpriteArt):
		p P q  primary, light, dark      w W v  secondary, light, dark
		s S t  skin                      h H j  hair
		l L    trousers                  f      shoes
		k black  z charcoal  x white  X pale grey  g G d metal  b B n wood
		y Y gold  o orange  r R red  e E green  c C cyan  u U blue  m M violet
	The outline is added automatically.
	hat.cover hides hair above that row (24 hides all of it).
]]
local AnimeArt = require(script.Parent.AnimeArt)
local HeroArt = {}

HeroArt.head = { 7, 4, [[
.ssssssss.
ssSSssssss
sSSsssssss
ssssssssss
sssskssksS
sssskssksS
tsssssssss
.ttsssttt.]] }

HeroArt.hair = {
	short = { 6, 3, [[
..hhhhhhhh..
.hhhHHHhhhh.
.hhhhhhhhhhh
.hhhjhhjhhh.
.hhj......j.
.hj.........]] },
	spiky = { 5, 1, [[
...h..hh..h...
..hhhhhhhhhh..
.hhhhHHhhhhhh.
..hhHHhhhhhhhh
.hhhhhhhhhhhh.
hhhhjhhjhhjh..
..hhj.........
.hhj..........]] },
	long = { 6, 3, [[
..hhhhhhhh..
.hhhHHHhhhh.
hhhhhhhhhhhh
hhhhjhhhhjhh
hhhj......j.
hhj.........
hhj.........
hhj.........
hhhj........
hhhh........
.hhh........
.hhj........
..j.........]] },
	bun = { 6, 1, [[
..hhHhh.....
..jhhhj.....
..hhhhhhhh..
.hhhHHHhhhh.
.hhhhhhhhhhh
.hhjhhhhjhh.
.hhj......j.
.hj.........]] },
	afro = { 4, 1, [[
....hhhhhhh.....
..hhhhhhhhhhh...
.hhhhHHHhhhhhh..
.hhhHHhhhhhhhhh.
hhhhhhhhhhhhhhh.
hhhhhjhhhjhhhhhh
hhhhj......jhhh.
hhhj.........hh.
.hhj............
..hhj...........]] },
	mohawk = { 6, 1, [[
....hhhhh...
...hhHHhhh..
...hhHhhhh..
...hhhhhhh..
.j..hhhhh.j.
.jj.......j.
.j..........]] },
	ponytail = { 3, 3, [[
.....hhhhhhhh..
.hh.hhhHHHhhhh.
hhhhhhhhhhhhhhh
hhhhhhjhhhhjhh.
hhj.hhj......j.
hhj.hj.........
.hhj...........
.hhj...........
..hj...........]] },
	curly = { 5, 2, [[
...hh.hhh.hh..
..hhhhhHhhhhh.
.hhHHhhhHHhhhh
.hhhhhhhhhhhhh
hhhhjhhjhhjhhh
hhhj.j..j..jhh
.hhh........j.
.hhj..........
..hj..........]] },
	bob = { 5, 3, [[
...hhhhhhhh...
..hhhHHHhhhh..
.hhhHhhhhhhhh.
.hhhhhhhhhhhh.
.hhhj.....jhh.
.hhj.......hh.
.hhj.......hh.
.hhhj.....jhh.
..hh.......h..]] },
	swept = { 6, 2, [[
......hhhhh..
..hhhhhhHHhhh
.hhhhHHHhhhhh
.hhhhhhhhhhh.
.hhhhhhhhj...
.hhhj........
.hj..........]] },
	braids = { 5, 3, [[
...hhhhhhhh...
..hhHhhHhhhh..
.hhhhhhhhhhhh.
.hhhjhhhjhhhh.
.hhj.......jh.
.hh........hh.
.hj.........j.
.hh........hh.
.jh........jh.
.hh........hh.
.jh...........
..w...........]] },
} :: { [string]: { any } }

HeroArt.hat = {
	cap = { 6, 2, [[
..pppppppp......
.pPPpppwwpp.....
.ppppppwwppp....
.qqqqqqqqqqqpppp
............qqqq]], cover = 6 },
	hardhat = { 5, 1, [[
....yyyyyy.....
..yyYYyyyyyy...
..yYYyyyyyyy...
..yyyyyyyyyy...
.yyyyyyyyyyyyy.
.oooooooooooooo]], cover = 6 },
	wizard = { 4, 1, [[
.......ppp......
......pPpp......
.....pPppp......
....ppppppp.....
...wwwwwwwww....
ppppppppppppppp.]], cover = 6 },
	crown = { 7, 1, [[
y...yy...y
yy.yYYy.yy
yyYyrryyyy
yYYyyyyyoo]], cover = 4 },
	knight = { 6, 1, [[
.pp..........
pppGGGGGGG...
.ppGGGGGGGG..
.GGGGGGGGGGg.
.GGGGGGGGGGg.
.GgggggggggG.
.GgkkkkkkkkG.
.GgkxkkxkkkG.
.GGggggggggG.
.gGGgkgkgkg..
..gggggggg...]], cover = 24 },
	ninja = { 4, 3, [[
....pppppppp..
...pPPppppppp.
...pppppppppp.
wwwwwwwwwwwwww
w..ppp........
.w.ppp........
...ppp........
...pppppppppp.
....qpppppppp.]], cover = 24 },
	pirate = { 4, 1, [[
....zzzzzzzz....
..zzzzzxxzzzzz..
.zzzzzzxxzzzzzz.
zzyyyyyyyyyyyyzz
.zz..........zz.]], cover = 5 },
	headband = { 5, 6, [[
..ppppppppppp
.pp..........
pp.p.........
p............]] },
	halo = { 8, 0, [[
.YYYYYY.
Y......y
.yyyyyy.]] },
	horns = { 4, 1, [[
x..............x
xx............xx
xXx..........xXx
.XXx........xXX.
..XXd......dXX..]] },
	chef = { 6, 1, [[
..xxx.xxxx...
.xxxxxxxxxxx.
.xXxxxxxxxXx.
..xxXxxxxxx..
..XXXXXXXXX..
..xxxxxxxxx..]], cover = 6 },
	police = { 6, 2, [[
..UUUUUUUUU...
.UuuuuyuuuuU..
.UuuuyyyuuuU..
..kkkkkkkkkk..
......zzzzzzzz]], cover = 6 },
	firehat = { 4, 1, [[
......yyrr......
....rrryyyrr....
...rRRryyyrrr...
...rRrrryrrrr...
..rrrrrrrrrrrr..
ddddddddddddddd.]], cover = 6 },
	space = { 5, 2, [[
...xxxxxxxx...
..xxxxxxxxxx..
.xxx......xxx.
.xx........xx.
.xx.......Cxx.
.xX........Xx.
.xX........xx.
.xX........xx.
.xxX......Xxx.
..xxxxxxxxxx..]], cover = 4 },
	headphones = { 5, 2, [[
...zzzzzzzz...
..z........z..
.z..........z.
.z..........z.
.p..........p.
ppp........ppp
pPp........pPp
ppp........ppp
.p..........p.]] },
	antenna = { 7, 0, [[
.r.....r..
.g.....g..
..g...g...
..g...g...]] },
	beret = { 5, 2, [[
.....q........
..ppppppppp...
.pPPpppppppp..
.ppppppppppp..
..qqqqqqqqqq..]], cover = 5 },
	laurel = { 6, 5, [[
E.e.E.e.E.e.
eeeeeeeeeeee]] },
	hood = { 5, 2, [[
...ppppppppp..
..pPPppppppppp
.pPppppppppppp
.ppppqqqqqqqpp
.pppq.......q.
.ppq..........
.ppq..........
.ppq..........
.pppq.........
..pppq........]], cover = 24 },
	tophat = { 5, 1, [[
...zzzzzzzz...
...zdzzzzzz...
...zzzzzzzz...
...rrrrrrrr...
.zzzzzzzzzzzz.]], cover = 5 },
	grad = { 4, 1, [[
......zzz.......
...zzzzzzzzz....
zzzzzzzzzzzzzzz.
..zzzzzzzzzzz.y.
...zzzzzzzzz..y.
..............yy]], cover = 5 },
	visor = { 7, 7, [[
zzzzzzzzzzz
zzcCCCxCCCz
..zccccccz.]] },
	bandana = { 4, 3, [[
....pppppppp...
...pPppwpppwpp.
...ppwpppwppppp
.qqqqqqqqqqqqqq
pp.............
p.p............]], cover = 6 },
	miner = { 5, 1, [[
....yyyyyy.....
..yyYYyyyggg...
..yYYyyygGxCg..
..yyyyyyygCCg..
.yyyyyyyyyggyy.
.oooooooooooooo]], cover = 6 },
	feather = { 5, 1, [[
.r...........
.rr..........
.rRr.........
..rxr........
...xr........
..pwpwpwpwpwp]] },
	cowl = { 6, 1, [[
..q.......q.
..pq.....qp.
..ppppppppp.
.pPPpppppppp
.ppppppppppp
.ppppppppppp
.ppppppppppp
.ppppxppxppp
.ppppxppxppp
.pp.........
..p.........]], cover = 24 },
	mitre = { 7, 1, [[
....ww....
...wyyw...
..wwyyww..
.wyyyyyyw.
.wwwyywwwv
.yyyyyyyyy]], cover = 6 },
} :: { [string]: any }

HeroArt.top = {
	tee = { 6, 12, [[
..pppPPppp..
.pppppppppp.
ppqppppppqpp
ss.pppppp.ss
ss.pppppp.ss
...qqqqqq...]] },
	jersey = { 6, 12, [[
..pppwwppp..
.pppppppppp.
wwqpwwwwpqww
ss.pwppwp.ss
ss.pwwwwp.ss
...wwwwww...]] },
	suit = { 6, 12, [[
..ppxwwxpp..
.pppxwwxppp.
ppqppwwppqpp
pp.ppwwpp.pp
ss.ppkppp.ss
...pppppp...]] },
	robe = { 6, 12, [[
..ppwwwwpp..
.ppppwwpppp.
ppqppwwppqpp
pp.ppwwpp.pp
ww.ppwwpp.ww
s..pppppp..s]] },
	armor = { 6, 12, [[
.GGpPPPPpGG.
GGgpPPPppgGG
ggqpppwppqgg
gg.ppwwpp.gg
ss.qppppq.ss
...dyyyyd...]] },
	coat = { 6, 12, [[
..ppwwwwpp..
.pppxwwxppp.
ppqppwwppqpp
pp.ppwwpp.pp
ss.ppwwpp.ss
..pppwwppp..]] },
	vest = { 6, 12, [[
..ppxxxxpp..
.xppxxxxppx.
xXqpxxxxpqXx
ss.ppxxpp.ss
ss.ppxxpp.ss
...ppwwpp...]] },
	hoodie = { 6, 12, [[
.qppppppppq.
.ppqxppxqpp.
ppqpxppxpqpp
pp.pppppp.pp
ss.pqqqqp.ss
...wwwwww...]] },
	gi = { 6, 12, [[
..pppsspPp..
.ppppwspppp.
ppqpppwppqpp
ss.pppppp.ss
ss.wwwwww.ss
...ppwwpp...]] },
	uniform = { 6, 12, [[
..ppwwwwpp..
.yppppppppy.
ppqpyppppqpp
pp.ppyppp.pp
ss.kkyykk.ss
...pppppp...]] },
	space = { 6, 12, [[
..xxxxxxxx..
.xxxppppxxx.
xxXxpwrpxXxx
xx.xxxxxx.xx
pp.XxxxxX.pp
...pppppp...]] },
	overalls = { 6, 12, [[
..wpwwwwpw..
.wwpwwwwpww.
wwvppppppvww
ss.pyppyp.ss
ss.pppppp.ss
...pppppp...]] },
	tunic = { 6, 12, [[
..ppwwwwpp..
.pppPwwPppp.
ppqpPPPppqpp
ss.pppppp.ss
ss.bbybbb.ss
..pppppppp..]] },
	apron = { 6, 12, [[
..ppwwwwpp..
.pppwwwwppp.
ppqwwwwwwqpp
ss.wwwwww.ss
ss.wvvvvw.ss
...wwwwww...]] },
} :: { [string]: { any } }

-- Tops whose trousers match the jacket.
HeroArt.matching = { suit = true, uniform = true, gi = true, robe = true, space = true, overalls = true } :: { [string]: boolean }

HeroArt.legs = {
	pants = { 8, 18, [[
llllllll.
lll..lll.
LLL..LLL.
ffff.ffff]] },
	shorts = { 8, 18, [[
llllllll.
lll..lll.
sss..sss.
ffff.ffff]] },
	robe = { 7, 18, [[
.pppppppp.
pppppppppp
pppqppqppp
wwwwwwwwww]] },
} :: { [string]: { any } }

HeroArt.face = {
	beard = { 7, 9, [[
h.........
hh..hhhhhh
.hhhhhtthh
..jhhhhhh.]] },
	mustache = { 10, 10, [[
hhhhhhh
h.....h]] },
	bigbeard = { 7, 9, [[
h.........
hhh.hhhhhh
hhhhhtthhh
.hhhhhhhhh
..hhHhhhhh
...hhhhhh.
....jhhj..]] },
	glasses = { 9, 7, [[
.zzzzzzz
zzCxzCxz
.zCCzCCz
..zzzzz.]] },
	shades = { 8, 8, [[
kkkkkkkkk
..kzx.kzx]] },
	mask = { 9, 10, [[
wwwwwwww
vwwwwww.]] },
	eyepatch = { 7, 6, [[
kk........
..kk......
...kkk....
...kkk....]] },
	paint = { 9, 7, [[
.pppppp.
........
........
pp...pp.]] },
} :: { [string]: { any } }

HeroArt.back = {
	cape = { 3, 12, [[
....wwwwwwwwww.
...wwwwwwwwwwww
..wwWwwwwwwwwww
..wWwwwwwwwwww.
.wWwwwwwwwwww..
.vwwwwwwwwwww..
.vwwwwwwwwww...
vvwwwwwwwwww...
vvvvwwwwww.....]] },
	wings = { 1, 8, [[
x....................x
xxx................xxx
xxxx..............xxxx
Xxxxx............xxxxX
xXxxxx..........xxxxXx
.xXxxxx........xxxxXx.
..xXxxx........xxxXx..
...xXxx........xxXx...
....xxx........xxx....]] },
	pack = { 2, 12, [[
..bbbb
.bBBbb
.bBBbb
.bnnbb
.bBBbb
..bbbb]] },
	quiver = { 2, 8, [[
r.x...
.r.xr.
..x.x.
.bbbb.
.bBbb.
..bBbb
..bBbb
...bbb
...bbb]] },
	tank = { 2, 11, [[
..gG..
.gGgg.
.gGgg.
.gGgg.
.gddg.
.gGgg.
..gg..]] },
} :: { [string]: { any } }

local function pole(top: string, x: number, y: number, col: number, len: number, c: string): { any }
	return { x, y, top .. string.rep("\n" .. string.rep(".", col) .. c, len) }
end

HeroArt.held = {
	basketball = { 17, 13, ".oooo.\noonnoo\nnnnnnn\noonnoo\noonnoo\n.oooo." },
	soccer = { 17, 13, ".xxxx.\nxxkkxx\nkxkkxk\nxxxxxx\nxkxxkx\n.xxxx." },
	football = { 17, 13, "..bbb.\n.bbxBb\nbbxxxb\nbbbxbb\n.bbb.." },
	tennis = { 18, 13, ".EEE.\nExEEE\nEExEE\nEEExE\n.EEE." },
	puck = { 18, 18, "zzzzz\nkkkkk" },
	bat = { 16, 5, "...BBB\n...BBb\n..BBBb\n..BBb.\n..BBb.\n..Bb..\n..Bb..\n.Bb...\n.Bb...\n.nb...\n.n....\n.n...." },
	stick = { 17, 6, "b\nB\nb\nb\nb\nb\nb\nb\nb\nb\nb\nb\nb\nbb\n.xxkxx" },
	racket = { 16, 5, "..rrrr.\n.rXxXxr\n.rxXxXr\n.rXxXxr\n.rxXxXr\n..rrrr.\n...rr..\n...b...\n..bb...\n..b....\n.bb....\n.b....." },
	sword = { 15, 4, "..G..\n.GGg.\n.GGg.\n.GGg.\n.GGg.\n.GGg.\n.GGg.\n.GGg.\nyyyyy\n..b..\n..b..\n..y.." },
	greatsword = { 15, 1, "...G...\n..GGg..\n.GGGgg.\n.GGGgg.\n.GGGgg.\n.GGGgg.\n.GGGgg.\n.GGGgg.\n.GGGgg.\n.GGGgg.\nyyyyyyy\n..nbn..\n...b...\n...b...\n...b...\n...y..." },
	dagger = { 15, 9, "..G..\n.GGg.\n.GGg.\n.GGg.\n.GGg.\nyyyyy\n..b..\n..b.." },
	katana = { 15, 3, ".....G\n....GG\n....Gg\n...GG.\n...Gg.\n...Gg.\n..GG..\n..Gg..\n..Gg..\n.yyyy.\n..k...\n..r...\n..k..." },
	axe = { 17, 4, "b.Gg..\nbGGGg.\nbGGGGg\nbGGGGg\nbGGGg.\nb.Gg..\nb\nb\nb\nb\nb\nb\nn" },
	hammer = pole("ggggggg\ngGGGGGg\ngGGGGGg\nddddddd", 15, 4, 3, 9, "b"),
	spear = pole("..G..\n.GGg.\n.GGg.\n.ggg.\n..r..", 16, 1, 2, 15, "b"),
	staff = pole(".PPP.\nPxPpq\nPPppq\n.pqq.\n.bBb.", 16, 2, 2, 14, "b"),
	wand = { 16, 9, "...Y.\n..YxY\n...Y.\n..n..\n.n...\n.n...\nn...." },
	bow = { 16, 9, ".bb...\n.Xbb..\n.X.bb.\n.X..b.\n.X..bb\nrXBBBBG\n.X..bb\n.X..b.\n.X.bb.\n.Xbb..\n.bb..." },
	blaster = { 15, 12, ".zz......\nzzzzzzzc.\nddgggGccC\ndzzzzzzc.\n.zz.zz...\n.zz......" },
	book = { 16, 12, "MMMMMMM\nMxxMxxM\nMxXMXxM\nMxxMxxM\nMMMMMMM" },
	camera = { 15, 11, "..zz....\nzzzzzzz.\nzrzgggzz\nzzgCxCgz\nzzgCCCgz\nzzzgggzz" },
	phone = { 17, 11, "zzzz\nzCCz\nzCxz\nzccz\nzccz\nzzzz" },
	mic = { 16, 9, "..gGg\n..GgG\n..gGg\n..zz.\n.zz..\n.zz..\n.z..." },
	guitar = { 11, 9, ".........nn\n........nb.\n.......nb..\n.oo...nb...\noooo.nb....\noYoonbo....\nooonkoo....\noonnooo....\n.oooooo....\n..oooo....." },
	pan = { 16, 8, ".zzzzz.\nzzggzzz\nzgGggzz\nzggggzz\n.zzzzz.\n..zz...\n..n....\n..n....\n.n....." },
	wrench = { 16, 7, ".G..G\n.G..g\n.GGgg\n..Gg.\n..Gg.\n..Gg.\n.Gg..\n.Gg..\n.gg.." },
	flask = { 17, 10, ".bb..\n.xx..\n.xx..\nxeeex\nxeEex\nxeeex\n.xxx." },
	gavel = { 16, 9, ".nnnnn.\nnbBBbbn\n.nnnnn.\n...b...\n...b...\n..b....\n..b...." },
	shield = { 15, 11, "ggggggg\ngpPpppg\ngpPwppg\ngpwwwpg\ngppwppg\n.gpppg.\n..ggg.." },
	torch = { 16, 7, "..o..\n.oYo.\n.oyYo\n.royr\n..rr.\n..bb.\n..b..\n..b..\n.nb.." },
	flag = pole("Y......\nbppppp.\nbpPPppp\nbppwwpp\nbppppp.\nbppp...", 17, 2, 0, 12, "b"),
	briefcase = { 15, 15, "..nnn..\nbbbbbbb\nbBBBBBb\nbbbybbb\nbBBBBBb\nbbbbbbb" },
	clipboard = { 16, 11, "..gg..\nbbggbb\nbxxxxb\nbxXXxb\nbxxxxb\nbxXXxb\nbbbbbb" },
	drill = { 15, 12, "yyyyy...\nyYyyygg.\nyyyyyGGGg\n.oo.....\n.oo.....\n.zzz...." },
	hose = { 14, 12, ".....gg..\nrrrrrGGCC\nrrrrrGGCx\n.r...gg..\n.rr......\n..rr.....\n...rr...." },
	sign = pole("rrrrrrr\nrxxxxxr\nrxrrrxr\nrxxxxxr\nrrrrrrr", 15, 4, 3, 10, "b"),
	orb = { 17, 11, ".MMMM.\nMxxMMM\nMxMMMM\nMMMMMm\nMMMMmm\n.mmmm." },
	scythe = pole("bGGGG..\nbbgGGG.\nb...gGG\nb.....g", 17, 3, 0, 14, "b"),
	trident = pole("y.y.y\ny.y.y\nyyyyy\n..y..", 16, 1, 2, 15, "b"),
	brush = { 16, 6, "..pp\n.ppP\n.ppp\n.yy.\n.bb.\n.b..\n.b..\nbb..\nb...\nb..." },
	coin = { 17, 12, ".yyy.\nyYYyo\nyYyyo\nyyyyo\n.ooo." },
	cutlass = { 15, 5, "....GG.\n...GGg.\n..GGg..\n..GGg..\n..GGg..\n..GGg..\n..GGg..\n.yyyyy.\n.yb.y..\n..byy.." },
	gloves = { 4, 14, ".rrr.........rrr.\nrRrrr.......rRrrr\nrrrrr.......rrrrr\n.rrr.........rrr." },
	baton = { 16, 7, "....x\n...xx\n...X.\n..X..\n..X..\n.z...\n.z...\n.z..." },
	controller = { 14, 14, ".zzzzzz.\nzgzzzzrz\nzzzzzzyz\nzz....zz" },
	whip = { 16, 8, ".nnnnn.\nn.....n\n......n\n..nnnn.\n.n.....\n.nn....\n..b....\n.b....." },
	syringe = { 16, 8, "......g\n.....g.\n...xx..\n..xCx..\n.xCx...\nxCx....\n.x.....\ng......" },
	cards = { 15, 11, "xxxx.xxx\nxrrxxkkx\nxrrxxkkx\nxxxxxxxx\n.xxx.xxx" },
} :: { [string]: { any } }

-- Working people: clothes and tools for the professions.
for name, art in {
	scrubcap = { 6, 2, "..pppppppp..\n.ppPPpppppp.\npppppppppppp\nqqqqqqqqqqq.", cover = 6 },
	nurse = { 7, 2, "..xxxxxx.\n.xxxrxxxx\n.xxrrrxxx\n..xxrxxx.", cover = 5 },
	straw = { 3, 3, "....yyyyyyyy....\n...yYYyyyyyyy...\n...rrrrrrrrrr...\nyyyyyyyyyyyyyyyyy", cover = 6 },
	bowler = { 5, 2, "....zzzzzz....\n...zzdzzzzzz..\n...zzzzzzzzz..\n...pppppppppp.\n.zzzzzzzzzzzzz", cover = 6 },
	captain = { 5, 1, "...xxxxxxxx...\n..xxxxxxxxxx..\n..xxxxyyxxxx..\n..UUUUUUUUUU..\n.....zzzzzzzzz", cover = 6 },
	cowboy = { 3, 1, "......bb.bb.....\n.....bbBbBBb....\n.....bbbbbbbb...\nb....nnnnnnnn..b\nbbbbbbbbbbbbbbbb\n..bbbbbbbbbbbb..", cover = 6 },
	aviator = { 6, 2, "..nnnnnnnn..\n.nbbnnnnnnn.\n.nzzzzzzzzz.\n.nzCCzzCCzz.\n.nnnnnnnnnn.", cover = 7 },
	headwrap = { 5, 1, "....pppppp....\n..ppPPpppppp..\n.pPPppwpppppp.\n.pppqqpppqqpp.\n.qqpppqqpppqq.", cover = 6 },
} do
	HeroArt.hat[name] = art
end
for name, art in {
	scrubs = { 6, 12, "..ppsssspp..\n.ppppsspppp.\nppqppppppqpp\nss.pppxpp.ss\nss.pppppp.ss\n...pppppp..." },
	labcoat = { 6, 12, "..xxppppxx..\n.xxxppppxxx.\nxxXxxppxxXxx\nxx.xxppxx.xx\nss.xXppXx.ss\n..xxxppxxx.." },
	hivis = { 6, 12, "..oowwwwoo..\n.ooowwwwooo.\nwwoowwwwooww\nss.YYYYYY.ss\nss.oowwoo.ss\n...YYYYYY..." },
	sweater = { 6, 12, "..qppppppq..\n.pppppppppp.\nppqwpwpwpqpp\npp.pwpwpw.pp\nss.pppppp.ss\n...qqqqqq..." },
} do
	HeroArt.top[name] = art
end
HeroArt.matching.scrubs = true
for name, art in {
	scissors = { 16, 10, "G...G\n.G.G.\n..G..\n.rGr.\nr.r.r\nrr.rr" },
	broom = { 15, 5, "...b.\n...b.\n...b.\n...b.\n..b..\n..b..\n..b..\n..b..\n..b..\n..b..\n.rrr.\n.yyy.\nyyyyy\nyoyoy" },
	saw = { 14, 13, "bb.......\nb.GGGGGGG\nb.GGGGGgg\nbb.g.g.g." },
	shovel = pole(".GGG.\nGGGGg\nGGGGg\n.GGg.", 15, 3, 2, 12, "b"),
	rake = pole("ggggggg\ng.g.g.g", 15, 5, 3, 11, "b"),
	pickaxe = pole(".ggGgg.\ngg.b.gg\ng..b..g", 15, 4, 3, 10, "b"),
	plate = { 15, 12, "..ooo..\n.ryyer.\nxxxxxxx\n.XXXXX." },
	mug = { 16, 12, "xxxx..\nxnnxxx\nxxxx.x\nxxxxxx\nxxxx.." },
	laptop = { 14, 11, ".zzzzzz.\n.zcCccz.\n.zcccCz.\n.zzzzzz.\ngggggggg" },
	microscope = { 16, 10, "..zz..\n..ggz.\n...gg.\n..zg.z\n.z...z\n.zzzzz" },
	stetho = { 16, 9, "z...z\nz...z\n.z.z.\n..z..\n..z..\n.ggg.\n.gxg." },
	letter = { 15, 12, "xxxxxxx\nxXxxxXx\nxxXxXxx\nxxxrxxx\nxxxxxxx" },
	box = { 14, 11, "BBBBBBBB\nBBBxxBBb\nbbbbbbbb\nbbbbbbbb\nbbbbbbbb\nnnnnnnnn" },
	globe = { 16, 10, ".uuuu.\nueeuuu\nueeueu\nuuueeu\n.uuuu.\n..yy..\n.yyyy." },
	ruler = { 17, 5, "yyy\nyyk\nyyy\nykk\nyyy\nyyk\nyyy\nykk\nyyy\nyyk\nyyy\nykk\nyyy" },
	scale = { 14, 9, "....y....\n.yyyyyyy.\n.y..y..y.\nyyy.y.yyy\n....y....\n....y....\n...yyy..." },
	magnifier = { 16, 9, ".ggg.\ngCxCg\ngxCCg\ngCCCg\n.ggg.\n.n...\nnn...\nn...." },
	bouquet = { 15, 9, ".r.y.m.\nrRryYmM\n.reyem.\n..eee..\n..eee..\n...e...\n..xxx.." },
	basket = { 15, 13, "..nnn..\n.n...n.\nererere\nbBbBbBb\nbbbbbbb\n.bbbbb." },
	fish = { 15, 11, ".cc...c\ncCCc.cc\nckCCccc\ncCCc.cc\n.cc...c" },
	rod = { 15, 3, ".....n.\n.....nX\n....n.X\n....n.X\n...n..X\n...n..X\n..n...g\n..n....\n..n....\n.nn....\n.z.....\n.zz....\n.n....." },
	megaphone = { 14, 11, ".....rrr\n..xxxrrr\nxxxxxrrr\n..xxxrrr\n.z...rrr\n.z......" },
	yarn = { 15, 12, ".mmm.X\nmMmMmX\nmmMmX.\nmMmmm.\n.mmm.." },
	wheel = { 15, 10, ".zzzzz.\nz..z..z\nz.zzz.z\nzzzyzzz\nz.zzz.z\nz..z..z\n.zzzzz." },
	paper = { 16, 10, "xxxxx\nxXXXx\nxxxxx\nxXXxx\nxxxxx\nxXXXx\nxxxxx" },
	telescope = { 14, 10, "......yy\n....yyzz\n..zzyyz.\nzzyyz...\nzz......" },
	bucket = { 15, 14, ".g...g.\n.ggggg.\nuuuuuuu\nuCuuuuu\n.uuuuu.\n.uuuuu." },
	lantern = { 16, 11, ".ggg.\n.zzz.\n.zYz.\nzYyYz\nzYyYz\n.zzz." },
	trumpet = { 14, 12, "......yy\nyyyyyyYy\n.y.y.yyy\n.yyyy.yy" },
	clapper = { 15, 11, "zxzxzxz\nxzxzxzx\nzzzzzzz\nzXXXXXz\nzzzzzzz" },
	bone = { 15, 13, "xx....xx\nxxxxxxxx\nXXxxxxXX\nXX....XX" },
	pizza = { 15, 12, "ooooooo\nyryyyry\n.yyryy.\n..yyy..\n...y..." },
	cake = { 15, 11, "...r...\n.RRRRR.\nRxRxRxR\nbBbBbBb\nnnnnnnn" },
	bread = { 15, 13, ".BBBBBB.\nBbBbBbBB\nbbbbbbbb" },
	key = { 16, 9, "yyy..\ny.y..\nyyy..\n.y...\n.y...\n.yy..\n.y...\n.yy.." },
	vase = { 16, 10, ".ooo.\n..r..\n.ooo.\nooooo\nxoxox\nooooo\n.ooo." },
	quill = { 16, 8, "...xx\n..xXx\n..xX.\n.xX..\n.xX..\n.k...\nk...." },
} do
	HeroArt.held[name] = art
end
-- People from history.
for name, art in {
	bicorne = { 3, 0, ".......zzzz.......\n....zzzzzzzzzz....\n..zzzzdzzzuxrzzz..\n.zzzdzzzzzzyzzzzz.\nzzzzzzzzzzzzzzzzzz\nzzzyyyyyyyyyyyyzzz\n.zz............zz.", cover = 6 },
	corinthian = { 4, 0, "...wwwwwwwww....\n..wwWWwwwwwwww..\n.www.yyyyyy.www.\n.ww.yYYyyyyy.ww.\nww.yYYyyyyyyy...\nww.yYyyyyyyyyo..\nww.yyyyyyyyyyo..\nw..yyyooooooyo..\nw..yyy......yo..\n...yyy......yo..\n...oyyy....yyo..\n....oyy....yo...", cover = 24 },
	nemes = { 4, 2, "....yyyyyyyy....\n...yyuuyuuyuyE..\n..yyuuyyuuyyuy..\n..yuuyyuuyyuuy..\n.yyuuyyyyyyyyy..\n.yuuy...........\n.yyuu...........\n.yuuy...........\nyyuuy...........\nyuuyy...........\nyyuuy...........\n.yuuy...........\n..yy............", cover = 24 },
	furhat = { 4, 0, "........r.......\n.......ppp......\n.....ppPPppp....\n...ppPPpppppqq..\n..bBbBbBbBbBbBn.\n..BbBbBbBbBbBbn.\n..bBbBbBbBbBbBn.\n..bBn...........\n..Bbn...........\n...bn...........", cover = 7 },
	uraeus = { 6, 3, ".........Ey.\n.........Yy.\n.yyyyyyyyyyy\n.oyoyoyoyoyo" },
} do
	HeroArt.hat[name] = art
end
HeroArt.top.toga = { 6, 12, "..wwwssspp..\n.wWWwwsppww.\nwwWwwppwwwvw\nss.wppWww.ss\nss.ppwwwv.ss\n..ppwwwwvv.." }
HeroArt.top.ruff = { 6, 12, ".xXxXxXxXxX.\n.pXxXxXxXpp.\nppqpwwwwpqpp\npP.ppwwpp.pp\nxx.ppyypp.xx\n...pppppp..." }
for name, art in {
	apple = { 17, 12, "..n.e.\n..nee.\n.rrnrr\nrRrrrr\nrRrrrr\n.rrrr." },
	violin = { 13, 8, "........nn\n.......nk.\n......nk..\n..oo.nk...\n.ooookoo..\n.oYkknoo..\n..oknoo...\nooknkoo...\noYoooo....\n.oooo....." },
	scroll = { 15, 10, "BBBBBBBB\nnbbbbbbn\n.xxxxxx.\n.xXXXXx.\n.xxxxxx.\n.xXXXxx.\n.xxxxxx.\nnbbbbbbn\nBBBBBBBB" },
	crook = { 15, 2, ".yuyu.\ny....y\nu....u\n.....y\n....yu\n....u.\n...y..\n...u..\n...y..\n...u..\n...y..\n...u..\n...y..\n...u..\n...y..\n...u..\n...y..\n...u.." },
	eagle = pole("yy...yy\nyyyyyyy\n.yYYyy.\n..yyy..\nrrrrrrr\nrryyyrr\nrrrrrrr\nr.r.r.r", 15, 1, 3, 12, "b"),
	mirror = { 15, 7, "..yyy..\n.yCCCy.\nyCxxCCy\nyCxCCCy\nyCCCCcy\n.yCccy.\n..yyy..\n...y...\n...y...\n...o..." },
	playmask = { 15, 10, "xxxxxxx\nxxxxxxx\nxkkxkkx\nxxxxxxx\nxkxxxkx\nxkkkkkx\n.xRRRx.\n..xxx.." },
	twinswords = { 13, 4, "G........G\nGG......GG\n.Gg....GG.\n.GGg..GGg.\n..GGgGGg..\n...GGGg...\n...gGGg...\n..GGggGg..\n..yy..yy..\n.yk....ky.\n.r......r.\n.k......k." },
} do
	HeroArt.held[name] = art
end
for _, part in { "hair", "hat", "top", "legs", "face", "back", "held" } do
	local into = (HeroArt :: any)[part]
	for name, art in AnimeArt[part] do
		assert(not into[name], "drawn twice: " .. name)
		into[name] = art
	end
end
for _, name in { "battlegi", "kimono", "pilot", "mantle" } do
	HeroArt.matching[name] = true
end
return HeroArt
