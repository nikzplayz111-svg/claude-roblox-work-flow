--!strict
-- Larger set pieces. p/P/q = main colour, w/W/v = second colour.
return {
	-- case: lid and body are separate so the lid can fly open
	caseLid = [[
....pppppppppppppppppp....
..ppPPPPPPPPPPPPPPPPpppp..
.pPPPPPPPPPPPPPPPPPPPpppp.
.pPPwwPPPPPPPPPPPPPPwwppq.
pPPPwwPPPPPPPPPPPPPPwwpppq
pPPPwwPPPPPPPPPPPPPPwwpppq
pPPPwwPPPPPPPPPPPPPPwwppqq
pppqwwqqqqqqqqqqqqqqwwqqqq
yyyyyyyyyyYYYYYYyyyyyyyyyo
oooooooooyYzzzzYyooooooooo]],
	caseBody = [[
qqqqvvqqqyYzkkzYyqqqvvqqqq
pPPPwwPPPyYzkkzYyPppwwpppq
pPPPwwPPPyyYYYYyyPppwwpppq
pPPPwwPPPPyyyyyyPPppwwpppq
pPPPwwPPPPPPPPPPPPppwwpppq
pPPPwwPPPPPPPPPPPpppwwpppq
pPPPwwPPPPPPPPPPppppwwpppq
pPPPwwPPPPPPPPPpppppwwppqq
pPPpwwppppppppppppppwwpqqq
qqqqvvqqqqqqqqqqqqqqvvqqqq
.dddddd............dddddd.]],
	-- dungeon scenery (drawn in the palette's back and mid colours)
	trees = [[
.........pp.........
........pppp........
......pppPpppp......
.....ppPPppppppp....
...pppPPppppqpppp...
..ppppppppppppqppp..
....pppPpppqqqpp....
...ppPPppppppppppp..
..ppPPpppppppqqpppp.
.pppppppqpppppppqppp
ppppPPpppppqppppppqp
.pppPpppppppppqppqp.
...pppqqpppqqppqp...
.........vw.........
.........vw.........
........vvw.........
........vwww........
.......vvvwww.......]],
	pillars = [[
pppppppppppppp
qPPPPPPPpppppq
.qPPPPPpppppq.
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
..pPPqPpqppq..
.pPPPPPpppppq.
pPPPPPPpppppqq
qqqqqqqqqqqqqq]],
	graves = [[
......pp......
......pp......
....pppppp....
......pp......
......pp......
....pppppp....
..ppPPpppppp..
.pPPPpppppppq.
.pPPppppppppq.
.pPpqqqqqqppq.
.pPpppppppppq.
.pPppqqqqpppq.
.pppppppppppq.
.ppppppppppqq.
pppppppppppqqq
wwwwwwwwwwwwww]],
	ruins = [[
....p.........pp....
...ppp...ppppppp....
..pPpppppPPpppppq...
..pPPqqpPPqqpppqq...
..pPp.......pppq....
..pPp.......pppq....
..pPp........ppq....
..pPp........ppq....
.ppPpp......pppqq...
.pPPpp......pppqq...
.pPppq......pppqq.p.
.ppppq..pp..ppqqqppp
ppppppppPpppppqqqppq]],
	spikes = [[
........p...........
.......pp...........
.......pPp......p...
......pPPp.....pp...
......pPPpp....pPp..
..p...pPppp...pPPp..
..pp.pPPppq...pPppp.
.pPp.pPPpppq.pPPppq.
.pPppPPppppq.pPPppq.
pPPppPPpppppqPPpppqq
pPppPPPppppqqPPpppqq
pPppPPpppppqpPppppqq]],
	towers = [[
......pp............
......pp.....pppp...
...pppppp....pPPp...
...pPPppq...ppPPppp.
...pwpwpq...pwpwpwq.
...pPpppq...pPPpppq.
.pppwpwpqppppwpwpwq.
.pPpPpppqPPpppPpppq.
.pwpwpwpqwpwpwpwpwq.
.pPpPpppqPPpppPpppq.
.pwpwpwpqwpwpwpwpwq.
.pPpPpppqPPpppPpppq.
.pwpwpwpqwpwpwpwpwq.
.pPpPpppqPPpppPpppq.
.pwpwpwpqwpwpwpwpwq.]],
	crystals = [[
.........P..........
........PPp.........
........PPp.........
.......PPPpp........
.......PPPpp....P...
..P....PPPppq..PPp..
.PPp...PPPppq..PPp..
.PPpq..PPPppq.PPPpq.
.PPpq.PPPPppq.PPPpq.
PPPppqPPPPpppqPPppqq
PPPppqPPPPpppqPPppqq
.ppppqqpppppqqppppq.]],
	cloud = [[
......pppp........
...pppPPPPpp.ppp..
..pPPPPPPPPpppPPp.
.pPPPPPPPPPPPPPPPp
ppPPPPPPPPPPPPPPpp
.qqqqqqqqqqqqqqqq.]],
} :: { [string]: string }
