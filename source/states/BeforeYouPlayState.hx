package states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
 * "Before you wanna play" - layar pembuka yang muncul SEBELUM layar judul / menu.
 *
 * Utena + pertanyaan "Do you love Gushing Over Magical Girls?" dengan pilihan Yes / No.
 *   YES -> wajah gugup kena glitch, berganti gambar lama, teks "How delightful..." muncul, lalu lanjut ke layar judul.
 *   NO  -> "JUST GO AWAY, YOU LITTLE!!!" lalu game ditutup.
 *
 * Semua gambar / font / suara DIBACA DARI FOLDER MOD (mods/GushingMod/...), sama seperti skrip Lua-nya:
 *   images/bywp_portrait.png + .xml, images/bywp_gugup.png, images/bywp_gugup_g1..g6.png
 *   fonts/BeforeYouPlay.ttf
 *   sounds/byp_intro.ogg, byp_type.ogg, byp_glitch1..4.ogg, byp_corrupt.ogg
 */
typedef BypStep = {t:Float, f:Void->Void};

class BeforeYouPlayState extends MusicBeatState
{
	// ===== PENGATURAN =====
	static final ENABLED:Bool = true;            // false = lewati layar ini
	static final SHOW_ONLY_ONCE:Bool = false;    // true = setelah memilih Yes, tidak muncul lagi
	static final INTRO_SPEED:Float = 1.0;        // 1.0 = seperti semula, 1.25 = lebih cepat 25%
	static final FONT:String = 'BeforeYouPlay.ttf';
	static final WAIT_BEFORE_TYPING:Float = 0.7;
	static final TYPE_SPEED_Q:Float = 0.06;
	static final TYPE_SPEED_Y:Float = 0.028;
	static final GLITCH_FPS:Float = 18;

	// Posisi (layar 1280x720)
	static final PORTRAIT_X:Float = 107;
	static final PORTRAIT_Y:Float = 116;
	static final Q_CX:Float = 890;  static final Q_TOP:Float = 150; static final Q_SIZE:Int = 66; static final Q_PITCH:Float = 90;
	static final J_CX:Float = 905;  static final J_TOP:Float = 275; static final J_SIZE:Int = 72; static final J_PITCH:Float = 96;
	static final H_CX:Float = 905;  static final H_TOP:Float = 215; static final H_SIZE:Int = 54; static final H_PITCH:Float = 72;
	static final TEXT_MIN_LEFT:Float = 575;
	static final TEXT_MAX_RIGHT:Float = 1255;
	static final OPT_SIZE:Int = 50;
	static final YES_X:Float = 708;
	static final NO_X:Float = 1088;
	static final OPT_Y:Float = 477;

	static final Q_LINES:Array<String> = ['Do you love', '"Gushing Over', 'Magical Girls"?'];
	static final J_LINES:Array<String> = ['JUST GO AWAY,', 'YOU LITTLE!!!'];
	static final H_LINES:Array<String> = ['How delightful,', 'you can play this mod.', 'But be careful, the file', 'might be corrupted...'];

	// frame potret: 0 normal, 1 gelap, 2 bertanduk, 3..24 frame glitch
	static final FRAME_NORMAL:Int = 0;
	static final FRAME_DARK:Int = 1;
	static final FRAME_HORN:Int = 2;
	// Gambar setelah memilih YES (setelah glitch). FRAME_NORMAL = gambar awal yang lama (tersenyum).
	// Ganti ke FRAME_HORN untuk versi bertanduk.
	static final YES_FRAME:Int = FRAME_NORMAL;

	var portrait:FlxSprite;
	var nervousSpr:FlxSprite;
	var ngSprs:Array<FlxSprite> = [];

	var qLines:Array<FlxText> = [];
	var jLines:Array<FlxText> = [];
	var hLines:Array<FlxText> = [];
	var lineInfo:Map<FlxText, {x:Float, top:Float, full:String, size:Int, curW:Float}> = new Map();

	var yesTxt:FlxText;
	var noTxt:FlxText;
	var cursor:FlxSprite;
	var bars:Array<FlxSprite> = [];

	var phase:String = 'fadein';
	var pt:Float = 0;
	var now:Float = 0;
	var sel:Int = 0;          // 0 belum, 1 yes, 2 no
	var nervous:Bool = true;
	var yesReveal:Bool = false;
	var textGlitchUntil:Float = -1;
	var leaving:Bool = false;

	var seq:Array<BypStep> = null;
	var seqT:Float = 0;
	var seqI:Int = 0;

	var typing:{tags:Array<FlxText>, li:Int, ci:Int, speed:Float, acc:Float, n:Int, onDone:Void->Void} = null;
	var glitch:{kind:String, untilT:Float, acc:Float, nerv:Bool} = null;

	override function create()
	{
		FlxTransitionableState.skipNextTransOut = true;
		super.create();
		FlxG.mouse.visible = false;

		if (!ENABLED || (SHOW_ONLY_ONCE && FlxG.save.data != null && FlxG.save.data.bywpAccepted == true))
		{
			leaving = true;
			goToTitle();
			return;
		}

		bgColor = FlxColor.BLACK;

		// ---- potret ----
		portrait = new FlxSprite(PORTRAIT_X, PORTRAIT_Y);
		portrait.frames = Paths.getSparrowAtlas('bywp_portrait');
		for (i in 0...25)
			portrait.animation.addByIndices('f' + i, 'p', [i], '', 24, false);
		portrait.animation.play('f' + FRAME_NORMAL, true);
		portrait.antialiasing = true;
		portrait.alpha = 0;
		add(portrait);

		nervousSpr = new FlxSprite(PORTRAIT_X, PORTRAIT_Y);
		nervousSpr.loadGraphic(Paths.image('bywp_gugup'));
		nervousSpr.antialiasing = true;
		nervousSpr.alpha = 0;
		add(nervousSpr);

		for (i in 1...7)
		{
			var s = new FlxSprite(PORTRAIT_X, PORTRAIT_Y);
			s.loadGraphic(Paths.image('bywp_gugup_g' + i));
			s.antialiasing = true;
			s.alpha = 0;
			add(s);
			ngSprs.push(s);
		}

		// ---- teks ----
		for (i in 0...Q_LINES.length) qLines.push(makeLine(Q_LINES[i], Q_SIZE, Q_CX, Q_TOP + i * Q_PITCH, false));
		for (i in 0...J_LINES.length) jLines.push(makeLine(J_LINES[i], J_SIZE, J_CX, J_TOP + i * J_PITCH, true));
		for (i in 0...H_LINES.length) hLines.push(makeLine(H_LINES[i], H_SIZE, H_CX, H_TOP + i * H_PITCH, true));

		yesTxt = makeOption('Yes', YES_X);
		noTxt = makeOption('No', NO_X);

		cursor = new FlxSprite(0, 0);
		cursor.makeGraphic(100, 100, FlxColor.WHITE);
		cursor.alpha = 0;
		add(cursor);

		for (i in 0...8)
		{
			var b = new FlxSprite(0, 0);
			b.makeGraphic(120, 8, FlxColor.WHITE);
			b.alpha = 0;
			add(b);
			bars.push(b);
		}

		playSnd('byp_intro', 0.7);
	}

	function makeLine(str:String, size:Int, cx:Float, top:Float, clamp:Bool):FlxText
	{
		var t = new FlxText(0, top, 0, str, size);
		t.setFormat(Paths.font(FONT), size, FlxColor.WHITE, LEFT);
		var w:Float = t.textField.textWidth + 4;
		if (w < size * 1.5) w = str.length * size * 0.5; // perkiraan kalau pengukuran gagal
		var x:Float = cx - w / 2;
		if (clamp)
		{
			if (x + w > TEXT_MAX_RIGHT) x = TEXT_MAX_RIGHT - w;
			if (x < TEXT_MIN_LEFT) x = TEXT_MIN_LEFT;
		}
		t.x = x;
		t.text = '';
		t.alpha = 0.01;
		add(t);
		lineInfo.set(t, {x: x, top: top, full: str, size: size, curW: 0});
		return t;
	}

	function makeOption(str:String, cx:Float):FlxText
	{
		var t = new FlxText(0, OPT_Y, 0, str, OPT_SIZE);
		t.setFormat(Paths.font(FONT), OPT_SIZE, FlxColor.WHITE, LEFT);
		var w:Float = t.textField.textWidth + 4;
		if (w < OPT_SIZE) w = 100;
		t.x = cx - w / 2;
		t.color = 0xFFBBBBBB;
		t.alpha = 0.01;
		add(t);
		return t;
	}

	function playSnd(name:String, vol:Float)
	{
		var s = Paths.sound(name);
		if (s != null) FlxG.sound.play(s, vol);
	}

	// ---------- potret & glitch ----------
	function goPortrait()
	{
		nervous = false;
		nervousSpr.alpha = 0;
		for (s in ngSprs) s.alpha = 0;
		portrait.alpha = 1;
	}

	function showNG(k:Int)
	{
		nervousSpr.alpha = 0;
		for (i in 0...ngSprs.length)
		{
			ngSprs[i].alpha = (i == k) ? 1 : 0;
			ngSprs[i].x = PORTRAIT_X + ((i == k) ? FlxG.random.int(-14, 14) : 0);
		}
	}

	function endNG()
	{
		for (s in ngSprs) s.alpha = 0;
		if (nervous) nervousSpr.alpha = 1;
	}

	function setFrame(i:Int)
	{
		if (nervous) goPortrait();
		portrait.animation.play('f' + i, true);
	}

	function startGlitch(kind:String, dur:Float)
	{
		var nerv:Bool = nervous && kind == 'normal';
		if (nervous && !nerv) goPortrait();
		glitch = {kind: kind, untilT: now + dur, acc: 0, nerv: nerv};
		if (nerv) showNG(FlxG.random.int(0, 5));
	}

	function stopGlitch()
	{
		if (glitch != null && glitch.nerv) endNG();
		glitch = null;
		if (yesReveal) setFrame(YES_FRAME);
	}

	function glitchSet(kind:String):Array<Int>
	{
		switch (kind)
		{
			case 'normal': return [3, 4, 5, 6, 7, 8, 21, 22];
			case 'dark': return [9, 10, 11, 12, 13, 14];
			case 'noise': return [21, 22, 23, 24];
			default: return [15, 16, 17, 18, 19, 20, 23, 24];
		}
	}

	// ---------- teks ----------
	function lineAlpha(tags:Array<FlxText>, a:Float)
	{
		for (t in tags) t.alpha = a;
	}

	function showAll(tags:Array<FlxText>)
	{
		for (t in tags)
		{
			t.text = lineInfo.get(t).full;
			t.alpha = 1;
		}
	}

	function startTyping(tags:Array<FlxText>, speed:Float, onDone:Void->Void)
	{
		typing = {tags: tags, li: 0, ci: 0, speed: speed, acc: 0, n: 0, onDone: onDone};
		lineAlpha(tags, 1);
		for (t in tags) t.text = '';
		cursor.alpha = 1;
	}

	function cursorFollow(t:FlxText)
	{
		var d = lineInfo.get(t);
		var w:Float = t.textField.textWidth + 4;
		if (w < d.curW) w = d.curW; // lebar tidak boleh mundur (hindari kursor loncat)
		d.curW = w;
		var S:Float = d.size * 0.95;
		var k:Float = S / 100;
		cursor.scale.set(k, k);
		cursor.updateHitbox();
		cursor.x = d.x + w + d.size * 0.03;
		cursor.y = d.top + d.size * 0.43;
	}

	// ---------- urutan kejadian ----------
	function startSeq(list:Array<BypStep>)
	{
		seq = list;
		seqT = 0;
		seqI = 0;
	}

	function seqNo()
	{
		startSeq([
			{t: 0.00, f: function() playSnd('byp_type', 0.5)},
			{t: 0.35, f: function() { playSnd('byp_glitch1', 0.8); startGlitch('normal', 1.1); }},
			{t: 0.50, f: function() { lineAlpha(qLines, 0); yesTxt.alpha = 0; }},
			{t: 1.45, f: function() { stopGlitch(); setFrame(FRAME_DARK); }},
			{t: 2.70, f: function() {
				noTxt.alpha = 0;
				playSnd('byp_glitch2', 0.8);
				showAll(jLines);
				textGlitchUntil = now + 0.8;
			}},
			{t: 5.70, f: function() { playSnd('byp_glitch3', 0.8); startGlitch('dark', 1.2); textGlitchUntil = now + 1.2; }},
			{t: 6.90, f: function() { stopGlitch(); portrait.alpha = 0; lineAlpha(jLines, 0); }},
			{t: 7.90, f: function() quitGame()}
		]);
	}

	function seqYes()
	{
		startSeq([
			{t: 0.40, f: function() { lineAlpha(qLines, 0); noTxt.alpha = 0; }},
			{t: 1.90, f: function() yesTxt.alpha = 0},
			{t: 3.00, f: function() { playSnd('byp_glitch4', 0.8); startGlitch('normal', 0.9); }},
			{t: 3.90, f: function() { startGlitch('horn', 0.01); glitch = {kind: 'noise', untilT: now + 0.5, acc: 0, nerv: false}; }},
			{t: 4.40, f: function() startGlitch('horn', 0.5)},
			{t: 4.90, f: function() { stopGlitch(); yesReveal = true; setFrame(YES_FRAME); }},
			{t: 5.10, f: function() startTyping(hLines, TYPE_SPEED_Y, function() cursor.alpha = 0)},
			{t: 8.80, f: function() { playSnd('byp_corrupt', 0.9); startGlitch('horn', 1.5); textGlitchUntil = now + 2.5; }},
			{t: 11.30, f: function() { startGlitch('horn', 1.2); textGlitchUntil = now + 1.5; }},
			{t: 13.60, f: function() { startGlitch('horn', 1.4); textGlitchUntil = now + 1.4; }},
			{t: 15.60, f: function() { startGlitch('horn', 0.9); textGlitchUntil = now + 1.0; }},
			{t: 16.60, f: function() { stopGlitch(); portrait.alpha = 0; }},
			{t: 17.40, f: function() { lineAlpha(hLines, 0); textGlitchUntil = -1; }},
			{t: 18.40, f: function() finishIntro()}
		]);
	}

	function choose(which:Int)
	{
		if (phase != 'choice') return;
		phase = 'chosen';
		sel = which;
		yesTxt.color = (which == 1) ? FlxColor.WHITE : 0xFF777777;
		noTxt.color = (which == 2) ? FlxColor.WHITE : 0xFF777777;
		if (which == 1) seqYes(); else seqNo();
	}

	function highlight(which:Int)
	{
		yesTxt.color = (which == 1) ? FlxColor.WHITE : 0xFFBBBBBB;
		noTxt.color = (which == 2) ? FlxColor.WHITE : 0xFFBBBBBB;
	}

	function inBox(mx:Float, my:Float, cx:Float):Bool
	{
		return mx >= cx - 130 && mx <= cx + 130 && my >= OPT_Y - 50 && my <= OPT_Y + 100;
	}

	function quitGame()
	{
		if (leaving) return;
		leaving = true;
		lime.system.System.exit(0);
	}

	function finishIntro()
	{
		if (SHOW_ONLY_ONCE && FlxG.save.data != null)
		{
			FlxG.save.data.bywpAccepted = true;
			FlxG.save.flush();
		}
		goToTitle();
	}

	function goToTitle()
	{
		leaving = true;
		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = true;
		MusicBeatState.switchState(new TitleState());
	}

	// ---------- update ----------
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (leaving || portrait == null) return;

		elapsed *= INTRO_SPEED;
		now += elapsed;
		pt += elapsed;

		if (phase == 'fadein')
		{
			var a:Float = Math.min(1, pt / 0.6);
			if (nervous) nervousSpr.alpha = a; else portrait.alpha = a;
			if (pt >= WAIT_BEFORE_TYPING + 0.6)
			{
				phase = 'typingQ';
				startTyping(qLines, TYPE_SPEED_Q, function() {
					phase = 'showopts';
					pt = 0;
				});
			}
		}
		else if (phase == 'showopts')
		{
			// kursor berkedip sebentar di ujung tulisan, lalu Yes / No muncul
			cursor.alpha = (Math.floor(pt / 0.17) % 2 == 0) ? 1 : 0;
			if (pt >= 0.6)
			{
				cursor.alpha = 0;
				yesTxt.alpha = 1;
				noTxt.alpha = 1;
				phase = 'choice';
			}
		}

		// mengetik
		if (typing != null)
		{
			typing.acc += elapsed;
			while (typing != null && typing.acc >= typing.speed)
			{
				typing.acc -= typing.speed;
				var t:FlxText = typing.tags[typing.li];
				var d = lineInfo.get(t);
				var full:String = d.full;
				if (typing.ci == 0) d.curW = 0;
				typing.ci++;
				// spasi diketik bersama huruf berikutnya (lebar teks berakhir spasi tidak terbaca benar)
				if (full.charAt(typing.ci - 1) == ' ' && typing.ci < full.length) typing.ci++;
				t.text = full.substr(0, typing.ci);
				var ch:String = full.charAt(typing.ci - 1);
				if (ch != ' ')
				{
					typing.n++;
					var every:Int = (typing.speed < 0.05) ? 3 : 2;
					if (typing.n % every == 0) playSnd('byp_type', 0.35);
				}
				if (typing.ci >= full.length)
				{
					typing.li++;
					typing.ci = 0;
					if (typing.li >= typing.tags.length)
					{
						var cb = typing.onDone;
						typing = null;
						if (cb != null) cb();
					}
				}
			}
			if (typing != null) cursorFollow(typing.tags[typing.li]);
		}

		// pilihan
		if (phase == 'choice')
		{
			var tapped:Bool = false;
			var mx:Float = -1000;
			var my:Float = -1000;
			#if mobile
			for (touch in FlxG.touches.list)
			{
				if (touch != null && touch.justPressed)
				{
					tapped = true;
					mx = touch.x;
					my = touch.y;
				}
			}
			#else
			mx = FlxG.mouse.x;
			my = FlxG.mouse.y;
			tapped = FlxG.mouse.justPressed;
			if (inBox(mx, my, YES_X)) highlight(1);
			else if (inBox(mx, my, NO_X)) highlight(2);
			else if (sel == 0) highlight(0);
			#end
			if (tapped)
			{
				if (inBox(mx, my, YES_X)) choose(1);
				else if (inBox(mx, my, NO_X)) choose(2);
			}
			if (phase == 'choice')
			{
				if (controls.UI_LEFT_P) { sel = 1; highlight(1); }
				if (controls.UI_RIGHT_P) { sel = 2; highlight(2); }
				if (controls.ACCEPT && sel > 0) choose(sel);
			}
		}

		// urutan Yes / No
		if (seq != null)
		{
			seqT += elapsed;
			while (seq != null && seqI < seq.length && seqT >= seq[seqI].t)
			{
				var f = seq[seqI].f;
				seqI++;
				f();
				if (leaving) return;
			}
		}

		// glitch karakter
		if (glitch != null)
		{
			if (now >= glitch.untilT)
			{
				if (glitch.nerv) endNG();
				glitch = null;
				if (yesReveal) setFrame(YES_FRAME);
			}
			else
			{
				glitch.acc += elapsed;
				if (glitch.acc >= 1 / GLITCH_FPS)
				{
					glitch.acc = 0;
					if (glitch.nerv)
						showNG(FlxG.random.int(0, 5));
					else
					{
						var set:Array<Int> = glitchSet(glitch.kind);
						setFrame(set[FlxG.random.int(0, set.length - 1)]);
						portrait.x = PORTRAIT_X + FlxG.random.int(-14, 14);
					}
				}
			}
		}
		else
			portrait.x = PORTRAIT_X;

		// glitch teks (getar + batang putih)
		if (now < textGlitchUntil)
		{
			for (tags in [jLines, hLines])
			{
				for (t in tags)
				{
					var d = lineInfo.get(t);
					if (t.alpha > 0)
					{
						t.x = d.x + FlxG.random.int(-18, 18);
						t.alpha = 0.5 + FlxG.random.float() * 0.5;
					}
				}
			}
			for (b in bars)
			{
				if (FlxG.random.float() < 0.5)
				{
					b.alpha = 0.9;
					b.x = 600 + FlxG.random.int(0, 560);
					b.y = 220 + FlxG.random.int(0, 260);
					b.scale.x = 0.3 + FlxG.random.float() * 2.5;
				}
				else
					b.alpha = 0;
			}
		}
		else if (textGlitchUntil > 0)
		{
			textGlitchUntil = -1;
			for (b in bars) b.alpha = 0;
			for (t => d in lineInfo) t.x = d.x;
		}
	}
}
